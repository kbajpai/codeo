#!/usr/bin/env bash
# Where the time of a codeo skill's run went, from this Claude Code session's transcript: five buckets
# (model, tools, network, engineer, idle) that partition the wall time from the skill's invocation to now.
#
#   clock.sh snap <skill> [--since <ISO-8601 UTC>]
#       Prints one JSON object: {skill, start, end, wall, buckets:{model,tools,network,engineer,idle},
#       unmeasured:[{bucket,seconds}], tokens:[{model,scope,input,cached,output,total}]}, seconds as integers. A bucket the transcript cannot measure is
#       null and its time is listed under unmeasured; no estimate is ever printed for it.
#       <skill> is the bare name (qc, not /codeo:qc). The start is the latest invocation of /codeo:<skill>
#       in this session's transcript; --since overrides it when there is none, e.g. after the session
#       was resumed from another one. CODEO_CLOCK_NOW (ISO-8601 UTC) ends the snapshot; default is now.
#       tokens has a row per model for the main thread (scope "main"), one per model for the subagents
#       (scope "subagents") and a model "all" row summing every row; counted as usage.sh counts them.
#       The partition rules are in lib/clock.jq.
set -euo pipefail

die() { echo "clock.sh: $*" >&2; exit 1; }

[[ ${1:-} == snap ]] || die "usage: clock.sh snap <skill> [--since <ISO-8601>]"
skill=${2:-}
[[ -n $skill ]] || die "name the skill: clock.sh snap <skill> [--since <ISO-8601>]"
since=
if [[ -n ${3:-} ]]; then
    [[ $3 == --since ]] || die "unknown argument: $3"
    since=${4:?--since needs a timestamp}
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

end=${CODEO_CLOCK_NOW:-$(date -u +%Y-%m-%dT%H:%M:%SZ)}

# Subagent transcripts (<sid>/subagents/*.jsonl) add no wall time of their own: the buckets read only the
# main one, and the subagents' lines go in separately as $sub, for the token rows alone.
shopt -s nullglob
subagents=("${transcript%.jsonl}"/subagents/*.jsonl)
jq -s -f "$(dirname "${BASH_SOURCE[0]}")/../lib/clock.jq" \
    --arg skill "$skill" --arg since "$since" --arg end "$end" \
    --slurpfile sub <(cat /dev/null "${subagents[@]}") "$transcript"
