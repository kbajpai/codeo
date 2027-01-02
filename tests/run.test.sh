#!/usr/bin/env bash
# Exercises tests/run.sh against a scratch tests/ directory holding one passing and one failing
# stub, so the runner's filter, exit status and success line are checked without running the
# real suite (which would recurse into this file).
#
#   run.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"
unset CODEO_TEST_TIMES CODEO_TEST_PROGRESS CODEO_TEST_TIMEOUT

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# run.sh finds the tests next to itself, so the scratch copy sees only the stubs.
mkdir -p "$scratch/tests"
cp "$repo_root/tests/run.sh" "$scratch/tests/run.sh"
printf '#!/usr/bin/env bash\necho "stub ok"\n' > "$scratch/tests/alpha.test.sh"
printf '#!/usr/bin/env bash\necho "stub boom"\nexit 1\n' > "$scratch/tests/beta.test.sh"
runner="$scratch/tests/run.sh"

fail() { echo "FAIL: $1" >&2; exit 1; }

out=$(bash "$runner" alpha 2>&1) || fail "passing filter should exit 0"
[[ "$out" == *"all cases passed"* ]] || fail "success should print 'all cases passed'"

rc=0
out=$(bash "$runner" beta 2>&1) || rc=$?
[[ "$rc" -ne 0 ]] || fail "failing filter should exit non-zero"
[[ "$out" == *"stub boom"* ]] || fail "a failing file's output should be printed"
[[ "$out" != *"all cases passed"* ]] || fail "failure must not print 'all cases passed'"

rc=0
out=$(bash "$runner" 2>&1) || rc=$?
[[ "$rc" -ne 0 ]] || fail "no filter runs every file, so the failing one should fail the run"

# The suite is hermetic: a CODEO_GOLDEN_DIR in the caller's environment never reaches a test, so
# the replay runs its synthetic directory rather than a project's golden data.
printf '#!/usr/bin/env bash\n[[ -z ${CODEO_GOLDEN_DIR+set} ]] || { echo "golden dir leaked"; exit 1; }\n' > "$scratch/tests/gamma.test.sh"
out=$(CODEO_GOLDEN_DIR=/nowhere bash "$runner" gamma 2>&1) || fail "CODEO_GOLDEN_DIR must be unset for the tests: $out"

# Every other CODEO_* and ANTIGRAVITY_* variable is dropped too (including CODEO_TEST_TIMES,
# CODEO_TEST_PROGRESS and CODEO_TEST_TIMEOUT); only the runner's own CODEO_TEST_JOBS stays.
printf '#!/usr/bin/env bash\nleak=$(compgen -e | grep -E "^(CODEO_|ANTIGRAVITY_)" | grep -v "^CODEO_TEST_JOBS$" || true)\n[[ -z $leak ]] || { echo "leaked: $leak"; exit 1; }\n' > "$scratch/tests/delta.test.sh"
out=$(CODEO_SBX=true CODEO_GATE_MAC_HOST=nowhere.invalid ANTIGRAVITY_AGENT=1 ANTIGRAVITY_CONVERSATION_ID=c1 CODEO_TEST_JOBS=1 CODEO_TEST_TIMES=1 CODEO_TEST_PROGRESS=1 CODEO_TEST_TIMEOUT=30 bash "$runner" delta 2>&1) || fail "host CODEO_*/ANTIGRAVITY_* variables must not reach the tests: $out"

