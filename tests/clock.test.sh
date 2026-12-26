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
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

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

case_desc=clock_snap_since_compares_epoch_seconds_not_strings
cp "$main" "$scratch_root/main.keep"
{
    printf '%s\n' '{"type":"user","timestamp":"2026-01-01T00:00:00Z","isSidechain":false,"message":{"role":"user","content":"<command-name>/codeo:qc</command-name>"}}'
    printf '%s\n' '{"type":"assistant","timestamp":"2026-01-01T00:01:20.500Z","requestId":"r","isSidechain":false,"message":{"id":"f1","model":"claude-sonnet-5-5","role":"assistant","content":[{"type":"text","text":"ok"}],"usage":{"input_tokens":4,"output_tokens":1}}}'
} >"$main"
for since in 2026-01-01T00:01:20Z 2026-01-01T00:01:20+00:00 2026-01-01T01:01:20+01:00; do
    fsnap=$(CODEO_CLOCK_NOW=2026-01-01T00:02:00Z "$clock" snap qc --since "$since")
    assert_eq "same-second entry counted for $since" 5 "$(jq '.tokens[] | select(.scope == "all") | .total' <<<"$fsnap")"
done
cp "$scratch_root/main.keep" "$main.keep"

case_desc=clock_snap_since_that_is_not_a_time_names_it
for bad in yesterday 2026-01-01; do
    fout=$(CODEO_CLOCK_NOW=2026-01-01T00:02:00Z "$clock" snap qc --since "$bad" 2>"$scratch_root/since.err") && rc=0 || rc=$?
    assert_eq "exit for $bad" 1 "$rc"
    assert_eq "stdout for $bad" "" "$fout"
    assert_eq "stderr for $bad" "clock.sh: --since is not an ISO-8601 time: $bad" "$(<"$scratch_root/since.err")"
done
cp "$scratch_root/main.keep" "$main"
rm -f "$main.keep"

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

# --- agy rows: recorded review.sh runs join the snapshot's tokens -----------------------------------
# Records are written by hand into a scratch repository's .git/codeo/agy-runs.jsonl; clock.sh snap runs inside it.
agyrepo="$scratch_root/agyrepo"
mkdir -p "$agyrepo"
git -C "$agyrepo" init -q
mkdir -p "$agyrepo/.git/codeo"
agyfile="$agyrepo/.git/codeo/agy-runs.jsonl"
agy_usage=$(jq -c .usage "$plugin_root/tests/fixtures/agy/ok-sample.json")
# agy_record <session> <ts> <model> <duration> [usage-json]
agy_record() {
    jq -nc --arg s "$1" --arg t "$2" --arg m "$3" --argjson d "$4" --argjson u "${5:-$agy_usage}" \
        '{ts:$t, point:"review", session:$s, model:$m, duration_seconds:$d, num_turns:1, usage:$u}' >>"$agyfile"
}
agy_snap() { (cd "$agyrepo" && snap_fixture "$1"); }

: >"$agyfile"
base_snap=$(agy_snap subagent)

case_desc=clock_snap_agy_row
agy_record sess-1 2026-01-01T00:00:30Z gemini-4-flash 11.8
agy_record sess-1 2026-01-01T00:00:40Z gemini-4-neon-high 30.2
agy_record sess-1 2026-01-01T00:00:50Z gemini-4-neon-high 33.8
agy_snap_json=$(agy_snap subagent)
assert_eq "flash row" '{"model":"agy gemini-4-flash","scope":"agy","input":9928,"cached":0,"output":982,"total":10910,"thinking":965,"duration":12,"runs":1}' "$(jq -c '.tokens[] | select(.model == "agy gemini-4-flash")' <<<"$agy_snap_json")"
assert_eq "neon row" '{"model":"agy gemini-4-neon-high","scope":"agy","input":19856,"cached":0,"output":1964,"total":21820,"thinking":1930,"duration":64,"runs":2}' "$(jq -c '.tokens[] | select(.model == "agy gemini-4-neon-high")' <<<"$agy_snap_json")"
assert_eq "no first field leaks" 0 "$(jq '[.tokens[] | select(has("first"))] | length' <<<"$agy_snap_json")"
assert_eq "row order" 'main subagents agy agy all' "$(jq -r '[.tokens[].scope] | join(" ")' <<<"$agy_snap_json")"
assert_eq "all row is Claude plus agy" '{"model":"all","scope":"all","input":33414,"cached":7000,"output":3658,"total":44072}' "$(jq -c '.tokens[] | select(.scope == "all")' <<<"$agy_snap_json")"

case_desc=clock_snap_agy_buckets_still_sum_to_wall
assert_eq "buckets equal the no-agy snapshot's" "$(jq -c '[.wall, .buckets, .unmeasured]' <<<"$base_snap")" "$(jq -c '[.wall, .buckets, .unmeasured]' <<<"$agy_snap_json")"
assert_eq "sum" "$(jq .wall <<<"$agy_snap_json")" "$(jq '([.buckets[] | numbers] | add // 0) + ([.unmeasured[]?.seconds] | add // 0)' <<<"$agy_snap_json")"

case_desc=clock_snap_no_agy_identical
: >"$agyfile"
assert_eq "empty record" "$(jq -S . <<<"$base_snap")" "$(jq -S . <<<"$(agy_snap subagent)")"
rm -f "$agyfile"
assert_eq "no record file" "$(jq -S . <<<"$base_snap")" "$(jq -S . <<<"$(agy_snap subagent)")"
assert_eq "same as outside a repository" "$(jq -S . <<<"$base_snap")" "$(jq -S . <<<"$(cd "$scratch_root" && snap_fixture subagent)")"

case_desc=clock_snap_agy_window_excludes_run_after_end_and_other_session
: >"$agyfile"
agy_record sess-1 2026-01-01T00:02:00Z gemini-4-flash 5
agy_record sess-2 2026-01-01T00:00:30Z gemini-4-flash 5
agy_record sess-1 2025-12-31T23:59:00Z gemini-4-flash 5
assert_eq "no agy rows" "$(jq -S . <<<"$base_snap")" "$(jq -S . <<<"$(agy_snap subagent)")"

case_desc=clock_log_unchanged_by_agy_rows
host="$fixtures"
agy_snap subagent >"$scratch_root/agy-snap.json"
assert_eq "no agy text" 0 "$(CODEO_HOST_RECORD=$host/host-linux "$clock" log "$scratch_root/agy-snap.json" | grep -c agy || true)"
printf '%s' "$base_snap" >"$scratch_root/base-snap.json"
assert_eq "same time line" "$(CODEO_HOST_RECORD=$host/host-linux "$clock" log "$scratch_root/base-snap.json")" "$(CODEO_HOST_RECORD=$host/host-linux "$clock" log "$scratch_root/agy-snap.json")"

# --- clock.sh log and table: render a snapshot file (or stdin) -------------------------------------
host="$fixtures"
log_of() { CODEO_HOST_RECORD=${2:-$host/host-linux} "$clock" log "$fixtures/$1"; }

case_desc=clock_log_prints_one_exact_line
assert_eq "line" ' · time: model 4m12s · tools 1m05s · network 0m38s · engineer 6m40s · idle 0m00s · wall 12m35s · on linux-x86_64' "$(log_of snap-known.json)"
assert_eq "one line" 1 "$(log_of snap-known.json | wc -l)"

case_desc=clock_log_reads_stdin_with_dash
assert_eq "stdin" "$(log_of snap-known.json)" "$(CODEO_HOST_RECORD=$host/host-linux "$clock" log - <"$fixtures/snap-known.json")"

case_desc=clock_log_minutes_may_exceed_59
assert_eq "wall" ' · time: model 0m01s · tools 0m01s · network 0m01s · engineer 67m52s · idle 0m00s · wall 67m55s · on linux-x86_64' "$(log_of snap-long.json)"

case_desc=clock_log_null_bucket_reads_unmeasured_with_remainder
assert_eq "line" ' · time: model unmeasured · tools 0m10s · network 0m10s · engineer 0m30s · idle 0m00s · unmeasured 0m50s · wall 1m40s · on linux-x86_64' "$(log_of snap-unmeasured.json)"

case_desc=clock_log_machine_tags
assert_eq "linux" "linux-x86_64" "$(log_of snap-known.json | sed 's/.* on //')"
assert_eq "macos" "macos-arm64" "$(log_of snap-known.json "$host/host-macos" | sed 's/.* on //')"
assert_eq "wsl" "wsl2-x86_64" "$(log_of snap-known.json "$host/host-wsl" | sed 's/.* on //')"
assert_eq "ubuntu" "linux-x86_64" "$(log_of snap-known.json "$host/host-ubuntu" | sed 's/.* on //')"
assert_eq "dgx" "linux-aarch64" "$(log_of snap-known.json "$host/host-dgx" | sed 's/.* on //')"
assert_eq "no record" "unrecorded" "$(log_of snap-known.json "$scratch_root/none" | sed 's/.* on //')"
printf 'host_name=x\n' >"$scratch_root/partial"
assert_eq "facts missing" "unrecorded" "$(log_of snap-known.json "$scratch_root/partial" | sed 's/.* on //')"

