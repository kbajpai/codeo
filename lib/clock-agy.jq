# Partitions the wall time of a codeo skill's run in Antigravity (agy) mode from transcript_full.jsonl
# into the same five buckets and JSON schema as lib/clock.jq:
#   {skill, start, end, wall, buckets:{model,tools,network,engineer,idle},
#    unmeasured:[{bucket,seconds}], tokens:[{model,scope,input,cached,output,total}]}
#
# Input: one pre-parsed JSON array of parent transcript objects on stdin;
#   --slurpfile sub <file holding one JSON array of subagent transcript objects>
#   --argjson agy <rows of lib/agy-rows.jq, [] without any>
#   --arg skill S --arg since ISO --arg end ISO
#
# Notes on agy transcript measurement (Spike #362 A15):
# - Parent lines carry created_at (ISO-8601 UTC), type (USER_INPUT, PLANNER_RESPONSE, GENERIC, ...),
#   source (USER_EXPLICIT, MODEL), tool_calls[].name, and (on token-bearing responses) model,
#   input_tokens, cache_read_tokens, output_tokens.
# - Subagent transcripts may use top-level token keys or nested usage/token_usage objects and
#   modelName/timestamp fields; model-response lines omitting token fields are skipped cleanly.
# - Per-tool approval waits are not recorded separately from tool execution in transcript_full.jsonl,
#   so approval time stays inside the tool interval (no fabricated split).

include "epoch";

def num_or_zero: if type == "number" then . else 0 end;

