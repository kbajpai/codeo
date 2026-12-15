#!/usr/bin/env bash
# Exercises the agy run reader (lib/agy-runs.sh, lib/agy-rows.jq, lib/epoch.jq) against hand-written records
# in scratch repositories.
#
#   agy-usage.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

scratch_root=$(mktemp -d)
trap 'rm -rf "$scratch_root"' EXIT
export HOME="$scratch_root/home"
export CLAUDE_CONFIG_DIR="$scratch_root/claude"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
mkdir -p "$HOME" "$CLAUDE_CONFIG_DIR"

failures=0
case_desc=
assert_eq() {
    if [[ $2 != "$3" ]]; then
        echo "FAIL: $case_desc — $1: want [$2] got [$3]"
        failures=$((failures + 1))
    fi
}

# shellcheck source=../lib/agy-runs.sh
source "$plugin_root/lib/agy-runs.sh"

mkrepo() { # dir
    mkdir -p "$1"
    git -C "$1" init -q
    git -C "$1" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
}
record() { # repo session ts model duration usage-json  (model "" = no .model)
    local f
    f=$(codeo_agy_runs_file "$1")
    mkdir -p "$(dirname "$f")"
    jq -nc --arg s "$2" --arg t "$3" --arg m "$4" --argjson d "$5" --argjson u "$6" \
        '{ts:$t, point:"review", session:$s, duration_seconds:$d, num_turns:1, usage:$u}
         + (if $m == "" then {} else {model:$m} end)' >>"$f"
}
rows() { (cd "$repo" && codeo_agy_rows "$@"); }

repo="$scratch_root/repo"
mkrepo "$repo"
sid=sess-1
t0=2026-01-01T00:00:00Z
t1=2026-01-01T01:00:00Z

case_desc=rows_empty_without_file
assert_eq "no record" '[]' "$(rows "$sid" "$t0" | jq -c .)"
assert_eq "no session" '[]' "$(rows "" "$t0" | jq -c .)"

case_desc=thinking_not_added
ok_usage=$(jq -c .usage "$plugin_root/tests/fixtures/agy/ok-sample.json")
record "$repo" "$sid" 2026-01-01T00:30:00Z "" 11.8 "$ok_usage"
out=$(rows "$sid" "$t0" "$t1")
assert_eq "output" 982 "$(jq .[0].output <<<"$out")"
assert_eq "thinking" 965 "$(jq .[0].thinking <<<"$out")"
assert_eq "input" 9928 "$(jq .[0].input <<<"$out")"
assert_eq "total = input + cached + output = total_tokens (cached is 0)" 10910 "$(jq .[0].total <<<"$out")"

case_desc=cached_split
repo2="$scratch_root/repo2"
mkrepo "$repo2"
record "$repo2" "$sid" 2026-01-01T00:30:00Z "" 1 '{"input_tokens":1000,"cache_read_tokens":400,"output_tokens":50,"thinking_tokens":20,"total_tokens":1050}'
out=$(cd "$repo2" && codeo_agy_rows "$sid" "$t0" "$t1")
assert_eq "input_tokens excludes the cache reads" 1000 "$(jq .[0].input <<<"$out")"
assert_eq "cached" 400 "$(jq .[0].cached <<<"$out")"
assert_eq "total ignores agy's total_tokens" 1450 "$(jq .[0].total <<<"$out")"

case_desc=rows_by_label
repo3="$scratch_root/repo3"
mkrepo "$repo3"
record "$repo3" "$sid" 2026-01-01T00:10:00Z gemini-4-neon-high 2 '{"input_tokens":5,"output_tokens":1}'
record "$repo3" "$sid" 2026-01-01T00:20:00Z "" 2 '{"input_tokens":7,"output_tokens":2}'
out=$(cd "$repo3" && codeo_agy_rows "$sid" "$t0" "$t1")
assert_eq "labels, sorted" '["agy","agy gemini-4-neon-high"]' "$(jq -c 'map(.model)' <<<"$out")"
assert_eq "scope" '["agy","agy"]' "$(jq -c 'map(.scope)' <<<"$out")"

