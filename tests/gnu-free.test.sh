#!/usr/bin/env bash
# Guards the portability of the core scripts and release tooling (issue #365): no GNU-only `date -d`, `sed -i`,
# `sed ...//I` or bare `sha256sum`. The tests in macos_tests and the libraries in macos_libs (tests/fixtures/) run
# on macOS and are also refused `stat -c`, `find -printf` and `script -c` (#572). Each case is a function named in
# the final cases=( ... ) array: a scan of the scripts and their tests for those forms, a check that each covered
# suite has its tests/gnu-free-<suite>.test.sh wrapper, a check that the intake-lease library is scanned too, and a
# self-test of the patterns. The wrappers run
# the suites under a `date` and a `sed` that refuse
# the GNU flags and with sha256sum hidden (tests/gnu-free-run.sh); tests/run.sh schedules them as files (#408).
#
#   bash tests/gnu-free.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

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
gnu_re='date[[:space:]]+((-[a-zA-Z]+)[[:space:]]+)*(-[a-zA-Z]*d|--date)|sed[[:space:]]+((-[a-zA-Z]*[ef][[:space:]]+([^[:space:]'"'"'"]+|'"'"'[^'"'"']*'"'"'|"[^"]*")|-[a-zA-Z]+)[[:space:]]+)*(-[a-zA-Z]*i([[:space:]]|$)|--in-place)'
scripts=(scripts/inflight.sh scripts/intake.sh scripts/qc-verdict.sh scripts/dossier-check.sh scripts/release.sh scripts/offboard.sh tools/release.sh lib/gate-app.sh)
covered=(inflight intake-lease intake-lease-steal qc-verdict dossier-check release)
libs=(intake-lease-lib)
macos_tests=(cmd-mode git-env serve serve-portable serve-hosts host install intake offboard portable-time worktree-pool ui script-progress release-runner)
for _cc in "$repo"/tests/codeo-command*.test.sh; do
    [[ -e "$_cc" ]] || continue
    _cc=$(basename "$_cc" .test.sh)
    macos_tests+=("$_cc")
done
unset _cc
macos_libs=(codeo-command-lib)
bsd_stat_re='stat[[:space:]]+((-[a-zA-Z]+)[[:space:]]+)*(-[a-zA-Z]*c|--format|--printf)([[:space:]=]|$)'
bsd_other_re='find[[:space:]].*[[:space:]]-printf|script(_abs)?"?[[:space:]]+((-[a-zA-Z]+)[[:space:]]+)*(-[a-zA-Z]*c|--command)([[:space:]=]|$)'
bsd_re="$bsd_stat_re|$bsd_other_re"
sha_pipe_re='sha256sum[[:space:]]*\||\|[[:space:]]*sha256sum|\$\(sha256sum([[:space:]<]|$)|(^|[[:space:];|&(])sha256sum[[:space:]]+["'"'"'$/<-]'

