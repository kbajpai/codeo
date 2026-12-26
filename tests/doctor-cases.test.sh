#!/usr/bin/env bash
# Guards the split of tests/doctor.test.sh into doctor.test.sh, doctor-2.test.sh and doctor-3.test.sh (issue #421):
# every top-level function of a doctor part is a case listed in the cases=( ... ) array of its own file or a helper
# declared in its helpers=( ... ) array, no case is listed twice across the parts, and every part sources
# tests/fixtures/doctor-lib.sh and does not define the library's fail, run or sync_origin itself. A function that is
# defined but listed nowhere would run nowhere and pass silently; this fails on it.
# Four cases, each a function named in the final cases=( ... ) array.
#
#   bash tests/doctor-cases.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

failures=0
current=""

parts=(doctor.test.sh doctor-2.test.sh doctor-3.test.sh)

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

# defined_names <file>: the names of its top-level functions.
defined_names() {
    sed -n 's/^\([A-Za-z_][A-Za-z0-9_]*\)() .*/\1/p' "$1"
}

# array_names <file> <array>: the names inside its <array>=( ... ) block, one per line.
array_names() {
    sed -n "/^$2=(\$/,/^)\$/p" "$1" | sed -n 's/^[[:space:]]*\([A-Za-z_][A-Za-z0-9_]*\)[[:space:]]*$/\1/p'
}

the_three_parts_exist() {
    local f
    for f in "${parts[@]}"; do
        [[ -f "$repo/tests/$f" ]] || fail "tests/$f is missing"
    done
}

every_function_is_a_case_or_a_declared_helper() {
    local f name
    local -a defined cases_listed helpers_listed
    for f in "${parts[@]}"; do
        [[ -f "$repo/tests/$f" ]] || continue
        mapfile -t defined < <(defined_names "$repo/tests/$f")
        mapfile -t cases_listed < <(array_names "$repo/tests/$f" cases)
        mapfile -t helpers_listed < <(array_names "$repo/tests/$f" helpers)
        for name in ${defined[@]+"${defined[@]}"}; do
            [[ " ${cases_listed[*]-} ${helpers_listed[*]-} " == *" $name "* ]] || fail "$f: $name is defined but in neither its cases nor its helpers array"
        done
        for name in ${cases_listed[@]+"${cases_listed[@]}"} ${helpers_listed[@]+"${helpers_listed[@]}"}; do
            [[ " ${defined[*]-} " == *" $name "* ]] || fail "$f: $name is listed but not defined in the file"
        done
    done
}

every_case_is_listed_once() {
    local f all_listed="" dup
    for f in "${parts[@]}"; do
        [[ -f "$repo/tests/$f" ]] || continue
        all_listed+="$(array_names "$repo/tests/$f" cases)"$'\n'
    done
    dup=$(printf '%s' "$all_listed" | sort | uniq -d)
    [[ -z "$dup" ]] || fail "listed more than once: $(printf '%s' "$dup" | tr '\n' ' ')"
}

every_part_sources_the_library() {
    local f name
    for f in "${parts[@]}"; do
        [[ -f "$repo/tests/$f" ]] || continue
        grep -q 'source .*doctor-lib\.sh' "$repo/tests/$f" || fail "$f: does not source tests/fixtures/doctor-lib.sh"
        for name in fail run sync_origin; do
            ! grep -q "^$name()" "$repo/tests/$f" || fail "$f: sources the library and defines $name"
        done
    done
}

cases=(
    the_three_parts_exist
    every_function_is_a_case_or_a_declared_helper
    every_case_is_listed_once
    every_part_sources_the_library
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
