#!/usr/bin/env bash
# Tests lib/time.sh, the jq-based replacement for GNU `date -u -d`. Each case is a function named in the final
# cases=( ... ) array; add a case by writing a function and listing it.
#
#   bash tests/portable-time.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../lib/time.sh
source "$repo/lib/time.sh"
# shellcheck source=portable-helpers.sh
source "$repo/tests/portable-helpers.sh"

failures=0
current=""

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

# expect_out <expected> <function> [args...]: the function succeeds and prints exactly <expected>.
expect_out() {
    local want=$1 out rc=0
    shift
    out=$("$@" 2>&1) || rc=$?
    [[ "$rc" == 0 ]] || fail "$* returned $rc: $out"
    [[ "$out" == "$want" ]] || fail "$* printed '$out', want '$want'"
}

# expect_refused <function> [args...]: the function fails and prints nothing to stdout or stderr.
expect_refused() {
    local out rc=0
    out=$("$@" 2>&1) || rc=$?
    [[ "$rc" != 0 ]] || fail "$* succeeded: $out"
    [[ -z "$out" ]] || fail "$* printed '$out'"
}

t_epoch_of_iso() {
    expect_out 1797033600 time_epoch_of_iso 2026-12-12T00:00:00Z
    expect_out 0 time_epoch_of_iso 1970-01-01T00:00:00Z
}

t_epoch_of_iso_rejects_impossible_times() {
    local bad
    for bad in 2026-02-30T00:00:00Z 2026-12-12T23:59:60Z 2026-13-01T00:00:00Z 2026-12-12T24:00:00Z 2025-02-29T00:00:00Z 2026-04-31T00:00:00Z 2026-00-10T00:00:00Z; do
        expect_refused time_epoch_of_iso "$bad"
    done
    expect_out 1709208000 time_epoch_of_iso 2024-02-29T12:00:00Z
    expect_out 1797076799 time_epoch_of_iso 2026-12-12T11:59:59Z
}

t_epoch_of_iso_rejects_bad_shape() {
    local bad
    for bad in '' 2026-12-12 '2026-12-12 00:00:00' 2026-12-12T00:00:00 'x' '2026-12-12T00:00:00Z; id'; do
        expect_refused time_epoch_of_iso "$bad"
    done
}

t_epoch_of_iso_bad_shape_does_not_call_jq() {
    local d out rc=0
    d=$(mktemp -d)
    printf '#!/bin/sh\ntouch "%s/called"\n' "$d" >"$d/jq"
    chmod +x "$d/jq"
    out=$(PATH="$d:$PATH" time_epoch_of_iso 'not a time' 2>&1) || rc=$?
    [[ "$rc" != 0 ]] || fail "succeeded"
    [[ -z "$out" ]] || fail "printed '$out'"
    [[ ! -e "$d/called" ]] || fail "jq was called"
    rm -rf "$d"
}

t_iso_of_epoch() {
    expect_out 2026-12-12T00:00:00Z time_iso_of_epoch 1797033600
    expect_out 1970-01-01T00:00:00Z time_iso_of_epoch 0
    expect_refused time_iso_of_epoch ''
    expect_refused time_iso_of_epoch abc
    expect_out 1969-12-31T00:00:00Z time_iso_of_epoch -86400
    expect_refused time_iso_of_epoch 1.5
}

t_epoch_of_date() {
    expect_out 1797033600 time_epoch_of_date 2026-12-12
    expect_out 1709164800 time_epoch_of_date 2024-02-29
}

t_epoch_of_date_rejects_invalid() {
    local bad
    for bad in 2026-02-30 2026-13-01 2026-1-1 '' 12/12/2026 2026-02-30T00:00:00Z 2026-12-12T00:00:00Z 2026-00-10 2025-02-29; do
        expect_refused time_epoch_of_date "$bad"
    done
}

t_negative_epochs() {
    expect_out -86400 time_epoch_of_date 1969-12-31
    time_valid_date 1969-12-31 || fail "time_valid_date 1969-12-31 refused"
    expect_out -60 time_epoch_of_iso 1969-12-31T23:59:00Z
    # jq 1.8 cannot read the last two seconds before 1970 (epochs -2 and -1): refused, harmlessly.
}

t_valid_date() {
    local good bad
    for good in 2024-02-29 2026-12-12; do
        time_valid_date "$good" || fail "time_valid_date $good refused"
    done
    for bad in 2026-02-30 2026-13-01 2026-1-1 '' 12/12/2026 2026-02-30T00:00:00Z; do
        expect_refused time_valid_date "$bad"
    done
    expect_out '' time_valid_date 2026-12-12
}

t_no_date_call() {
    if grep -qE '(^|[^[:alnum:]_])date([^[:alnum:]_]|$)' <(grep -v '^[[:space:]]*#' "$repo/lib/time.sh"); then
        fail "lib/time.sh calls date"
    fi
}

t_sha256_text() {
    local f
    expect_out ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad sha256_text abc
    f=$(mktemp)
    printf 'abc' > "$f"
    expect_out "$(sha256_of "$f")" sha256_text abc
    # a trailing newline in the argument is part of the input
    printf 'abc\n' > "$f"
    expect_out "$(sha256_of "$f")" sha256_text $'abc\n'
    rm -f "$f"
}

cases=(
    t_epoch_of_iso
    t_epoch_of_iso_rejects_impossible_times
    t_epoch_of_iso_rejects_bad_shape
    t_epoch_of_iso_bad_shape_does_not_call_jq
    t_iso_of_epoch
    t_epoch_of_date
    t_epoch_of_date_rejects_invalid
    t_negative_epochs
    t_valid_date
    t_no_date_call
    t_sha256_text
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
