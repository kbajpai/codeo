# Partitions the wall time of a codeo skill's run into five buckets, in one jq pass.
# Run by scripts/clock.sh as `jq -s -f lib/clock.jq --arg skill S --arg since ISO --arg end ISO <main transcript>`;
# --slurpfile sub <subagent transcripts>; prints {skill, start, end, wall, buckets:{model,tools,network,engineer,idle},
# unmeasured:[{bucket,seconds}], tokens:[{model,scope,input,cached,output,total}]}.
#
# Every instant from $since to $end lands in exactly one bucket (seconds are integers, so the sums are exact):
#   model     an api-request entry's time to the last assistant entry of that request (grouped by requestId);
#             also an Agent/Task call or a wait on a background task. A transcript with no api-request entry
#             cannot measure it: each request is then taken from the user entry before its first assistant
#             entry, and that time is reported under `unmeasured` while buckets.model is null.
#   tools     a tool_use entry to its matching tool_result, except the network commands below.
#   network   the same, when any segment of a Bash command is gh, scripts/github.sh (or any path ending
#             github.sh, also run through bash), curl, wget, or git push/fetch/pull/clone/ls-remote; segments
#             split on &&, ||, ;, |, &, a newline, $( ) and backticks, after quoted text is blanked, so the
#             whole call counts as network. Also any tool named mcp__* and WebFetch. An engineer prompt wins first.
#   engineer  a tool call whose tool_result carries permissionDecision.source "user" or starting
#             with "user_" (the engineer answered a prompt: "user", or "user_temporary" as a real transcript spells it; the sources
#             "config" and the like are rules, not the engineer); and a whole gap between measured intervals that holds a message the engineer typed.
#   idle      any other gap over 60 s. A gap is the time between two measured intervals (model, tool). The
#             last user entry in it that is a typed message (not a tool_result, not isMeta, origin.kind absent
#             or "human") makes the whole gap engineer, whatever its length; a peer hand-back (isMeta with
#             origin.kind "peer") or a task notification makes it model. Other entries (system, attachment,
#             isMeta skill text ...) neither cut nor classify a gap. Without such an entry a gap over 60 s is
#             idle, and one of 60 s or less joins the interval before it (exactly 60 s joins).
# A request is the api-request entry whose id equals the assistant entries' requestRef (else requestId).
# Overlapping intervals (parallel tool calls) go to whichever started first. A tool call with no result runs
# to the next entry after it that is not an assistant entry of the same request, or to the snapshot end.
# Time arithmetic is jq's fromdateiso8601 on timestamps stripped of fractional seconds (Z or a +HH:MM offset), never
# date(1); every comparison is on epoch seconds. A time that is not ISO-8601 stops with a message naming it.

def epoch:
    . as $in
    | sub("\\.[0-9]+"; "")
    | if test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(Z|[+-][0-9]{2}:?[0-9]{2})$") | not
      then error("not an ISO-8601 time: \($in)")
      else capture("^(?<b>.{19})(?<o>.*)$")
           | (.b + "Z" | fromdateiso8601)
             - (if .o == "Z" then 0
                else ((.o[0:1] | if . == "-" then -1 else 1 end)
                      * ((.o[1:3] | tonumber) * 3600 + (.o | gsub(":"; "") | .[3:5] | tonumber) * 60)) end)
      end;