case_desc=clock_log_one_format_whatever_the_host
base=$(log_of snap-known.json | sed 's/ on .*//')
for rec in host-macos host-wsl; do
    assert_eq "$rec format" "$base" "$(log_of snap-known.json "$host/$rec" | sed 's/ on .*//')"
done
assert_eq "no record format" "$base" "$(log_of snap-known.json "$scratch_root/none" | sed 's/ on .*//')"

case_desc=clock_host_label_lists_facts
# shellcheck source=../lib/host.sh
source "$plugin_root/lib/host.sh"
assert_eq "linux" 'devbox · Linux 6.5.0 x86_64 · 8 CPUs · 16 GiB · Docker Engine 27.3.1' "$(CODEO_HOST_RECORD=$host/host-linux codeo_host_label)"
assert_eq "macos (CRLF)" 'studio · macOS 15.1 arm64 · 12 CPUs · 32 GiB · Docker Desktop 4.35.0' "$(CODEO_HOST_RECORD=$host/host-macos codeo_host_label)"
assert_eq "partial" 'x' "$(CODEO_HOST_RECORD=$scratch_root/partial codeo_host_label)"
assert_eq "none" unrecorded "$(CODEO_HOST_RECORD=$scratch_root/none codeo_host_label)"

# --- clock settings and the compact table ---
# with_cfg <json|none> <cmd...>: runs the command in a scratch git repository whose .codeo/config.json is <json>.
cfg_n=0
with_cfg() {
    local json=$1 d
    shift
    cfg_n=$((cfg_n + 1))
    d="$scratch_root/cfg$cfg_n"
    rm -rf "$d"
    mkdir -p "$d/.codeo"
    git -C "$d" init -q
    [[ $json == none ]] || printf '%s' "$json" >"$d/.codeo/config.json"
    (cd "$d" && "$@")
}
step_cfg='{"clock":{"chat":"step"}}'
tok_cfg='{"clock":{"chat":"step","stepTokens":true}}'

case_desc=clock_table_prints_nothing_by_default
for cfg in none '{"clock":{"chat":"off"}}' '{"clock":{"chat":"summary"}}'; do
    out=$(with_cfg "$cfg" "$clock" table "$fixtures/snap-known.json" 2>&1) && rc=0 || rc=$?
    assert_eq "$cfg output" "" "$out"
    assert_eq "$cfg exit" 0 "$rc"
done

case_desc=clock_table_step_is_compact
got=$(with_cfg "$step_cfg" "$clock" table "$fixtures/snap-known.json")
assert_eq "table" "$(cat "$fixtures/table-known.md")" "$got"
assert_eq "four lines" 4 "$(wc -l <<<"$got")"
assert_eq "stdin" "$got" "$(with_cfg "$step_cfg" "$clock" table - <"$fixtures/snap-known.json")"
assert_eq "unmeasured" "$(cat "$fixtures/table-unmeasured.md")" "$(with_cfg "$step_cfg" "$clock" table "$fixtures/snap-unmeasured.json")"

case_desc=clock_table_force
for cfg in none '{"clock":{"chat":"off"}}'; do
    assert_eq "$cfg before" "$(cat "$fixtures/table-known.md")" "$(with_cfg "$cfg" "$clock" table --force "$fixtures/snap-known.json")"
    assert_eq "$cfg after" "$(cat "$fixtures/table-known.md")" "$(with_cfg "$cfg" "$clock" table "$fixtures/snap-known.json" --force)"
done

case_desc=clock_table_step_tokens
got=$(with_cfg "$tok_cfg" "$clock" table "$fixtures/snap-known.json")
want="$(cat "$fixtures/table-known.md")

| Model | Input | Cached | Output | Total |
|---|--:|--:|--:|--:|
| opus-5-5 | 14k | 110k | 1k | 125k |
| sonnet-5-5 (subagents) | 22k | 40k | 3k | 65k |
| **All models** | **36k** | **150k** | **4k** | **190k** |"
assert_eq "several models" "$want" "$got"
one=$(jq -c '.tokens |= map(select(.scope != "subagents"))' "$fixtures/snap-known.json")
got=$(with_cfg "$tok_cfg" "$clock" table - <<<"$one")
assert_eq "one model rows" 1 "$(grep -c '^| opus-5-5' <<<"$got")"
assert_eq "one model no all row" 0 "$(grep -c 'All models' <<<"$got" || true)"
for cfg in '{"clock":{"chat":"step","stepTokens":false}}' "$step_cfg"; do
    assert_eq "no token table" 4 "$(with_cfg "$cfg" "$clock" table "$fixtures/snap-known.json" | wc -l)"
done

case_desc=clock_table_stepTokens_no_rows
jq -c '.tokens = []' "$fixtures/snap-known.json" >"$scratch_root/no-tokens.json"
got=$(with_cfg "$tok_cfg" "$clock" table "$scratch_root/no-tokens.json")
assert_eq "no rows: four lines" 4 "$(wc -l <<<"$got")"
assert_eq "no rows: no token header" 0 "$(grep -c 'Model | Input' <<<"$got" || true)"
assert_eq "no rows: ends at the table" "$(tail -n 1 <<<"$got")" "$(sed -n 4p <<<"$got")"

case_desc=clock_table_agy_row
: >"$agyfile"
agy_record sess-1 2026-01-01T00:00:30Z gemini-4-flash 11.8
agy_record sess-1 2026-01-01T00:00:40Z gemini-4-neon-high 30.2
agy_record sess-1 2026-01-01T00:00:50Z gemini-4-neon-high 33.8
agy_table=$(agy_snap subagent | with_cfg "$tok_cfg" "$clock" table -)
assert_eq "singular" '| agy gemini-4-flash (1 run, 0m 12s) | 10k | 0 | 982 | 11k |' "$(grep 'gemini-4-flash' <<<"$agy_table")"
assert_eq "plural" '| agy gemini-4-neon-high (2 runs, 1m 04s) | 20k | 0 | 2k | 22k |' "$(grep 'gemini-4-neon-high' <<<"$agy_table")"
assert_eq "all models sums agy" '| **All models** | **33k** | **7k** | **4k** | **44k** |' "$(grep 'All models' <<<"$agy_table")"
assert_eq "agy rows between the subagent row and All models" 'opus-5-5 (subagents) agy gemini-4-flash (1 run, 0m 12s) agy gemini-4-neon-high (2 runs, 1m 04s) **All models**' \
    "$(grep -A4 'opus-5-5 (subagents)' <<<"$agy_table" | cut -d'|' -f2 | sed 's/^ *//; s/ *$//' | paste -sd' ')"
assert_eq "no ragged rows" "" "$(awk -F'|' '/^\| (agy|\*\*All)/ { if (NF != 7) print }' <<<"$agy_table")"

case_desc=clock_table_renders_a_snapshot_without_agy_rows
assert_eq "table without agy equals the old one" "$(with_cfg "$tok_cfg" "$clock" table - <<<"$base_snap")" "$(with_cfg "$tok_cfg" "$clock" table - <<<"$(jq -c '.tokens |= map(select(.scope != "agy"))' <<<"$base_snap")")"
assert_eq "no agy text" 0 "$(with_cfg "$tok_cfg" "$clock" table - <<<"$base_snap" | grep -c agy || true)"

case_desc=clock_log_rejects_extra_argument
for verb in log table; do
    out=$(with_cfg "$step_cfg" "$clock" "$verb" "$fixtures/snap-known.json" extra 2>"$scratch_root/err") && rc=0 || rc=$?
    assert_eq "$verb exit" 1 "$rc"
    assert_eq "$verb stdout" "" "$out"
    assert_eq "$verb stderr lines" 1 "$(wc -l <"$scratch_root/err")"
    assert_eq "$verb usage" 1 "$(grep -c '^clock.sh: usage: ' "$scratch_root/err" || true)"
done

case_desc=clock_settings_empty_config_is_defaults
out=$(with_cfg "" "$clock" table "$fixtures/snap-known.json" 2>&1) && rc=0 || rc=$?
assert_eq "empty exit" 0 "$rc"
assert_eq "empty output" "" "$out"
got=$(with_cfg "" "$clock" table "$fixtures/snap-known.json" --force)
assert_eq "empty force table" "$(cat "$fixtures/table-known.md")" "$got"
assert_eq "empty force lines" 4 "$(wc -l <<<"$got")"

case_desc=clock_table_invalid_settings
while IFS='|' read -r cfg want; do
    out=$(with_cfg "$cfg" "$clock" table "$fixtures/snap-known.json" 2>"$scratch_root/err") && rc=0 || rc=$?
    assert_eq "$want exit" 1 "$rc"
    assert_eq "$want stdout" "" "$out"
    assert_eq "$want stderr lines" 1 "$(wc -l <"$scratch_root/err")"
    assert_eq "$want prefix" 1 "$(grep -c "^clock.sh: .*$want" "$scratch_root/err" || true)"
    with_cfg "$cfg" "$clock" table --force "$fixtures/snap-known.json" >/dev/null 2>&1 && rc=0 || rc=$?
    assert_eq "$want force exit" 1 "$rc"
    assert_eq "$want snap still works" 0 "$(with_cfg "$cfg" "$clock" log "$fixtures/snap-known.json" >/dev/null 2>&1 && echo 0 || echo 1)"
