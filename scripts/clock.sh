#!/usr/bin/env bash
# Where the time of a codeo skill's run went, from this Claude Code session's transcript: five buckets
# (model, tools, network, engineer, idle) that partition the wall time from the skill's invocation to now.
#
#   clock.sh snap <skill> [--since <ISO-8601>]
#       Prints one JSON object: {skill, start, end, wall, buckets:{model,tools,network,engineer,idle},
#       unmeasured:[{bucket,seconds}], tokens:[{model,scope,input,cached,output,total}]}, seconds as integers. A bucket the transcript cannot measure is
#       null and its time is listed under unmeasured; no estimate is ever printed for it.
#       <skill> is the bare name (qc, not /codeo:qc). The start is the latest invocation of /codeo:<skill>
#       in this session's transcript; --since overrides it when there is none, e.g. after the session
#       was resumed from another one; its zone is Z, ±HH:MM or ±HHMM. CODEO_CLOCK_NOW (ISO-8601, zone Z, ±HH:MM or ±HHMM, as --since)
#       ends the snapshot; default is now.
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
#   clock.sh table <snap-file|-> [--force]
#       Prints the snapshot as a compact Markdown block of four lines: a heading `**⏱️ `/codeo:<skill>` · <wall>**
#       · 🪙 **<total tokens>**`, then the time table (model, tools, network, engineer, idle, and an `❓ Unmeasured`
#       column only when a remainder exists). With clock.stepTokens true a blank line and the token table follow
#       (one row per model, per subagent model and per agy model, and All models when there is more than one
#       row). Gated by clock.chat in .codeo/config.json: it prints nothing unless clock.chat is `step`, or
#       --force is given. An invalid clock.* value exits 1 with one line, --force or not. No money.
#
#   clock.sh run <N> [--dir <path>] [--state merged|abandoned|stashed] [--json | --comment | --chat] [--force]
#       One run's totals from the issue's dossiers (init.md, plan.md, implement.md, qc.md, close.md; a missing
#       file is a step with no row). The dossiers are in --dir, else .codeo/<N>/ under the git toplevel (cwd when
#       not in a repo), else .codeo/done/<N>/. Every `## Log` entry (`- YYYY-MM-DD — ...`, indented lines
#       continue it, fenced blocks ignored) is read; send-back rounds are more entries of the same step and are
#       summed. An entry's time part gives the five buckets and wall (the `unmeasured` remainder is part of
#       wall already); its tokens are every model group's fresh + cached + out. The token figures are the
#       rounded ones the Log recorded (14k, 1.2M), so the sums are approximate. An entry with no ` · time: ` part
#       has no clock: it is left out of every sum, never counted as zero. A step whose entries all lack one prints
#       `no clock`; a step with both sums the clocked ones and a footnote counts the others. Exception: an unclocked
#       entry whose every token group is an agy row (label `agy` or `agy <model>`, e.g. init's context map) adds its
#       tokens to its step and the Total, and `agyLines` counts it in --json; the footnote then ends `, except the agy
#       tokens on K of them.` An unclocked entry with any other group (implement's spec tests) adds nothing. A bucket that is
#       `unmeasured` in a counted entry is `unmeasured` in its step and in the Total.
#       Default: a Markdown table headed `**🏁 Workflow total: #<N> · <state>**` (state defaults to `in progress`),
#       a row per present step and a bold Total row. --json: one JSON object,
#       {issue, state, machine:{tag,label}, tags:[...], steps:{init|plan|implement|qc|close:{model,tools,network,
#       engineer,idle,wall,tokens,clocked,unclocked}}, total:{same}}, seconds as integers, null = unmeasured (and
#       a step with clocked 0 has null buckets, wall 0, tokens 0); machine is the host running `run`, tags the
#       distinct `on <tag>` values of the counted entries. --comment: the comment body to post on the issue: the
#       table, the Tokens-by-model block in `<details>`, `Machine: <label>`, and the --json object on one line in
#       `<!-- codeo-clock ... -->`. No money.
#       Tokens by model: every counted entry's model groups (and the agy-only unclocked lines' groups) are summed
#       per model label from the rounded Log figures; --json gets a top-level `models` list [{model, input, cached,
#       output, total}] (Claude labels first, then `agy` labels, each sorted; absent when no tokens were recorded)
#       and the default table, --chat and --comment end with a `🪙 Tokens by model (<total>)` table (one row per
#       model, a bold All models row when there are several; plain in the default and --chat, in <details> in
#       --comment, placed after the footnote and before `Machine:`).
#       --chat prints what the default does, but only when clock.chat is not off; --comment prints its body only when
#       clock.comment is not off (both read .codeo/config.json under the git top level, defaults summary; --force
#       prints regardless). An invalid clock.* value exits 1 with one line even with --force. The default table and
#       --json never read the keys. Of --json, --comment and --chat the last one given wins.
#
#   clock.sh compare [--label <label>] [--file <comment-file>...]
#       Compares runs across machines from posted `run --comment` records. With --file each file is a comment
#       body; without, github.sh lists the issues labelled <label> (default benchmark) and the newest comment
#       of each that holds a record is used. Records are grouped by machine label, one column per machine
#       (labels sorted); runs on one label are averaged per bucket (whole seconds, half up) and a Runs row says
#       how many; a bucket unmeasured in any of a machine's runs is `unmeasured` for it. Compared: model,
#       tools, network and their total. Engineer wait and idle follow in a "not compared" table. Records with
#       no clocked time, or with a step (init, plan, implement, qc, close) that has no clocked Log entry, and
#       comments without a readable record, are skipped with one stderr line each. A cost-only line in a step
#       that also has a clocked entry does not drop the run. A run whose Log entries name more than one machine
#       (`tags` holds a tag other than the close machine's) is skipped too: `clock: <file> ran on more than one
#       machine (#N); skipped`.
#
#   clock.sh bench [--dry-run]
#       Files the fixed benchmark issue (title and body read from docs/benchmark-issue.md next to this script)
#       through github.sh with the `benchmark` label, creating the label when it is missing (matched without regard to case), and prints the new
#       issue number. A failed label step is an error and no issue is filed. --dry-run prints the title and the
#       body and calls no github.sh verb. Run the workflow on the issue, then compare. See docs/benchmark-issue.md.
set -euo pipefail