# Caller git config and repo-override variables never reach the tests; GIT_CONFIG_GLOBAL=/dev/null,
# GIT_CONFIG_NOSYSTEM=1, GIT_SSH_COMMAND=false and GIT_TERMINAL_PROMPT=0 are set (#624, #725).
cat > "$scratch/tests/gitiso.test.sh" <<'GITISO'
#!/usr/bin/env bash
[[ "${GIT_CONFIG_GLOBAL:-}" == /dev/null ]] || { echo "GIT_CONFIG_GLOBAL=${GIT_CONFIG_GLOBAL:-unset}"; exit 1; }
[[ "${GIT_CONFIG_NOSYSTEM:-}" == 1 ]] || { echo "GIT_CONFIG_NOSYSTEM=${GIT_CONFIG_NOSYSTEM:-unset}"; exit 1; }
[[ "${GIT_SSH_COMMAND:-}" == false ]] || { echo "GIT_SSH_COMMAND=${GIT_SSH_COMMAND:-unset}"; exit 1; }
[[ "${GIT_TERMINAL_PROMPT:-}" == 0 ]] || { echo "GIT_TERMINAL_PROMPT=${GIT_TERMINAL_PROMPT:-unset}"; exit 1; }
for v in GIT_CONFIG GIT_CONFIG_SYSTEM GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT GIT_CONFIG_KEY_0 GIT_CONFIG_VALUE_0 GIT_DIR GIT_WORK_TREE GIT_AUTHOR_NAME GIT_SSH; do
    [[ -z ${!v+set} ]] || { echo "leaked $v"; exit 1; }
done
GITISO
out=$(GIT_CONFIG=/tmp/x GIT_CONFIG_GLOBAL=/tmp/x GIT_CONFIG_SYSTEM=/tmp/x GIT_CONFIG_NOSYSTEM=0 \
    GIT_CONFIG_PARAMETERS="'core.autocrlf=true'" GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=user.name GIT_CONFIG_VALUE_0=Wrong \
    GIT_DIR=/tmp/x GIT_WORK_TREE=/tmp/x GIT_AUTHOR_NAME=Wrong GIT_SSH=/tmp/badssh GIT_SSH_COMMAND=ssh \
    bash "$runner" gitiso 2>&1) \
    || fail "caller git config variables must not reach the tests: $out"
rm -f "$scratch/tests/gitiso.test.sh"

# Several patterns run the union of the files they select, each file once; one that selects nothing is an error.
printf '#!/usr/bin/env bash\necho one >> "%s"\n' "$scratch/multi-ran" > "$scratch/tests/mone.test.sh"
printf '#!/usr/bin/env bash\necho two >> "%s"\n' "$scratch/multi-ran" > "$scratch/tests/mtwo.test.sh"
rm -f "$scratch/multi-ran"
out=$(bash "$runner" mone mtwo 2>&1) || fail "two matching patterns should exit 0: $out"
[[ "$(sort "$scratch/multi-ran" | tr '\n' ' ')" == "one two " ]] || fail "both patterns' files should run"
rm -f "$scratch/multi-ran"
bash "$runner" mone m >/dev/null 2>&1 || fail "overlapping patterns should exit 0"
[[ "$(wc -l < "$scratch/multi-ran" | tr -d ' ')" == 2 ]] || fail "a file selected by two patterns runs once"
rm -f "$scratch/multi-ran" "$scratch/tests/mone.test.sh" "$scratch/tests/mtwo.test.sh"
got=$(bash "$runner" --list alpha gamma | sort | tr '\n' ' ')
[[ "$got" == "alpha.test.sh gamma.test.sh " ]] || fail "--list with two patterns, got '$got'"
got=$(bash "$runner" --list alpha a | tr '\n' ' ')
[[ "$got" == "alpha.test.sh "* && "$got" != *"alpha.test.sh alpha.test.sh"* ]] || fail "overlapping patterns list a file once, got '$got'"
[[ "$(bash "$runner" --list alpha a | grep -c '^alpha.test.sh$')" == 1 ]] || fail "alpha.test.sh should be listed once"
rc=0
out=$(bash "$runner" alpha nosuch 2>&1) || rc=$?
[[ "$rc" -eq 1 ]] || fail "a pattern that matches nothing among several should exit 1, got $rc"
[[ "$out" == *"nosuch"* ]] || fail "the unmatched pattern should be named, got '$out'"
got1=$(bash "$runner" --shard 1/2 --list alpha gamma | tr '\n' ' ')
got2=$(bash "$runner" --shard 2/2 --list alpha gamma | tr '\n' ' ')
[[ "$got1" == "alpha.test.sh " && "$got2" == "gamma.test.sh " ]] || fail "two patterns are dealt as one union, got '$got1' / '$got2'"

