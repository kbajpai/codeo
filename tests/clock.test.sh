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

if [[ $failures -gt 0 ]]; then
    echo "$failures assertion(s) failed" >&2
    exit 1
fi
echo "all cases passed"
