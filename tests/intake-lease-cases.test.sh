#!/usr/bin/env bash
# Guards the split of tests/intake-lease.test.sh into intake-lease.test.sh and intake-lease-steal.test.sh (issue #421):
# no case_desc= literal is in two parts, every part sources tests/fixtures/intake-lease-lib.sh, and no part
# defines a function the library already defines. A case text repeated in two parts would mean a case copied
# rather than moved; this fails on it.
# Four cases, each a function named in the final cases=( ... ) array.
#
#   bash tests/intake-lease-cases.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
lib="$repo/tests/fixtures/intake-lease-lib.sh"

failures=0
current=""

# Both parts of the split; add a part here when a new intake-lease-*.test.sh file is created.
parts=(intake-lease.test.sh intake-lease-steal.test.sh)

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

the_parts_exist() {
    local f
    [[ -f "$lib" ]] || fail "tests/fixtures/intake-lease-lib.sh is missing"
    for f in "${parts[@]}"; do
        [[ -f "$repo/tests/$f" ]] || fail "tests/$f is missing"
    done
}

no_case_desc_is_in_two_parts() {
    local f all="" dup
    for f in "${parts[@]}"; do
        [[ -f "$repo/tests/$f" ]] || continue
        # A repeat inside one part is allowed: collapse each part's literals before comparing across parts.
        all+="$(grep -E '^[[:space:]]*case_desc=' "$repo/tests/$f" | sort -u)"$'\n'
    done
    dup=$(printf '%s' "$all" | sort | uniq -d)
    [[ -z "$dup" ]] || fail "case text in two parts: $(printf '%s' "$dup" | tr '\n' '|')"
}

every_part_sources_the_library() {
    local f
    for f in "${parts[@]}"; do
        [[ -f "$repo/tests/$f" ]] || continue
        grep -q 'source .*intake-lease-lib\.sh' "$repo/tests/$f" || fail "$f: does not source tests/fixtures/intake-lease-lib.sh"
    done
}

no_part_redefines_a_library_function() {
    local f name
    [[ -f "$lib" ]] || return 0
    while IFS= read -r name; do
        for f in "${parts[@]}"; do
            [[ -f "$repo/tests/$f" ]] || continue
            ! grep -q "^$name() " "$repo/tests/$f" || fail "$f: defines $name, which the library defines"
        done
    done < <(sed -n 's/^\([A-Za-z_][A-Za-z0-9_]*\)() .*/\1/p' "$lib")
}

cases=(
    the_parts_exist
    no_case_desc_is_in_two_parts
    every_part_sources_the_library
    no_part_redefines_a_library_function
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