# A pattern starting with ^ matches only names that start with the rest; others stay substrings.
printf '#!/usr/bin/env bash\necho ok\n' > "$scratch/tests/gamma.test.sh"
printf '#!/usr/bin/env bash\necho ok\n' > "$scratch/tests/x-gamma.test.sh"
got=$(bash "$runner" --list '^gamma' | tr '\n' ' ')
[[ "$got" == "gamma.test.sh " ]] || fail "^gamma lists only the file that starts with gamma, got '$got'"
got=$(bash "$runner" --list gamma | sort | tr '\n' ' ')
[[ "$got" == "gamma.test.sh x-gamma.test.sh " ]] || fail "gamma stays a substring, got '$got'"
rc=0
out=$(bash "$runner" --list '^nosuch' 2>&1) || rc=$?
[[ "$rc" -eq 1 && "$out" == *"'^nosuch'"* ]] || fail "an anchored pattern matching nothing exits 1 naming it, got $rc '$out'"
rc=0
out=$(bash "$runner" --list '^amma' 2>&1) || rc=$?
[[ "$rc" -eq 1 ]] || fail "^amma matches no file name start, got $rc"
rm -f "$scratch/tests/gamma.test.sh" "$scratch/tests/x-gamma.test.sh"

# CODEO_TEST_TIMES: opt-in per-file seconds, slowest first, before the success line; never leaks to test files.
printf '#!/usr/bin/env bash\n[[ -z ${CODEO_TEST_TIMES+set} ]] || { echo "CODEO_TEST_TIMES leaked"; exit 1; }\nsleep 1\n' > "$scratch/tests/slowpoke.test.sh"
out=$(CODEO_TEST_TIMES=1 bash "$runner" alpha slowpoke 2>&1) || fail "timed run should exit 0"
[[ "$out" == *"run.sh: slowest files:"* ]] || fail "CODEO_TEST_TIMES prints the slowest-files header, got '$out'"
[[ "$out" =~ [0-9]+s\ slowpoke\.test\.sh ]] || fail "the slow stub is listed with its seconds, got '$out'"
[[ "$out" == *"run.sh: files 2, workers "* && "$out" == *"total file seconds "* ]] || fail "the totals line is printed, got '$out'"
out=$(bash "$runner" alpha slowpoke 2>&1) || fail "untimed run should exit 0"
[[ "$out" != *"slowest files"* && "$out" != *"slowpoke"* && "$out" != *"total file seconds"* ]] || fail "without CODEO_TEST_TIMES nothing is printed, got '$out'"
rm -f "$scratch/tests/slowpoke.test.sh"

# An empty shard with timing on: no unbound variable, exit 0.
rc=0
out=$(CODEO_TEST_TIMES=1 bash "$runner" --shard 2/2 alpha 2>&1) || rc=$?
[[ "$rc" -eq 0 && "$out" != *"unbound"* && "$out" == *"files 0,"* ]] || fail "an empty shard with CODEO_TEST_TIMES exits 0 cleanly, got $rc '$out'"