case_desc=label_sanitised
repo4="$scratch_root/repo4"
mkrepo "$repo4"
long=$(printf 'x%.0s' $(seq 1 500))
record "$repo4" "$sid" 2026-01-01T00:10:00Z "a | b · c$long" 1 '{}'
out=$(cd "$repo4" && codeo_agy_rows "$sid" "$t0" "$t1")
label=$(jq -r '.[0].model' <<<"$out")
rest=${label#agy }
assert_eq "label keeps its prefix" "agy " "${label:0:4}"
if [[ $rest == *'|'* || $rest == *' '* || $rest == *'·'* ]]; then
    echo "FAIL: $case_desc — unsafe character left in [$rest]"
    failures=$((failures + 1))
fi
assert_eq "at most 64 characters after the prefix" 1 "$([[ ${#rest} -le 64 && ${#rest} -gt 0 ]] && echo 1 || echo 0)"
assert_eq "missing usage still counts the run" 1 "$(jq '.[0].runs' <<<"$out")"

case_desc=durations_summed_before_rounding
repo5="$scratch_root/repo5"
mkrepo "$repo5"
for m in 10 20 30; do record "$repo5" "$sid" "2026-01-01T00:$m:00Z" "" 0.4 '{"input_tokens":1}'; done
out=$(cd "$repo5" && codeo_agy_rows "$sid" "$t0" "$t1")
assert_eq "duration" 1 "$(jq '.[0].duration' <<<"$out")"
assert_eq "runs" 3 "$(jq '.[0].runs' <<<"$out")"

case_desc=window_bounds
repo6="$scratch_root/repo6"
mkrepo "$repo6"
record "$repo6" "$sid" 2026-01-01T00:59:59Z "" 1 '{"input_tokens":1}'
record "$repo6" "$sid" 2026-01-01T01:00:00Z "" 1 '{"input_tokens":10}'
record "$repo6" "$sid" 2026-01-01T02:00:00Z "" 1 '{"input_tokens":100}'
record "$repo6" "$sid" 2026-01-01T02:00:01Z "" 1 '{"input_tokens":1000}'
out=$(cd "$repo6" && codeo_agy_rows "$sid" 2026-01-01T01:00:00Z 2026-01-01T02:00:00Z)
assert_eq "the runs at since and at end only" 110 "$(jq '.[0].input' <<<"$out")"
out=$(cd "$repo6" && codeo_agy_rows "$sid" 2026-01-01T02:00:00+01:00 2026-01-01T03:00:00+01:00)
assert_eq "offset bounds, same window" 110 "$(jq '.[0].input' <<<"$out")"
out=$(cd "$repo6" && codeo_agy_rows "$sid" 2026-01-01T01:00:00Z)
assert_eq "no end: no upper bound" 1110 "$(jq '.[0].input' <<<"$out")"

case_desc=other_session_and_other_repo_not_counted
repo7="$scratch_root/repo7"
repo8="$scratch_root/repo8"
mkrepo "$repo7"
mkrepo "$repo8"
record "$repo7" other-sess 2026-01-01T00:30:00Z "" 1 '{"input_tokens":1}'
record "$repo8" "$sid" 2026-01-01T00:30:00Z "" 1 '{"input_tokens":2}'
out=$(cd "$repo7" && codeo_agy_rows "$sid" "$t0" "$t1")
assert_eq "other session and other repository absent" '[]' "$(jq -c . <<<"$out")"

case_desc=bad_line_skipped
repo9="$scratch_root/repo9"
mkrepo "$repo9"
record "$repo9" "$sid" 2026-01-01T00:10:00Z "" 1 '{"input_tokens":1}'
printf 'not json {\n' >>"$(codeo_agy_runs_file "$repo9")"
record "$repo9" "$sid" 2026-01-01T00:20:00Z "" 1 '{"input_tokens":2}'
out=$(cd "$repo9" && codeo_agy_rows "$sid" "$t0" "$t1")
assert_eq "both good lines read" 3 "$(jq '.[0].input' <<<"$out")"
assert_eq "both counted" 2 "$(jq '.[0].runs' <<<"$out")"

case_desc=runs_file_in_worktree
git -C "$repo" worktree add -q "$scratch_root/wt" -b wt
want="$(cd "$repo" && cd .git && pwd -P)/codeo/agy-runs.jsonl"
assert_eq "worktree resolves to the main checkout's record" "$want" "$(codeo_agy_runs_file "$scratch_root/wt")"
assert_eq "main checkout" "$want" "$(codeo_agy_runs_file "$repo")"

case_desc=runs_file_outside_repo
mkdir -p "$scratch_root/plain"
status=0
out=$(codeo_agy_runs_file "$scratch_root/plain") || status=$?
assert_eq "exit status" 1 "$status"
assert_eq "no output" "" "$out"

if [[ $failures -gt 0 ]]; then
    echo "$failures failure(s)"
    exit 1
fi
echo "all cases passed"