done <<'CASES'
{"clock":{"chat":"loud"}}|clock.chat
{"clock":{"comment":"step"}}|clock.comment
{"clock":{"stepTokens":"true"}}|clock.stepTokens
{"clock":{"chat":["off"]}}|clock.chat
{"clock":{"chat":["step"]}}|clock.chat
{"clock":{"comment":["off"]}}|clock.comment
{"clock":{"chat":1}}|clock.chat
{"clock":{"comment":true}}|clock.comment
{"clock":{"stepTokens":1}}|clock.stepTokens
{"clock":"x"}|clock
not json|invalid JSON
CASES
no_cfg_snap=$(agy_snap subagent)
mkdir -p "$agyrepo/.codeo"
printf '%s' '{"clock":"x"}' >"$agyrepo/.codeo/config.json"
assert_eq "snap ignores a bad config" "$(jq -S . <<<"$no_cfg_snap")" "$(jq -S . <<<"$(agy_snap subagent)")"
rm -rf "$agyrepo/.codeo"

case_desc=clock_table_rows_have_header_cell_count
for f in snap-known snap-long snap-unmeasured; do
    with_cfg "$tok_cfg" "$clock" table "$fixtures/$f.json" | awk -v f="$f" '
        function cells(s) { gsub(/\\\\/, "", s); gsub(/\\\|/, "", s); return gsub(/\|/, "|", s) - 1 }
        /^\|/ { n = cells($0); if (!inblock) { hdr = n; inblock = 1 } else if (n != hdr) print "ragged row in " f ": " $0; next }
        { inblock = 0 }' >"$scratch_root/ragged"
    assert_eq "$f ragged rows" "" "$(cat "$scratch_root/ragged")"
done

case_desc=clock_table_escapes_cell_text_and_has_no_money
printf '%s' '{"skill":"qc","wall":10,"buckets":{"model":10,"tools":0,"network":0,"engineer":0,"idle":0},"unmeasured":[],"tokens":[{"model":"a|b","scope":"main","input":1,"cached":1,"output":1,"total":3},{"model":"all","scope":"all","input":1,"cached":1,"output":1,"total":3}]}' >"$scratch_root/pipe.json"
assert_eq "escaped pipe" '| a\|b | 1 | 1 | 1 | 3 |' "$(with_cfg "$tok_cfg" "$clock" table --force "$scratch_root/pipe.json" | grep 'a\\|b')"
for f in snap-known snap-unmeasured; do
    assert_eq "$f money words" 0 "$(with_cfg "$tok_cfg" "$clock" table --force "$fixtures/$f.json" | grep -ciE '[$]|cost|usd|price')"
done

case_desc=clock_log_line_keeps_the_dossier_log_valid
usage_line='- 2026-12-11 — planned: x · cost: codeo 1.1.0 · 12m · fable-5-2 7k in + 1k cached / 2k out'
entry="$usage_line$(log_of snap-known.json)"
# shellcheck source=../lib/version.sh
source "$plugin_root/lib/version.sh"
assert_eq "stamp" 1.1.0 "$(printf '## Log\n\n%s\n' "$entry" | codeo_stamps_of)"
dossier="$scratch_root/dossier"
cp -r "$plugin_root/tests/fixtures/dossiers/good-basic" "$dossier"
sed -i '/^- 2026-03-04 — Q1 answered/a '"${entry//&/\\&}" "$dossier/plan.md"
assert_eq "plan.md has the line" 1 "$(grep -cF -- "$entry" "$dossier/plan.md")"
assert_eq "dossier-check output" "" "$(bash "$plugin_root/scripts/dossier-check.sh" "$dossier" 2>&1)"

# --- clock.sh run <N>: one run's totals from the dossiers' Log lines ------------------------------
dossiers="$fixtures/dossiers"
run() { CODEO_HOST_RECORD=${CODEO_HOST_RECORD:-$host/host-linux} "$clock" run "$@"; }

case_desc=clock_run_table_sums_rounds_per_step_with_total
assert_eq "table" "$(cat "$fixtures/run-ok.md")" "$(run 244 --dir "$dossiers/run-ok" --state merged)"

case_desc=clock_run_state_defaults_to_in_progress
assert_eq "heading" '**🏁 Workflow total: #244 · in progress**' "$(run 244 --dir "$dossiers/run-ok" | head -n1)"

case_desc=clock_run_step_without_clock_reads_no_clock
got=$(run 244 --dir "$dossiers/run-old")
assert_eq "plan row" '| plan | no clock | no clock | no clock | no clock | no clock | no clock | no clock |' "$(grep '^| plan ' <<<"$got")"
assert_eq "init is counted" '| init | 0m 20s | 0m 05s | 0m 15s | 0m 30s | 0m 00s | 1m 10s | 16k |' "$(grep '^| init ' <<<"$got")"
assert_eq "total leaves the old lines out" '| **Total** | **4m 32s** | **1m 10s** | **0m 53s** | **7m 10s** | **0m 00s** | **13m 45s** | **141k** |' "$(grep '^| \*\*Total' <<<"$got")"
assert_eq "no footnote" 0 "$(grep -c 'had no clock' <<<"$got")"

case_desc=clock_run_mixed_step_sums_clocked_lines_and_footnotes
got=$(run 244 --dir "$dossiers/run-mixed")
assert_eq "plan row" '| plan | 4m 00s | 0m 30s | 0m 10s | 5m 00s | 0m 00s | 9m 40s | 72k |' "$(grep '^| plan ' <<<"$got")"
assert_eq "last line" '1 Log line(s) had no clock and are not counted.' "$(grep 'Log line(s)' <<<"$got")"

# agy rows on Log lines (#359): a clocked line's agy rows are in its step; a cost-only line counts only when every group is agy
T=' · time: model 0m20s · tools 0m05s · network 0m15s · engineer 0m30s · idle 0m00s · wall 1m10s · on linux-x86_64'
AGY='agy gemini-4-neon-high 20k in + 0 cached / 2k out (1k thinking, 1m04s, 2 runs)'
agy_dir() {   # agy_dir <name>: a scratch dossier dir; the caller writes <name>/<step>.md
    mkdir -p "$scratch_root/$1"
    echo "$scratch_root/$1"
}

case_desc=clock_run_mixed_old_and_new_lines
d=$(agy_dir mixed-agy)
{
    printf '## Log\n\n'
    printf -- '- 2026-12-01 — old: x · cost: codeo 1.0.0 · 3m · fable-5-2 5k in + 10k cached / 1k out%s\n' "$T"
    printf -- '- 2026-12-02 — new: x · cost: codeo 1.1.1 · 3m · fable-5-2 5k in + 10k cached / 1k out · %s%s\n' "$AGY" "$T"
} >"$d/init.md"
for s in plan implement qc close; do
    printf '## Log\n\n- 2026-12-03 — %s: x · cost: codeo 1.1.1 · 3m · fable-5-2 1k in + 1k cached / 1k out%s\n' "$s" "$T" >"$d/$s.md"
done
out=$(run 244 --dir "$d" --json 2>&1) && rc=0 || rc=$?
assert_eq "exit" 0 "$rc"
assert_eq "init tokens include the agy row" '{"model":40,"tools":10,"network":30,"engineer":60,"idle":0,"wall":140,"tokens":54000,"clocked":2,"unclocked":0}' "$(jq -c .steps.init <<<"$out")"
assert_eq "no agyLines on a clocked line" null "$(jq .total.agyLines <<<"$out")"

case_desc=clock_run_init_map_line_counted
d=$(agy_dir map-agy)
{
    printf '## Log\n\n'
    printf -- '- 2026-12-01 — started: x · cost: codeo 1.1.0 · 3m · fable-5-2 5k in + 10k cached / 1k out%s\n' "$T"
    printf -- '- 2026-12-01 — context map by agy · cost: codeo 1.1.1 · %s\n' "$AGY"
} >"$d/init.md"
out=$(run 244 --dir "$d" --json)
assert_eq "init" '{"model":20,"tools":5,"network":15,"engineer":30,"idle":0,"wall":70,"tokens":38000,"clocked":1,"unclocked":1,"agyLines":1}' "$(jq -c .steps.init <<<"$out")"
assert_eq "total" '{"model":20,"tools":5,"network":15,"engineer":30,"idle":0,"wall":70,"tokens":38000,"clocked":1,"unclocked":1,"agyLines":1}' "$(jq -c .total <<<"$out")"

case_desc=clock_run_spec_tests_line_still_excluded
d=$(agy_dir spec-agy)
{
    printf '## Log\n\n'
    printf -- '- 2026-12-01 — built: x · cost: codeo 1.1.1 · 3m · fable-5-2 5k in + 10k cached / 1k out%s\n' "$T"
    printf -- '- 2026-12-01 — spec tests by agy · cost: codeo 1.1.1 · fable-5-2 9k in + 9k cached / 9k out · %s\n' "$AGY"
} >"$d/implement.md"
out=$(run 244 --dir "$d" --json)
assert_eq "implement" '{"model":20,"tools":5,"network":15,"engineer":30,"idle":0,"wall":70,"tokens":16000,"clocked":1,"unclocked":1}' "$(jq -c .steps.implement <<<"$out")"

