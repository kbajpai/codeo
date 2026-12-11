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
#
#   clock.sh log <snap-file|->
#       Reads a snapshot (a file, or - for stdin) and prints ONE line to append right after usage.sh's output
#       in a dossier Log entry: ` · time: model 4m12s · tools 1m05s · network 0m38s · engineer 6m40s · idle
#       0m00s · wall 12m35s · on <tag>`. A bucket the snapshot has as null reads `unmeasured`, and then
#       ` · unmeasured <time>` (the remainder) comes before `wall`. <tag> is the machine tag from the host
#       record (lib/host.sh: linux-x86_64, macos-arm64, wsl2-x86_64, or `unrecorded`).
#
#   clock.sh table <snap-file|->
#       Prints the snapshot as Markdown: a bold heading, the time table (shares are whole percents that sum
#       to 100, bars of 10 blocks, an Unmeasured row only when a remainder exists, a bold wall row), then
#       `**🪙 Tokens**` and the token table (one row per model, per subagent model, and All models). No money.
set -euo pipefail

die() { echo "clock.sh: $*" >&2; exit 1; }

plugin_lib=$(dirname "${BASH_SOURCE[0]}")/../lib

if [[ ${1:-} == log || ${1:-} == table ]]; then
    verb=$1
    src=${2:-}
    [[ -n $src ]] || die "usage: clock.sh $verb <snap-file|->"
    [[ $src == - || -r $src ]] || die "cannot read $src"
    snap=$(cat -- "$src")
    jq -e 'type == "object" and has("wall") and has("buckets")' <<<"$snap" >/dev/null 2>&1 \
        || die "$src is not a clock.sh snapshot"
    # shellcheck source=../lib/mdcell.sh
    source "$plugin_lib/mdcell.sh"
    # Durations: compact `4m12s` for the log line, spaced `4m 12s` for the tables (minutes may pass 59).
    defs='def dur($sp): (. / 60 | floor) as $m | (. % 60) as $s
              | "\($m)m\(if $sp then " " else "" end)\(if $s < 10 then "0" else "" end)\($s)s";
          def secs: [.unmeasured[]?.seconds] | add // 0;
          def names: ["model","tools","network","engineer","idle"];'
    if [[ $verb == log ]]; then
        # shellcheck source=../lib/host.sh
        source "$plugin_lib/host.sh"
        jq -r "$defs"'
            . as $s
            | " · time: " + ([names[] as $b | "\($b) \(if $s.buckets[$b] == null then "unmeasured" else $s.buckets[$b] | dur(false) end)"] | join(" · "))
              + (if (($s.unmeasured // []) | length) > 0 then " · unmeasured \($s | secs | dur(false))" else "" end)
              + " · wall \($s.wall | dur(false))"' <<<"$snap" | tr -d '\n'
        printf ' · on %s\n' "$(codeo_host_tag)"
        exit 0
    fi

    skill=$(codeo_md_cell "$(jq -r '.skill // "?"' <<<"$snap")")
    # Time table, rows tab-separated: icon, bucket, time, share, bar. Shares by largest remainder so they sum to 100.
    time_rows=$(jq -r "$defs"'
        def bar($p): ((($p + 5) / 10 | floor)) as $f | ("▓" * $f) + ("░" * (10 - $f));
        . as $s
        | ($s.wall) as $w
        | ([ {key:"model",icon:"🧠",label:"Model"}, {key:"tools",icon:"🛠️",label:"Tool execution"},
             {key:"network",icon:"🌐",label:"Network / GitHub"}, {key:"engineer",icon:"🙋",label:"Engineer wait"},
             {key:"idle",icon:"💤",label:"Idle"} ] | map(. + {sec: $s.buckets[.key]})) as $rows
        | ($s | secs) as $rem
        | ($rows + (if (($s.unmeasured // []) | length) > 0 then [{icon:"❓",label:"Unmeasured",sec:$rem}] else [] end)) as $all
        | ([$all | to_entries[] | select(.value.sec != null) | {i:.key, v:.value.sec}]) as $m
        | ($m | map(.v * 100 / (if $w > 0 then $w else 1 end) | floor)) as $fl
        | ($m | map((.v * 100) - ((.v * 100 / (if $w > 0 then $w else 1 end) | floor) * (if $w > 0 then $w else 1 end)))) as $rm
        | (if $w > 0 then 100 - ($fl | add // 0) else 0 end) as $extra
        | ([range(0; $m | length)] | sort_by([-$rm[.], .]) | .[:$extra]) as $bump
        | ([range(0; $m | length) | {key: ($m[.].i | tostring), value: ($fl[.] + (if ([.] | inside($bump)) then 1 else 0 end))}] | from_entries) as $share
        | $all | to_entries[]
        | .key as $i | .value as $r
        | if $r.sec == null then [$r.icon, $r.label, "unmeasured", "–", bar(0)]
          else ($share[$i | tostring]) as $p | [$r.icon, $r.label, ($r.sec | dur(true)), "\($p)%", bar($p)] end
        | @tsv' <<<"$snap")
    wall=$(jq -r "$defs"'.wall | dur(true)' <<<"$snap")
    printf '**⏱️ Performance: `/codeo:%s` · %s**\n\n' "$skill" "$wall"
    echo '| | Bucket | Time | Share | |'
    echo '|---|---|--:|--:|---|'
    while IFS=$'\t' read -r icon label time share bar; do
        printf '| %s | %s | %s | %s | %s |\n' "$icon" "$(codeo_md_cell "$label")" "$time" "$share" "$bar"
    done <<<"$time_rows"
    printf '| ⏱️ | **Wall time** | **%s** | **100%%** | |\n\n' "$wall"
    echo '**🪙 Tokens**'
    echo
    echo '| Model | Input | Cached | Output | Total |'
    echo '|---|--:|--:|--:|--:|'
    # n is usage.sh's rounding: 14000 -> 14k, 1234567 -> 1.2M.
    jq -r '
        def n: if . >= 1e6 then "\(. / 1e5 | round / 10)M" elif . >= 1e3 then "\(. / 1e3 | round)k" else tostring end;
        (.tokens // []) as $t
        | ($t | map(select(.scope == "main"))) + ($t | map(select(.scope == "subagents"))) + ($t | map(select(.scope == "all")))
        | .[]
        | [ (.scope == "all" | tostring),
            (if .scope == "all" then "-" elif .scope == "subagents" then "\(.model) (subagents)" else .model end),
            (.input | n), (.cached | n), (.output | n), (.total | n) ] | @tsv' <<<"$snap" |
        while IFS=$'\t' read -r total label input cached output sum; do
            if [[ $total == true ]]; then
                printf '| **All models** | **%s** | **%s** | **%s** | **%s** |\n' "$input" "$cached" "$output" "$sum"
            else
                printf '| %s | %s | %s | %s | %s |\n' "$(codeo_md_cell "$label")" "$input" "$cached" "$output" "$sum"
            fi
        done
    exit 0
fi

[[ ${1:-} == snap ]] || die "usage: clock.sh snap <skill> [--since <ISO-8601>] | log <snap-file|-> | table <snap-file|->"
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
