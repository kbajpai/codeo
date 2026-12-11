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

case_desc=clock_table_prints_the_two_tables
got=$("$clock" table "$fixtures/snap-known.json")
assert_eq "table" "$(cat "$fixtures/table-known.md")" "$got"
assert_eq "first line is the heading" '**⏱️ Performance: `/codeo:qc` · 12m 35s**' "$(head -n1 <<<"$got")"
assert_eq "stdin" "$got" "$("$clock" table - <"$fixtures/snap-known.json")"

case_desc=clock_table_unmeasured_row
assert_eq "table" "$(cat "$fixtures/table-unmeasured.md")" "$("$clock" table "$fixtures/snap-unmeasured.json")"

case_desc=clock_table_shares_sum_to_100
for f in snap-known snap-long snap-thirds snap-half snap-unmeasured; do
    sum=$("$clock" table "$fixtures/$f.json" | awk -F'|' '/^\| .* \| [0-9]+% \|/ && !/Wall time/ { gsub(/[^0-9]/, "", $5); s += $5 } END { print s }')
    assert_eq "$f share sum" 100 "$sum"
done
assert_eq "thirds" '34% 33% 33%' "$("$clock" table "$fixtures/snap-thirds.json" | grep -oE '[0-9]+%' | head -3 | paste -sd' ')"

case_desc=clock_table_rows_have_header_cell_count
for f in snap-known snap-long snap-unmeasured; do
    "$clock" table "$fixtures/$f.json" | awk -v f="$f" '
        function cells(s) { gsub(/\\\\/, "", s); gsub(/\\\|/, "", s); return gsub(/\|/, "|", s) - 1 }
        /^\|/ { n = cells($0); if (!inblock) { hdr = n; inblock = 1 } else if (n != hdr) print "ragged row in " f ": " $0; next }
        { inblock = 0 }' >"$scratch_root/ragged"
    assert_eq "$f ragged rows" "" "$(cat "$scratch_root/ragged")"
done

case_desc=clock_table_escapes_cell_text_and_has_no_money
printf '%s' '{"skill":"qc","wall":10,"buckets":{"model":10,"tools":0,"network":0,"engineer":0,"idle":0},"unmeasured":[],"tokens":[{"model":"a|b","scope":"main","input":1,"cached":1,"output":1,"total":3},{"model":"all","scope":"all","input":1,"cached":1,"output":1,"total":3}]}' >"$scratch_root/pipe.json"
assert_eq "escaped pipe" '| a\|b | 1 | 1 | 1 | 3 |' "$("$clock" table "$scratch_root/pipe.json" | grep 'a\\|b')"
for f in snap-known snap-unmeasured; do
    assert_eq "$f money words" 0 "$("$clock" table "$fixtures/$f.json" | grep -ciE '[$]|cost|usd|price')"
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

if [[ $failures -gt 0 ]]; then
    echo "$failures assertion(s) failed" >&2
    exit 1
fi
echo "all cases passed"