case_desc=run_unstamped_cost_segment_counted
d=$(agy_dir unstamped-agy)
{
    printf '## Log\n\n'
    printf -- '- 2026-12-01 — started: x · cost: codeo 1.1.0 · 3m · fable-5-2 5k in + 10k cached / 1k out%s\n' "$T"
    printf -- '- 2026-12-01 — context map by agy · cost: agy gemini-4-neon-high 20k in + 0 cached / 2k out (1k thinking, 1m04s, 2 runs)\n'
} >"$d/init.md"
out=$(run 244 --dir "$d" --json)
assert_eq "agyLines" 1 "$(jq .steps.init.agyLines <<<"$out")"
assert_eq "tokens include the unstamped agy line" 38000 "$(jq .steps.init.tokens <<<"$out")"
d=$(agy_dir unstamped-claude)
{
    printf '## Log\n\n'
    printf -- '- 2026-12-01 — started: x · cost: codeo 1.1.0 · 3m · fable-5-2 5k in + 10k cached / 1k out%s\n' "$T"
    printf -- '- 2026-12-01 — other · cost: fable-5-2 5k in + 0 cached / 1k out\n'
} >"$d/init.md"
out=$(run 244 --dir "$d" --json)
assert_eq "unstamped claude line adds nothing" 16000 "$(jq .steps.init.tokens <<<"$out")"
assert_eq "no agyLines" null "$(jq .steps.init.agyLines <<<"$out")"

case_desc=clock_run_footnote_wording
got=$(run 244 --dir "$scratch_root/map-agy")
assert_eq "new wording" '1 Log line(s) had no clock and are not counted, except the agy tokens on 1 of them.' "$(grep 'Log line(s)' <<<"$got")"
assert_eq "init row" '| init | 0m 20s | 0m 05s | 0m 15s | 0m 30s | 0m 00s | 1m 10s | 38k |' "$(grep '^| init ' <<<"$got")"
got=$(run 244 --dir "$scratch_root/spec-agy")
assert_eq "old wording" '1 Log line(s) had no clock and are not counted.' "$(grep 'Log line(s)' <<<"$got")"
d=$(agy_dir only-agy)
printf '## Log\n\n- 2026-12-01 — context map by agy · cost: codeo 1.1.1 · %s\n' "$AGY" >"$d/init.md"
got=$(run 244 --dir "$d")
assert_eq "all-unclocked step reads no clock" '| init | no clock | no clock | no clock | no clock | no clock | no clock | no clock |' "$(grep '^| init ' <<<"$got")"
assert_eq "its tokens are in the total (json)" 22000 "$(run 244 --dir "$d" --json | jq .total.tokens)"
assert_eq "step json tokens" 22000 "$(run 244 --dir "$d" --json | jq .steps.init.tokens)"

case_desc=clock_run_comment_then_compare
d=$(agy_dir cmp-agy)
{
    printf '## Log\n\n'
    printf -- '- 2026-12-01 — started: x · cost: codeo 1.1.0 · 3m · fable-5-2 5k in + 10k cached / 1k out%s\n' "$T"
    printf -- '- 2026-12-01 — context map by agy · cost: codeo 1.1.1 · %s\n' "$AGY"
} >"$d/init.md"
for s in plan implement qc close; do
    printf '## Log\n\n- 2026-12-03 — %s: x · cost: codeo 1.1.1 · 3m · fable-5-2 1k in + 1k cached / 1k out · %s%s\n' "$s" "$AGY" "$T" >"$d/$s.md"
done
run 244 --dir "$d" --comment >"$scratch_root/agy-comment.md"
out=$("$clock" compare --file "$scratch_root/agy-comment.md" 2>&1) && rc=0 || rc=$?
assert_eq "compare exit" 0 "$rc"
assert_eq "compare prints its table" 1 "$(grep -c 'Compared total' <<<"$out")"

case_desc=clock_run_unmeasured_bucket_makes_cell_and_total_unmeasured
got=$(run 244 --dir "$dossiers/run-unmeasured")
assert_eq "qc row" '| qc | unmeasured | 0m 10s | 0m 10s | 0m 30s | 0m 00s | 1m 40s | 125k |' "$(grep '^| qc ' <<<"$got")"
assert_eq "total" '| **Total** | **unmeasured** | **0m 15s** | **0m 25s** | **1m 00s** | **0m 00s** | **2m 50s** | **141k** |' "$(grep '^| \*\*Total' <<<"$got")"

case_desc=clock_run_all_rows_have_header_cell_count
for d in run-ok run-old run-mixed run-unmeasured; do
    run 244 --dir "$dossiers/$d" | awk -v d="$d" '
        !/^\|/ { h = 0 }
        /^\|/ { n = gsub(/\|/, "|"); if (!h) h = n; else if (n != h) print "ragged in " d ": " $0 }' >"$scratch_root/ragged"
    assert_eq "$d ragged rows" "" "$(cat "$scratch_root/ragged")"
done

case_desc=clock_run_json_shape
json=$(run 244 --dir "$dossiers/run-ok" --state merged --json)
assert_eq "one line" 1 "$(wc -l <<<"$json")"
assert_eq "issue/state" '244 merged' "$(jq -r '"\(.issue) \(.state)"' <<<"$json")"
assert_eq "machine" 'linux-x86_64 devbox · Linux 6.5.0 x86_64 · 8 CPUs · 16 GiB · Docker Engine 27.3.1' "$(jq -r '"\(.machine.tag) \(.machine.label)"' <<<"$json")"
assert_eq "tags" '["linux-x86_64"]' "$(jq -c .tags <<<"$json")"
assert_eq "step keys" '["init","plan","implement","qc","close"]' "$(jq -c '.steps | keys_unsorted' <<<"$json")"
assert_eq "plan" '{"model":370,"tools":40,"network":20,"engineer":540,"idle":0,"wall":970,"tokens":95000,"clocked":2,"unclocked":0}' "$(jq -c .steps.plan <<<"$json")"
assert_eq "implement tokens (rounded figures)" 1370000 "$(jq .steps.implement.tokens <<<"$json")"
assert_eq "total" '{"model":1812,"tools":580,"network":333,"engineer":1330,"idle":20,"wall":4075,"tokens":1646000,"clocked":6,"unclocked":0}' "$(jq -c .total <<<"$json")"
js=$(run 244 --dir "$dossiers/run-unmeasured" --json)
assert_eq "null bucket" null "$(jq '.steps.qc.model' <<<"$js")"
assert_eq "null total" null "$(jq '.total.model' <<<"$js")"
assert_eq "tags are distinct and sorted" '["linux-x86_64","macos-arm64"]' "$(jq -c .tags <<<"$js")"
jo=$(run 244 --dir "$dossiers/run-old" --json)
assert_eq "no clock step" '{"model":null,"tools":null,"network":null,"engineer":null,"idle":null,"wall":0,"tokens":0,"clocked":0,"unclocked":2}' "$(jq -c .steps.plan <<<"$jo")"
assert_eq "no money" 0 "$(jq '[.. | strings, (objects | keys[]) | select(test("cost|usd|price|[$]"; "i"))] | length' <<<"$json")"

case_desc=clock_run_comment_has_table_machine_and_hidden_record
com=$(run 244 --dir "$dossiers/run-ok" --state merged --comment)
assert_eq "table first" "$(run 244 --dir "$dossiers/run-ok" --state merged | head -n 11)" "$(head -n 11 <<<"$com")"
assert_eq "machine line" 'Machine: devbox · Linux 6.5.0 x86_64 · 8 CPUs · 16 GiB · Docker Engine 27.3.1' "$(grep '^Machine: ' <<<"$com")"
assert_eq "one record line" 1 "$(grep -c '^<!-- codeo-clock ' <<<"$com")"
assert_eq "record is the json" "$(jq -S . <<<"$json")" "$(sed -n 's/^<!-- codeo-clock \(.*\) -->$/\1/p' <<<"$com" | jq -S .)"
assert_eq "no early comment end" 1 "$(grep -o -e '-->' <<<"$com" | wc -l)"
assert_eq "unrecorded machine" 'Machine: unrecorded' "$(CODEO_HOST_RECORD=$scratch_root/none run 244 --dir "$dossiers/run-ok" --comment | grep '^Machine: ')"

case_desc=clock_run_models_block
assert_eq "plain run ends with the block (run-ok.md)" "$(cat "$fixtures/run-ok.md")" "$(run 244 --dir "$dossiers/run-ok" --state merged)"
got=$(run 244 --dir "$dossiers/run-ok" --state merged)
assert_eq "heading total is the Total row's Tokens cell" "$(grep '^| \*\*Total\*\*' <<<"$got" | awk -F'|' '{gsub(/[ *]/, "", $9); print $9}')" "$(sed -n 's/^\*\*🪙 Tokens by model (\(.*\))\*\*$/\1/p' <<<"$got")"
assert_eq "--chat equals plain run" "$got" "$(run 244 --dir "$dossiers/run-ok" --state merged --chat)"