# Worker count: nproc, else sysctl -n hw.ncpu (macOS has no nproc), else 2. The mirror holds every
# command on PATH except nproc and sysctl; a stub xargs records the number after -P.
# shellcheck disable=SC1091  # the fixture is not followed without -x
source "$repo_root/tests/fixtures/path-without.sh"
mirror=$(path_without "$scratch/mirror" nproc sysctl)
stubs="$scratch/stubs"
mkdir -p "$stubs"
cat > "$stubs/xargs" <<STUB
#!/usr/bin/env bash
args=("\$@")
while [[ \$# -gt 0 ]]; do
  [[ "\$1" == -P ]] && printf '%s\\n' "\$2" > "$scratch/jobs"
  shift
done
exec "$mirror/xargs" "\${args[@]}"
STUB
chmod +x "$stubs/xargs"

# stub_nproc / stub_sysctl <n>: a stub in $stubs printing <n> (sysctl exits 1 for an empty <n>).
stub_nproc() { printf '#!/usr/bin/env bash\necho %s\n' "$1" > "$stubs/nproc"; chmod +x "$stubs/nproc"; }
stub_sysctl() {
    printf '#!/usr/bin/env bash\n[[ "$*" == "-n hw.ncpu" ]] || exit 1\n' > "$stubs/sysctl"
    if [[ -n "$1" ]]; then printf 'echo %s\n' "$1" >> "$stubs/sysctl"; else printf 'exit 1\n' >> "$stubs/sysctl"; fi
    chmod +x "$stubs/sysctl"
}
jobs_for() {
    rm -f "$scratch/jobs" "$stubs/nproc" "$stubs/sysctl"
    [[ -z "$1" ]] || stub_nproc "$1"
    [[ -z "$2" ]] || stub_sysctl "$2"
    shift 2
    env "$@" PATH="$stubs:$mirror" bash "$runner" alpha >/dev/null 2>&1 || return 1
    cat "$scratch/jobs"
}

got=$(jobs_for '' 6 -u CODEO_TEST_JOBS) || fail "no nproc: the run should pass"
[[ "$got" == 6 ]] || fail "no nproc, sysctl 6 should use 6 workers, got '$got'"
got=$(jobs_for '' '' -u CODEO_TEST_JOBS) || fail "no nproc, no sysctl: the run should pass"
[[ "$got" == 2 ]] || fail "no nproc and no sysctl should use 2 workers, got '$got'"
got=$(jobs_for 3 6 -u CODEO_TEST_JOBS) || fail "nproc 3: the run should pass"
[[ "$got" == 3 ]] || fail "nproc should win over sysctl, got '$got'"
got=$(jobs_for 3 6 CODEO_TEST_JOBS=5) || fail "CODEO_TEST_JOBS=5: the run should pass"
[[ "$got" == 5 ]] || fail "CODEO_TEST_JOBS should win over nproc, got '$got'"
got=$(jobs_for 0 '' -u CODEO_TEST_JOBS) || fail "nproc 0: the run should pass"
[[ "$got" == 2 ]] || fail "nproc 0 with sysctl failing should use 2 workers, got '$got'"

# ---- ordering and sharding: a second scratch tests/ whose stubs have chosen sizes and log their name -------
sdir="$scratch/shardtests"
mkdir -p "$sdir/tests"
cp "$repo_root/tests/run.sh" "$sdir/tests/run.sh"
# mkstub <name> <kb>: <name>.test.sh of about <kb> KB that appends its own file name to $RAN_LOG.
mkstub() {
    {
        printf '#!/usr/bin/env bash\nbasename "$0" >> "${RAN_LOG:?}"\n# '
        head -c "$(($2 * 1000))" /dev/zero | tr '\0' x
        printf '\n'
    } > "$sdir/tests/$1.test.sh"
}
mkstub a-small 1
mkstub b-big 30
mkstub c-mid 10
mkstub d-mid 10
# lst <run.sh arguments>: the files run.sh would run, in dispatch order, one per line (nothing is run).
lst() { bash "$sdir/tests/run.sh" --list "$@"; }
joined() { tr '\n' ' '; }

# Size is the fallback weight, so the biggest file comes first and ties go by name.
got=$(lst | joined)
[[ "$got" == "b-big.test.sh c-mid.test.sh d-mid.test.sh a-small.test.sh " ]] || fail "largest-first by size, got '$got'"

# What is dispatched is what --list says, in that order (one worker, so the log is the dispatch order).
RAN_LOG="$scratch/ran-order"
export RAN_LOG
rm -f "$RAN_LOG"
CODEO_TEST_JOBS=1 bash "$sdir/tests/run.sh" >/dev/null 2>&1 || fail "the ordered stubs should pass"
got=$(joined < "$RAN_LOG")
[[ "$got" == "b-big.test.sh c-mid.test.sh d-mid.test.sh a-small.test.sh " ]] || fail "dispatch order, got '$got'"

# A table entry overrides size. A stale name, a comment, a non-integer weight are ignored without a word.
printf 'a-small.test.sh\t99\ngone.test.sh\t5000\nb-big.test.sh\tnotanumber\n# c-mid.test.sh\t500\nnoise without a tab\n' > "$sdir/tests/weights.tsv"
err=$(lst 2>&1 >/dev/null) || fail "a stale weights table must not fail the run"
[[ -z "$err" ]] || fail "a stale weights table must be silent, got '$err'"
got=$(lst | joined)
[[ "$got" == "a-small.test.sh b-big.test.sh c-mid.test.sh d-mid.test.sh " ]] || fail "weights.tsv ordering, got '$got'"
rm -f "$sdir/tests/weights.tsv"
got=$(lst | joined)
[[ "$got" == "b-big.test.sh c-mid.test.sh d-mid.test.sh a-small.test.sh " ]] || fail "no weights.tsv falls back to size, got '$got'"

# The pattern still filters, and a pattern that matches nothing is still an error.
got=$(lst mid | joined)
[[ "$got" == "c-mid.test.sh d-mid.test.sh " ]] || fail "pattern filter with --list, got '$got'"
rc=0
bash "$sdir/tests/run.sh" nothing-matches >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 1 ]] || fail "a pattern that matches nothing should exit 1, got $rc"