def blocks: .message.content | if type == "array" then . else [] end;
def text_of: .message.content | if type == "string" then . else ([.[]? | .text? // empty] | join(" ")) end;
def network($c):
    ($c | gsub("[0-9]*>&[0-9-]"; "")
        | gsub("\"(?<p>[^\"]*github\\.sh)\""; .p)
        | gsub("\"[^\"]*\""; "Q") | gsub("'[^']*'"; "Q")) as $s
    | any($s | split("&|\\|\\||[;|\\n`]|\\$\\("; null)[];
          test("^\\s*((bash|sh)\\s+)?([^\\s\"]*github\\.sh|gh|curl|wget)(\\s|$)")
          or test("^\\s*git(\\s+-C\\s+\\S+)?\\s+(push|fetch|pull|clone|ls-remote)(\\s|$)"));

# tokens, counted as scripts/usage.sh does: assistant entries from the start on with usage, not synthetic,
# unique by message.id (the main transcript's entry wins over a subagent's), plus an end bound.
# $sub holds the subagent transcripts' entries; they never reach the partition below.
def token_rows($main; $sub; $since; $end):
    ([ ($main | map(. + {scope: "main"})[]), ($sub[] | . + {scope: "subagents"}) ]
     | map(select(.type == "assistant" and (.timestamp | epoch) >= $since and .message.usage != null
                  and (.message.model // "<synthetic>") != "<synthetic>" and (.timestamp | epoch) <= $end))
     | unique_by(.message.id)) as $entries
    | def row($model; $scope; $es):
          ($es | map(.message.usage | (.input_tokens // 0) + (.cache_creation_input_tokens // 0)) | add // 0) as $in
          | ($es | map(.message.usage.cache_read_input_tokens // 0) | add // 0) as $cached
          | ($es | map(.message.usage.output_tokens // 0) | add // 0) as $out
          | {model: $model, scope: $scope, input: $in, cached: $cached, output: $out, total: ($in + $cached + $out)};
      [ ("main", "subagents") as $scope
        | $entries | map(select(.scope == $scope)) | group_by(.message.model)[]
        | row(.[0].message.model | sub("^claude-"; ""); $scope; .) ]
      | . + [row("all"; "all"; $entries)];

. as $raw
| ($since | epoch) as $start
| ($end | epoch) as $end
# an assistant entry with neither requestRef nor requestId (rid "noid-N") is a request of its own
| [ [ .[] | select(.timestamp != null and (.isSidechain | not)) | . + {t: (.timestamp | epoch)} ] | to_entries[]
    | .value + (if .value.type == "assistant" then {rid: (.value.requestRef // .value.requestId // "noid-\(.key)")} else {} end) ] as $all
| ($all | map(select(.type == "api-request"))) as $reqs
| ($all | map(select(.type == "assistant"))) as $asst
| ($all | map(select(.type == "user"))) as $users

# tool calls: tool_use entry -> tool_result entry
| ( [ $users[] | . as $u | blocks[] | select(.type == "tool_result")
      | {key: .tool_use_id, value: {t: $u.t, user: ((($u.permissionDecision // {}) | .source? // "" | tostring) | . == "user" or startswith("user_"))}} ] | from_entries ) as $results
| [ $asst[] | . as $a | blocks[] | select(.type == "tool_use")
    | ($results[.id]) as $r
    | ($r // {t: ([ $all[] | select(.t > $a.t and (.type != "assistant" or .rid != $a.rid)) | .t ] | min // $end),
              user: false}) as $r
    | {f: $a.t, t: $r.t,
       b: (if $r.user then "engineer"
           elif (.name | IN("Agent", "Task", "TaskOutput", "BashOutput")) then "model"
           elif (.name | startswith("mcp__") or . == "WebFetch") then "network"
           elif .name == "Bash" and network(.input.command // "") then "network"
           else "tools" end)} ] as $toolsegs

# model requests
| ($asst | group_by(.rid) | map({id: .[0].rid, first: (map(.t) | min), last: (map(.t) | max)})) as $groups
| ($reqs | length > 0) as $measured
| (if $measured then
     [ $reqs[] | . as $r | $groups[] | select(.id == $r.id and .last >= $r.t) | {f: $r.t, t: .last, b: "model"} ]
   else
     [ $groups[] | . as $g
       | ([ $users[] | select(.t <= $g.first) | .t ] | max // $g.first) as $from
       | {f: $from, t: $g.last, b: "model"} ]
   end) as $modelsegs

# clip to the window, first-started wins on overlap
| ( reduce (($modelsegs + $toolsegs) | sort_by(.f))[] as $s ({cur: $start, out: []};
      ([$s.f, .cur] | max) as $f | ([$s.t, $end] | min) as $t
      | if $t > $f then .out += [{f: $f, t: $t, b: $s.b}] | .cur = $t else . end) ) as $covered

# entries that classify a gap: typed by the engineer, or a hand-back (peer, task notification)
| ([ $users[] | select(blocks | any(.type == "tool_result") | not)
      | (text_of | contains("<task-notification>")) as $note
      | (.origin.kind? // "human") as $kind
      | if $note or (.isMeta == true and $kind == "peer") then {t: .t, b: "model"}
        elif .isMeta != true and $kind == "human" then {t: .t, b: "engineer"}
        else empty end ]) as $marks

# fill the gaps between measured intervals; the whole gap is classified by its last mark
| ( reduce ($covered.out[], {f: $end, t: $end, b: "end"}) as $s ({cur: $start, out: []};
      (if $s.f > .cur then {f: .cur, t: $s.f} else null end) as $g
      | (if $g == null then .
         else
           ([ $marks[] | select(.t > $g.f and .t <= $g.t) ] | max_by(.t) | .b?) as $b
           | if $b != null then .out += [{f: $g.f, t: $g.t, b: $b}]
             elif ($g.t - $g.f) <= 60 then .out += [{f: $g.f, t: $g.t, b: (.out[-1].b // "model")}]
             else .out += [{f: $g.f, t: $g.t, b: "idle"}] end
         end)
      | if $s.b == "end" then . else .out += [$s] | .cur = $s.t end) ).out as $parts

| ($parts | group_by(.b) | map({key: .[0].b, value: (map(.t - .f) | add)}) | from_entries) as $sum
| ["model", "tools", "network", "engineer", "idle"] as $names
| ($names | map({key: ., value: ($sum[.] // 0)}) | from_entries) as $buckets
| {skill: $skill,
   start: ($start | todate),
   end: ($end | todate),
   wall: ($end - $start),
   buckets: (if $measured then $buckets else $buckets + {model: null} end),
   unmeasured: (if $measured or $buckets.model == 0 then [] else [{bucket: "model", seconds: $buckets.model}] end),
   tokens: token_rows($raw; $sub; $start; $end)}
