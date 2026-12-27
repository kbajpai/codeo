#!/usr/bin/env bash
# Compares or applies this repository's GitHub rulesets: the JSON files under .github/rulesets/.
# This repository only, not part of the shipped plugin scripts. Run it from any directory; it works at
# the repository root. The default repository comes from .repo.owner and .repo.name of .codeo/config.json.
#
# The rulesets follow the committed .gate.mode of .codeo/config.json ("github" or "local"; absent is
# "github"; a person's own gate settings are not read). check and apply use copies of the files changed
# as follows, every other value and file as it is:
#   codeo-gate.json      enforcement: local active, github disabled; pins codeo/gate integration_id
#                        to gate.appId when set in .codeo/config.json
#   main-checks.json     enforcement: local disabled, github active
#   default-branch.json  keeps required_approving_review_count and require_code_owner_review as
#                        declared in the file in both local and github modes
#
#   rulesets.sh check [--repo <owner/name>]
#       Read-only. For each file (as the mode wants it), finds the live ruleset by name and compares name,
#       target, enforcement, conditions and rules and bypass_actors. target, enforcement and bypass_actors
#       must be equal;
#       conditions and rules compare by meaning: the live ref patterns must apply to a probe ref of each
#       pattern in the file (lib/refmatch.jq, the matcher doctor uses) and no live exclude may remove one,
#       and each file rule needs a live rule of the same type whose parameters cover the file's.
#       Also checks that .github/CODEOWNERS lists each required path with the repository owner. Prints one
#       "rulesets: <name>: <what differs>" line per difference; exit 1 if any, else 0.
#   rulesets.sh apply [--repo <owner/name>]
#       Creates each missing ruleset (POST) and updates each existing one by id (PUT), codeo-gate first
#       under local and last under github, so that a partial run leaves the required check in place.
#       Stops at the first failed write. Exit 0, or 1 naming the ruleset that failed.
#   rulesets.sh -h | --help
#       Prints this text.
#
# Reads gh from PATH. Exit codes: 0 done, 1 a difference or failure, 2 a usage error.
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

usage_text() { sed -n '2,/^set -euo/{/^set -euo/d;s/^# \{0,1\}//;p;}' "${BASH_SOURCE[0]}"; }
usage_error() { echo "rulesets: $*" >&2; usage_text >&2; exit 2; }

required_paths=(/.codeo/config.json /.codeo/overlays/ /.github/ /scripts/qc-verdict.sh /scripts/overlap.sh
    /lib/env.sh /tests/ /.devcontainer/ /templates/ /templates/containers/ /tools/
    /lib/version.sh /lib/gate-user.sh /lib/gate-bypass.sh /lib/gate-app.sh /scripts/inflight.sh /scripts/gate*.sh /scripts/run-suites.sh
    /scripts/scope.sh /scripts/doctor.sh /scripts/setup.sh /scripts/codeo-init.sh /scripts/review.sh
    /scripts/rulesets.sh /hooks/ /.claude/settings.json /.claude-plugin/ /install.sh)