die() { echo "clock.sh: $*" >&2; exit 1; }

plugin_lib=$(dirname "${BASH_SOURCE[0]}")/../lib

# clock_settings: reads clock.* from .codeo/config.json under the git top level (the working directory outside a
# repository) and sets CHAT, COMMENT and STEPTOKENS; a missing file means the defaults. Invalid values die.
clock_settings() {
    local top cfg vals
    top=$(git rev-parse --show-toplevel 2>/dev/null) || top=$PWD
    cfg=$top/.codeo/config.json
    CHAT=summary COMMENT=summary STEPTOKENS=false
    [[ -f $cfg ]] || return 0
    vals=$(jq -r '
        if type != "object" then "E\tinvalid JSON in \($p): not an object"
        elif has("clock") and (.clock | type) != "object" then "E\tclock must be an object, got \(.clock | tojson)"
        else (.clock // {}) as $c
          | if ($c | has("chat")) and (($c.chat | type) != "string" or (["off","summary","step"] | index($c.chat) == null)) then "E\tclock.chat must be off, summary or step, got \($c.chat | tojson)"
            elif ($c | has("comment")) and (($c.comment | type) != "string" or (["off","summary"] | index($c.comment) == null)) then "E\tclock.comment must be off or summary, got \($c.comment | tojson)"
            elif ($c | has("stepTokens")) and ($c.stepTokens | type) != "boolean" then "E\tclock.stepTokens must be true or false, got \($c.stepTokens | tojson)"
            else "O\t\($c.chat // "summary")\t\($c.comment // "summary")\t\($c.stepTokens // false)" end
        end' --arg p "$cfg" "$cfg" 2>/dev/null) || die "invalid JSON in $cfg"
    [[ -n $vals ]] || return 0   # an empty or blank file holds no keys: the defaults
    case $vals in
        E*) die "${vals#E$'\t'}" ;;
    esac
    IFS=$'\t' read -r _ CHAT COMMENT STEPTOKENS <<<"$vals"
}

if [[ ${1:-} == run ]]; then
    issue=${2:-}
    [[ $issue =~ ^[0-9]+$ ]] || die "usage: clock.sh run <N> [--dir <path>] [--state merged|abandoned|stashed] [--json | --comment | --chat] [--force]"
    shift 2
    # has_steps <dir>: the directory holds at least one step file.
    has_steps() {
        local f
        for f in init plan implement qc close; do [[ -f $1/$f.md ]] && return 0; done
        return 1
    }
    dir='' state='in progress' mode=table force=0
    while (($#)); do
        case $1 in
            --dir) dir=${2:-}; [[ -n $dir ]] || die "--dir needs a path"; shift 2 ;;
            --state)
                state=${2:-}
                [[ $state == merged || $state == abandoned || $state == stashed ]] || die "unknown state: ${state:-(none)} (merged, abandoned or stashed)"
                shift 2 ;;
            --json) mode=json; shift ;;
            --comment) mode=comment; shift ;;
            --chat) mode=chat; shift ;;
            --force) force=1; shift ;;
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
        local step=$1 text=$2 usage rest tok=0 a b c tag=- rec groups=
        while [[ $text == *'  '* ]]; do text=${text//  / }; done   # a wrapped line may hold runs of spaces
        usage=$text
        local re_time=' · time: model ([^ ]+) · tools ([^ ]+) · network ([^ ]+) · engineer ([^ ]+) · idle ([^ ]+)( · unmeasured [^ ]+)? · wall ([^ ]+)( · on ([^ ]+))?'
        local re_tok='([0-9.]+[kM]?) in \+ ([0-9.]+[kM]?) cached / ([0-9.]+[kM]?) out'
        if [[ $text == *' · time: '* && ' · time: '${text##* · time: } =~ $re_time ]]; then
            rec="1	$(secs "${BASH_REMATCH[1]}")	$(secs "${BASH_REMATCH[2]}")	$(secs "${BASH_REMATCH[3]}")	$(secs "${BASH_REMATCH[4]}")	$(secs "${BASH_REMATCH[5]}")	$(secs "${BASH_REMATCH[7]}")"
            [[ -n ${BASH_REMATCH[9]} ]] && tag=${BASH_REMATCH[9]}
            usage=${text% · time: *}
        else
            rec="0	null	null	null	null	null	null"
        fi
        # Every segment of the cost part (split on ` · `) with token figures is one or more groups; its label is the
        # text before the first figure. A line with no clock whose groups are all agy rows adds those tokens (#359).
        local seg label jlabel agy_n=0 other_n=0 agy_tok=0 seg_tok
        rest=$usage
        while [[ -n $rest ]]; do
            seg=${rest%% · *}
            [[ $rest == *' · '* ]] && rest=${rest#* · } || rest=
            [[ $seg =~ $re_tok ]] || continue
            label=${seg%%"${BASH_REMATCH[0]}"*}
            label=${label% }
            label=${label#cost: }   # the first segment of the cost part has no stamp before it when the plugin version is unstampable
            seg_tok=0
            jlabel=${label//\\/\\\\}; jlabel=${jlabel//\"/\\\"}; jlabel=${jlabel//$'\t'/ }
            while [[ $seg =~ $re_tok ]]; do
                a=$(num "${BASH_REMATCH[1]}") b=$(num "${BASH_REMATCH[2]}") c=$(num "${BASH_REMATCH[3]}")
                seg_tok=$((seg_tok + a + b + c))
                groups+="${groups:+,}{\"m\":\"$jlabel\",\"i\":$a,\"c\":$b,\"o\":$c}"
                seg=${seg#*"${BASH_REMATCH[0]}"}
            done
            tok=$((tok + seg_tok))
            if [[ $label == agy || $label == 'agy '* ]]; then agy_n=$((agy_n + 1)); agy_tok=$((agy_tok + seg_tok)); else other_n=$((other_n + 1)); fi
        done
        local add=0 flag=0
        if [[ ${rec%%	*} == 0 ]] && ((agy_n > 0 && other_n == 0)); then add=$agy_tok flag=1; fi
        rows+="$step	$rec	$tok	$tag	$add	$flag	[$groups]"$'\n'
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

    # --chat and --comment print nothing when their key says off, unless --force; a bad value is an error either way.
    if [[ $mode == chat || $mode == comment ]]; then
        clock_settings
        if [[ $force == 0 && ( ($mode == chat && $CHAT == off) || ($mode == comment && $COMMENT == off) ) ]]; then
            exit 0
        fi
    fi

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
            idle: (.[6] | fromjson), wall: (.[7] | fromjson), tokens: (.[8] | tonumber), tag: .[9], agyTok: (.[10] | tonumber), agy: (.[11] == "1"), groups: (.[12] | fromjson)}] as $all
        | (reduce ($all | map(.step) | unique[]) as $s ({}; .[$s] = ($all | map(select(.step == $s))))) as $by
        | (["init","plan","implement","qc","close"] | map(select($by[.] != null))) as $present
        | def agyadd($e): {tokens: ([$e[].agyTok] | add // 0), n: ([$e[] | select(.agy)] | length)};
          def withagy($e; $base): agyadd($e) as $a
              | $base + {tokens: ($base.tokens + $a.tokens)} + (if $a.n > 0 then {agyLines: $a.n} else {} end);   # agy-only unclocked lines: tokens only
        ($all | map(select(.clock or .agy) | .groups[]) | group_by(.m)
            | map({model: .[0].m, input: (map(.i) | add), cached: (map(.c) | add), output: (map(.o) | add)}
                  | . + {total: (.input + .cached + .output)})
            | (map(select(.model == "agy" or (.model | startswith("agy "))) ) | sort_by(.model)) as $agy
            | (map(select(.model != "agy" and ((.model | startswith("agy ")) | not))) | sort_by(.model)) + $agy) as $models
        | ($present | map({key: ., value: ($by[.] | . as $st | (map(select(.clock)) as $c | withagy($st; ($c | agg) + {clocked: ($c | length), unclocked: (length - ($c | length))}))) }) | from_entries) as $steps
        | ($all | map(select(.clock))) as $counted
        | {issue: $issue, state: $state, machine: {tag: $tag, label: $label},
           tags: ([$counted[].tag | select(. != "-")] | unique),
           steps: $steps,
           total: withagy($all; ($counted | agg) + {clocked: ($counted | length), unclocked: (($all | length) - ($counted | length))})}
          + (if ($models | length) > 0 then {models: $models} else {} end)
        ' <<<"$rows")
    json=${json//>/\\u003e}

    if [[ $mode == json ]]; then
        printf '%s\n' "$json"
        exit 0
    fi

    # models_block <details|plain>: the Tokens-by-model table from $json; nothing when no tokens were recorded.
    models_block() {
        local total cells cell line
        total=$(jq -r 'def n: if . >= 1e6 then "\(. / 1e5 | round / 10)M" elif . >= 1e3 then "\(. / 1e3 | round)k" else tostring end;
            if has("models") then [.models[].total] | add | n else empty end' <<<"$json")
        [[ -n $total ]] || return 0
        if [[ $1 == details ]]; then
            printf '<details><summary>🪙 Tokens by model (%s)</summary>\n\n' "$total"
        else
            printf '**🪙 Tokens by model (%s)**\n\n' "$total"
        fi
        echo '| Model | In | Cached | Out | Total |'
        echo '|---|--:|--:|--:|--:|'
        jq -r 'def n: if . >= 1e6 then "\(. / 1e5 | round / 10)M" elif . >= 1e3 then "\(. / 1e3 | round)k" else tostring end;
            (.models | map([.model, (.input | n), (.cached | n), (.output | n), (.total | n)])) as $r
            | $r[] , (if ($r | length) > 1 then
                ["**All models**"] + ([.models[] | .input] | add | n | "**\(.)**" | [.]) + ([.models[] | .cached] | add | n | "**\(.)**" | [.])
                  + ([.models[] | .output] | add | n | "**\(.)**" | [.]) + ([.models[] | .total] | add | n | "**\(.)**" | [.]) else empty end)
            | @tsv' <<<"$json" |
            while IFS=$'\t' read -r -a cells; do
                line='|'
                for cell in "${cells[@]}"; do
                    if [[ $cell == '**All models**' ]]; then line+=" $cell |"; else line+=" $(codeo_md_cell "$cell") |"; fi
                done
                printf '%s\n' "$line"
            done
        [[ $1 == details ]] && printf '\n</details>\n'
        return 0
    }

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
        mixed_agy=$(jq -r '[.steps[] | select(.clocked > 0 and .unclocked > 0) | .agyLines // 0] | add // 0' <<<"$json")
        if ((mixed_agy > 0)); then
            printf '\n%s Log line(s) had no clock and are not counted, except the agy tokens on %s of them.\n' "$mixed" "$mixed_agy"
        else
            ((mixed == 0)) || printf '\n%s Log line(s) had no clock and are not counted.\n' "$mixed"
        fi
        if [[ $mode == comment ]]; then
            if [[ $(jq 'has("models")' <<<"$json") == true ]]; then printf '\n'; models_block details; fi
            printf '\nMachine: %s\n\n<!-- codeo-clock %s -->\n' "$(codeo_md_cell "$label")" "$json"
        elif [[ $(jq 'has("models")' <<<"$json") == true ]]; then
            printf '\n'
            models_block plain
        fi
    }
    exit 0
fi

if [[ ${1:-} == log || ${1:-} == table ]]; then
    verb=$1
    shift
    force=0 src=
    for arg in "$@"; do
        if [[ $verb == table && $arg == --force ]]; then force=1
        elif [[ -z $src ]]; then src=$arg
        else die "usage: clock.sh $verb <snap-file|->$([[ $verb == table ]] && echo ' [--force]')"; fi
    done
    [[ -n $src ]] || die "usage: clock.sh $verb <snap-file|->$([[ $verb == table ]] && echo ' [--force]')"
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

    clock_settings
    [[ $force == 1 || $CHAT == step ]] || exit 0
    skill=$(codeo_md_cell "$(jq -r '.skill // "?"' <<<"$snap")")
    # n is usage.sh's rounding: 14000 -> 14k, 1234567 -> 1.2M.
    nfmt='def n: if . >= 1e6 then "\(. / 1e5 | round / 10)M" elif . >= 1e3 then "\(. / 1e3 | round)k" else tostring end;'
    wall=$(jq -r "$defs"'.wall | dur(true)' <<<"$snap")
    all_total=$(jq -r "$defs$nfmt"'[.tokens[]? | select(.scope == "all") | .total | n] | first // empty' <<<"$snap")
    printf '**⏱️ `/codeo:%s` · %s**' "$skill" "$wall"
    [[ -z $all_total ]] || printf ' · 🪙 **%s**' "$all_total"
    printf '\n'
    jq -r "$defs"'
        . as $s
        | ($s.unmeasured // []) as $u
        | (["🧠 Model","🛠️ Tools","🌐 Network","🙋 Engineer","💤 Idle"] + (if ($u | length) > 0 then ["❓ Unmeasured"] else [] end)) as $h
        | ([names[] as $b | if $s.buckets[$b] == null then "unmeasured" else $s.buckets[$b] | dur(true) end]
           + (if ($u | length) > 0 then [$s | secs | dur(true)] else [] end)) as $r
        | "| " + ($h | join(" | ")) + " |", "|" + ($h | map("--:|") | join("")), "| " + ($r | join(" | ")) + " |"' <<<"$snap"
    if [[ $STEPTOKENS == true ]]; then
        tok_rows=$(jq -r "$defs$nfmt"'
            (.tokens // []) as $t
            | (($t | map(select(.scope == "main"))) + ($t | map(select(.scope == "subagents"))) + ($t | map(select(.scope == "agy")))) as $rows
            | $rows + ($t | map(select(.scope == "all")) | if ($rows | length) == 1 then [] else . end)
            | .[]
            | [ (.scope == "all" | tostring),
                (if .scope == "all" then "-" elif .scope == "subagents" then "\(.model) (subagents)"
                 elif .scope == "agy" then "\(.model) (\(.runs // 0) \(if (.runs // 0) == 1 then "run" else "runs" end), \((.duration // 0) | dur(true)))"
                 else .model end),
                (.input | n), (.cached | n), (.output | n), (.total | n) ] | @tsv' <<<"$snap")
        if [[ -n $tok_rows ]]; then
            echo
            echo '| Model | Input | Cached | Output | Total |'
            echo '|---|--:|--:|--:|--:|'
            while IFS=$'\t' read -r total label input cached output sum; do
                if [[ $total == true ]]; then
                    printf '| **All models** | **%s** | **%s** | **%s** | **%s** |\n' "$input" "$cached" "$output" "$sum"
                else
                    printf '| %s | %s | %s | %s | %s |\n' "$(codeo_md_cell "$label")" "$input" "$cached" "$output" "$sum"
                fi
            done <<<"$tok_rows"
        fi
    fi
    exit 0
fi

if [[ ${1:-} == compare ]]; then
    shift
    label=benchmark files=() use_files=0
    while (($#)); do
        case $1 in
            --label) label=${2:-}; [[ -n $label ]] || die "--label needs a name"; shift 2 ;;
            --file) [[ -n ${2:-} ]] || die "--file needs a path"; files+=("$2"); use_files=1; shift 2 ;;
            *) die "unknown argument: $1" ;;
        esac
    done
    # shellcheck source=../lib/mdcell.sh
    source "$plugin_lib/mdcell.sh"
    recs=
    # last_record <name> <text>: sets rec to the last readable record in the text, else empty. A line that opens
    # a record but is not valid JSON of the right shape costs one stderr line.
    last_record() {
        local line json
        rec=
        while IFS= read -r line; do
            line=${line%$'\r'}
            [[ $line == '<!-- codeo-clock '* ]] || continue
            json=${line#'<!-- codeo-clock '}
            json=${json%' -->'}
            if jq -e 'def okn: . == null or (type == "number" and . >= 0);
                   type == "object" and (.total | type) == "object"
                   and (.machine.label | type == "string" and length > 0)
                   and (.total.clocked | type) == "number"
                   and all(.total.model, .total.tools, .total.network, .total.engineer, .total.idle, .total.wall, .total.tokens; okn)' <<<"$json" >/dev/null 2>&1; then
                rec=$json
            else
                echo "clock: $1 has an unreadable clock record; skipped" >&2
            fi
        done <<<"$2"
        return 0
    }
    # add_record <name>: rec joins recs unless it has no clocked time or a step (init, plan, implement, qc, close)
    # with no clocked Log entry: a missing step would pull the average down. A cost-only line in a step that
    # also has a clocked entry does not drop the run.
    add_record() {
        local n
        if [[ -z $rec ]]; then
            echo "clock: $1 has no clock record; skipped" >&2
        elif [[ $(jq -r '.total.clocked // 0' <<<"$rec") == 0 ]]; then
            n=$(jq -r '.issue // "?"' <<<"$rec")
            echo "clock: $1 has no clocked time (#$n); skipped" >&2
        elif steps=$(jq -r '. as $r | ["init","plan","implement","qc","close"] | map(select((($r.steps // {})[.].clocked // 0) <= 0)) | join(",")' <<<"$rec") \
            && [[ -n $steps ]]; then
            n=$(jq -r '.issue // "?"' <<<"$rec")
            echo "clock: $1 is missing a clocked step (#$n $steps); skipped" >&2
        elif [[ $(jq -r '(.machine.tag // "") as $m | [(.tags // [])[] | select(. != $m)] | length' <<<"$rec") != 0 ]]; then
            n=$(jq -r '.issue // "?"' <<<"$rec")
            echo "clock: $1 ran on more than one machine (#$n); skipped" >&2
        else
            recs+=$(jq -c . <<<"$rec")$'\n'
        fi
    }
    if ((use_files)); then
        for f in "${files[@]}"; do
            [[ -r $f ]] || die "cannot read $f"
            last_record "$f" "$(cat -- "$f")"
            add_record "$f"
        done
    else
        gh_sh=$(dirname "${BASH_SOURCE[0]}")/github.sh
        gh_hint="; compare reads issues through the project's .codeo/config.json, so run it inside a configured project or pass --file"
        gh_err=$(mktemp)
        issues=$(bash "$gh_sh" issue list-label "$label" 2>"$gh_err") || { reason=$(<"$gh_err"); rm -f "$gh_err"; die "github.sh issue list-label $label failed: $reason$gh_hint"; }
        while IFS= read -r iline; do
            [[ -n $iline ]] || continue
            n=$(jq -r '.number' <<<"$iline")
            comments=$(bash "$gh_sh" issue comments "$n" 2>"$gh_err") || { reason=$(<"$gh_err"); rm -f "$gh_err"; die "github.sh issue comments $n failed: $reason$gh_hint"; }
            found=
            while IFS= read -r cline; do
                [[ -n $cline ]] || continue
                last_record "#$n" "$(jq -r '.body // ""' <<<"$cline")"
                [[ -z $rec ]] || found=$rec
            done <<<"$comments"
            rec=$found
            add_record "#$n"
        done <<<"$issues"
        rm -f "$gh_err"
    fi
    [[ -n $recs ]] || die "no clock records to compare"

    # Rows come out as JSON arrays of cells: heading counts, header labels, then the two tables' rows.
    out=$(jq -sr '
        def dur: (. / 60 | floor) as $m | (. % 60) as $s | "\($m)m \(if $s < 10 then "0" else "" end)\($s)s";
        def avg($b): if any(.[]; .total[$b] == null) then null
                     else ((([.[].total[$b]] | add) * 2 + length) / (2 * length) | floor) end;
        def cell: if . == null then "unmeasured" else dur end;
        (group_by(.machine.label) | map({label: (.[0].machine.label | gsub("[\t\n\r]"; " ")), runs: length,
            model: avg("model"), tools: avg("tools"), network: avg("network"), engineer: avg("engineer"), idle: avg("idle")})) as $m
        | [$m[] | . + {total: (if .model == null or .tools == null or .network == null then null else .model + .tools + .network end)}] as $m
        | ["\($m | length)", "\(length)"],
          (["", "Bucket"] + [$m[].label]),
          (["🧠", "Model"] + [$m[].model | cell]),
          (["🛠️", "Tools"] + [$m[].tools | cell]),
          (["🌐", "Network / GitHub"] + [$m[].network | cell]),
          (["", "**Compared total**"] + [$m[].total | cell | "**\(.)**"]),
          (["", "Runs"] + [$m[].runs | tostring]),
          (["🙋", "Engineer wait"] + [$m[].engineer | cell]),
          (["💤", "Idle"] + [$m[].idle | cell])
        | @json' <<<"$recs")
    mapfile -t jrows <<<"$out"
    emit_row() {
        local cells c line='|'
        mapfile -t cells < <(jq -r '.[]' <<<"$1")
        for c in "${cells[@]}"; do
            if [[ -z $c ]]; then line+=" |"; else line+=" $(codeo_md_cell "$c") |"; fi
        done
        printf '%s\n' "$line"
    }
    emit_sep() {
        local line='|---|---' i
        for ((i = 0; i < $1; i++)); do line+='|--:'; done
        printf '%s|\n' "$line"
    }
    counts=$(jq -r '"\(.[0]) machine(s), \(.[1]) run(s)"' <<<"${jrows[0]}")
    ncols=$(jq 'length - 2' <<<"${jrows[1]}")
    printf '**🖥️ Machine comparison: %s**\n\n' "$counts"
    emit_row "${jrows[1]}"; emit_sep "$ncols"
    for i in 2 3 4 5 6; do emit_row "${jrows[i]}"; done
    printf '\n**Not compared** — engineer wait and idle depend on the person, not the machine:\n\n'
    emit_row "${jrows[1]}"; emit_sep "$ncols"
    for i in 7 8; do emit_row "${jrows[i]}"; done
    exit 0
fi

if [[ ${1:-} == bench ]]; then
    dry=0
    case ${2:-} in
        '') ;;
        --dry-run) dry=1 ;;
        *) die "usage: clock.sh bench [--dry-run]" ;;
    esac
    [[ $# -le 2 ]] || die "usage: clock.sh bench [--dry-run]"
    doc=$(dirname "${BASH_SOURCE[0]}")/../docs/benchmark-issue.md
    title='' body=''
    if [[ -r $doc ]]; then
        title=$(awk '/^### Title[[:space:]]*$/ {f=1; next} f && NF {sub(/\r$/, ""); print; exit}' "$doc")
        body=$(awk '/^<!-- benchmark-body:start -->[[:space:]]*$/ {f=1; next} /^<!-- benchmark-body:end -->[[:space:]]*$/ {f=0} f {sub(/\r$/, ""); print}' "$doc")
    fi
    [[ -n $title && -n ${body//[[:space:]]/} ]] || die "benchmark issue text not found in $doc"
    if ((dry)); then
        printf '%s\n\n%s\n' "$title" "$body"
        exit 0
    fi
    gh_sh=$(dirname "${BASH_SOURCE[0]}")/github.sh
    body_file=$(mktemp)
    trap 'rm -f "$body_file"' EXIT
    printf '%s\n' "$body" >"$body_file"
    labels=$(bash "$gh_sh" label list 2>/dev/null) || die "github.sh label list failed"
    if ! grep -qixF benchmark <<<"$labels"; then
        bash "$gh_sh" label create benchmark >/dev/null 2>&1 || die "github.sh label create benchmark failed"
    fi
    created=$(bash "$gh_sh" issue create "$title" "$body_file" benchmark 2>/dev/null) || die "github.sh issue create failed"
    number=$(jq -r '.number // empty' <<<"$created" 2>/dev/null) || number=
    [[ $number =~ ^[0-9]+$ ]] || die "github.sh issue create gave no issue number"
    echo "$number"
    exit 0
fi

[[ ${1:-} == snap ]] || die "usage: clock.sh snap <skill> [--since <ISO-8601>] | log <snap-file|-> | table <snap-file|-> | run <N> [--dir <path>] | compare [--label <label>] [--file <comment-file>...] | bench [--dry-run]"
skill=${2:-}
[[ -n $skill ]] || die "name the skill: clock.sh snap <skill> [--since <ISO-8601>]"
since=
if [[ -n ${3:-} ]]; then
    [[ $3 == --since ]] || die "unknown argument: $3"
    since=${4:?--since needs a timestamp}
    jq -n -L "$plugin_lib" --arg s "$since" 'include "epoch"; $s | epoch' >/dev/null 2>&1 || die "--since is not an ISO-8601 time: $since"
fi

# shellcheck source=../lib/engine.sh
source "$plugin_lib/engine.sh"
# shellcheck source=../lib/agy-runs.sh
source "$plugin_lib/agy-runs.sh"
# shellcheck source=../lib/agy-transcript.sh
source "$plugin_lib/agy-transcript.sh"

if codeo_agy_mode_active; then
    transcript=$(codeo_agy_transcript_resolve) || die "no agy transcript found for this session"
    if [[ -z $since ]]; then
        since=$(codeo_agy_skill_since "$transcript" "$skill")
        [[ -n $since ]] || die "/codeo:$skill was not invoked in this session; pass --since"
    fi
    end=${CODEO_CLOCK_NOW:-$(date -u +%Y-%m-%dT%H:%M:%SZ)}
    cid=${ANTIGRAVITY_CONVERSATION_ID:-${ANTIGRAVITY_ROOT_CONVERSATION_ID:-}}
    agy_rows=$(codeo_agy_rows "$cid" "$since" "$end" 2>/dev/null) || agy_rows='[]'
    subagents=()
    while IFS= read -r _sub; do
        [[ -n $_sub ]] && subagents+=("$_sub")
    done < <(codeo_agy_subagent_paths "$transcript" "$cid")
    codeo_agy_jsonl_to_array "$transcript" | jq -L "$plugin_lib" -f "$plugin_lib/clock-agy.jq" \
        --arg skill "$skill" --arg since "$since" --arg end "$end" \
        --argjson agy "$agy_rows" --slurpfile sub <(codeo_agy_jsonl_to_array ${subagents[@]+"${subagents[@]}"})
    exit 0
fi

sid=${CLAUDE_CODE_SESSION_ID:-}
[[ -n $sid ]] || die "CLAUDE_CODE_SESSION_ID is unset — run this from inside Claude Code"
transcript=$(find "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects" -maxdepth 2 -name "$sid.jsonl" -print -quit)
[[ -n $transcript ]] || die "no transcript found for session $sid"

if [[ -z $since ]]; then
    since=$(jq -rs --arg cmd "<command-name>/codeo:$skill</command-name>" \
        --arg skill "codeo:$skill" '
        [ .[] | select(
            (.type == "user"
                and (((.message.content | if type == "array" then any(.[]?; .type? == "tool_result") else false end) | not))
                and ((.message.content | tostring) | contains($cmd))) or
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
# shellcheck source=../lib/agy-runs.sh
source "$plugin_lib/agy-runs.sh"
agy_rows=$(codeo_agy_rows "$sid" "$since" "$end")
jq -s -L "$(dirname "${BASH_SOURCE[0]}")/../lib" -f "$(dirname "${BASH_SOURCE[0]}")/../lib/clock.jq" \
    --arg skill "$skill" --arg since "$since" --arg end "$end" \
    --argjson agy "$agy_rows" --slurpfile sub <(cat /dev/null ${subagents[@]+"${subagents[@]}"}) "$transcript"
