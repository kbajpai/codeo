#!/usr/bin/env bash
# Sourced by tests that must count the sleeps their own run started, not every sleep on the machine:
# tests/run.sh runs test files in parallel, so a count of all `sleep`s sees the other files' (#338).
#
#   sleep_ledger_install <bin-dir> <ledger>
#       Creates <bin-dir>/sleep, which appends its pid to <ledger> and then execs the real sleep (the
#       one `command -v sleep` finds now) with the same arguments, so the pid stays the sleep's own.
#       Run the script under test with PATH="<bin-dir>:…", the stub's directory first. Creates <bin-dir>
#       and an empty <ledger>. Returns 1 with one line on stderr, installing nothing, when no sleep is
#       found or the one found is <bin-dir>/sleep (the stub would exec itself).
#   sleep_ledger_left <ledger>
#       Prints how many pids in <ledger> are alive and run a command whose first word has the
#       basename sleep (a recycled pid is not counted). Prints 0 for an absent or empty ledger.
#       A sleep between writing its pid and its exec reads as bash, so it is not counted; that window is
#       microseconds, which a straggler that lives for seconds does not fall in.
sleep_ledger_install() {
    local bin=$1 ledger=$2 real
    real=$(command -v sleep) || {
        echo "sleep_ledger_install: no sleep found" >&2
        return 1
    }
    if [[ "$real" == "$bin/sleep" ]]; then
        echo "sleep_ledger_install: the sleep found is $bin/sleep itself" >&2
        return 1
    fi
    mkdir -p "$bin"
    : >"$ledger"
    printf '#!/bin/bash\necho "$$" >>%q\nexec %q "$@"\n' "$ledger" "$real" >"$bin/sleep"
    chmod +x "$bin/sleep"
}

sleep_ledger_left() {
    local ledger=$1 pid args first n=0
    if [[ -f "$ledger" ]]; then
        while read -r pid; do
            [[ -n "$pid" ]] || continue
            args=$(ps -o args= -p "$pid" 2>/dev/null) || continue
            first=${args#"${args%%[![:space:]]*}"}
            first=${first%%[[:space:]]*}
            [[ "${first##*/}" == sleep ]] && n=$((n + 1))
        done <"$ledger"
    fi
    echo "$n"
}