cmd=""
repo=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help) usage_text; exit 0 ;;
        check|apply) [[ -z "$cmd" ]] || usage_error "one command only"; cmd=$1; shift ;;
        --repo) [[ $# -ge 2 && -n "$2" ]] || usage_error "--repo needs <owner/name>"; repo=$2; shift 2 ;;
        *) usage_error "unknown argument: $1" ;;
    esac
done
[[ -n "$cmd" ]] || usage_error "a command is required (check or apply)"

if [[ -z "$repo" ]]; then
    repo=$(jq -r '.repo.owner + "/" + .repo.name' "$root/.codeo/config.json" 2>/dev/null) || repo=""
    [[ -n "$repo" && "$repo" != "/" && "$repo" != null* ]] || { echo "rulesets: no repository: pass --repo or set .repo in .codeo/config.json" >&2; exit 1; }
fi

shopt -s nullglob
files=("$root"/.github/rulesets/*.json)
[[ ${#files[@]} -gt 0 ]] || { echo "rulesets: no ruleset files under .github/rulesets" >&2; exit 1; }

# A config that is there but unreadable stops the run: read as "github" it would re-enable main-checks.
mode=github
if [[ -e "$root/.codeo/config.json" ]]; then
    mode=$(jq -r 'if .gate.mode == null then "github" else .gate.mode end' "$root/.codeo/config.json") \
        || { echo "rulesets: cannot read gate.mode of .codeo/config.json" >&2; exit 1; }
fi
[[ "$mode" == github || "$mode" == local ]] || { echo 'rulesets: gate.mode must be "github" or "local"' >&2; exit 1; }

app_id_json='null'
if [[ -e "$root/.codeo/config.json" ]]; then
    app_id_json=$(jq -c 'if (.gate | type) == "object" and (.gate | has("appId")) and .gate.appId != null then
        if (.gate.appId | type) == "number" and (.gate.appId | floor) == .gate.appId and .gate.appId >= 1 then .gate.appId
        else error("bad") end
      else null end' "$root/.codeo/config.json" 2>/dev/null) \
        || { echo "rulesets: gate.appId must be a positive integer" >&2; exit 1; }
fi

# The copies keep the file names; check and apply read only these.
copies=$(mktemp -d)
trap 'rm -rf "$copies"' EXIT
for i in "${!files[@]}"; do
    f=${files[$i]}
    copy="$copies/${f##*/}"
    jq --arg mode "$mode" --arg file "${f##*/}" --argjson app_id "$app_id_json" '
        if $file == "codeo-gate.json" then
            .enforcement = (if $mode == "local" then "active" else "disabled" end)
            | if $app_id != null then
                (.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks) |=
                  map(if .context == "codeo/gate" then . + {integration_id: $app_id} else . end)
              else . end
        elif $file == "main-checks.json" then .enforcement = (if $mode == "local" then "disabled" else "active" end)
        else . end' "$f" > "$copy" && [[ -s "$copy" ]] || { echo "rulesets: cannot read ${f##*/}" >&2; exit 1; }
    files[i]=$copy
done

owner=$(jq -r '.repo.owner // empty' "$root/.codeo/config.json" 2>/dev/null) || owner=""
[[ -n "$owner" ]] || owner=${repo%%/*}

# --paginate prints one array per page; slurping and adding them makes one listing of every page.
listing=$(gh api --paginate "repos/$repo/rulesets") || { echo "rulesets: cannot list rulesets of $repo" >&2; exit 1; }
listing=$(jq -s 'add // []' <<<"$listing") || { echo "rulesets: cannot read the listing of rulesets of $repo" >&2; exit 1; }
id_for() { jq -r --arg n "$1" '[.[] | select(.name == $n) | .id] | first // empty' <<<"$listing"; }

# Meaning comparison, in jq. covers($l; $f): live value $l holds everything file value $f asks for.
# Objects: every file key is present live and covered. Arrays: every file element is covered by some
# live element. Anything else: equal.
cmp_defs='
include "refmatch";
def covers($l; $f):
  if ($f | type) == "object" then
    ($l | type) == "object" and all($f | keys[]; . as $k | ($l | has($k)) and covers($l[$k]; $f[$k]))
  elif ($f | type) == "array" then
    ($l | type) == "array" and all($f[]; . as $e | any($l[]; covers(.; $e)))
  else $l == $f end;
def norm_checks:
  map({context: .context, integration_id: (.integration_id // null)}) | sort_by(.context, .integration_id);
def rule_ok($lr; $fr):
  $lr.type == $fr.type
  and covers($lr.parameters // {}; $fr.parameters // {})
  and (if $fr.type == "required_status_checks" then
         (($lr.parameters.required_status_checks // []) | norm_checks) == (($fr.parameters.required_status_checks // []) | norm_checks)
       else true end);
def rules_ok($l; $f):
  all($f[]; . as $r | any($l[]; rule_ok(.; $r)));
# Probe refs for one file include/exclude pattern: ** is x/y, * and ? are x. ~DEFAULT_BRANCH is probed as
# refs/heads/main with base main, so a live include of ~DEFAULT_BRANCH, ~ALL or a pattern that matches
# refs/heads/main satisfies it. ~ALL probes branch refs for branch targets and tag refs for tag targets.
def probes($target):
  if . == "~ALL" then
    if $target == "branch" then ["refs/heads/x", "refs/heads/x/y"]
    elif $target == "tag" then ["refs/tags/x"]
    else ["refs/heads/x", "refs/tags/x"] end
  elif . == "~DEFAULT_BRANCH" then ["refs/heads/main"]
  else [gsub("\\*\\*"; "x/y") | gsub("[*?]"; "x")] end;
def conditions_ok($l; $f; $target):
  all(($f.ref_name.include // [])[] | probes($target)[]; . as $p | rs_applies({conditions: $l}; $p; "main"))
  and all(($f.ref_name.exclude // [])[] | probes($target)[]; . as $p | (rs_applies({conditions: $l}; $p; "main") | not));
'

do_check() {
    local bad=0 f name id live p line
    for f in "${files[@]}"; do
        name=$(jq -r .name "$f")
        id=$(id_for "$name")
        if [[ -z "$id" ]]; then echo "rulesets: $name: not found live"; bad=1; continue; fi
        live=$(gh api "repos/$repo/rulesets/$id") || { echo "rulesets: $name: cannot read live ruleset $id"; bad=1; continue; }
        local key
        for key in target enforcement; do
            jq -n -e --slurpfile l <(echo "$live") --slurpfile f "$f" --arg k "$key" '$f[0][$k] == $l[0][$k]' >/dev/null \
                || { echo "rulesets: $name: $key differs"; bad=1; }
        done
        jq -n -e -L "$root/lib" --slurpfile l <(echo "$live") --slurpfile f "$f" "$cmp_defs"'
            conditions_ok($l[0].conditions // {}; $f[0].conditions // {}; $f[0].target // "")' >/dev/null \
            || { echo "rulesets: $name: conditions differ"; bad=1; }
        jq -n -e -L "$root/lib" --slurpfile l <(echo "$live") --slurpfile f "$f" "$cmp_defs"'
            rules_ok($l[0].rules // []; $f[0].rules // [])' >/dev/null \
            || { echo "rulesets: $name: rules differ"; bad=1; }
        jq -n -e --slurpfile l <(echo "$live") --slurpfile f "$f" \
            '($l[0].bypass_actors // [] | sort) == ($f[0].bypass_actors // [] | sort)' >/dev/null \
            || { echo "rulesets: $name: bypass_actors differ"; bad=1; }
    done
    for p in "${required_paths[@]}"; do
        line=$(awk -v p="$p" '$1 == p && $2 ~ /^@/ { print; exit }' "$root/.github/CODEOWNERS" 2>/dev/null) || line=""
        if [[ -z "$line" ]]; then
            echo "rulesets: .github/CODEOWNERS: lacks $p"; bad=1
        elif ! tr -s '[:space:]' '\n' <<<"$line" | tail -n +2 | grep -qxF "@$owner"; then
            echo "rulesets: .github/CODEOWNERS: $p is not owned by @$owner"; bad=1
        fi
    done
    return "$bad"
}

do_apply() {
    local f name id gate="$copies/codeo-gate.json" ordered=()
    for f in "${files[@]}"; do [[ "$f" == "$gate" ]] || ordered+=("$f"); done
    if [[ -e "$gate" ]]; then
        if [[ "$mode" == local ]]; then ordered=("$gate" "${ordered[@]}"); else ordered+=("$gate"); fi
    fi
    for f in "${ordered[@]}"; do
        name=$(jq -r .name "$f")
        id=$(id_for "$name")
        if [[ -z "$id" ]]; then
            gh api -X POST "repos/$repo/rulesets" --input "$f" >/dev/null || { apply_stopped "$name" create; return 1; }
        else
            gh api -X PUT "repos/$repo/rulesets/$id" --input "$f" >/dev/null || { apply_stopped "$name" "update $id"; return 1; }
        fi
    done
}

apply_stopped() {
    echo "rulesets: $1: apply failed ($2)" >&2
    echo "rulesets: the remaining rulesets were not applied" >&2
}

case "$cmd" in
    check) do_check || exit 1 ;;
    apply) do_apply || exit 1 ;;
esac
