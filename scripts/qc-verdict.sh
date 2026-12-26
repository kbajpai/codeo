#!/usr/bin/env bash
# Reads a pull request's qc verdict from the archived dossiers its diff adds or changes, enforces
# scripts/dossier-check.sh and scripts/overlap.sh --outside on delivered dossiers, fails closed on
# a live dossier the head still carries, and optionally fails closed when qc.requireDossier is true
# on the base branch and a non-exempt PR lacks an archived qc.md. This is the qc-verdict required
# check; its verdict-line pattern is transcribed here, not re-derived.
#
#   qc-verdict.sh <base> <head> [--author <login>]
#       Run from the repo root; <base>/<head> are any commit-ish (the merge base of the two is
#       used, so a required check can pass the PR's head and its target branch tip directly).
#       --author <login> (or CODEO_PR_AUTHOR) supplies the PR author login for qc.exemptActors.
#       Prints one "qc-verdict: ..." line per judged dossier on stdout, one per archived
#       done/<N>/ the diff touches without adding or changing its qc.md ("not judged"), or
#       "qc-verdict: no archived dossier in this PR" when the diff adds, modifies or renames
#       nothing under a numeric done/<N>/ (and qc.requireDossier is false) -- a PR that only
#       deletes there reports the same -- and exits 0.
#       Every judged archive (its done/<N>/qc.md is added, modified or renamed in the diff) and
#       every delivered archive (its done/<N>/plan.md is added or renamed into place) is checked
#       with scripts/dossier-check.sh against the dossier files committed at <head> (failing on
#       any FAIL finding; benign drift findings exit 0).
#       Every delivered archive whose plan.md is added or renamed into place (round >= 1, including
#       unheaded 1-round plans) also fails when its footprint omits a path the diff changes
#       (overlap.sh --outside), reported as
#       "<state>/done/<N>/plan.md: round <k> footprint omits: <paths>".
#       When qc.requireDossier is true in <base>'s .codeo/config.json (never read from <head>), a
#       PR with no judged done/<N>/qc.md fails closed unless the PR author matches qc.exemptActors
#       (case-insensitively) or every changed path matches qc.exemptGlobs.
#       Every failure reason goes to stderr, naming the file; every file is checked and every
#       failure reported before the non-zero exit.
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$script_dir/../lib/env.sh"
# state_rel is a git pathspec relative to the repo root; from a subdirectory it would match nothing.
[[ -n $CODEO_PROJECT_ROOT ]] || codeo_die "not inside a git repository"
cd "$CODEO_PROJECT_ROOT"

