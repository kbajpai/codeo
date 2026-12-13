#!/usr/bin/env bash
# Sourced by tests/gnu-free-<suite>.test.sh (not run by tests/run.sh: the name is not *.test.sh).
#
#   gnu_free_run <suite> [VAR=value ...]
#
# Runs tests/<suite>.test.sh with a `date` and a `sed` that refuse the GNU flags and with sha256sum hidden
# (make_bsd_stubs in tests/portable-helpers.sh), the BSD-style check issue #365 added and issue #408 moved out
# of tests/gnu-free.test.sh's serial loop. Any VAR=value is set for that run. Prints "all cases passed" and
# returns 0 when the suite does; otherwise prints one FAIL line and returns 1.
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=tests/portable-helpers.sh
source "$repo/tests/portable-helpers.sh"

gnu_free_run() {
    local name=$1 stubs rc=0 out
    shift
    stubs=$(mktemp -d)
    make_bsd_stubs "$stubs"
    out=$(cd "$repo" && env "$@" PATH="$(bsd_path "$stubs")" "$(command -v bash)" "tests/$name.test.sh" 2>&1) || rc=$?
    rm -rf "$stubs"
    if ((rc != 0)); then
        printf 'FAIL tests/%s.test.sh exited %s under BSD-style tools: %s\n' "$name" "$rc" \
            "$(printf '%s\n' "$out" | grep -m1 -E 'FAIL|illegal|not found' || printf '%s\n' "$out" | tail -n 1)"
        return 1
    fi
    echo "all cases passed"
}