case_desc=clock_run_models_agy
d=$(agy_dir mod-agy)
{
    printf '## Log\n\n'
    printf -- '- 2026-12-01 — started: x · cost: codeo 1.1.1 · 3m · fable-5-2 5k in + 10k cached / 1k out · zeta-9 1k in + 1k cached / 1k out · %s%s\n' "$AGY" "$T"
    printf -- '- 2026-12-01 — context map by agy · cost: codeo 1.1.1 · agy gemini-4-flash 3k in + 1k cached / 1k out\n'
    printf -- '- 2026-12-01 — other · cost: codeo 1.1.1 · opus-5-5 9k in + 9k cached / 9k out\n'
} >"$d/init.md"
want='**🪙 Tokens by model (46k)**

| Model | In | Cached | Out | Total |
|---|--:|--:|--:|--:|
| fable-5-2 | 5k | 10k | 1k | 16k |
| zeta-9 | 1k | 1k | 1k | 3k |
| agy gemini-4-flash | 3k | 1k | 1k | 5k |
| agy gemini-4-neon-high | 20k | 0 | 2k | 22k |
| **All models** | **29k** | **12k** | **5k** | **46k** |'
assert_eq "claude rows, then agy rows; the unclocked claude line adds none" "$want" "$(run 244 --dir "$d" | sed -n '/^\*\*🪙 Tokens by model/,$p')"
assert_eq "no opus row" 0 "$(run 244 --dir "$d" | grep -c opus-5-5 || true)"
assert_eq "heading equals the Total row" "46k" "$(run 244 --dir "$d" | grep '^| \*\*Total' | awk -F'|' '{gsub(/[ *]/, "", $9); print $9}')"
d=$(agy_dir mod-agy-only)
printf '## Log\n\n- 2026-12-01 — context map by agy · cost: codeo 1.1.1 · %s\n' "$AGY" >"$d/init.md"
assert_eq "agy-only unclocked line gives its row" '| agy gemini-4-neon-high | 20k | 0 | 2k | 22k |' "$(run 244 --dir "$d" | grep '^| agy ')"

case_desc=clock_run_models_single_and_none
d=$(agy_dir mod-one)
printf '## Log\n\n- 2026-12-01 — started: x · cost: codeo 1.1.1 · 3m · fable-5-2 5k in + 10k cached / 1k out%s\n' "$T" >"$d/init.md"
got=$(run 244 --dir "$d")
assert_eq "heading" '**🪙 Tokens by model (16k)**' "$(grep '^\*\*🪙' <<<"$got")"
assert_eq "one row" '| fable-5-2 | 5k | 10k | 1k | 16k |' "$(tail -n1 <<<"$got")"
assert_eq "no All models" 0 "$(grep -c 'All models' <<<"$got" || true)"
d=$(agy_dir mod-none)
printf '## Log\n\n- 2026-12-01 — started: x%s\n' "$T" >"$d/init.md"
for m in "" --comment --chat; do
    got=$(run 244 --dir "$d" $m)
    assert_eq "no block ($m)" 0 "$(grep -c 'Tokens by model\|<details' <<<"$got" || true)"
done
assert_eq "no models key" false "$(run 244 --dir "$d" --json | jq 'has("models")')"

case_desc=clock_run_json_models
jm=$(run 244 --dir "$dossiers/run-ok" --state merged --json)
assert_eq "models" '[{"model":"fable-5-2","input":157000,"cached":1412000,"output":17000,"total":1586000},{"model":"opus-5-5","input":50000,"cached":3000,"output":7000,"total":60000}]' "$(jq -c .models <<<"$jm")"
assert_eq "models sum to the total" true "$(jq '([.models[].total] | add) == .total.tokens' <<<"$jm")"
assert_eq "other keys unchanged" '["issue","state","machine","tags","steps","total"]' "$(jq -c 'del(.models) | keys_unsorted' <<<"$jm")"
assert_eq "total unchanged" '{"model":1812,"tools":580,"network":333,"engineer":1330,"idle":20,"wall":4075,"tokens":1646000,"clocked":6,"unclocked":0}' "$(jq -c .total <<<"$jm")"
assert_eq "claude first, then agy, each sorted" '["fable-5-2","zeta-9","agy gemini-4-flash","agy gemini-4-neon-high"]' "$(run 244 --dir "$scratch_root/mod-agy" --json | jq -c '[.models[].model]')"
assert_eq "agy-only line sums too" true "$(run 244 --dir "$scratch_root/mod-agy" --json | jq '([.models[].total] | add) == .total.tokens')"
assert_eq "absent without tokens" false "$(run 244 --dir "$scratch_root/mod-none" --json | jq 'has("models")')"

case_desc=clock_run_comment_details
com=$(run 244 --dir "$dossiers/run-ok" --state merged --comment)
assert_eq "blank before details" "" "$(sed -n 11p <<<"$com")"
assert_eq "details block" "$(cat "$fixtures/run-ok-details.md")" "$(sed -n 12,20p <<<"$com")"
assert_eq "blank, then Machine" "" "$(sed -n 21p <<<"$com")"
assert_eq "Machine line follows" 'Machine: devbox · Linux 6.5.0 x86_64 · 8 CPUs · 16 GiB · Docker Engine 27.3.1' "$(sed -n 22p <<<"$com")"
assert_eq "record ends the body" 1 "$(tail -n1 <<<"$com" | grep -c '^<!-- codeo-clock .* -->$' || true)"
assert_eq "no plain block" 0 "$(grep -c '^\*\*🪙 Tokens by model' <<<"$com" || true)"
assert_eq "record has models" 2 "$(sed -n 's/^<!-- codeo-clock \(.*\) -->$/\1/p' <<<"$com" | jq '.models | length')"
printf '%s\n' "$com" >"$scratch_root/details-comment.md"
assert_eq "compare reads it" 0 "$("$clock" compare --file "$scratch_root/details-comment.md" >/dev/null 2>&1; echo $?)"

case_desc=clock_run_gating
r() { with_cfg "$@"; }   # r <json|none> run ...
plain=$(run 244 --dir "$dossiers/run-ok" --state merged)
body=$(run 244 --dir "$dossiers/run-ok" --state merged --comment)
js=$(run 244 --dir "$dossiers/run-ok" --state merged --json)
off='{"clock":{"chat":"off","comment":"off"}}'
out=$(r "$off" run 244 --dir "$dossiers/run-ok" --comment) && rc=0 || rc=$?
assert_eq "comment off: exit" 0 "$rc"
assert_eq "comment off: nothing" "" "$out"
assert_eq "comment off, --force" "$body" "$(r "$off" run 244 --dir "$dossiers/run-ok" --state merged --comment --force)"
assert_eq "comment off, --force first" "$body" "$(r "$off" run 244 --dir "$dossiers/run-ok" --force --state merged --comment)"
out=$(r "$off" run 244 --dir "$dossiers/run-ok" --chat) && rc=0 || rc=$?
assert_eq "chat off: exit" 0 "$rc"
assert_eq "chat off: nothing" "" "$out"
assert_eq "chat off, --force" "$plain" "$(r "$off" run 244 --dir "$dossiers/run-ok" --state merged --chat --force)"
for cfg in none '{"clock":{"chat":"summary"}}' '{"clock":{"chat":"step"}}'; do
    assert_eq "$cfg --chat" "$plain" "$(r "$cfg" run 244 --dir "$dossiers/run-ok" --state merged --chat)"
    assert_eq "$cfg --comment" "$body" "$(r "$cfg" run 244 --dir "$dossiers/run-ok" --state merged --comment)"
done
assert_eq "chat off does not gate the comment" "$body" "$(r '{"clock":{"chat":"off"}}' run 244 --dir "$dossiers/run-ok" --state merged --comment)"
assert_eq "comment off does not gate --chat" "$plain" "$(r '{"clock":{"comment":"off"}}' run 244 --dir "$dossiers/run-ok" --state merged --chat)"
assert_eq "plain run ignores off" "$plain" "$(r "$off" run 244 --dir "$dossiers/run-ok" --state merged)"
assert_eq "--json ignores off" "$js" "$(r "$off" run 244 --dir "$dossiers/run-ok" --state merged --json)"
assert_eq "--chat --comment: last wins" "$body" "$(run 244 --dir "$dossiers/run-ok" --state merged --chat --comment)"
assert_eq "--comment --chat: last wins" "$plain" "$(run 244 --dir "$dossiers/run-ok" --state merged --comment --chat)"
while IFS='|' read -r cfg want; do
    for m in --chat --comment "--chat --force" "--comment --force"; do
        # shellcheck disable=SC2086
        out=$(r "$cfg" run 244 --dir "$dossiers/run-ok" $m 2>"$scratch_root/err") && rc=0 || rc=$?
        assert_eq "$want $m exit" 1 "$rc"
        assert_eq "$want $m stdout" "" "$out"
        assert_eq "$want $m stderr" 1 "$(grep -c "^clock.sh: .*$want" "$scratch_root/err" || true)"
    done
    assert_eq "$want plain run unaffected" "$(run 244 --dir "$dossiers/run-ok")" "$(r "$cfg" run 244 --dir "$dossiers/run-ok")"
    assert_eq "$want --json unaffected" "$(run 244 --dir "$dossiers/run-ok" --json)" "$(r "$cfg" run 244 --dir "$dossiers/run-ok" --json)"
