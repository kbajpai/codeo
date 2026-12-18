#!/usr/bin/env bash
# What this Claude Code session has spent since a codeo skill was last invoked in it — wall
# time plus tokens per model, subagents included — as one line for that skill's dossier `## Log`.
# The line opens with `codeo <version> · ` (this plugin's version, from lib/version.sh), so the Log
# line records which codeo wrote it; with no readable version the line is printed without it.
#
#   usage.sh <skill> [--since <ISO-8601>] [--agy-only]
#       <skill> is the bare name (qc, not /codeo:qc). The start is the latest invocation of
#       /codeo:<skill> in this session's transcript; --since overrides it when there is none,
#       e.g. after the session was resumed from another one. --since and --agy-only come in either order.
#       --since must be ISO-8601 (zone Z, +HH:MM / -HH:MM or +HHMM / -HHMM); anything else stops with one `usage.sh:` line.
#       Headless agy runs recorded in the window (lib/agy-runs.sh) follow the Claude groups, one group per
#       model label: `agy <model> <in> in + <cached> cached / <out> out (<t> thinking, <m>m<ss>s, <n> runs)`.
#       --agy-only prints only those groups, with no elapsed minutes, or `nothing recorded since <since>`.
set -euo pipefail

lib=$(cd "$(dirname "${BASH_SOURCE[0]}")/../lib" && pwd)
# shellcheck source=../lib/version.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/version.sh"
# shellcheck source=../lib/agy-runs.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/agy-runs.sh"

die() { echo "usage.sh: $*" >&2; exit 1; }

skill=${1:-}
[[ -n $skill ]] || die "name the skill: usage.sh <skill> [--since <ISO-8601>] [--agy-only]"
shift
since=
agy_only=false
while [[ $# -gt 0 ]]; do
    case $1 in
    --since)
        [[ $# -ge 2 ]] || die "--since needs a timestamp"
        since=$2
        shift 2
        ;;
    --agy-only)
        agy_only=true
        shift
        ;;
    *) die "unknown argument: $1" ;;
    esac
done

if [[ -n $since ]]; then
    jq -n -L "$lib" --arg s "$since" 'include "epoch"; $s | epoch' >/dev/null 2>&1 \
        || die "--since is not an ISO-8601 time: $since"
fi

sid=${CLAUDE_CODE_SESSION_ID:-}
[[ -n $sid ]] || die "CLAUDE_CODE_SESSION_ID is unset — run this from inside Claude Code"
transcript=$(find "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects" -maxdepth 2 -name "$sid.jsonl" -print -quit)
[[ -n $transcript ]] || die "no transcript found for session $sid"

if [[ -z $since ]]; then
    since=$(jq -rs --arg cmd "<command-name>/codeo:$skill</command-name>" \
        --arg skill "codeo:$skill" '
        [ .[] | select(
            (.type == "user" and ((.message.content | tostring) | contains($cmd))) or
            (.type == "assistant" and any(.message.content[]?;
                .type == "tool_use" and .name == "Skill" and .input.skill == $skill)))
          | .timestamp ] | max // empty' "$transcript")
    [[ -n $since ]] || die "/codeo:$skill was not invoked in this session; pass --since"
fi

shopt -s nullglob
files=("$transcript" "${transcript%.jsonl}"/subagents/*.jsonl)

ver=; if codeo_version_stampable; then ver="codeo $(codeo_version) · "; fi

agy_rows=$(codeo_agy_rows "$sid" "$since" 2>/dev/null) || {
    echo "usage.sh: the agy runs could not be read; the agy rows are left out" >&2
    agy_rows='[]'
}

cat "${files[@]}" | jq -rs -L "$lib" --arg since "$since" --arg ver "$ver" --argjson agy "$agy_rows" \
    --argjson only "$agy_only" '
    include "epoch";
    def n: if . >= 1e6 then "\(. / 1e5 | round / 10)M"
           elif . >= 1e3 then "\(. / 1e3 | round)k" else tostring end;
    def dur: "\(. / 60 | floor)m\(. % 60 | tostring | if length < 2 then "0" + . else . end)s";
    ($agy | map("\(.model) \(.input | n) in + \(.cached | n) cached / \(.output | n) out ("
                + "\(.thinking | n) thinking, \(.duration | dur), \(.runs) run\(if .runs == 1 then "" else "s" end))")) as $agyg
    | ($since | epoch) as $lo
    | ($agy | map(.first | epoch) | min) as $agystart
    | [ .[] | select(.type == "assistant" and .message.usage != null
                   and (.message.model // "<synthetic>") != "<synthetic>")
            | . + {t: (try (.timestamp | epoch) catch null)}
            | select(.t != null and .t >= $lo) ]
    | unique_by(.message.id)
    | (map(.t) | min) as $cstart
    | ([$cstart, $agystart] | map(select(. != null)) | min) as $start
    | group_by(.message.model)
    | map({ model: (.[0].message.model | sub("^claude-"; "")),
            fresh: (map(.message.usage | (.input_tokens // 0) + (.cache_creation_input_tokens // 0)) | add),
            cached: (map(.message.usage.cache_read_input_tokens // 0) | add),
            out: (map(.message.usage.output_tokens // 0) | add) })
    | map("\(.model) \(.fresh | n) in + \(.cached | n) cached / \(.out | n) out")
    | if $only then
        (if ($agyg | length) == 0 then $ver + "nothing recorded since \($since)" else $ver + ($agyg | join(" · ")) end)
      elif $start == null then $ver + "nothing recorded since \($since)"
      else $ver + (["\((now - $start) / 60 | round)m"] + . + $agyg | join(" · ")) end'