def ts_epoch:
    (.created_at // .timestamp // .ts // null) as $raw
    | if ($raw | type) == "string" and $raw != "" then (try ($raw | epoch) catch null) else null end;

def model_name:
    (.model // .modelName // .message.model // "agy")
    | if type == "string" and . != "" then sub("^models/"; "") else "agy" end;

def tok_in:
    (.input_tokens // .usage.input_tokens // .usage.inputTokens // .token_usage.input_tokens // .tokens.input // .message.usage.input_tokens // 0) | num_or_zero;

def tok_cached:
    (.cache_read_tokens // .cache_read_input_tokens // .usage.cache_read_tokens // .usage.cache_read_input_tokens // .usage.cacheReadInputTokens // .token_usage.cache_read_tokens // .tokens.cached // .message.usage.cache_read_input_tokens // 0) | num_or_zero;

def tok_out:
    (.output_tokens // .usage.output_tokens // .usage.outputTokens // .token_usage.output_tokens // .tokens.output // .message.usage.output_tokens // 0) | num_or_zero;

def network_cmd($c):
    ($c | tostring | gsub("[0-9]*>&[0-9-]"; "")
        | gsub("\"(?<p>[^\"]*github\\.sh)\""; .p)
        | gsub("\"[^\"]*\""; "Q") | gsub("'[^']*'"; "Q")) as $s
    | any($s | split("&|\\|\\||[;|\\n`]|\\$\\("; null)[];
          test("^\\s*((bash|sh)\\s+)?([^\\s\"]*github\\.sh|gh|curl|wget)(\\s|$)")
          or test("^\\s*git(\\s+-C\\s+\\S+)?\\s+(push|fetch|pull|clone|ls-remote)(\\s|$)"));

def tool_bucket($calls):
    if any($calls[]; (.name // "") | IN("invoke_subagent", "Agent", "Task")) then "model"
    elif any($calls[];
        ((.name // "") | startswith("mcp_") or startswith("mcp__") or IN("search_web", "WebFetch"))
        or (((.name // "") | IN("run_command", "Bash"))
            and network_cmd((.args // .input // {}) | (.CommandLine // .command // "")))) then "network"
    else "tools" end;

def token_entries($arr; $scope; $since; $end):
    [ $arr | to_entries[]
      | .key as $idx | .value
      | ts_epoch as $t
      | select($t != null and $t >= $since and $t <= $end)
      | (tok_in) as $in | (tok_cached) as $cached | (tok_out) as $out
      | select(($in + $cached + $out) > 0)
      | { dedup: ($scope + ":" + ((.step_index // .id // .message.id // $idx) | tostring)),
          model: model_name, scope: $scope,
          input: $in, cached: $cached, output: $out } ]
    | unique_by(.dedup);

def token_rows($main; $sub; $agy; $since; $end):
    (token_entries($main; "main"; $since; $end) + token_entries($sub; "subagents"; $since; $end)) as $entries
    | [ ("main", "subagents") as $scope
        | $entries | map(select(.scope == $scope)) | group_by(.model)[]
        | { model: .[0].model, scope: $scope,
            input: (map(.input) | add // 0),
            cached: (map(.cached) | add // 0),
            output: (map(.output) | add // 0),
            total: (map(.input + .cached + .output) | add // 0) } ]
    | . + [ $agy[] | {model, scope, input, cached, output, total, thinking, duration, runs} ]
    | . + [ { model: "all", scope: "all",
              input: (map(.input) | add // 0),
              cached: (map(.cached) | add // 0),
              output: (map(.output) | add // 0),
              total: (map(.total) | add // 0) } ];

. as $raw
| (($sub[0] // []) | if type == "array" then . else [] end) as $subarr
| ($since | epoch) as $start
| ($end | epoch) as $end_t
| ([ $raw[] | ts_epoch as $t | select($t != null) | . + {t: $t} ] | sort_by(.t)) as $events
| ([ $events[] | select(.t >= $start and .t <= $end_t) ]) as $win
| (if ($win | length) == 0 then
     { buckets: {model: 0, tools: 0, network: 0, engineer: 0, idle: (if ($end_t - $start) > 60 then ($end_t - $start) else 0 end)},
       unmeasured: (if ($end_t - $start) > 0 and ($end_t - $start) <= 60 then [{bucket: "model", seconds: ($end_t - $start)}] else [] end),
       no_events: true }
   else
     # Build contiguous segments across events in [$start, $end_t].
     ( [ range(0; $win | length) as $i
         | $win[$i] as $cur
         | (if $i + 1 < ($win | length) then $win[$i + 1].t else $end_t end) as $next_t
         | ($cur.tool_calls // []) as $calls
         | (if ($cur.type // "") == "USER_INPUT" or ($cur.source // "") == "USER_EXPLICIT" then
              "model"
            elif ($cur.type // "") == "PLANNER_RESPONSE" and ($calls | length) > 0 then
              tool_bucket($calls)
            elif ($cur.type // "") == "PLANNER_RESPONSE" then
              (if ($i + 1 < ($win | length)) and (($win[$i + 1].type // "") == "USER_INPUT" or ($win[$i + 1].source // "") == "USER_EXPLICIT") then
                 "engineer"
               elif ($next_t - $cur.t) > 60 then "idle"
               else "model" end)
            else
              (if ($next_t - $cur.t) > 60 then "idle" else "model" end)
            end) as $b
         | {f: $cur.t, t: $next_t, b: $b} ]
       | (if $win[0].t > $start then
            [{f: $start, t: $win[0].t, b: (if ($win[0].t - $start) > 60 then "idle" else "model" end)}] + .
          else . end)
       | map(select(.t > .f))
     ) as $parts
     | ($parts | group_by(.b) | map({key: .[0].b, value: (map(.t - .f) | add)}) | from_entries) as $sum
     | { buckets: (["model", "tools", "network", "engineer", "idle"] | map({key: ., value: ($sum[.] // 0)}) | from_entries),
         unmeasured: [],
         no_events: false }
   end) as $res
| { skill: $skill,
    start: ($start | todate),
    end: ($end_t | todate),
    wall: ($end_t - $start),
    buckets: (if $res.no_events and (($res.unmeasured | length) > 0) then $res.buckets + {model: null} else $res.buckets end),
    unmeasured: $res.unmeasured,
    tokens: token_rows($raw; $subarr; $agy; $start; $end_t) }