done <<'CASES'
{"clock":{"chat":"loud"}}|clock.chat
{"clock":{"comment":"step"}}|clock.comment
{"clock":{"stepTokens":"true"}}|clock.stepTokens
{"clock":{"chat":["off"]}}|clock.chat
{"clock":{"chat":["step"]}}|clock.chat
{"clock":{"comment":["off"]}}|clock.comment
{"clock":{"chat":1}}|clock.chat
{"clock":{"comment":true}}|clock.comment
{"clock":{"stepTokens":1}}|clock.stepTokens
{"clock":"x"}|clock
not json|invalid JSON
CASES

case_desc=clock_settings_empty_config_uses_defaults
for cfg in '' '  
'; do
    d="$scratch_root/emptycfg"
    rm -rf "$d"; mkdir -p "$d/.codeo"; git -C "$d" init -q
    printf '%s' "$cfg" >"$d/.codeo/config.json"
    got=$(bash -c 'die() { echo "$*" >&2; exit 1; }; source <(sed -n "/^clock_settings()/,/^}/p" "$1"); cd "$2" && clock_settings && echo "$CHAT $COMMENT $STEPTOKENS"' _ "$clock" "$d" 2>&1)
    assert_eq "empty/blank config: defaults" "summary summary false" "$got"
done

case_desc=clock_run_finds_live_then_done_dossiers
repo="$scratch_root/repo"
mkdir -p "$repo/.codeo/done"
git -C "$repo" init -q
cp -r "$dossiers/run-ok" "$repo/.codeo/done/244"
assert_eq "done layout, from a subdirectory" "$(run 244 --dir "$dossiers/run-ok")" "$(cd "$repo" && mkdir -p sub && cd sub && run 244)"
cp -r "$dossiers/run-old" "$repo/.codeo/244"
assert_eq "live wins over done" '| plan | no clock | no clock | no clock | no clock | no clock | no clock | no clock |' "$(cd "$repo" && run 244 | grep '^| plan ')"
rm -rf "$repo/.codeo/244" "$repo/.git"
assert_eq "not a repo: cwd" "$(run 244 --dir "$dossiers/run-ok")" "$(cd "$repo" && run 244)"

case_desc=clock_run_errors_are_one_line_exit_1
for args in "244 --dir $scratch_root/nowhere" "999"; do
    # shellcheck disable=SC2086
    out=$(cd "$scratch_root" && run $args 2>&1) && rc=0 || rc=$?
    assert_eq "exit ($args)" 1 "$rc"
    assert_eq "message ($args)" "clock.sh: no dossiers for #${args%% *}" "$out"
done
out=$(run 244 --dir "$dossiers/run-ok" --bogus 2>&1) && rc=0 || rc=$?
assert_eq "unknown flag exit" 1 "$rc"
assert_eq "unknown flag lines" 1 "$(wc -l <<<"$out")"
out=$(run 244 --dir "$dossiers/run-ok" --state weird 2>&1) && rc=0 || rc=$?
assert_eq "unknown state exit" 1 "$rc"
assert_eq "unknown state lines" 1 "$(wc -l <<<"$out")"

case_desc=clock_run_reads_the_last_time_part_and_only_the_log_section
dec="$scratch_root/decoy"
mkdir -p "$dec"
q='· time: model 1m00s · tools 1m00s · network 1m00s · engineer 1m00s · idle 1m00s · wall 5m00s'
{
    printf '## Log\n\n'
    printf -- '- 2026-12-01 — old round quoted %s · cost: codeo 1.0.0 · 1m · m 1k in + 1k cached / 1k out · time: model 0m01s · tools 0m01s · network 0m01s · engineer 0m01s · idle 0m01s · wall 0m05s · on linux-x86_64\n' "$q"
    printf -- '- 2026-12-02 — said "x %s" | pipe · cost: codeo 1.1.0 · 1m · m 2k in + 3k cached / 4k out · time: model 0m10s · tools 0m20s · network 0m30s · engineer 0m40s · idle 0m50s · wall 2m30s · on linux-x86_64\n' "$q"
    printf '\n## Logbook\n\n'
    printf -- '- 2026-12-03 — not the log · time: model 9m00s · tools 9m00s · network 9m00s · engineer 9m00s · idle 9m00s · wall 45m00s\n'
} >"$dec/qc.md"
jd=$(run 244 --dir "$dec" --json)
assert_eq "qc" '{"model":11,"tools":21,"network":31,"engineer":41,"idle":51,"wall":155,"tokens":12000,"clocked":2,"unclocked":0}' "$(jq -c .steps.qc <<<"$jd")"

case_desc=clock_run_wrapped_log_line_with_a_double_space_is_still_clocked
wrap="$scratch_root/wrap"
mkdir -p "$wrap"
{
    printf '## Log\n\n'
    printf -- '- 2026-12-02 — wrapped · cost: codeo 1.1.0 · 1m · m 2k in + 3k cached / 4k out · time: model 0m10s ·\n'
    printf '  tools 0m20s  · network 0m30s · engineer 0m40s · idle 0m50s · wall 2m30s · on linux-x86_64\n'
} >"$wrap/qc.md"
jw=$(run 244 --dir "$wrap" --json)
assert_eq "qc clocked" '{"model":10,"tools":20,"network":30,"engineer":40,"idle":50,"wall":150,"tokens":9000,"clocked":1,"unclocked":0}' "$(jq -c .steps.qc <<<"$jw")"

case_desc=clock_run_dir_without_step_files_is_no_dossiers
mkdir -p "$scratch_root/emptydir" "$scratch_root/r2/.codeo/244"
git -C "$scratch_root/r2" init -q
# shellcheck disable=SC2066
for args in "244 --dir $scratch_root/emptydir"; do
    # shellcheck disable=SC2086
    out=$(cd "$scratch_root" && run $args 2>&1) && rc=0 || rc=$?
    assert_eq "exit" 1 "$rc"
    assert_eq "message" "clock.sh: no dossiers for #244" "$out"
done
out=$(cd "$scratch_root/r2" && run 244 2>&1) && rc=0 || rc=$?
assert_eq "empty live dir exit" 1 "$rc"
assert_eq "empty live dir message" "clock.sh: no dossiers for #244" "$out"
mkdir -p "$scratch_root/r2/.codeo/done"
cp -r "$dossiers/run-ok" "$scratch_root/r2/.codeo/done/244"
assert_eq "empty live dir does not shadow done" "$(run 244 --dir "$dossiers/run-ok")" "$(cd "$scratch_root/r2" && run 244)"

case_desc=clock_snap_session_without_subagents_dir_runs_under_set_u
rm -rf "$CLAUDE_CONFIG_DIR/projects"; mkdir -p "$CLAUDE_CONFIG_DIR/projects/p"
cp "$fixtures/plain.jsonl" "$main"
snap=$(CODEO_CLOCK_NOW=$(jq -rs 'map(.timestamp) | max' "$main") "$clock" snap qc 2>&1) && rc=0 || rc=$?
assert_eq "exit" 0 "$rc"
assert_eq "wall" 330 "$(jq -r '.wall' <<<"$snap")"

# ---- compare ----
cmpdir="$fixtures/compare"
compare() { "$clock" compare "$@"; }
all_files=("$cmpdir/alpha-1.md" "$cmpdir/alpha-2.md" "$cmpdir/beta.md" "$cmpdir/gamma-decoy.md" "$cmpdir/norecord.md" "$cmpdir/zero.md")
file_args=()
for f in "${all_files[@]}"; do file_args+=(--file "$f"); done

case_desc=clock_compare_files_golden_output
out=$(compare "${file_args[@]}" 2>"$scratch_root/cmp.err")
want='**🖥️ Machine comparison: 3 machine(s), 4 run(s)**

| | Bucket | Alpha | Beta\|Box | Gamma |
|---|---|--:|--:|--:|
| 🧠 | Model | 1m 41s | 3m 20s | 60m 00s |
| 🛠️ | Tools | 0m 51s | 1m 00s | 2m 05s |
| 🌐 | Network / GitHub | 0m 30s | unmeasured | 0m 59s |
| | **Compared total** | **3m 02s** | **unmeasured** | **63m 04s** |
| | Runs | 2 | 1 | 1 |

**Not compared** — engineer wait and idle depend on the person, not the machine:

| | Bucket | Alpha | Beta\|Box | Gamma |
|---|---|--:|--:|--:|
| 🙋 | Engineer wait | 0m 15s | 0m 00s | 0m 07s |
| 💤 | Idle | 0m 06s | 0m 00s | 0m 03s |'
assert_eq "output" "$want" "$out"

case_desc=clock_compare_averages_half_up_and_unmeasured_stays_unmeasured
assert_eq "alpha model 100.5 -> 101" "| 🧠 | Model | 1m 41s | 3m 20s | 60m 00s |" "$(grep 'Model' <<<"$out")"
assert_eq "beta network and total" "| 🌐 | Network / GitHub | 0m 30s | unmeasured | 0m 59s |" "$(grep 'Network' <<<"$out")"

