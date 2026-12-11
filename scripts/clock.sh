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
#
#   clock.sh run <N> [--dir <path>] [--state merged|abandoned|stashed] [--json | --comment]
#       One run's totals from the issue's dossiers (init.md, plan.md, implement.md, qc.md, close.md; a missing
#       file is a step with no row). The dossiers are in --dir, else .codeo/<N>/ under the git toplevel (cwd when
#       not in a repo), else .codeo/done/<N>/. Every `## Log` entry (`- YYYY-MM-DD — ...`, indented lines
#       continue it, fenced blocks ignored) is read; send-back rounds are more entries of the same step and are
#       summed. An entry's time part gives the five buckets and wall (the `unmeasured` remainder is part of
#       wall already); its tokens are every model group's fresh + cached + out. The token figures are the
#       rounded ones the Log recorded (14k, 1.2M), so the sums are approximate. An entry with no ` · time: ` part
#       has no clock: it is left out of every sum, never counted as zero. A step whose entries all lack one prints
#       `no clock`; a step with both sums the clocked ones and a footnote counts the others. A bucket that is
#       `unmeasured` in a counted entry is `unmeasured` in its step and in the Total.
#       Default: a Markdown table headed `**🏁 Workflow total: #<N> · <state>**` (state defaults to `in progress`),
#       a row per present step and a bold Total row. --json: one JSON object,
#       {issue, state, machine:{tag,label}, tags:[...], steps:{init|plan|implement|qc|close:{model,tools,network,
#       engineer,idle,wall,tokens,clocked,unclocked}}, total:{same}}, seconds as integers, null = unmeasured (and
#       a step with clocked 0 has null buckets, wall 0, tokens 0); machine is the host running `run`, tags the
#       distinct `on <tag>` values of the counted entries. --comment: the comment body to post on the issue: the
#       table, `Machine: <label>`, and the --json object on one line in `<!-- codeo-clock ... -->`. No money.
set -euo pipefail

die() { echo "clock.sh: $*" >&2; exit 1; }

plugin_lib=$(dirname "${BASH_SOURCE[0]}")/../lib

