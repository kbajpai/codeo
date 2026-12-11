#!/usr/bin/env bash
# Exercises clock.sh snap against fabricated Claude Code transcripts under a scratch CLAUDE_CONFIG_DIR.
#
#   clock.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
#
# Each transcript in tests/fixtures/clock/ is copied to $CLAUDE_CONFIG_DIR/projects/p/sess-1.jsonl and
# measured with `clock.sh snap qc`. Its first user entry is the /codeo:qc invocation; the wall time runs
# from there to the snapshot end, which the test passes as an ISO time in CODEO_CLOCK_NOW (the
# fixture's last timestamp). tests/fixtures/clock/expected.tsv holds the answer for each fixture, one
# line of tab-separated fields: fixture, model, tools, network, engineer, idle, wall, unmeasured_s
# (seconds). A model cell of "unmeasured" means the bucket is null in the snapshot and unmeasured_s is
# the remainder reported in its place. Files under tests/fixtures/clock/<fixture>/ are that fixture's
# subagent transcripts, copied to <sid>/subagents/.
#
# Snapshot shape read here: {wall, buckets:{model,tools,network,engineer,idle}, unmeasured:[{bucket,seconds}]}.
set -euo pipefail

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
clock="$plugin_root/scripts/clock.sh"
fixtures="$plugin_root/tests/fixtures/clock"

scratch_root=$(mktemp -d)
trap 'rm -rf "$scratch_root"' EXIT
export HOME="$scratch_root/home"
export CLAUDE_CONFIG_DIR="$scratch_root/claude"
export CLAUDE_CODE_SESSION_ID=sess-1
mkdir -p "$HOME"

failures=0
case_desc=
assert_eq() {
    if [[ $2 != "$3" ]]; then
        echo "FAIL: $case_desc — $1: want [$2] got [$3]"
        failures=$((failures + 1))
    fi
}

main="$CLAUDE_CONFIG_DIR/projects/p/sess-1.jsonl"