case_desc=clock_compare_engineer_and_idle_only_in_the_not_compared_table
first=${out%%'**Not compared**'*}
second=${out#*'**Not compared**'}
[[ $first != *Engineer* && $first != *Idle* ]] && ok=1 || ok=0
assert_eq "compared table has neither" 1 "$ok"
[[ $second == *Engineer* && $second == *Idle* && $second != *Model* ]] && ok=1 || ok=0
assert_eq "second table has both and no model" 1 "$ok"

case_desc=clock_compare_skips_unusable_comments_with_one_stderr_line_each
err=$(cat "$scratch_root/cmp.err")
assert_eq "stderr" "clock: $cmpdir/gamma-decoy.md has an unreadable clock record; skipped
clock: $cmpdir/norecord.md has no clock record; skipped
clock: $cmpdir/zero.md has no clocked time (#105); skipped" "$err"

case_desc=clock_compare_nothing_usable_fails
out2=$(compare --file "$cmpdir/norecord.md" --file "$cmpdir/zero.md" 2>/dev/null) && rc=0 || rc=$?
assert_eq "exit" 1 "$rc"
err2=$(compare --file "$cmpdir/norecord.md" 2>&1 >/dev/null) || true
assert_eq "last line" "clock.sh: no clock records to compare" "$(tail -n1 <<<"$err2")"
assert_eq "stdout empty" "" "$out2"

case_desc=clock_compare_wrong_shape_records_are_skipped_and_the_rest_continues
for bad in badstring negative; do
    o=$(compare --file "$cmpdir/$bad.md" --file "$cmpdir/alpha-1.md" 2>"$scratch_root/bad.err") && rc=0 || rc=$?
    assert_eq "$bad exit" 0 "$rc"
    assert_eq "$bad alpha still compared" "| 🧠 | Model | 1m 40s |" "$(grep Model <<<"$o")"
    assert_eq "$bad stderr names the file" "clock: $cmpdir/$bad.md has an unreadable clock record; skipped" "$(head -n1 "$scratch_root/bad.err")"
done

case_desc=clock_compare_absent_bucket_is_unmeasured
o=$(compare --file "$cmpdir/absent.md")
assert_eq "network" "| 🌐 | Network / GitHub | unmeasured |" "$(grep Network <<<"$o")"
assert_eq "total" "|  | **Compared total** | **unmeasured** |" "$(grep Compared <<<"$o" | sed 's/^| |/|  |/')"

case_desc=clock_compare_skips_a_run_with_a_step_that_has_no_clocked_entry
o=$(compare --file "$cmpdir/unclocked-step.md" --file "$cmpdir/alpha-1.md" 2>"$scratch_root/unc.err")
assert_eq "average is alpha-1 alone" "| 🧠 | Model | 1m 40s |" "$(grep Model <<<"$o")"
assert_eq "runs" "| | Runs | 1 |" "$(grep Runs <<<"$o")"
assert_eq "stderr" "clock: $cmpdir/unclocked-step.md is missing a clocked step (#107 qc); skipped" "$(cat "$scratch_root/unc.err")"
assert_eq "only that run: nothing to compare" 1 "$(compare --file "$cmpdir/unclocked-step.md" >/dev/null 2>&1; echo $?)"

case_desc=clock_compare_skips_a_run_that_never_reached_a_step
o=$(compare --file "$cmpdir/partial.md" --file "$cmpdir/alpha-1.md" 2>"$scratch_root/part.err")
assert_eq "runs" "| | Runs | 1 |" "$(grep Runs <<<"$o")"
assert_eq "stderr" "clock: $cmpdir/partial.md is missing a clocked step (#109 implement,qc,close); skipped" "$(cat "$scratch_root/part.err")"

case_desc=clock_compare_counts_a_run_whose_step_also_has_a_cost_only_line
o=$(compare --file "$cmpdir/cost-only-extra.md" 2>"$scratch_root/cost.err")
assert_eq "runs" "| | Runs | 1 |" "$(grep Runs <<<"$o")"
assert_eq "no stderr" "" "$(cat "$scratch_root/cost.err")"

case_desc=clock_compare_skips_a_run_that_ran_on_more_than_one_machine
o=$(compare --file "$cmpdir/multi-machine.md" --file "$cmpdir/alpha-1.md" 2>"$scratch_root/multi.err")
assert_eq "runs" "| | Runs | 1 |" "$(grep Runs <<<"$o")"
assert_eq "stderr" "clock: $cmpdir/multi-machine.md ran on more than one machine (#110); skipped" "$(cat "$scratch_root/multi.err")"
assert_eq "only that run: nothing to compare" 1 "$(compare --file "$cmpdir/multi-machine.md" >/dev/null 2>&1; echo $?)"
o=$(compare --file "$cmpdir/one-machine.md" 2>"$scratch_root/one.err")
assert_eq "same-machine tags count" "| | Runs | 1 |" "$(grep Runs <<<"$o")"
assert_eq "no stderr" "" "$(cat "$scratch_root/one.err")"

case_desc=clock_compare_crlf_comment_record_is_used
o=$(compare --file "$cmpdir/crlf.md")
assert_eq "model" "| 🧠 | Model | 0m 10s |" "$(grep Model <<<"$o")"

case_desc=clock_compare_last_valid_record_in_a_comment_wins
o=$(compare --file "$cmpdir/twice.md")
assert_eq "model" "| 🧠 | Model | 1m 00s |" "$(grep Model <<<"$o")"
assert_eq "runs" "| | Runs | 1 |" "$(grep Runs <<<"$o")"

case_desc=clock_compare_unrecorded_machine_has_its_own_column
# An unrecorded host's entries all read `on unrecorded`; the fixture's entries name linux-x86_64, so its tags are rewritten.
CODEO_HOST_RECORD=/nonexistent "$clock" run 244 --dir "$dossiers/run-ok" --comment | sed 's/"tags":\["linux-x86_64"\]/"tags":["unrecorded"]/' >"$scratch_root/unrec.md"
o=$(compare --file "$scratch_root/unrec.md" --file "$cmpdir/alpha-1.md")
assert_eq "header" "| | Bucket | Alpha | unrecorded |" "$(grep Bucket <<<"$o" | head -n1)"

# github path: a stub gh answering gh api by path.
case_desc=clock_compare_github_path_takes_newest_record_comment_per_issue
gh_root="$scratch_root/ghrepo"
mkdir -p "$gh_root/.codeo" "$scratch_root/ghbin" "$scratch_root/ghfix"
git -C "$gh_root" init -q
printf '%s\n' '{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main"}' >"$gh_root/.codeo/config.json"
cat >"$scratch_root/ghbin/gh" <<'STUB'
#!/usr/bin/env bash
path= q=
shift
while (($#)); do
    case $1 in -q) q=$2; shift 2 ;; -X|-f|-F) shift 2 ;; -*) shift ;; *) path=$1; shift ;; esac
done
f="$GH_FIX/$(printf %s "$path" | tr -c A-Za-z0-9 _).json"
[[ -f $GH_FIX/fail ]] && { echo "gh: boom" >&2; exit 1; }
[[ -f $f ]] || { echo "gh-stub: no fixture $path" >&2; exit 1; }
jq -rc "$q" "$f"
STUB
chmod +x "$scratch_root/ghbin/gh"
printf '%s\n' '[{"number":7,"title":"a","state":"closed"},{"number":8,"title":"b","state":"closed"}]' >"$scratch_root/ghfix/repos_acme_widgets_issues.json"
old=$(tail -n1 "$cmpdir/alpha-1.md")
new=$(tail -n1 "$cmpdir/alpha-2.md")
beta=$(tail -n1 "$cmpdir/beta.md")
jq -n --arg old "$old" --arg new "$new" --arg h 'hello' \
    '[{id:1,body:("old\n"+$old),created_at:"2026-01-01T00:00:00Z",user:{login:"u"}},
      {id:2,body:("newer\n"+$new),created_at:"2026-01-02T00:00:00Z",user:{login:"u"}},
      {id:3,body:$h,created_at:"2026-01-03T00:00:00Z",user:{login:"u"}}]' >"$scratch_root/ghfix/repos_acme_widgets_issues_7_comments.json"
jq -n --arg b "$beta" '[{id:4,body:$b,created_at:"2026-01-01T00:00:00Z",user:{login:"u"}}]' >"$scratch_root/ghfix/repos_acme_widgets_issues_8_comments.json"
# shellcheck disable=SC2120
gh_compare() { (cd "$gh_root" && PATH="$scratch_root/ghbin:$PATH" GH_FIX="$scratch_root/ghfix" "$clock" compare "$@"); }
gout=$(gh_compare 2>&1)
assert_eq "heading" '**🖥️ Machine comparison: 2 machine(s), 2 run(s)**' "$(head -n1 <<<"$gout")"
assert_eq "model row uses issue 7's newest record" "| 🧠 | Model | 1m 41s | 3m 20s |" "$(grep 'Model' <<<"$gout")"