# bsd_gnu_hit <line>: succeeds when <line> uses a GNU-only stat/find/script form that BSD tools reject.
# A line carrying a BSD `stat -f` fallback exempts only the stat check, never find -printf or script -c.
bsd_gnu_hit() {
    [[ $1 =~ $bsd_other_re ]] && return 0
    [[ $1 =~ $bsd_stat_re && $1 != *'stat -f'* ]]
}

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
    for f in "${libs[@]}"; do
        while IFS= read -r line; do
            n=${line%%:*}
            [[ $line =~ ^[0-9]+:[[:space:]]*(#|$) ]] && continue
            [[ $line == *'gnu-free: ok'* ]] && continue
            if [[ $line =~ $gnu_re ]]; then
                fail "tests/fixtures/$f.sh:$n holds a GNU-only form: ${line#*:}"
            fi
        done < <(grep -n '' "$repo/tests/fixtures/$f.sh")
    done
    local paths=()
    for f in "${macos_tests[@]}"; do paths+=("tests/$f.test.sh"); done
    for f in "${macos_libs[@]}"; do paths+=("tests/fixtures/$f.sh"); done
    for f in "${paths[@]}"; do
        while IFS= read -r line; do
            n=${line%%:*}
            [[ $line =~ ^[0-9]+:[[:space:]]*(#|$) ]] && continue
            [[ $line == *'gnu-free: ok'* ]] && continue
            if [[ $line =~ $gnu_re ]]; then
                fail "$f:$n holds a GNU-only form: ${line#*:}"
            elif [[ $line =~ $sha_pipe_re ]]; then
                fail "$f:$n pipes through sha256sum: ${line#*:}"
            elif bsd_gnu_hit "$line"; then
                fail "$f:$n holds a form BSD tools reject: ${line#*:}"
            fi
        done < <(grep -n '' "$repo/$f")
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

# the_intake_lease_library_is_scanned: the lines moved out of tests/intake-lease*.test.sh into the library (#421)
# keep being checked; this fails if the library drops out of libs or goes missing.
the_intake_lease_library_is_scanned() {
    [[ " ${libs[*]} " == *" intake-lease-lib "* ]] || fail "libs does not contain intake-lease-lib"
    [[ -f "$repo/tests/fixtures/intake-lease-lib.sh" ]] || fail "tests/fixtures/intake-lease-lib.sh is missing"
}

# scanner_catches_tricky_gnu_and_sha_forms: self-test that gnu_re and sha_pipe_re catch the subtle forms (#444/#513).
scanner_catches_tricky_gnu_and_sha_forms() {
    local s
    for s in 'sed -e s/a/b/ -i f' "sed -e 's/a/b/' -i f" $'sed\t-i f'; do
        [[ $s =~ $gnu_re ]] || fail "gnu_re missed: $s"
    done
    for s in 'sha256sum "$f" | cut -d" " -f1' 'h=$(sha256sum <"$f")' 'printf x | sha256sum'; do
        [[ $s =~ $sha_pipe_re ]] || fail "sha_pipe_re missed: $s"
    done
    if [[ 'for tool in shasum sha256sum; do' =~ $sha_pipe_re ]]; then
        fail "sha_pipe_re falsely flagged a tool list"
    fi
    for s in 'stat -c %a f' 'stat -L -c %a f' 'stat --format=%s f' "stat --format '%s' f" "stat --printf '%s' f" 'stat --printf=%s f' \
        "find . -printf '%p'" 'script -qec "$cmd" f' 'script -qc x f' 'script -q -c "$cmd" f' '"$script_abs" -qec "$cmd" f' \
        '"$script_abs" -q -c "$cmd" f' 'script --command "$cmd" f' 'script --command="$cmd" f' \
        "stat -f %z f; find . -printf '%p'" 'stat -f %z f; script -q -c x f'; do
        bsd_gnu_hit "$s" || fail "bsd_gnu_hit missed: $s"
    done
    for s in "printf '%s' x" 'go_need_script || return 0' 'script_abs=$(command -v script)' \
        'stat -f %z f 2>/dev/null || stat -c %s f' 'script -q "$out" bash -c "echo hi"'; do
        ! bsd_gnu_hit "$s" || fail "bsd_gnu_hit falsely flagged: $s"
    done
}

# every_codeo_command_suite_is_scanned: mac-check.sh selects ^codeo-command dynamically, so macos_tests must
# include every tests/codeo-command*.test.sh on disk (#580).
every_codeo_command_suite_is_scanned() {
    local f name count=0
    for f in "$repo"/tests/codeo-command*.test.sh; do
        [[ -e "$f" ]] || continue
        count=$((count + 1))
        name=$(basename "$f" .test.sh)
        [[ " ${macos_tests[*]} " == *" $name "* ]] || fail "macos_tests omits tests/$name.test.sh"
    done
    ((count > 0)) || fail "no tests/codeo-command*.test.sh files found"
}

cases=(
    scan_for_gnu_forms
    every_covered_suite_has_a_wrapper
    the_intake_lease_library_is_scanned
    every_codeo_command_suite_is_scanned
    scanner_catches_tricky_gnu_and_sha_forms
)
for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
