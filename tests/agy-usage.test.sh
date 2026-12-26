#!/usr/bin/env bash
# Exercises the agy run reader (lib/agy-runs.sh, lib/agy-rows.jq, lib/epoch.jq) against hand-written records
# in scratch repositories.
#
#   agy-usage.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

scratch_root=$(mktemp -d)
trap 'rm -rf "$scratch_root"' EXIT
export HOME="$scratch_root/home"
export CLAUDE_CONFIG_DIR="$scratch_root/claude"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
mkdir -p "$HOME" "$CLAUDE_CONFIG_DIR"
export CODEO_CROSS_ENGINE=1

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
assert_eq "first = the earliest included run's ts" '"2026-01-01T00:30:00Z"' "$(jq -c .[0].first <<<"$out")"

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

# ---- the writer: review.sh run -> codeo_agy_record, driven through the stub agy ----------------------------------

review_script="$plugin_root/scripts/review.sh"
fixtures="$plugin_root/tests/fixtures/agy"
mkdir -p "$scratch_root/stubbin"
printf '#!/usr/bin/env bash\nexec "%s" "$@"\n' "$fixtures/stub-agy.sh" >"$scratch_root/stubbin/stub-agy"
chmod +x "$scratch_root/stubbin/stub-agy"
PATH="$scratch_root/stubbin:$PATH"
export PATH
stub="stub-agy"
export TMPDIR="$scratch_root/tmp"
mkdir -p "$TMPDIR"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

# run_repo [model]: a repository with a committed README and a committed config whose agy is the stub.
run_repo() {
    local dir
    dir=$(mktemp -d -p "$scratch_root")
    git -C "$dir" -c init.defaultBranch=main init -q
    mkdir "$dir/.codeo"
    jq -n --arg c "$stub" --arg m "${1:-}" \
        '{schema: 1, repo: {owner: "o", name: "n"}, baseBranch: "main", review: {agy: ({command: $c} + (if $m == "" then {} else {model: $m} end))}}' \
        >"$dir/.codeo/config.json"
    echo tracked >"$dir/README.md"
    git -C "$dir" add README.md .codeo/config.json
    git -C "$dir" commit -q -m init
    echo "$dir"
}
# make_reply <file> <findings-or-map-sample> <model|""> <usage-json|"">: the sample as agy prints it, with the figures the record keeps.
make_reply() {
    jq -c --arg m "$3" --arg u "$4" \
        '. + {duration_seconds: 11.817843635, num_turns: 1}
         + (if $m == "" then {} else {model: $m} end)
         + (if $u == "" then {} else {usage: ($u | fromjson)} end)' "$2" >"$1"
}
# review_run <dir> <point> <file>...: runs review.sh from dir; sets out (stdout), err (stderr) and rc.
review_run() {
    local dir=$1
    shift
    rc=0
    out=$(cd "$dir" && bash "$review_script" run "$@" 2>"$scratch_root/review.err") || rc=$?
    err=$(<"$scratch_root/review.err")
}
warn_lines() { grep -c '^codeo: agy run not recorded:' <<<"$err" || true; }
record_lines() { # dir: how many lines the record has
    local f
    f=$(codeo_agy_runs_file "$1") || { echo 0; return; }
    if [[ -f $f ]]; then wc -l <"$f" | tr -d ' '; else echo 0; fi
}
want_ok_usage=$ok_usage
input_dir=$(mktemp -d -p "$scratch_root")
echo criteria >"$input_dir/criteria.md"
since=2000-01-01T00:00:00Z
make_reply "$scratch_root/reply-m1.json" "$fixtures/findings-sample.json" m1 "$want_ok_usage"
make_reply "$scratch_root/reply-nomodel.json" "$fixtures/findings-sample.json" "" "$want_ok_usage"
wsid=sess-writer

