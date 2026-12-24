#!/usr/bin/env bash
# Which test suites a change needs — one rule for CI and the local quality gate, so they cannot
# disagree about what a change touches.
#
#   scope.sh [--config <file>] <base> <head>
#       Run from the project root. Diffs <base>...<head> and prints, in GITHUB_OUTPUT's key=value
#       form, one line per configured suite:
#         suite.<name>=true|false
#       and, only when `environment` is configured, whether the change touches its resource:
#         deploy=true|false
#       followed on stderr by the paths that decided each true. With --config <file>, suites,
#       skipGlobs, environment and resources are read from <file> (e.g. the gatekeeper's trusted
#       base-branch config) instead of $CODEO_STATE_DIR/config.json. With no suites configured it
#       prints nothing and exits 0, before any diff. With suites configured, a revision that does
#       not resolve prints one `scope:` line on stderr and exits 1, with nothing on stdout. Renames
#       are off (`--no-renames`), so a rename lists both its old and its new path and a deletion
#       counts.
#
#   scope.sh [--config <file>] --delivered-since <base> <revision> <head>
#       The same answer for the branch's own delivery since <revision> (the revision last put on
#       the environment): only the paths that changed between <revision> and <head> and are in the
#       branch's delivery against <base>, at <head> (`git diff <base>...<head>`) or at <revision>
#       (`git diff <base>...<revision>`). Code that arrived by merging <base> after <revision> is
#       in the first set but in neither delivery, so it does not by itself flip `deploy=` to true;
#       a path the branch changed before <revision> and <base> changed after it stays; so does one
#       the branch changed before <revision> and reverted after it, though it no longer differs
#       from <base>. Every line the script prints, suites included,
#       is judged over that set. An unresolvable <base>, <revision> or <head> is the same
#       `scope: cannot diff` exit 1.
#
#   The rule: paths matching `skipGlobs` are ignored; a suite is true if any remaining path
#   matches one of its `paths`; a remaining path matching NO suite's `paths` makes EVERY suite
#   true. The skip list names what is safe to ignore rather than what is code, so a path nobody
#   thought about runs everything: missing a skip costs minutes, missing a run ships a broken build.
#   `deploy` looks at every changed path, skipped or not, against the `paths` of the entry in
#   `resources` that `environment.resource` names.
#
#   Glob semantics (matched against the whole repo-relative path, "/" separated):
#     *    any run of characters within one path segment (never "/")
#     ?    one character within a segment
#     **   any run of characters across segments; "**/" also matches no directory at all,
#          so "src/**/x.cs" matches "src/x.cs"
#     everything else is literal (no brackets, braces or extglob)
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"