# snap_fixture <name>: installs the fixture and prints its snapshot JSON.
snap_fixture() {
    rm -rf "$CLAUDE_CONFIG_DIR/projects"
    mkdir -p "$CLAUDE_CONFIG_DIR/projects/p/sess-1/subagents"
    cp "$fixtures/$1.jsonl" "$main"
    if [[ -d $fixtures/$1 ]]; then
        cp "$fixtures/$1"/*.jsonl "$CLAUDE_CONFIG_DIR/projects/p/sess-1/subagents/"
    fi
    CODEO_CLOCK_NOW=$(jq -rs 'map(.timestamp) | max' "$main") "$clock" snap qc
}

while IFS=$'\t' read -r name model tools network engineer idle wall unmeasured; do
    case_desc=clock_snap_${name//-/_}_buckets_match_expected
    snap=$(snap_fixture "$name")
    if [[ $model == unmeasured ]]; then
        assert_eq "model is null" null "$(jq -r '.buckets.model' <<<"$snap")"
        assert_eq "unmeasured remainder" "$unmeasured" "$(jq -r '[.unmeasured[]?.seconds] | add // 0' <<<"$snap")"
    else
        assert_eq "model" "$model" "$(jq -r '.buckets.model' <<<"$snap")"
        assert_eq "no unmeasured remainder" 0 "$(jq -r '[.unmeasured[]?.seconds] | add // 0' <<<"$snap")"
    fi
    assert_eq "tools" "$tools" "$(jq -r '.buckets.tools' <<<"$snap")"
    assert_eq "network" "$network" "$(jq -r '.buckets.network' <<<"$snap")"
    assert_eq "engineer" "$engineer" "$(jq -r '.buckets.engineer' <<<"$snap")"
    assert_eq "idle" "$idle" "$(jq -r '.buckets.idle' <<<"$snap")"
    assert_eq "wall" "$wall" "$(jq -r '.wall' <<<"$snap")"

    case_desc=clock_snap_${name//-/_}_buckets_and_unmeasured_sum_to_wall
    sum=$(jq -r '([.buckets[] | numbers] | add // 0) + ([.unmeasured[]?.seconds] | add // 0)' <<<"$snap")
    assert_eq "five buckets plus unmeasured equal wall" "$wall" "$sum"
done <"$fixtures/expected.tsv"

# --- tokens: counted exactly as scripts/usage.sh counts them ---------------------------------------
usage="$plugin_root/scripts/usage.sh"
row() { jq -c --arg m "$2" --arg s "$3" '.tokens[] | select(.model == $m and .scope == $s)' <<<"$1"; }

case_desc=clock_snap_tokens_per_model_main_subagents_and_all
snap=$(snap_fixture subagent)
# main: m1 (10+100 in, 1000 cached, 5 out) and m2 (20 in, 2000 cached, 7 out); the entry before the start
# and the duplicate id m2 in the subagent file do not count. subagent: sm1 (3000+500 in, 4000 cached, 700 out).
assert_eq "main row" '{"model":"sonnet-5-5","scope":"main","input":130,"cached":3000,"output":12,"total":3142}' "$(row "$snap" sonnet-5-5 main)"
assert_eq "subagents row" '{"model":"opus-5-5","scope":"subagents","input":3500,"cached":4000,"output":700,"total":8200}' "$(row "$snap" opus-5-5 subagents)"
assert_eq "all row" '{"model":"all","scope":"all","input":3630,"cached":7000,"output":712,"total":11342}' "$(row "$snap" all all)"
assert_eq "row count" 3 "$(jq '.tokens | length' <<<"$snap")"

case_desc=clock_snap_tokens_equal_message_id_counts_once_main_wins
assert_eq "no subagents row for the shared id" "" "$(row "$snap" sonnet-5-5 subagents)"

case_desc=clock_snap_tokens_exclude_entries_before_since
since_snap=$(CODEO_CLOCK_NOW=2026-01-01T00:01:20Z "$clock" snap qc --since 2026-01-01T00:01:00Z)
assert_eq "only m2 after --since" '{"model":"sonnet-5-5","scope":"main","input":20,"cached":2000,"output":7,"total":2027}' "$(row "$since_snap" sonnet-5-5 main)"
assert_eq "all row after --since" 2027 "$(jq '.tokens[] | select(.scope == "all") | .total' <<<"$since_snap")"

case_desc=clock_snap_tokens_exclude_entries_after_end
end_snap=$(CODEO_CLOCK_NOW=2026-01-01T00:00:20Z "$clock" snap qc)
assert_eq "all row up to end" "$((110 + 1000 + 5))" "$(jq '.tokens[] | select(.scope == "all") | .total' <<<"$end_snap")"

case_desc=clock_snap_has_no_money_field
assert_eq "money keys or symbols" 0 "$(jq '[.. | strings, (objects | keys[]) | select(test("cost|usd|price|[$]"; "i"))] | length' <<<"$snap")"

case_desc=clock_snap_tokens_agree_with_usage_sh
line=$("$usage" qc --since 2026-01-01T00:00:00Z)
# usage.sh prints "<model> <fresh> in + <cached> cached / <out> out" per model, numbers rounded (1234 -> 1k);
# the snapshot's main and subagents rows of a model, rounded the same way, must give the same text.
for model in sonnet-5-5 opus-5-5; do
    want=$(jq -r --arg m "$model" '
        def n: if . >= 1e6 then "\(. / 1e5 | round / 10)M" elif . >= 1e3 then "\(. / 1e3 | round)k" else tostring end;
        [.tokens[] | select(.model == $m)] | "\(map(.input) | add | n) in + \(map(.cached) | add | n) cached / \(map(.output) | add | n) out"' <<<"$snap")
    assert_eq "usage.sh text for $model" "$model $want" "$(grep -oE "$model [0-9.]+[kM]? in \+ [0-9.]+[kM]? cached / [0-9.]+[kM]? out" <<<"$line")"
done

if [[ $failures -gt 0 ]]; then
    echo "$failures assertion(s) failed" >&2
    exit 1
fi
echo "all cases passed"
