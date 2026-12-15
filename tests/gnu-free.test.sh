#!/usr/bin/env bash
# Guards the portability of the core scripts and release tooling (issue #365): no GNU-only `date -d`, `sed -i`,
# `sed ...//I` or bare `sha256sum`. Two cases, each a function named in the final cases=( ... ) array:
# a scan of the scripts and their tests for the GNU forms, and a check that each covered suite has its
# tests/gnu-free-<suite>.test.sh wrapper. The wrappers run the suites under a `date` and a `sed` that refuse
# the GNU flags and with sha256sum hidden (tests/gnu-free-run.sh); tests/run.sh schedules them as files (#408).
#
#   bash tests/gnu-free.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

failures=0
current=""

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

# GNU-only forms: date -d/-ud/--date, sed -i and clusters such as -Ei/-ri, --in-place. A line with the text
# "gnu-free: ok" (as a trailing comment) is exempt in every file. The tests listed in macos_tests run on the
# macOS job (issue #427): they are scanned with the same pattern, and a pipeline use of sha256sum
# (`sha256sum |` or `| sha256sum`) is a hit there too; a tool-name list such as `... shasum sha256sum; do` is not.
gnu_re='date +(-[a-zA-Z]+ +)*(-[a-zA-Z]*d|--date)|sed +(-[a-zA-Z]+ +)*(-[a-zA-Z]*i|--in-place)'
scripts=(scripts/inflight.sh scripts/intake.sh scripts/qc-verdict.sh scripts/dossier-check.sh tools/release.sh)
covered=(inflight intake-lease qc-verdict dossier-check release)
macos_tests=(cmd-mode serve serve-portable)
sha_pipe_re='sha256sum[[:space:]]*\||\|[[:space:]]*sha256sum'

# scan_for_gnu_forms: comments and blank lines are dropped; each hit is named by file and line.
scan_for_gnu_forms() {
    local f n line
    for f in "${scripts[@]}"; do
        while IFS= read -r line; do
            n=${line%%:*}
            [[ $line =~ ^[0-9]+:[[:space:]]*(#|$) ]] && continue
            [[ $line == *'gnu-free: ok'* ]] && continue
            if [[ $line =~ $gnu_re|//I ]]; then
                fail "$f:$n holds a GNU-only form: ${line#*:}"
            elif [[ $line == *sha256sum* ]]; then
                fail "$f:$n uses sha256sum: ${line#*:}"
            fi
        done < <(grep -n '' "$repo/$f")
    done
    for f in "${covered[@]}"; do
        while IFS= read -r line; do
            n=${line%%:*}
            [[ $line =~ ^[0-9]+:[[:space:]]*(#|$) ]] && continue
            [[ $line == *'gnu-free: ok'* ]] && continue
            if [[ $line =~ $gnu_re ]]; then
                fail "tests/$f.test.sh:$n holds a GNU-only form: ${line#*:}"
            fi
        done < <(grep -n '' "$repo/tests/$f.test.sh")
    done
    for f in "${macos_tests[@]}"; do
        while IFS= read -r line; do
            n=${line%%:*}
            [[ $line =~ ^[0-9]+:[[:space:]]*(#|$) ]] && continue
            [[ $line == *'gnu-free: ok'* ]] && continue
            if [[ $line =~ $gnu_re ]]; then
                fail "tests/$f.test.sh:$n holds a GNU-only form: ${line#*:}"
            elif [[ $line =~ $sha_pipe_re ]]; then
                fail "tests/$f.test.sh:$n pipes through sha256sum: ${line#*:}"
            fi
        done < <(grep -n '' "$repo/tests/$f.test.sh")
    done
}

# every_covered_suite_has_a_wrapper: the BSD-stub run of each covered suite is its own test file, so
# tests/run.sh schedules it like any other; this fails when a suite is covered with no wrapper to run it.
every_covered_suite_has_a_wrapper() {
    local name wrapper
    for name in "${covered[@]}"; do
        wrapper="$repo/tests/gnu-free-$name.test.sh"
        if [[ ! -f "$wrapper" ]]; then
            fail "tests/gnu-free-$name.test.sh is missing"
        elif ! grep -Fq "gnu_free_run $name" "$wrapper"; then
            fail "tests/gnu-free-$name.test.sh does not run $name under gnu_free_run"
        fi
    done
}

cases=(
    scan_for_gnu_forms
    every_covered_suite_has_a_wrapper
)
for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
