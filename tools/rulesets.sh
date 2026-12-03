#!/usr/bin/env bash
# Compares or applies this repository's GitHub rulesets: the JSON files under .github/rulesets/.
# This repository only, not part of the shipped plugin scripts. Run it from any directory; it works at
# the repository root. The default repository comes from .repo.owner and .repo.name of .codeo/config.json.
#
#   rulesets.sh check [--repo <owner/name>]
#       Read-only. For each file, finds the live ruleset by name and compares name, target, enforcement,
#       conditions and rules (the live value must contain the file's) and bypass_actors (must be equal).
#       Also checks that .github/CODEOWNERS lists the required paths. Prints one
#       "rulesets: <name>: <what differs>" line per difference; exit 1 if any, else 0.
#   rulesets.sh apply [--repo <owner/name>]
#       Creates each missing ruleset (POST) and updates each existing one by id (PUT).
#       Exit 0, or 1 naming the ruleset that failed.
#   rulesets.sh -h | --help
#       Prints this text.
#
# Reads gh from PATH. Exit codes: 0 done, 1 a difference or failure, 2 a usage error.
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

usage_text() { sed -n '2,/^set -euo/{/^set -euo/d;s/^# \{0,1\}//;p;}' "${BASH_SOURCE[0]}"; }
usage_error() { echo "rulesets: $*" >&2; usage_text >&2; exit 2; }

required_paths=(/.codeo/config.json /.codeo/overlays/ /.github/ /scripts/qc-verdict.sh /scripts/overlap.sh
    /lib/env.sh /tests/ /.devcontainer/ /templates/containers/ /tools/
    /lib/version.sh /scripts/inflight.sh /hooks/ /.claude/settings.json /.claude-plugin/ /install.sh)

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

listing=$(gh api "repos/$repo/rulesets") || { echo "rulesets: cannot list rulesets of $repo" >&2; exit 1; }
id_for() { jq -r --arg n "$1" '[.[] | select(.name == $n) | .id] | first // empty' <<<"$listing"; }

do_check() {
    local bad=0 f name id live p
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
        for key in conditions rules; do
            jq -n -e --slurpfile l <(echo "$live") --slurpfile f "$f" --arg k "$key" '$l[0][$k] | contains($f[0][$k])' >/dev/null \
                || { echo "rulesets: $name: $key differ"; bad=1; }
        done
        jq -n -e --slurpfile l <(echo "$live") --slurpfile f "$f" \
            '($l[0].bypass_actors // [] | sort) == ($f[0].bypass_actors // [] | sort)' >/dev/null \
            || { echo "rulesets: $name: bypass_actors differ"; bad=1; }
    done
    for p in "${required_paths[@]}"; do
        if ! grep -qE "^${p//./\\.}[[:space:]]+@" "$root/.github/CODEOWNERS" 2>/dev/null; then
            echo "rulesets: .github/CODEOWNERS: lacks $p"; bad=1
        fi
    done
    return "$bad"
}

do_apply() {
    local bad=0 f name id
    for f in "${files[@]}"; do
        name=$(jq -r .name "$f")
        id=$(id_for "$name")
        if [[ -z "$id" ]]; then
            gh api -X POST "repos/$repo/rulesets" --input "$f" >/dev/null || { echo "rulesets: $name: apply failed (create)" >&2; bad=1; }
        else
            gh api -X PUT "repos/$repo/rulesets/$id" --input "$f" >/dev/null || { echo "rulesets: $name: apply failed (update $id)" >&2; bad=1; }
        fi
    done
    return "$bad"
}

case "$cmd" in
    check) do_check || exit 1 ;;
    apply) do_apply || exit 1 ;;
esac