case_desc=success_records_one_line
wrepo=$(run_repo)
AGY_STUB_MODE=reply AGY_STUB_REPLY="$scratch_root/reply-m1.json" CLAUDE_CODE_SESSION_ID=$wsid review_run "$wrepo" qc "$input_dir/criteria.md"
assert_eq "exit" 0 "$rc"
assert_eq "one line" 1 "$(record_lines "$wrepo")"
line=$(cat "$(codeo_agy_runs_file "$wrepo")" 2>/dev/null || true)
assert_eq "point" qc "$(jq -r .point <<<"$line")"
assert_eq "session" "$wsid" "$(jq -r .session <<<"$line")"
assert_eq "duration" 11.817843635 "$(jq .duration_seconds <<<"$line")"
assert_eq "turns" 1 "$(jq .num_turns <<<"$line")"
assert_eq "usage intact" "$want_ok_usage" "$(jq -c .usage <<<"$line")"
assert_eq "ts format" 1 "$(jq -r '.ts | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$") | if . then 1 else 0 end' <<<"$line")"
assert_eq "no stderr warning" 0 "$(warn_lines)"

case_desc=stdout_unchanged
assert_eq "stdout is the structured_output" "$(jq .structured_output "$scratch_root/reply-m1.json")" "$out"

case_desc=model_precedence
r1=$(run_repo m2)
AGY_STUB_MODE=reply AGY_STUB_REPLY="$scratch_root/reply-m1.json" CLAUDE_CODE_SESSION_ID=$wsid review_run "$r1" qc "$input_dir/criteria.md"
assert_eq ".model wins over the configured model" '["agy m1"]' "$(cd "$r1" && codeo_agy_rows "$wsid" "$since" | jq -c 'map(.model)')"
r2=$(run_repo m2)
AGY_STUB_MODE=reply AGY_STUB_REPLY="$scratch_root/reply-nomodel.json" CLAUDE_CODE_SESSION_ID=$wsid review_run "$r2" qc "$input_dir/criteria.md"
assert_eq "configured model when .model is absent" '["agy m2"]' "$(cd "$r2" && codeo_agy_rows "$wsid" "$since" | jq -c 'map(.model)')"
r3=$(run_repo)
AGY_STUB_MODE=reply AGY_STUB_REPLY="$scratch_root/reply-nomodel.json" CLAUDE_CODE_SESSION_ID=$wsid review_run "$r3" qc "$input_dir/criteria.md"
assert_eq "empty when neither" '["agy"]' "$(cd "$r3" && codeo_agy_rows "$wsid" "$since" | jq -c 'map(.model)')"

case_desc=failure_records_nothing
rf=$(run_repo)
for pair in error:13 timeout:12 garbage:14 wrong-shape:14; do
    AGY_STUB_MODE=${pair%%:*} CLAUDE_CODE_SESSION_ID=$wsid review_run "$rf" qc "$input_dir/criteria.md"
    assert_eq "exit of ${pair%%:*}" "${pair##*:}" "$rc"
    assert_eq "no line after ${pair%%:*}" 0 "$(record_lines "$rf")"
    assert_eq "no warning after ${pair%%:*}" 0 "$(warn_lines)"
done

