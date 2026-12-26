#!/usr/bin/env bash
# Guards the split of tests/codeo-command.test.sh (issue #409): every t_* function of a tests/codeo-command*.test.sh file is
# listed in the cases=( ... ) array of its own file and in no other, every file sources the helper library and does not
# define the library's cm_setup or cm_run itself, the six expected files exist, and no file lists an empty array. Four
# cases, each a function named in the final cases=( ... ) array.
#
#   bash tests/codeo-command-cases.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

failures=0
current=""

expected_files=(codeo-command.test.sh codeo-command-rm.test.sh codeo-command-check.test.sh codeo-command-go-done-serve.test.sh codeo-command-update.test.sh codeo-command-update-2.test.sh)

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

# case_files: the split files, one path per line; this guard matches the glob and is skipped.
case_files() {
    local f
    for f in "$repo"/tests/codeo-command*.test.sh; do
        [[ "$f" != "$repo/tests/codeo-command-cases.test.sh" ]] || continue
        printf '%s\n' "$f"
    done
}

# defined_names <file>: the names of its top-level t_* functions.
defined_names() {
    sed -n 's/^\(t_[A-Za-z0-9_]*\)() .*/\1/p' "$1"
}

# listed_names <file>: the t_* names inside its cases=( ... ) array.
listed_names() {
    sed -n '/^cases=($/,/^)$/p' "$1" | sed -n 's/^[[:space:]]*\(t_[A-Za-z0-9_]*\)[[:space:]]*$/\1/p'
}

t_the_six_files_exist() {
    local f
    for f in "${expected_files[@]}"; do
        [[ -f "$repo/tests/$f" ]] || fail "tests/$f is missing"
    done
}

t_no_file_lists_an_empty_array() {
    local f n=0
    while IFS= read -r f; do
        n=$((n + 1))
        [[ -n "$(listed_names "$f")" ]] || fail "${f##*/}: its cases=( ... ) array is empty or missing"
    done < <(case_files)
    ((n > 0)) || fail "no tests/codeo-command*.test.sh file found"
}

t_every_case_is_listed_once() {
    local f name all_listed="" dup
    local -a defined listed
    while IFS= read -r f; do
        mapfile -t defined < <(defined_names "$f")
        mapfile -t listed < <(listed_names "$f")
        for name in ${defined[@]+"${defined[@]}"}; do
            [[ " ${listed[*]-} " == *" $name "* ]] || fail "${f##*/}: $name is defined but not in its cases array"
        done
        for name in ${listed[@]+"${listed[@]}"}; do
            [[ " ${defined[*]-} " == *" $name "* ]] || fail "${f##*/}: $name is listed but not defined in the file"
            all_listed+="$name"$'\n'
        done
    done < <(case_files)
    dup=$(printf '%s' "$all_listed" | sort | uniq -d)
    [[ -z "$dup" ]] || fail "listed more than once: $(printf '%s' "$dup" | tr '\n' ' ')"
}

t_every_file_sources_the_library_and_leaves_its_helpers_there() {
    local f
    while IFS= read -r f; do
        grep -q 'source .*codeo-command-lib\.sh' "$f" || fail "${f##*/}: does not source tests/fixtures/codeo-command-lib.sh"
        ! grep -q '^cm_setup()' "$f" || fail "${f##*/}: sources the library and defines cm_setup"
        ! grep -q '^cm_run()' "$f" || fail "${f##*/}: sources the library and defines cm_run"
    done < <(case_files)
}

cases=(
    t_the_six_files_exist
    t_no_file_lists_an_empty_array
    t_every_case_is_listed_once
    t_every_file_sources_the_library_and_leaves_its_helpers_there
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