if [[ ${1:-} == run ]]; then
    issue=${2:-}
    [[ $issue =~ ^[0-9]+$ ]] || die "usage: clock.sh run <N> [--dir <path>] [--state merged|abandoned|stashed] [--json | --comment]"
    shift 2
    # has_steps <dir>: the directory holds at least one step file.
    has_steps() {
        local f
        for f in init plan implement qc close; do [[ -f $1/$f.md ]] && return 0; done
        return 1
    }
    dir='' state='in progress' mode=table
    while (($#)); do
        case $1 in
            --dir) dir=${2:-}; [[ -n $dir ]] || die "--dir needs a path"; shift 2 ;;
            --state)
                state=${2:-}
                [[ $state == merged || $state == abandoned || $state == stashed ]] || die "unknown state: ${state:-(none)} (merged, abandoned or stashed)"
                shift 2 ;;
            --json) mode=json; shift ;;
            --comment) mode=comment; shift ;;
            *) die "unknown argument: $1" ;;
        esac
    done
    if [[ -z $dir ]]; then
        top=$(git rev-parse --show-toplevel 2>/dev/null) || top=$PWD
        for cand in "$top/.codeo/$issue" "$top/.codeo/done/$issue"; do
            has_steps "$cand" && { dir=$cand; break; }
        done
    fi
    [[ -n $dir ]] && has_steps "$dir" || die "no dossiers for #$issue"

    # secs <4m12s|unmeasured>: whole seconds, or null.
    secs() {
        if [[ $1 =~ ^([0-9]+)m([0-9]+)s$ ]]; then echo $((10#${BASH_REMATCH[1]} * 60 + 10#${BASH_REMATCH[2]})); else echo null; fi
    }
    # num <14|14k|1.2M>: the figure as a whole number.
    num() {
        local v=$1 mult=1 frac=0 int
        case $v in *k) mult=1000; v=${v%k} ;; *M) mult=1000000; v=${v%M} ;; esac
        int=${v%%.*}
        [[ $v == *.* ]] && frac=${v#*.}
        frac=${frac:0:1}
        echo $((10#${int:-0} * mult + 10#${frac:-0} * mult / 10))
    }
    # entry <step> <text>: appends one TSV line to $rows.
    rows=
    entry() {
        local step=$1 text=$2 usage=$2 rest tok=0 a b c tag=- rec
        local re_time=' · time: model ([^ ]+) · tools ([^ ]+) · network ([^ ]+) · engineer ([^ ]+) · idle ([^ ]+)( · unmeasured [^ ]+)? · wall ([^ ]+)( · on ([^ ]+))?'
        local re_tok='([0-9.]+[kM]?) in \+ ([0-9.]+[kM]?) cached / ([0-9.]+[kM]?) out'
        if [[ $text == *' · time: '* && ' · time: '${text##* · time: } =~ $re_time ]]; then
            rec="1	$(secs "${BASH_REMATCH[1]}")	$(secs "${BASH_REMATCH[2]}")	$(secs "${BASH_REMATCH[3]}")	$(secs "${BASH_REMATCH[4]}")	$(secs "${BASH_REMATCH[5]}")	$(secs "${BASH_REMATCH[7]}")"
            [[ -n ${BASH_REMATCH[9]} ]] && tag=${BASH_REMATCH[9]}
            usage=${text% · time: *}
        else
            rec="0	null	null	null	null	null	null"
        fi
        rest=$usage
        while [[ $rest =~ $re_tok ]]; do
            a=$(num "${BASH_REMATCH[1]}") b=$(num "${BASH_REMATCH[2]}") c=$(num "${BASH_REMATCH[3]}")
            tok=$((tok + a + b + c))
            rest=${rest#*"${BASH_REMATCH[0]}"}
        done
        rows+="$step	$rec	$tok	$tag"$'\n'
    }
    for step in init plan implement qc close; do
        file=$dir/$step.md
        [[ -f $file && -r $file ]] || continue
        inlog=0 fenced=0 cur='' have=0
        while IFS= read -r line || [[ -n $line ]]; do
            line=${line%$'\r'}
            if [[ $line == '```'* || $line == '~~~'* ]]; then fenced=$((1 - fenced)); continue; fi
            ((fenced)) && continue
            if [[ $line == '## '* ]]; then
                ((have)) && entry "$step" "$cur"
                have=0 cur=
                [[ $line =~ ^##\ Log[[:space:]]*$ ]] && inlog=1 || inlog=0
                continue
            fi
            ((inlog)) || continue
            if [[ $line =~ ^-\ [0-9]{4}-[0-9]{2}-[0-9]{2}\ —\  ]]; then
                ((have)) && entry "$step" "$cur"
                have=1 cur=$line
            elif ((have)) && [[ $line == [[:space:]]* && -n ${line//[[:space:]]/} ]]; then
                cur+=" ${line#"${line%%[![:space:]]*}"}"
            else
                ((have)) && entry "$step" "$cur"
                have=0 cur=
            fi
        done <"$file"
        ((have)) && entry "$step" "$cur"
    done

    # shellcheck source=../lib/host.sh
    source "$plugin_lib/host.sh"
    # shellcheck source=../lib/mdcell.sh
    source "$plugin_lib/mdcell.sh"
    tag=$(codeo_host_tag)
    label=$(codeo_host_label)
    json=$(jq -Rsc --argjson issue "$issue" --arg state "$state" --arg tag "$tag" --arg label "$label" '
        def cols: ["model","tools","network","engineer","idle"];
        def agg:   # a list of counted entries -> sums, null where any is unmeasured
            . as $e
            | (reduce cols[] as $c ({}; .[$c] = (if ($e | length) == 0 or any($e[]; .[$c] == null) then null else ([$e[][$c]] | add) end)))
              + {wall: ([$e[].wall // 0] | add // 0), tokens: ([$e[].tokens] | add // 0)};
        [split("\n")[] | select(length > 0) | split("\t")
         | {step: .[0], clock: (.[1] == "1"),
            model: (.[2] | fromjson), tools: (.[3] | fromjson), network: (.[4] | fromjson), engineer: (.[5] | fromjson),
            idle: (.[6] | fromjson), wall: (.[7] | fromjson), tokens: (.[8] | tonumber), tag: .[9]}] as $all
        | (reduce ($all | map(.step) | unique[]) as $s ({}; .[$s] = ($all | map(select(.step == $s))))) as $by
        | (["init","plan","implement","qc","close"] | map(select($by[.] != null))) as $present
        | ($present | map({key: ., value: ($by[.] | (map(select(.clock)) as $c | ($c | agg) + {clocked: ($c | length), unclocked: (length - ($c | length))})) }) | from_entries) as $steps
        | ($all | map(select(.clock))) as $counted
        | {issue: $issue, state: $state, machine: {tag: $tag, label: $label},
           tags: ([$counted[].tag | select(. != "-")] | unique),
           steps: $steps,
           total: (($counted | agg) + {clocked: ($counted | length), unclocked: ($all | length) - ($counted | length)})}
        ' <<<"$rows")
    json=${json//>/\\u003e}

    if [[ $mode == json ]]; then
        printf '%s\n' "$json"
        exit 0
    fi

    table_rows=$(jq -r '
        def dur: (. / 60 | floor) as $m | (. % 60) as $s | "\($m)m \(if $s < 10 then "0" else "" end)\($s)s";
        def n: if . >= 1e6 then "\(. / 1e5 | round / 10)M" elif . >= 1e3 then "\(. / 1e3 | round)k" else tostring end;
        def row($name; $r; $bold):
            ([$name] + (if $r.clocked == 0 then ["no clock","no clock","no clock","no clock","no clock","no clock","no clock"]
                else ([$r.model, $r.tools, $r.network, $r.engineer, $r.idle] | map(if . == null then "unmeasured" else dur end))
                     + [($r.wall | dur), ($r.tokens | n)] end))
            | if $bold then map("**\(.)**") else . end | @tsv;
        (.steps | to_entries[] | row(.key; .value; false)), row("Total"; .total; true)' <<<"$json")
    {
        printf '**🏁 Workflow total: #%s · %s**\n\n' "$issue" "$(codeo_md_cell "$state")"
        echo '| Step | 🧠 Model | 🛠️ Tools | 🌐 Network | 🙋 Engineer | 💤 Idle | ⏱️ Wall | 🪙 Tokens |'
        echo '|---|--:|--:|--:|--:|--:|--:|--:|'
        while IFS=$'\t' read -r -a cells; do
            line='|'
            for cell in "${cells[@]}"; do line+=" $(codeo_md_cell "$cell") |"; done
            printf '%s\n' "$line"
        done <<<"$table_rows"
        mixed=$(jq -r '[.steps[] | select(.clocked > 0 and .unclocked > 0) | .unclocked] | add // 0' <<<"$json")
        ((mixed == 0)) || printf '\n%s Log line(s) had no clock and are not counted.\n' "$mixed"
        if [[ $mode == comment ]]; then
            printf '\nMachine: %s\n\n<!-- codeo-clock %s -->\n' "$(codeo_md_cell "$label")" "$json"
        fi
    }
    exit 0
fi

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

[[ ${1:-} == snap ]] || die "usage: clock.sh snap <skill> [--since <ISO-8601>] | log <snap-file|-> | table <snap-file|-> | run <N> [--dir <path>]"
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
