#!/usr/bin/env bash
# Guards tests/fixtures/sleep-ledger.sh: a stub sleep that records the pid of every sleep a test run
# started, and a count of those still alive, so a "no stragglers" check counts what its own run started
# and not the machine's other sleeps (#338). Each case is a function named in the final cases=( ... )
# array. Decoy sleeps the cases start are killed and waited for when the test exits.
#
#   bash tests/sleep-ledger.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

failures=0
current=""
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

started=()
scratch=$(mktemp -d)
cleanup() {
    local p
    for p in ${started[@]+"${started[@]}"}; do
        kill "$p" 2>/dev/null || true
        wait "$p" 2>/dev/null || true
    done
    rm -rf "$scratch"
}
trap cleanup EXIT

# shellcheck source=fixtures/sleep-ledger.sh
source "$repo/tests/fixtures/sleep-ledger.sh"
sleep_ledger_install "$scratch/bin" "$scratch/ledger"

# expect_left <ledger> <want>: fail unless sleep_ledger_left prints <want>.
expect_left() {
    local got
    got=$(sleep_ledger_left "$1")
    [[ "$got" == "$2" ]] || fail "sleep_ledger_left printed '$got', want '$2'"
}

# stop <pid>: kill and reap a sleep the case started.
stop() {
    kill "$1" 2>/dev/null || true
    wait "$1" 2>/dev/null || true
}

# command_of <pid>: print the basename of the first word of the pid's command line ("" when gone).
command_of() {
    local args first
    args=$(ps -o args= -p "$1" 2>/dev/null) || args=""
    first=${args#"${args%%[![:space:]]*}"}
    first=${first%%[[:space:]]*}
    echo "${first##*/}"
}

# await_exec <pid>: wait (up to 5s) until the stub has appended its pid to the ledger and exec'd the
# real sleep (the command's first word is sleep, not the stub's bash).
await_exec() {
    local i
    for ((i = 0; i < 100; i++)); do
        if grep -qx "$1" "$scratch/ledger" && [[ "$(command_of "$1")" == sleep ]]; then
            return 0
        fi
        sleep 0.05
    done
    fail "pid $1 never became a sleep listed in the ledger"
}

t_a_sleep_it_did_not_start_is_not_counted() {
    sleep 59 &
    started+=("$!")
    sleep 1 &
    started+=("$!")
    expect_left "$scratch/ledger" 0
}

t_a_sleep_started_through_the_stub_is_counted() {
    PATH="$scratch/bin:$PATH" sleep 30 &
    local p=$!
    started+=("$p")
    await_exec "$p"
    expect_left "$scratch/ledger" 1
    stop "$p"
    expect_left "$scratch/ledger" 0
}

t_a_finished_sleep_is_not_counted() {
    PATH="$scratch/bin:$PATH" sleep 1
    expect_left "$scratch/ledger" 0
}

t_a_recycled_pid_is_not_counted() {
    local ledger="$scratch/recycled"
    echo "$$" >"$ledger"
    expect_left "$ledger" 0
}

t_the_stub_keeps_the_pid_of_the_sleep() {
    PATH="$scratch/bin:$PATH" sleep 30 &
    local p=$!
    started+=("$p")
    await_exec "$p"
    local args
    args=$(ps -o args= -p "$p" 2>/dev/null) || args=""
    [[ "$(command_of "$p")" == sleep ]] || fail "pid $p runs '$args', want a command whose first word is sleep"
    grep -qx "$p" "$scratch/ledger" || fail "ledger does not hold $p"
    [[ "$args" == *"sleep 30" ]] || fail "pid $p runs '$args', want a command ending in 'sleep 30'"
    stop "$p"
}

t_install_refuses_to_exec_itself() {
    local before after rc=0
    before=$(cat "$scratch/bin/sleep")
    PATH="$scratch/bin:$PATH" sleep_ledger_install "$scratch/bin" "$scratch/l2" 2>/dev/null || rc=$?
    after=$(cat "$scratch/bin/sleep")
    [[ "$rc" == 1 ]] || fail "install returned $rc, want 1"
    [[ "$before" == "$after" ]] || fail "install rewrote the stub"
}

t_an_absent_ledger_counts_zero() {
    expect_left "$scratch/none" 0
}

cases=(
    t_a_sleep_it_did_not_start_is_not_counted
    t_a_sleep_started_through_the_stub_is_counted
    t_a_finished_sleep_is_not_counted
    t_a_recycled_pid_is_not_counted
    t_the_stub_keeps_the_pid_of_the_sleep
    t_install_refuses_to_exec_itself
    t_an_absent_ledger_counts_zero
)
for current in "${cases[@]}"; do
    "$current"
done
if ((failures > 0)); then exit 1; fi
echo "all cases passed"