case_desc=clock_compare_github_failure_keeps_reason_and_names_config_exit_1
touch "$scratch_root/ghfix/fail"
gerr=$(gh_compare 2>&1 >/dev/null) && rc=0 || rc=$?
assert_eq "exit" 1 "$rc"
[[ $gerr == "clock.sh: github.sh issue list-label benchmark failed: "*"gh: boom"*".codeo/config.json"*"--file" ]] && ok=yes || ok=no
assert_eq "message" yes "$ok"
rm -f "$scratch_root/ghfix/fail"

# bench: a stub gh that logs every call, answers label list, and copies the body file of a create.
bench_doc="$plugin_root/docs/benchmark-issue.md"
bench_log="$scratch_root/bench.log"
cat >"$scratch_root/ghbin/gh" <<'STUB'
#!/usr/bin/env bash
shift
args=("$@")
printf '%s\n' "${args[*]}" >>"$GH_LOG"
[[ -n ${GH_FAIL:-} && "${args[*]}" == *"$GH_FAIL"* ]] && { echo "gh: boom" >&2; exit 1; }
for a in "${args[@]}"; do
    case $a in body=@*) cp "${a#body=@}" "$GH_LOG.body.$(grep -c 'POST repos/acme/widgets/issues ' "$GH_LOG")" ;; esac
done
case "${args[*]}" in
    *"repos/acme/widgets/labels"*"-X POST"*|*"-X POST repos/acme/widgets/labels"*) ;;
    *"repos/acme/widgets/labels"*) cat "$GH_LABELS" ;;
    *"-X POST repos/acme/widgets/issues "*) n=$(grep -c 'POST repos/acme/widgets/issues ' "$GH_LOG"); echo "{\"number\":$((40 + n)),\"html_url\":\"u\"}" ;;
esac
STUB
chmod +x "$scratch_root/ghbin/gh"
gh_bench() { (cd "$gh_root" && PATH="$scratch_root/ghbin:$PATH" GH_LOG="$bench_log" GH_LABELS="$scratch_root/labels.txt" "$clock" bench "$@"); }
# bench_reset: empties the stub's log and body copies.
bench_reset() { rm -f "$bench_log" "$bench_log".body.*; : >"$bench_log"; }
doc_body=$(sed -n '/^<!-- benchmark-body:start -->$/,/^<!-- benchmark-body:end -->$/p' "$bench_doc" | sed '1d;$d')

case_desc=clock_bench_doc_regions_parse
assert_eq "title" "Add a hello script and its test" "$(awk '/^### Title$/{f=1;next} f&&NF{print;exit}' "$bench_doc")"
assert_eq "body first line" "### Description" "$(head -n1 <<<"$doc_body")"
for want in 'codeo-benchmark/hello.sh' 'codeo-benchmark/hello.test.sh' 'bash codeo-benchmark/hello.test.sh' '### Description' '### Motivation / Context' '### Key Requirements' '### Acceptance Criteria' '- [ ]'; do
    grep -qF -- "$want" <<<"$doc_body" || assert_eq "body has $want" yes no
done
if grep -qiE 'cost|price|money|dollar|\$|usd|€|£' <<<"$doc_body"; then assert_eq "body has no money wording" none found; fi

case_desc=clock_bench_files_labelled_issue_and_prints_its_number
bench_reset; printf '%s\n' bug >"$scratch_root/labels.txt"
bout=$(gh_bench 2>"$scratch_root/bench.err")
assert_eq "stdout is the number" 41 "$bout"
assert_eq "stderr empty" "" "$(cat "$scratch_root/bench.err")"
post=$(grep 'POST repos/acme/widgets/issues ' "$bench_log")
grep -qF 'title=Add a hello script and its test' <<<"$post" || assert_eq "title in POST" yes no
grep -qF 'labels[]=benchmark' <<<"$post" || assert_eq "label in POST" yes no
assert_eq "body file equals the doc's body region" "$doc_body" "$(cat "$bench_log.body.1")"
assert_eq "label created when absent" 1 "$(grep -c 'POST repos/acme/widgets/labels' "$bench_log")"
grep -qF 'name=benchmark' "$bench_log" || assert_eq "label name" yes no

case_desc=clock_bench_skips_label_create_when_present_and_files_a_second_issue
bench_reset; printf '%s\n' bug benchmark >"$scratch_root/labels.txt"
b1=$(gh_bench); b2=$(gh_bench)
assert_eq "first" 41 "$b1"
assert_eq "second is a new issue" 42 "$b2"
assert_eq "no label create" 0 "$(grep -c 'POST repos/acme/widgets/labels' "$bench_log")"
assert_eq "two issues filed" 2 "$(grep -c 'POST repos/acme/widgets/issues ' "$bench_log")"

case_desc=clock_bench_label_match_is_case_insensitive
bench_reset; printf '%s\n' bug Benchmark >"$scratch_root/labels.txt"
b1=$(gh_bench)
assert_eq "issue filed" 41 "$b1"
assert_eq "no label create" 0 "$(grep -c 'POST repos/acme/widgets/labels' "$bench_log")"

case_desc=clock_bench_dry_run_prints_text_and_calls_nothing
bench_reset
dry=$(gh_bench --dry-run)
assert_eq "log stays empty" 0 "$(wc -c <"$bench_log")"
assert_eq "title first" "Add a hello script and its test" "$(head -n1 <<<"$dry")"
grep -qF 'bash codeo-benchmark/hello.test.sh' <<<"$dry" || assert_eq "body printed" yes no

case_desc=clock_bench_failed_label_step_is_one_line_and_files_nothing
bench_reset; rm -f "$scratch_root/labels.txt"
berr=$(gh_bench 2>&1 >/dev/null) && rc=0 || rc=$?
assert_eq "exit" 1 "$rc"
assert_eq "lines" 1 "$(wc -l <<<"$berr")"
assert_eq "no issue filed" 0 "$(grep -c 'POST repos/acme/widgets/issues ' "$bench_log")"

case_desc=clock_bench_failed_label_create_files_no_issue
bench_reset; printf '%s\n' bug >"$scratch_root/labels.txt"
berr=$(GH_FAIL='-X POST repos/acme/widgets/labels' gh_bench 2>&1 >/dev/null) && rc=0 || rc=$?
assert_eq "exit" 1 "$rc"
assert_eq "message" "clock.sh: github.sh label create benchmark failed" "$berr"
assert_eq "no issue filed" 0 "$(grep -c 'POST repos/acme/widgets/issues ' "$bench_log")"

case_desc=clock_bench_failed_issue_create_is_one_line_and_prints_nothing
bench_reset; printf '%s\n' benchmark >"$scratch_root/labels.txt"
bout=$(GH_FAIL='-X POST repos/acme/widgets/issues ' gh_bench 2>"$scratch_root/bench.err") && rc=0 || rc=$?
assert_eq "exit" 1 "$rc"
assert_eq "stdout empty" "" "$bout"
assert_eq "message" "clock.sh: github.sh issue create failed" "$(cat "$scratch_root/bench.err")"

case_desc=clock_compare_without_config_says_why_and_suggests_file
mkdir -p "$scratch_root/noproj"
cerr=$(cd "$scratch_root/noproj" && "$clock" compare 2>&1) && rc=0 || rc=$?
assert_eq "exit" 1 "$rc"
[[ $cerr == *.codeo/config.json* ]] && ok=yes || ok=no
assert_eq "names config" yes "$ok"
[[ $cerr == *--file* ]] && ok=yes || ok=no
assert_eq "suggests --file" yes "$ok"
[[ $cerr == *"not inside a git repository"* ]] && ok=yes || ok=no
assert_eq "github.sh reason shown" yes "$ok"

case_desc=clock_bench_ill_formed_doc_is_one_line
mkdir -p "$scratch_root/fake/scripts" "$scratch_root/fake/lib" "$scratch_root/fake/docs"
cp "$clock" "$scratch_root/fake/scripts/clock.sh"; cp -r "$plugin_root"/lib/. "$scratch_root/fake/lib/"
for variant in missing notitle emptybody; do
    case $variant in
        missing) rm -f "$scratch_root/fake/docs/benchmark-issue.md" ;;
        notitle) printf '%s\n' 'x' '<!-- benchmark-body:start -->' 'b' '<!-- benchmark-body:end -->' >"$scratch_root/fake/docs/benchmark-issue.md" ;;
        emptybody) printf '%s\n' '### Title' '' 't' '<!-- benchmark-body:start -->' '<!-- benchmark-body:end -->' >"$scratch_root/fake/docs/benchmark-issue.md" ;;
    esac
    bench_reset
    berr=$(cd "$gh_root" && PATH="$scratch_root/ghbin:$PATH" GH_LOG="$bench_log" "$scratch_root/fake/scripts/clock.sh" bench 2>&1) && rc=0 || rc=$?
    assert_eq "$variant exit" 1 "$rc"
    assert_eq "$variant message" "clock.sh: benchmark issue text not found in $scratch_root/fake/scripts/../docs/benchmark-issue.md" "$berr"
    assert_eq "$variant no calls" 0 "$(wc -c <"$bench_log")"
done

if [[ $failures -gt 0 ]]; then
    echo "$failures assertion(s) failed" >&2
    exit 1
fi
echo "all cases passed"