# Every shard count: the shards are disjoint and their union is every matching file.
all=$(lst | LC_ALL=C sort)
for n in 1 2 3 4 7 10; do
    union=$(for ((k = 1; k <= n; k++)); do lst --shard "$k/$n"; done | LC_ALL=C sort)
    [[ "$union" == "$all" ]] || fail "shards of $n do not partition the files: got '$(printf '%s' "$union" | joined)'"
done
got=$(lst --shard=2/2 | joined)
[[ "$got" == "$(lst --shard 2/2 | joined)" ]] || fail "--shard=k/N and --shard k/N should agree"

# The deal is greedy by weight (30, 10, 10, 1): bin 1 takes the 30; the others go to the lighter bin.
got=$(lst --shard 1/2 | joined)
[[ "$got" == "b-big.test.sh " ]] || fail "shard 1/2, got '$got'"
got=$(lst --shard 2/2 | joined)
[[ "$got" == "c-mid.test.sh d-mid.test.sh a-small.test.sh " ]] || fail "shard 2/2 keeps the largest-first order, got '$got'"

# A pattern narrows the files first, then they are dealt.
got=$(lst --shard 1/2 mid | joined)
[[ "$got" == "c-mid.test.sh " ]] || fail "shard of a pattern, got '$got'"

# A shard with no file passes and runs nothing; a shard dispatches only its own files.
rm -f "$RAN_LOG"
out=$(bash "$sdir/tests/run.sh" --shard 6/6 2>&1) || fail "an empty shard should exit 0: $out"
[[ "$out" == *"all cases passed"* ]] || fail "an empty shard should print 'all cases passed'"
[[ ! -e "$RAN_LOG" ]] || fail "an empty shard must run nothing"
CODEO_TEST_JOBS=1 bash "$sdir/tests/run.sh" --shard 2/2 >/dev/null 2>&1 || fail "shard 2/2 should pass"
got=$(joined < "$RAN_LOG")
[[ "$got" == "c-mid.test.sh d-mid.test.sh a-small.test.sh " ]] || fail "shard 2/2 dispatch, got '$got'"