case_desc=usage_missing_fields_are_zero
ru=$(run_repo)
make_reply "$scratch_root/reply-nousage.json" "$fixtures/findings-sample.json" "" ""
make_reply "$scratch_root/reply-partial.json" "$fixtures/findings-sample.json" "" '{"input_tokens":7}'
AGY_STUB_MODE=reply AGY_STUB_REPLY="$scratch_root/reply-nousage.json" CLAUDE_CODE_SESSION_ID=$wsid review_run "$ru" qc "$input_dir/criteria.md"
assert_eq "exit without usage" 0 "$rc"
assert_eq "usage recorded as {}" '{}' "$(tail -n1 "$(codeo_agy_runs_file "$ru")" 2>/dev/null | jq -c .usage || true)"
out2=$(cd "$ru" && codeo_agy_rows "$wsid" "$since")
assert_eq "run counted" 1 "$(jq '.[0].runs' <<<"$out2")"
assert_eq "zeros" '[0,0,0,0]' "$(jq -c '.[0] | [.input, .cached, .output, .total]' <<<"$out2")"
assert_eq "duration kept" 12 "$(jq '.[0].duration' <<<"$out2")"
ru2=$(run_repo)
AGY_STUB_MODE=reply AGY_STUB_REPLY="$scratch_root/reply-partial.json" CLAUDE_CODE_SESSION_ID=$wsid review_run "$ru2" qc "$input_dir/criteria.md"
out2=$(cd "$ru2" && codeo_agy_rows "$wsid" "$since")
assert_eq "partial usage" '[7,0,0,7]' "$(jq -c '.[0] | [.input, .cached, .output, .total]' <<<"$out2")"
assert_eq "partial usage run counted" 1 "$(jq '.[0].runs' <<<"$out2")"

case_desc=unwritable_record_warns
rw=$(run_repo)
mkdir "$rw/.git/codeo"
chmod a-w "$rw/.git/codeo"
if [[ -w $rw/.git/codeo ]]; then # root ignores the mode: make the directory impossible to create into instead
    chmod u+w "$rw/.git/codeo"
    rmdir "$rw/.git/codeo"
    : >"$rw/.git/codeo"
fi
AGY_STUB_MODE=reply AGY_STUB_REPLY="$scratch_root/reply-m1.json" CLAUDE_CODE_SESSION_ID=$wsid review_run "$rw" qc "$input_dir/criteria.md"
assert_eq "exit" 0 "$rc"
assert_eq "stdout" "$(jq .structured_output "$scratch_root/reply-m1.json")" "$out"
assert_eq "one warning line" 1 "$(warn_lines)"
chmod -R u+w "$rw/.git/codeo" 2>/dev/null || true

case_desc=outside_repo_warns
# review.sh run cannot reach agy outside a repository (its settings need .codeo/config.json: exit 2), so the writer is
# called directly, as review.sh calls it, from a directory that is not a repository.
rn="$scratch_root/not-a-repo"
mkdir -p "$rn"
rc=0
out=$(cd "$rn" && CLAUDE_CODE_SESSION_ID=$wsid codeo_agy_record qc "$scratch_root/reply-m1.json" m2 2>"$scratch_root/review.err") || rc=$?
err=$(<"$scratch_root/review.err")
assert_eq "exit" 1 "$rc"
assert_eq "stdout" "" "$out"
assert_eq "one warning line" 1 "$(warn_lines)"
assert_eq "nothing written beside it" "" "$(ls -A "$rn")"
rc=0
(cd "$rn" && codeo_agy_record qc "$scratch_root/reply-m1.json" m2 2>/dev/null) || rc=$?
assert_eq "safe under set -e with || true" 1 "$rc"

case_desc=worktree_run_visible_in_main
rm_main=$(run_repo)
git -C "$rm_main" worktree add -q "$scratch_root/wt-map" -b mapwt
make_reply "$scratch_root/reply-map.json" "$fixtures/map-sample.json" m1 "$want_ok_usage"
AGY_STUB_MODE=reply AGY_STUB_REPLY="$scratch_root/reply-map.json" CLAUDE_CODE_SESSION_ID=$wsid review_run "$scratch_root/wt-map" map "$input_dir/criteria.md"
assert_eq "exit" 0 "$rc"
out2=$(cd "$rm_main" && codeo_agy_rows "$wsid" "$since")
assert_eq "visible from the main checkout" '["agy m1"]' "$(jq -c 'map(.model)' <<<"$out2")"
assert_eq "one run" 1 "$(jq '.[0].runs' <<<"$out2")"
assert_eq "point map" map "$(jq -r .point "$(codeo_agy_runs_file "$rm_main")" 2>/dev/null || true)"

