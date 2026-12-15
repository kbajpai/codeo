# Turns the per-repository agy run record (JSON lines, see lib/agy-runs.sh) into token rows for one session and
# one time window, applying the one token formula. Run as
#   jq -nR -L lib -f lib/agy-rows.jq --arg sid S --arg since ISO --arg end ISO < agy-runs.jsonl
# ($end empty: no upper bound). Prints [{model, scope:"agy", input, cached, output, thinking, total, duration, runs}],
# one row per label, sorted by label; first is the earliest included run's ts (a string); duration is whole seconds, the runs' duration_seconds summed then rounded once.
include "epoch";

# Whether agy's input_tokens already contains cache_read_tokens. Source: tests/fixtures/agy/cache-result.txt
# ("input-includes-cache: no"): input_tokens excludes the cache reads, and total_tokens is input + output.
def cache_in_input: false;

def row_label:
    (.model // "" | if type == "string" then . else tostring end
     | gsub("[^A-Za-z0-9._:/-]"; "_") | .[0:64]) as $m
    | if $m == "" then "agy" else "agy " + $m end;

# thinking_tokens is inside output_tokens already: shown, never added. total is never agy's total_tokens.
def num($k): (.usage | if type == "object" then .[$k] else null end) | if type == "number" then . else 0 end;
def tokens:
    num("input_tokens") as $i | num("cache_read_tokens") as $c
    | {input: (if cache_in_input then $i - $c else $i end), cached: $c,
       output: num("output_tokens"), thinking: num("thinking_tokens")};

($since | epoch) as $lo
| (if $end == "" then null else ($end | epoch) end) as $hi
| [ inputs
    | (try fromjson catch null)
    | select(type == "object" and $sid != "" and .session == $sid)
    | . as $r
    | (try ($r.ts | epoch) catch null) as $t
    | select($t != null and $t >= $lo and ($hi == null or $t <= $hi))
    | $r + {t: $t, label: ($r | row_label), tk: ($r | tokens),
            dur: ($r.duration_seconds | if type == "number" then . else 0 end)} ]
| group_by(.label)
| map(. as $g
      | ($g | map(.tk.input) | add) as $in | ($g | map(.tk.cached) | add) as $ca | ($g | map(.tk.output) | add) as $out
      | {model: $g[0].label, scope: "agy", input: $in, cached: $ca, output: $out,
         thinking: ($g | map(.tk.thinking) | add), total: ($in + $ca + $out),
         duration: ($g | map(.dur) | add | round), runs: ($g | length),
         first: ($g | min_by(.t) | .ts)})