# The state directory as git sees it, and as a regex: dossier paths are read from git, never from
# the filesystem.
state_rel=${CODEO_STATE_DIR#"$CODEO_PROJECT_ROOT"/}
state_re=${state_rel//./\\.}

usage() {
    echo "usage: qc-verdict.sh <base> <head> [--author <login>]" >&2
    exit 1
}

author_arg=""
pos_args=()
while (($# > 0)); do
    case $1 in
        --author)
            (($# >= 2)) || usage
            author_arg=$2
            shift 2
            ;;
        --author=*)
            author_arg=${1#--author=}
            shift
            ;;
        -*)
            usage
            ;;
        *)
            pos_args+=("$1")
            shift
            ;;
    esac
done
((${#pos_args[@]} == 2)) || usage

base_ref=${pos_args[0]}
head_ref=${pos_args[1]}
pr_author=${author_arg:-${CODEO_PR_AUTHOR:-}}
base=$(git merge-base "$base_ref" "$head_ref")

work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT

failures=0
fail() {
    echo "qc-verdict: $*" >&2
    failures=$((failures + 1))
}

# unfence_outcome: reads a markdown document on stdin, strips trailing CR, and prints the body of
# its '## Outcome' section (up to the next level-1 or level-2 ATX heading outside fenced blocks),
# replacing lines inside or delimiting ``` / ~~~ fenced blocks with empty lines so fenced headings
# and fenced verdict spans cannot spoof round or decision parsing.
unfence_outcome() {
    awk '
        function run(s, c,   n) { n = 0; while (substr(s, n + 1, 1) == c) n++; return n }
        {
            sub(/\r$/, "")
            if (fence_len == 0) {
                c = substr($0, 1, 1)
                if ((c == "`" || c == "~") && run($0, c) >= 3) {
                    fence_char = c; fence_len = run($0, c)
                    if (in_outcome) print ""
                    next
                }
                if (!in_outcome && $0 ~ /^## Outcome[[:space:]]*$/) {
                    in_outcome = 1
                    next
                }
                if (in_outcome && $0 ~ /^##? /) {
                    exit
                }
                if (in_outcome) print $0
            } else {
                n = run($0, fence_char)
                rest = substr($0, n + 1)
                if (n >= fence_len && rest ~ /^[ \t]*$/) fence_len = 0
                if (in_outcome) print ""
            }
        }'
}

# glob_to_regex <glob>: translates a repo-relative path glob (scope.sh semantics: * within segment,
# ? one non-/ char, ** across segments, **/ optional directory prefix) to an anchored ERE.
glob_to_regex() {
    local glob=$1 re='' i=0 c n=${#1}
    while ((i < n)); do
        c=${glob:i:1}
        case $c in
            '*')
                if [[ ${glob:i:2} == '**' ]]; then
                    if [[ ${glob:i+2:1} == '/' ]]; then
                        re+='(.*/)?'
                        i=$((i + 3))
                    else
                        re+='.*'
                        i=$((i + 2))
                    fi
                    continue
                fi
                re+='[^/]*'
                ;;
            '?') re+='[^/]' ;;
            '.' | '[' | ']' | '(' | ')' | '{' | '}' | '+' | '^' | '$' | '|' | '\') re+="\\$c" ;;
            *) re+=$c ;;
        esac
        i=$((i + 1))
    done
    printf '^%s$' "$re"
}

matches_any_regex() {
    local path=$1 re
    shift
    for re in "$@"; do
        [[ $path =~ $re ]] && return 0
    done
    return 1
}

# A live dossier means close has not archived it yet, or a review send-back moved it
# back out of done/ — the base branch never carries one, so its mere presence on the head fails closed,
# whether or not anything inside it changed in this diff.
# A git read that fails is a failure, never an empty list: "no match" from grep is empty only after
# git itself succeeded.
if ! tree=$(git ls-tree -d --name-only "$head_ref" "$state_rel/" 2>&1); then
    fail "cannot read the dossiers at $head_ref: ${tree##*$'\n'}"
    tree=
fi
while IFS= read -r path; do
    [[ -n $path ]] || continue
    fail "live dossier $path: close has not archived it, or review rework is in flight"
done < <(grep -E "^$state_re/[0-9]+\$" <<<"$tree" || true)

# Only dossiers this diff adds or changes are judged: an archive already on the base is history,
# and some predate the round-heading convention entirely.
# ':(glob)' stops '*' at '/' — git's default pathspec would also match done/50/sub/qc.md — and
# the grep keeps the numeric rule the live-dossier check above applies.
if ! changed=$(git diff --name-only --diff-filter=AMR "$base" "$head_ref" -- ":(glob)$state_rel/done/*/qc.md" 2>&1); then
    fail "cannot read the diff of $base..$head_ref: ${changed##*$'\n'}"
    changed=
fi
judged=$(grep -E "^$state_re/done/[0-9]+/qc\.md\$" <<<"$changed" || true)

while IFS= read -r path; do
    [[ -n $path ]] || continue
    content=$(git show "$head_ref:$path")

    # The '## Outcome' section, fence-aware, up to (not including) the next level-1 or level-2
    # heading outside fenced blocks. A line starting '### ' (three '#') does not match '^##? ',
    # so the round headings inside stay in scope while fenced examples are stripped.
    outcome=$(unfence_outcome <<<"$content")

    round_headings=$(grep -nE '^### Round [0-9]+' <<<"$outcome" || true)
    if [[ -z $round_headings ]]; then
        fail "$path: no ### Round in ## Outcome"
        continue
    fi

    # Only the last round is judged; everything from its heading to the end of '## Outcome'
    # (already bounded above) belongs to it.
    last_heading=$(tail -n1 <<<"$round_headings")
    last_line=${last_heading%%:*}
    round_num=$(sed -E 's/^### Round ([0-9]+).*/\1/' <<<"${last_heading#*:}")
    round=$(tail -n +"$last_line" <<<"$outcome")

    # The round's decision is the bold span qc writes it in — "**Verdict: …**" or
    # "**Routing: …**", at a line's start or mid-line. The label must sit inside the bold: text
    # like "The verdict is **clear**" or "**Verdict:** clear" is not a decision span (the latter
    # reads as the empty span "**Verdict:**", which fails closed as not clear). Matched on the
    # raw text outside fenced blocks, so an unbolded mention ("Round 1's verdict: clear") or a
    # fenced example is not a decision. The last span in the round decides. Lines are joined first,
    # so a span wrapped over two lines is still one span.
    spans=$(tr '\n' ' ' <<<"$round" \
        | grep -o -i -E '\*\*(verdict|routing)( then)?:[^*]*\*\*' \
        || true)
    if [[ -z $spans ]]; then
        fail "$path: no bold Verdict/Routing span in round $round_num"
        continue
    fi
    decision=$(tail -n1 <<<"$spans")
    # The span's text after the label, with backticks and underscores gone. "clear" must close
    # it — the word, then the end of the span or "." "," ";" ":" "—" "–" — so "clearly", "clear
    # once …", "not clear" and "back to …" all fail.
    # no sed I flag: BSD sed rejects it
    text=$(sed -E 's/\*\*//g; s/[`_]//g; s/^[[:space:]]*([Vv][Ee][Rr][Dd][Ii][Cc][Tt]|[Rr][Oo][Uu][Tt][Ii][Nn][Gg])( [Tt][Hh][Ee][Nn])?:[[:space:]]*//' <<<"$decision")
    if ! grep -q -i -E '^clear[[:space:]]*(\.|,|;|:|—|–|$)' <<<"$text"; then
        fail "$path: round $round_num is not clear: $decision"
        continue
    fi

    echo "qc-verdict: $path: round $round_num clear"
done <<<"$judged"

# Every numeric archive the diff adds, modifies or renames a file under — same filter as
# `judged`, so a PR that only deletes under done/ reports nothing here either. An archive that is
# touched but whose qc.md is not in the diff is named, not judged: reporting "no archived
# dossier" for it read as if nothing were touched at all. Not failing here is by design when
# qc.requireDossier is false. Of these, every delivered archive (`delivered`, below) is
# footprint-checked, and every judged or delivered archive is verified with dossier-check.sh.
if ! changed=$(git diff --name-only --diff-filter=AMR "$base" "$head_ref" -- "$state_rel/done/" 2>&1); then
    fail "cannot read the diff of $base..$head_ref: ${changed##*$'\n'}"
    changed=
fi
touched=$(sed -nE "s#^$state_re/done/([0-9]+)/.*#\\1#p" <<<"$changed" | sort -un)
# Only archives whose plan.md the diff adds or renames into place (delivered) are footprint-checked.
if ! changed=$(git diff --name-only --diff-filter=AR "$base" "$head_ref" -- ":(glob)$state_rel/done/*/plan.md" 2>&1); then
    fail "cannot read the diff of $base..$head_ref: ${changed##*$'\n'}"
    changed=
fi
delivered=$(sed -nE "s#^$state_re/done/([0-9]+)/plan\\.md\$#\\1#p" <<<"$changed" | sort -un)

for n in $touched; do
    is_judged=0
    is_delivered=0
    grep -qxF "$state_rel/done/$n/qc.md" <<<"$judged" && is_judged=1
    grep -qxF "$n" <<<"$delivered" && is_delivered=1

    # Run scripts/dossier-check.sh on every judged or delivered archive, extracting its dossier
    # files strictly from <head_ref> into a scratch directory (never touching the working tree).
    # Only FAIL findings (exit 1) or usage errors (exit >= 2) fail qc-verdict; benign drift
    # (such as intake issue.md header/section drift) exits 0 and passes.
    if ((is_judged || is_delivered)); then
        dossier_tmp="$work_dir/done-$n"
        mkdir -p "$dossier_tmp"
        extracted=0
        for step in issue init plan implement qc close; do
            if git cat-file -e "$head_ref:$state_rel/done/$n/$step.md" 2>/dev/null; then
                git show "$head_ref:$state_rel/done/$n/$step.md" >"$dossier_tmp/$step.md"
                extracted=1
            fi
        done
        if ((extracted)); then
            dc_rc=0
            dc_out=$(bash "$script_dir/dossier-check.sh" "$dossier_tmp" 2>&1) || dc_rc=$?
            if ((dc_rc == 1)); then
                dc_reported=0
                while IFS= read -r dc_line; do
                    [[ $dc_line == "FAIL "* ]] || continue
                    fail "$state_rel/done/$n/${dc_line#FAIL }"
                    dc_reported=1
                done <<<"$dc_out"
                ((dc_reported)) || fail "$state_rel/done/$n: dossier-check failed"
            elif ((dc_rc != 0)); then
                fail "$state_rel/done/$n: dossier-check failed (exit $dc_rc): ${dc_out%%$'\n'*}"
            fi
        fi
    fi

    # Every delivered archive (its plan.md is added or renamed into place, round >= 1, including an
    # unheaded 1-round plan) must have a footprint covering every path the branch changes.
    if ((is_delivered)) && plan=$(git show "$head_ref:$state_rel/done/$n/plan.md" 2>/dev/null); then
        plan_outcome=$(unfence_outcome <<<"$plan")
        plan_round=$(awk '
            /^### Round [0-9]+/ { k = $3 + 0; if (k > max) max = k }
            END { print (max >= 1 ? max : 1) }
        ' <<<"$plan_outcome")
        # A failing overlap.sh is a failure of its own, named and collected, not an abort.
        if ! omitted=$(bash "$script_dir/overlap.sh" --outside "$n" --base "$base" --head "$head_ref"); then
            fail "$state_rel/done/$n/plan.md: footprint check failed (overlap.sh exited non-zero)"
        else
            omitted=$(tr '\n' ' ' <<<"$omitted")
            omitted=${omitted% }
            [[ -z $omitted ]] || fail "$state_rel/done/$n/plan.md: round $plan_round footprint omits: $omitted"
        fi
    fi

    ((is_judged)) && continue
    if git cat-file -e "$head_ref:$state_rel/done/$n/qc.md" 2>/dev/null; then
        echo "qc-verdict: $state_rel/done/$n touched, qc.md unchanged by this PR: not judged"
    else
        echo "qc-verdict: $state_rel/done/$n touched, qc.md absent at head: not judged"
    fi
done

# Optional fail-closed missing-dossier policy read strictly from the committed base branch config
# (never from the PR head).
require_dossier=false
exempt_actors=()
exempt_glob_res=()
if git cat-file -e "$base_ref:$state_rel/config.json" 2>/dev/null; then
    base_cfg=$(git show "$base_ref:$state_rel/config.json" 2>/dev/null || true)
    if [[ -n $base_cfg ]] && jq -e 'type == "object" and has("qc") and .qc != null' <<<"$base_cfg" >/dev/null 2>&1; then
        qc_check_err=""
        if ! qc_check_err=$(jq -er '
            if (.qc | type) != "object" then error(".qc must be an object")
            elif (.qc | has("requireDossier")) and .qc.requireDossier != null and (.qc.requireDossier | type) != "boolean" then error("qc.requireDossier must be a boolean")
            elif (.qc | has("exemptActors")) and .qc.exemptActors != null and ((.qc.exemptActors | type) != "array" or ([.qc.exemptActors[] | type == "string" and length > 0 and (test("[\\s]") | not)] | all | not)) then error("qc.exemptActors must be an array of non-empty logins")
            elif (.qc | has("exemptGlobs")) and .qc.exemptGlobs != null and ((.qc.exemptGlobs | type) != "array" or ([.qc.exemptGlobs[] | type == "string" and length > 0 and (contains("\n") | not)] | all | not)) then error("qc.exemptGlobs must be an array of non-empty globs")
            else (.qc.requireDossier // false | tostring) end
        ' <<<"$base_cfg" 2>&1); then
            fail "invalid qc config in $base_ref:$state_rel/config.json: ${qc_check_err%%$'\n'*}"
        else
            require_dossier=$qc_check_err
            if [[ $require_dossier == true ]]; then
                while IFS= read -r actor; do
                    [[ -n $actor ]] && exempt_actors+=("$actor")
                done < <(jq -r '.qc.exemptActors[]? // empty' <<<"$base_cfg")
                while IFS= read -r g; do
                    [[ -n $g ]] && exempt_glob_res+=("$(glob_to_regex "$g")")
                done < <(jq -r '.qc.exemptGlobs[]? // empty' <<<"$base_cfg")
            fi
        fi
    fi
fi

if [[ $require_dossier == true && -z $judged ]]; then
    actor_exempt=0
    if [[ -n $pr_author && ${#exempt_actors[@]} -gt 0 ]]; then
        pr_author_lc=$(printf '%s' "$pr_author" | tr '[:upper:]' '[:lower:]')
        for ea in "${exempt_actors[@]}"; do
            ea_lc=$(printf '%s' "$ea" | tr '[:upper:]' '[:lower:]')
            if [[ $pr_author_lc == "$ea_lc" ]]; then
                actor_exempt=1
                break
            fi
        done
    fi
    if ((actor_exempt)); then
        if ((!failures)); then
            echo "qc-verdict: exempt actor ($pr_author); no archived dossier required"
        fi
    else
        diff_z="$work_dir/changed.z"
        if ! git diff --name-only -z --no-renames "$base" "$head_ref" >"$diff_z" 2>/dev/null; then
            fail "cannot read changed paths of $base..$head_ref"
        else
            non_exempt=()
            while IFS= read -r -d '' p; do
                [[ -n $p ]] || continue
                if ((${#exempt_glob_res[@]} == 0)) || ! matches_any_regex "$p" "${exempt_glob_res[@]}"; then
                    non_exempt+=("$p")
                fi
            done <"$diff_z"
            if ((${#non_exempt[@]} == 0)); then
                if ((!failures)); then
                    echo "qc-verdict: all changed paths exempt; no archived dossier required"
                fi
            else
                shown=$(printf '%s, ' "${non_exempt[@]:0:5}")
                shown=${shown%, }
                if ((${#non_exempt[@]} > 5)); then
                    shown="$shown (+$((${#non_exempt[@]} - 5)) more)"
                fi
                fail "no archived $state_rel/done/<N>/qc.md in this PR (qc.requireDossier is true; non-exempt paths: $shown)"
            fi
        fi
    fi
elif [[ -z $touched ]] && ((!failures)); then
    echo "qc-verdict: no archived dossier in this PR"
fi

if ((failures)); then
    exit 1
fi