case_desc=no_writes_in_tree
rt=$(run_repo)
tree_state() { (cd "$1" && git status --porcelain && find .codeo -type f | LC_ALL=C sort | xargs cksum); }
before=$(tree_state "$rt")
AGY_STUB_MODE=reply AGY_STUB_REPLY="$scratch_root/reply-m1.json" CLAUDE_CODE_SESSION_ID=$wsid review_run "$rt" qc "$input_dir/criteria.md"
assert_eq "exit" 0 "$rc"
assert_eq "recorded" 1 "$(record_lines "$rt")"
assert_eq "git status and .codeo unchanged" "$before" "$(tree_state "$rt")"

# ---- usage.sh: agy rows after the Claude groups, and --agy-only --------------------------------------------------------

usage_script="$plugin_root/scripts/usage.sh"
ver=$(jq -r .version "$plugin_root/.claude-plugin/plugin.json")
stamp="codeo $ver · "
mkdir -p "$CLAUDE_CONFIG_DIR/projects/p"
iso() { jq -nr --argjson t "$1" '$t | todate'; }
asst() { # timestamp id model in out
    jq -nc --arg t "$1" --arg id "$2" --arg m "$3" --argjson i "$4" --argjson o "$5" \
        '{type:"assistant",timestamp:$t,message:{id:$id,model:$m,usage:{input_tokens:$i,output_tokens:$o}}}'
}
cmd() { jq -nc --arg t "$1" '{type:"user",timestamp:$t,message:{content:"<command-name>/codeo:qc</command-name>"}}'; }
# transcript <sid>: a /codeo:qc invocation at 01:00 and one sonnet turn at 02:00 on 2026-01-01.
transcript() {
    { cmd 2026-01-01T01:00:00Z; asst 2026-01-01T02:00:00Z m1 claude-sonnet-5-5 2000 500; } >"$CLAUDE_CONFIG_DIR/projects/p/$1.jsonl"
}
# run_usage <repo> <sid> args...: runs usage.sh from repo; sets uout, uerr, urc.
run_usage() {
    local dir=$1 s=$2
    shift 2
    urc=0
    uout=$(cd "$dir" && CLAUDE_CODE_SESSION_ID=$s bash "$usage_script" "$@" 2>"$scratch_root/usage.err") || urc=$?
    uerr=$(<"$scratch_root/usage.err")
}
nomin() { sed -E "s/^(codeo [^ ]+ · )?[0-9]+m/\\1Nm/" <<<"$1"; } # elapsed minutes tick with the clock
agy_ok='agy 10k in + 0 cached / 982 out (965 thinking, 0m12s, 1 run)'
claude_ok='sonnet-5-5 2k in + 0 cached / 500 out'

ur=$(run_repo)
usid=usage-1
transcript "$usid"
run_usage "$ur" "$usid" qc
base=$uout
assert_eq "baseline exit" 0 "$urc"
assert_eq "baseline has the Claude group, no agy" 1 "$([[ $base == *"$claude_ok" && $base != *agy* ]] && echo 1 || echo 0)"

case_desc=usage_adds_agy_row
record "$ur" "$usid" 2026-01-01T02:30:00Z "" 11.817843635 "$ok_usage"
run_usage "$ur" "$usid" qc
assert_eq "exit" 0 "$urc"
assert_eq "the line ends with the agy group" 1 "$([[ $uout == *" · $claude_ok · $agy_ok" ]] && echo 1 || echo 0)"
assert_eq "the Claude part is unchanged" "$(nomin "$base")" "$(nomin "${uout% · $agy_ok}")"
assert_eq "opens with the version" "$stamp" "${uout:0:${#stamp}}"