scope_cfg_file=""
if [[ ${1:-} == --config ]]; then
    if [[ $# -lt 3 || -z ${2:-} ]]; then
        echo "usage: scope.sh [--config <file>] <base> <head>" >&2
        echo "       scope.sh [--config <file>] --delivered-since <base> <revision> <head>" >&2
        exit 1
    fi
    scope_cfg_file=$2
    shift 2
fi

delivered_base=""
if [[ ${1:-} == --delivered-since ]]; then
    if [[ $# -ne 4 ]]; then
        echo "usage: scope.sh --delivered-since <base> <revision> <head>" >&2
        exit 1
    fi
    delivered_base=$2
    shift 2
elif [[ $# -ne 2 ]]; then
    echo "usage: scope.sh [--config <file>] <base> <head>" >&2
    echo "       scope.sh [--config <file>] --delivered-since <base> <revision> <head>" >&2
    exit 1
fi

scope_cfg() {
    if [[ -n $scope_cfg_file ]]; then
        [[ -r $scope_cfg_file ]] || codeo_die "cannot read $scope_cfg_file"
        local out
        out=$(jq -er "$1" "$scope_cfg_file" 2>/dev/null) || return 1
        [[ -n $out && $out != "null" ]] || return 1
        printf '%s\n' "$out"
    else
        codeo_cfg "$1"
    fi
}

# Translates a glob to an anchored extended regex, one character at a time so that a path
# containing regex metacharacters or spaces is matched literally.
glob_to_regex() {
    local glob=$1 re='' i=0 c
    while ((i < ${#glob})); do
        c=${glob:i:1}
        if [[ $c == '*' ]]; then
            if [[ ${glob:i:2} == '**' ]]; then
                if [[ ${glob:i+2:1} == '/' ]]; then
                    re+='(.*/)?'
                    i=$((i + 3))
                else
                    re+='.*'
                    i=$((i + 2))
                fi
            else
                re+='[^/]*'
                i=$((i + 1))
            fi
            continue
        elif [[ $c == '?' ]]; then
            re+='[^/]'
        elif [[ $c =~ [][\\.^\$+\(\)\{\}\|] ]]; then
            re+="\\$c"
        else
            re+=$c
        fi
        i=$((i + 1))
    done
    printf '^%s$' "$re"
}

# matches_any <path> <regex>... — success when the path matches one of the regexes.
matches_any() {
    local path=$1 re
    shift
    for re in "$@"; do
        if [[ $path =~ $re ]]; then return 0; fi
    done
    return 1
}

# Reads the glob list printed by a scope_cfg filter into the named array; empty when absent.
read_globs() {
    local -n out=$1
    local line regexes
    out=()
    regexes=$(scope_cfg "$2" || true)
    while IFS= read -r line; do
        if [[ -n $line ]]; then out+=("$(glob_to_regex "$line")"); fi
    done <<<"$regexes"
}

# A command substitution below would swallow an unusable config's exit and skip every suite
# silently, so the config is checked here, at the top level, where its exit ends the script.
if [[ -n $scope_cfg_file ]]; then
    [[ -r $scope_cfg_file ]] || codeo_die "cannot read $scope_cfg_file"
    jq -e 'type == "object" and (.schema | type == "number")' "$scope_cfg_file" >/dev/null 2>&1 \
        || codeo_die "invalid JSON or missing .schema in $scope_cfg_file"
else
    codeo_cfg_required .schema >/dev/null
fi

suite_names=()
if names=$(scope_cfg '.suites[]?.name'); then
    while IFS= read -r line; do suite_names+=("$line"); done <<<"$names"
fi
# Nothing to decide; answering would only invent suites.
if [[ ${#suite_names[@]} -eq 0 ]]; then
    exit 0
fi

# The diff runs on its own, into a file, because a failure inside a process substitution never
# reaches `set -e`: an unresolvable revision would read as "nothing changed" and skip every suite.
# -z keeps a path with a newline or unusual bytes in one piece, unquoted.
diff_file=$(mktemp)
trap 'rm -f "$diff_file"' EXIT
git diff --name-only -z --no-renames "$1...$2" >"$diff_file" 2>/dev/null \
    || { echo "scope: cannot diff $1...$2 (unresolvable revision?)" >&2; exit 1; }
changed=()
if [[ -n $delivered_base ]]; then
    # The branch's own delivery, read the same way and kept as a set to intersect with.
    delivered_file=$(mktemp)
    trap 'rm -f "$diff_file" "$delivered_file"' EXIT
    git diff --name-only -z --no-renames "$delivered_base...$2" >"$delivered_file" 2>/dev/null \
        || { echo "scope: cannot diff $delivered_base...$2 (unresolvable revision?)" >&2; exit 1; }
    # What the branch had already delivered when <revision> was deployed: a path in it is running
    # the branch's version, so it still counts after the branch reverts it to the base's content.
    # Code that arrived by merging <base> after <revision> is not in it, so #17 holds.
    git diff --name-only -z --no-renames "$delivered_base...$1" >>"$delivered_file" 2>/dev/null \
        || { echo "scope: cannot diff $delivered_base...$1 (unresolvable revision?)" >&2; exit 1; }
    declare -A delivered=()
    while IFS= read -r -d '' path; do
        delivered[$path]=1
    done <"$delivered_file"
    while IFS= read -r -d '' path; do
        if [[ -n ${delivered[$path]:-} ]]; then changed+=("$path"); fi
    done <"$diff_file"
else
    while IFS= read -r -d '' path; do
        changed+=("$path")
    done <"$diff_file"
fi

skip_res=()   # filled through the nameref in read_globs
read_globs skip_res '.skipGlobs[]?'

remaining=()
for path in ${changed[@]+"${changed[@]}"}; do
    if ! matches_any "$path" ${skip_res[@]+"${skip_res[@]}"}; then
        remaining+=("$path")
    fi
done

# One array of regexes per suite (suite_res_<index>; bash has no nested arrays), loaded once:
# reading them inside the path loop spawns a jq per suite per path.
for i in "${!suite_names[@]}"; do
    read_globs "suite_res_$i" ".suites[$i].paths[]?"
done
declare -A suite_deciding=()   # suite index -> newline list of deciding paths
unknown=()
for path in ${remaining[@]+"${remaining[@]}"}; do
    known=false
    for i in "${!suite_names[@]}"; do
        declare -n suite_res="suite_res_$i"
        if matches_any "$path" ${suite_res[@]+"${suite_res[@]}"}; then
            known=true
            suite_deciding[$i]+="$path"$'\n'
        fi
    done
    if [[ $known != true ]]; then unknown+=("$path"); fi
done

for i in "${!suite_names[@]}"; do
    name=${suite_names[$i]}
    deciding=${suite_deciding[$i]:-}
    if [[ ${#unknown[@]} -gt 0 ]]; then
        # Fail-safe: a path no suite claims could affect any of them.
        printf 'scope: suite %s needed for unclassified paths:\n' "$name" >&2
        printf '  %s\n' "${unknown[@]}" >&2
        echo "suite.$name=true"
    elif [[ -n $deciding ]]; then
        printf 'scope: suite %s needed for:\n' "$name" >&2
        printf '%s' "$deciding" | sed 's/^/  /' >&2
        echo "suite.$name=true"
    else
        echo "suite.$name=false"
    fi
done

if resource=$(scope_cfg '.environment.resource'); then
    # Escape the name for jq by passing it as an argument rather than splicing it into the filter.
    cfg_path=${scope_cfg_file:-$CODEO_STATE_DIR/config.json}
    deploy_paths=$(jq -r --arg r "$resource" '.resources[]? | select(.name == $r) | .paths[]?' "$cfg_path")
    deploy_res=()
    while IFS= read -r line; do
        if [[ -n $line ]]; then deploy_res+=("$(glob_to_regex "$line")"); fi
    done <<<"$deploy_paths"
    deploy=false
    for path in ${changed[@]+"${changed[@]}"}; do
        if matches_any "$path" ${deploy_res[@]+"${deploy_res[@]}"}; then
            deploy=true
            echo "scope: deploy needed for: $path" >&2
        fi
    done
    echo "deploy=$deploy"
fi
