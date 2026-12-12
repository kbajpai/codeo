#!/usr/bin/env bash
# Guards the portability of the core scripts and release tooling (issue #365): no GNU-only `date -d`, `sed -i`,
# `sed ...//I` or bare `sha256sum`. Two cases, each a function named in the final cases=( ... ) array:
# a scan of the scripts and their tests for the GNU forms, and a run of the five covered tests with a `date`
# and a `sed` that refuse the GNU flags and with sha256sum hidden (make_bsd_stubs in tests/portable-helpers.sh).
#
#   bash tests/gnu-free.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
bash_abs=$(command -v bash)
# shellcheck source=tests/portable-helpers.sh
source "$repo/tests/portable-helpers.sh"

failures=0
current=""

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# GNU-only forms: date -d/-ud/--date, sed -i and clusters such as -Ei/-ri, --in-place. A line with the text
# "gnu-free: ok" (as a trailing comment) is exempt in every file.
gnu_re='date +(-[a-zA-Z]+ +)*(-[a-zA-Z]*d|--date)|sed +(-[a-zA-Z]+ +)*(-[a-zA-Z]*i|--in-place)'
scripts=(scripts/inflight.sh scripts/intake.sh scripts/qc-verdict.sh scripts/dossier-check.sh tools/release.sh)
covered=(inflight intake-lease qc-verdict dossier-check release)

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
}

# covered_tests_pass_without_gnu_tools: each covered test file under PATH=<stubs>:<symlinks without sha256sum>.
covered_tests_pass_without_gnu_tools() {
    local stubs="$scratch/stubs" name rc out
    make_bsd_stubs "$stubs"
    for name in "${covered[@]}"; do
        rc=0
        out=$(cd "$repo" && PATH=$(bsd_path "$stubs") "$bash_abs" "tests/$name.test.sh" 2>&1) || rc=$?
        if ((rc != 0)); then
            fail "tests/$name.test.sh exited $rc under BSD-style tools: $(printf '%s\n' "$out" | grep -m1 -E 'FAIL|illegal|not found' || printf '%s\n' "$out" | tail -n 1)"
        fi
    done
}

cases=(
    scan_for_gnu_forms
    covered_tests_pass_without_gnu_tools
)
for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