case_desc=usage_no_agy_run_identical
for variant in before-since other-session other-repo; do
    vr=$(run_repo)
    case $variant in
    before-since) record "$vr" "$usid" 2026-01-01T00:30:00Z "" 1 "$ok_usage" ;;
    other-session) record "$vr" other-sid 2026-01-01T02:30:00Z "" 1 "$ok_usage" ;;
    other-repo) record "$(run_repo)" "$usid" 2026-01-01T02:30:00Z "" 1 "$ok_usage" ;;
    esac
    run_usage "$vr" "$usid" qc
    assert_eq "$variant: same line as without a record" "$(nomin "$base")" "$(nomin "$uout")"
done

case_desc=usage_two_runs_two_labels
tr=$(run_repo)
record "$tr" "$usid" 2026-01-01T02:10:00Z gemini-4 61.6 '{"input_tokens":1500,"cache_read_tokens":2500,"output_tokens":40,"thinking_tokens":10}'
record "$tr" "$usid" 2026-01-01T02:20:00Z "" 2 '{"input_tokens":5,"output_tokens":1}'
record "$tr" "$usid" 2026-01-01T02:25:00Z "" 3 '{"input_tokens":6,"output_tokens":2}'
run_usage "$tr" "$usid" qc
assert_eq "two agy groups, sorted by label, joined by ·" 1 \
    "$([[ $uout == *" · agy 11 in + 0 cached / 3 out (0 thinking, 0m05s, 2 runs) · agy gemini-4 2k in + 3k cached / 40 out (10 thinking, 1m02s, 1 run)" ]] && echo 1 || echo 0)"

case_desc=usage_offset_ts_reads_like_z
orz=$(run_repo)
orz2=$(run_repo)
record "$orz" "$usid" 2026-01-01T03:30:00+01:00 "" 11.817843635 "$ok_usage"
record "$orz2" "$usid" 2026-01-01T02:30:00Z "" 11.817843635 "$ok_usage"
run_usage "$orz" "$usid" qc
off_line=$uout
assert_eq "offset repo exit" 0 "$urc"
run_usage "$orz2" "$usid" qc
assert_eq "offset repo exit (Z)" 0 "$urc"
assert_eq "offset and Z lines equal" "$(nomin "$uout")" "$(nomin "$off_line")"
assert_eq "line holds the Claude part" 1 "$([[ $off_line == *"$claude_ok"* ]] && echo 1 || echo 0)"
run_usage "$orz" "$usid" qc --agy-only
assert_eq "agy-only exit" 0 "$urc"
assert_eq "agy-only offset" "${stamp}$agy_ok" "$uout"

case_desc=usage_since_not_iso_is_refused
nor=$(run_repo)
for bad in yesterday 2026-01-01 "2026-01-01 01:00:00"; do
    for r in "$orz" "$nor"; do
        run_usage "$r" "$usid" qc --since "$bad"
        assert_eq "[$bad] exit" 1 "$urc"
        assert_eq "[$bad] stdout empty" "" "$uout"
        assert_eq "[$bad] stderr" "usage.sh: --since is not an ISO-8601 time: $bad" "$uerr"
    done
done

case_desc=usage_since_offset_means_the_instant
run_usage "$ur" "$usid" qc --since 2026-01-01T03:00:00+01:00
off_since=$uout
run_usage "$ur" "$usid" qc --since 2026-01-01T02:00:00Z
assert_eq "same instant, same line" "$(nomin "$uout")" "$(nomin "$off_since")"
assert_eq "holds the Claude group" 1 "$([[ $uout == *"$claude_ok"* ]] && echo 1 || echo 0)"

case_desc=usage_unreadable_record_keeps_the_claude_part
ubr=$(run_repo)
record "$ubr" "$usid" 2026-01-01T02:30:00Z "" 11.8 "$ok_usage"
ubf=$(codeo_agy_runs_file "$ubr")
chmod 000 "$ubf"
if [[ -r $ubf ]]; then
    echo skip