# An invalid shard exits 2, says why on stderr and runs nothing.
for bad in 0/4 5/4 a/b 1/0 1 '' 1/ /4 -1/4 1/2/3; do
    rm -f "$RAN_LOG"
    rc=0
    err=$(bash "$sdir/tests/run.sh" --shard "$bad" 2>&1 >/dev/null) || rc=$?
    [[ "$rc" -eq 2 ]] || fail "--shard '$bad' should exit 2, got $rc"
    [[ "$err" == *"--shard"* ]] || fail "--shard '$bad' should say what is wrong, got '$err'"
    [[ ! -e "$RAN_LOG" ]] || fail "--shard '$bad' must run nothing"
done
rc=0
bash "$sdir/tests/run.sh" --shard >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || fail "--shard with no value should exit 2, got $rc"

# The real tree: six shards partition every tests/*.test.sh, and none is empty. Nothing runs (--list).
real_all=$(bash "$repo_root/tests/run.sh" --list | LC_ALL=C sort)
real_files=$(cd "$repo_root/tests" && for f in *.test.sh; do printf '%s\n' "$f"; done | LC_ALL=C sort)
[[ "$real_all" == "$real_files" ]] || fail "--list should name every test file"
union=''
for k in 1 2 3 4 5 6; do
    part=$(bash "$repo_root/tests/run.sh" --shard "$k/6" --list)
    [[ -n "$part" ]] || fail "real shard $k/6 is empty"
    union=$(printf '%s\n%s\n' "$union" "$part")
done
union=$(printf '%s\n' "$union" | sed '/^$/d' | LC_ALL=C sort)
[[ "$union" == "$real_files" ]] || fail "the six real shards are not a partition of tests/*.test.sh"

# CODEO_TEST_PROGRESS=1: opt-in per-file progress lines (ok and FAIL), hermetic (never leaks to test files),
# and default output unchanged without it.
printf '#!/usr/bin/env bash\n[[ -z ${CODEO_TEST_PROGRESS+set} ]] || { echo "CODEO_TEST_PROGRESS leaked"; exit 1; }\necho ok\n' > "$scratch/tests/prog_ok.test.sh"
out=$(CODEO_TEST_PROGRESS=1 bash "$runner" alpha prog_ok 2>&1) || fail "progress passing run should exit 0: $out"
[[ "$out" =~ \[1/2\]\ (alpha|prog_ok)\.test\.sh\ ok\ \([0-9]+s\) ]] || fail "missing [1/2] progress line: $out"
[[ "$out" =~ \[2/2\]\ (alpha|prog_ok)\.test\.sh\ ok\ \([0-9]+s\) ]] || fail "missing [2/2] progress line: $out"
rc=0
out=$(CODEO_TEST_PROGRESS=1 bash "$runner" alpha beta 2>&1) || rc=$?
[[ "$rc" -ne 0 ]] || fail "progress failing run should exit non-zero"
[[ "$out" =~ \[[12]/2\]\ beta\.test\.sh\ FAIL\ \([0-9]+s\) ]] || fail "missing FAIL progress line: $out"
[[ "$out" =~ \[[12]/2\]\ alpha\.test\.sh\ ok\ \([0-9]+s\) ]] || fail "missing ok progress line beside FAIL: $out"
out=$(bash "$runner" alpha prog_ok 2>&1) || fail "default run should exit 0: $out"
[[ "$out" != *"[1/2]"* && "$out" != *"[2/2]"* ]] || fail "without CODEO_TEST_PROGRESS no progress line should print: $out"
rm -f "$scratch/tests/prog_ok.test.sh"

