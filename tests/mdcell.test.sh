#!/usr/bin/env bash
# Exercises lib/mdcell.sh: codeo_md_cell escapes a value for a Markdown table cell (backslash, pipe, line breaks).
#
#   mdcell.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
lib=$repo/lib/mdcell.sh

failures=0
current=
fail() { echo "FAIL $current: $*"; failures=$((failures + 1)); }

if [[ -f $lib ]]; then
    # shellcheck source=../lib/mdcell.sh
    source "$lib"
else
    fail "lib/mdcell.sh is missing"
    echo "$failures failure(s)"
    exit 1
fi

expect() {
    local got
    got=$(codeo_md_cell "$1")
    [[ $got == "$2" ]] || fail "codeo_md_cell [$1] gave [$got], wanted [$2]"
}

plain_text_is_unchanged() { expect 'plain text' 'plain text'; }
pipe_is_escaped() { expect 'a|b' 'a\|b'; }
backslash_is_doubled() { expect 'a\b' 'a\\b'; }
backslash_then_pipe_escapes_both() { expect 'a\|b' 'a\\\|b'; }
newline_becomes_a_space() { expect $'a\nb' 'a b'; }
crlf_becomes_two_spaces() { expect $'a\r\nb' 'a  b'; }
empty_stays_empty() { expect '' ''; }
sourcing_prints_nothing() {
    local out
    out=$(bash -c 'source "$1"' _ "$lib" 2>&1)
    [[ -z $out ]] || fail "sourcing printed: $out"
}

cases=(plain_text_is_unchanged pipe_is_escaped backslash_is_doubled backslash_then_pipe_escapes_both
    newline_becomes_a_space crlf_becomes_two_spaces empty_stays_empty sourcing_prints_nothing)
for current in "${cases[@]}"; do "$current"; done

if ((failures)); then echo "$failures failure(s)"; exit 1; fi
echo "all cases passed"