else
    run_usage "$ubr" "$usid" qc
    assert_eq "exit" 0 "$urc"
    assert_eq "Claude part only" "$(nomin "$base")" "$(nomin "$uout")"
    assert_eq "warning" "usage.sh: the agy runs could not be read; the agy rows are left out" "$uerr"
fi
chmod 600 "$ubf"

case_desc=usage_elapsed_starts_at_earliest_agy_run
now=$(date +%s)
esid=usage-2
{ cmd "$(iso $((now - 1800)))"; asst "$(iso $((now - 600)))" e1 claude-sonnet-5-5 10 5; } >"$CLAUDE_CONFIG_DIR/projects/p/$esid.jsonl"
er=$(run_repo)
record "$er" "$esid" "$(iso $((now - 1200)))" "" 1 '{"input_tokens":1}'
run_usage "$er" "$esid" qc --since "$(iso $((now - 1800)))"
assert_eq "elapsed counts from the agy run 20 minutes ago" 1 "$([[ $uout == "$stamp"20m\ ·* ]] && echo 1 || echo 0)"

case_desc=usage_agy_without_claude_entries
nsid=usage-3
cmd "$(iso $((now - 1800)))" >"$CLAUDE_CONFIG_DIR/projects/p/$nsid.jsonl"
nr=$(run_repo)
record "$nr" "$nsid" "$(iso $((now - 1200)))" "" 3 '{"input_tokens":1,"output_tokens":2}'
run_usage "$nr" "$nsid" qc
assert_eq "not 'nothing recorded'" 1 "$([[ $uout == "$stamp"20m\ ·\ agy\ 1\ in\ +\ 0\ cached\ /\ 2\ out\ \(0\ thinking,\ 0m03s,\ 1\ run\) ]] && echo 1 || echo 0)"

case_desc=agy_only_prints_only_agy
run_usage "$ur" "$usid" qc --agy-only
assert_eq "ver plus the agy group alone" "${stamp}$agy_ok" "$uout"
run_usage "$tr" "$usid" qc --agy-only
assert_eq "two groups joined" \
    "${stamp}agy 11 in + 0 cached / 3 out (0 thinking, 0m05s, 2 runs) · agy gemini-4 2k in + 3k cached / 40 out (10 thinking, 1m02s, 1 run)" "$uout"

case_desc=agy_only_none
vr=$(run_repo)
run_usage "$vr" "$usid" qc --agy-only
assert_eq "nothing recorded" "${stamp}nothing recorded since 2026-01-01T01:00:00Z" "$uout"

case_desc=agy_only_with_since_either_order
run_usage "$ur" "$usid" qc --agy-only --since 2026-01-01T00:00:00Z
assert_eq "agy-only first" "${stamp}$agy_ok" "$uout"
run_usage "$ur" "$usid" qc --since 2026-01-01T00:00:00Z --agy-only
assert_eq "since first" "${stamp}$agy_ok" "$uout"
run_usage "$ur" "$usid" qc --since 2026-01-01T03:00:00Z --agy-only
assert_eq "since after the run" "${stamp}nothing recorded since 2026-01-01T03:00:00Z" "$uout"

case_desc=usage_argument_errors
run_usage "$ur" "$usid" qc --since
assert_eq "--since without a value fails" 1 "$([[ $urc -ne 0 && $uerr == *"--since needs a timestamp"* ]] && echo 1 || echo 0)"
run_usage "$ur" "$usid" qc --bogus
assert_eq "unknown argument fails" 1 "$([[ $urc -ne 0 && $uerr == *"--bogus"* ]] && echo 1 || echo 0)"
run_usage "$ur" "$usid"
assert_eq "no skill fails" 1 "$([[ $urc -ne 0 && $uerr == *"name the skill"* ]] && echo 1 || echo 0)"

if [[ $failures -gt 0 ]]; then
    echo "$failures failure(s)"
    exit 1
fi
echo "all cases passed"