# CODEO_TEST_TIMEOUT: per-file timeout kills hung tests (and their child processes), names them with a timeout
# diagnostic, exits non-zero, never leaks into test files, rejects invalid values (exit 2), and works without
# timeout/gtimeout on PATH (#725).
printf '#!/usr/bin/env bash\n[[ -z ${CODEO_TEST_TIMEOUT+set} ]] || { echo "CODEO_TEST_TIMEOUT leaked"; exit 1; }\necho ok\n' > "$scratch/tests/tmo_ok.test.sh"
out=$(CODEO_TEST_TIMEOUT=30 bash "$runner" tmo_ok 2>&1) || fail "CODEO_TEST_TIMEOUT must not leak into passing tests: $out"
rm -f "$scratch/tests/tmo_ok.test.sh"

for bad_tmo in 0 -5 abc; do
    rc=0
    err=$(CODEO_TEST_TIMEOUT="$bad_tmo" bash "$runner" alpha 2>&1 >/dev/null) || rc=$?
    [[ "$rc" -eq 2 ]] || fail "CODEO_TEST_TIMEOUT='$bad_tmo' should exit 2, got $rc"
    [[ "$err" == *"CODEO_TEST_TIMEOUT"* ]] || fail "CODEO_TEST_TIMEOUT='$bad_tmo' should name the variable, got '$err'"
done

# shellcheck disable=SC1091  # the fixture is not followed without -x
source "$repo_root/tests/fixtures/sleep-ledger.sh"
tmo_sleep_bin="$scratch/tmo-sleep-bin"
tmo_ledger="$scratch/tmo-sleep.ledger"
sleep_ledger_install "$tmo_sleep_bin" "$tmo_ledger"
cat > "$scratch/tests/hang.test.sh" <<'HANG'
#!/usr/bin/env bash
echo "about to hang"
sleep 60 &
wait
HANG
t0=$(date +%s)
rc=0
out=$(PATH="$tmo_sleep_bin:$PATH" CODEO_TEST_TIMEOUT=2 CODEO_TEST_PROGRESS=1 bash "$runner" hang 2>&1) || rc=$?
elapsed=$(( $(date +%s) - t0 ))
[[ "$rc" -ne 0 ]] || fail "timed-out test should exit non-zero"
(( elapsed < 15 )) || fail "timed-out test took ${elapsed}s (expected near 2s): $out"
[[ "$out" == *"=== FAIL: hang.test.sh"* ]] || fail "timed-out test should appear under FAIL header: $out"
[[ "$out" == *"timed out after 2s"* ]] || fail "timed-out test should print timeout diagnostic: $out"
[[ "$out" == *"failed: hang.test.sh"* ]] || fail "timed-out test should appear in failed summary: $out"
[[ "$out" =~ \[1/1\]\ hang\.test\.sh\ FAIL\ \([0-9]+s\) ]] || fail "timed-out test should keep FAIL progress format: $out"
sleep 1
left=$(sleep_ledger_left "$tmo_ledger")
[[ "$left" -eq 0 ]] || fail "timed-out test left $left sleep process(es) behind"

# Same timeout behavior without timeout or gtimeout on PATH (pure-bash watchdog fallback).
: > "$tmo_ledger"
nobin_tmo=$(path_without "$scratch/no-timeouts-run" timeout gtimeout)
t0=$(date +%s)
rc=0
out=$(PATH="$tmo_sleep_bin:$nobin_tmo" CODEO_TEST_TIMEOUT=2 bash "$runner" hang 2>&1) || rc=$?
elapsed=$(( $(date +%s) - t0 ))
[[ "$rc" -ne 0 ]] || fail "timed-out test without timeout binary should exit non-zero"
(( elapsed < 15 )) || fail "timed-out test without timeout binary took ${elapsed}s: $out"
[[ "$out" == *"timed out after 2s"* ]] || fail "timed-out test without timeout binary missing diagnostic: $out"
sleep 1
left=$(sleep_ledger_left "$tmo_ledger")
[[ "$left" -eq 0 ]] || fail "timed-out test without timeout binary left $left sleep process(es) behind"
rm -f "$scratch/tests/hang.test.sh"

echo "all cases passed"
