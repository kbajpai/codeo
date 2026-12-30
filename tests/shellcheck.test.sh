#!/usr/bin/env bash
# Checks on tools/shellcheck.sh and .shellcheckrc (issue #366): the shellcheck scope holds every tracked
# shipped shell file and nothing else, the config disables exactly SC1007, and the gate fails a file with a
# warning. The gate cases run only when shellcheck is the pinned version, otherwise they print a skip note.
# Each case is a function named in the final cases=( ... ) array.
#
#   bash tests/shellcheck.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
gate="$repo/tools/shellcheck.sh"
roots=(scripts lib hooks tools install.sh .devcontainer .sbx templates/containers)

failures=0
current=""
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

# at_pin: true when the installed shellcheck is exactly the pinned 0.11.0.
at_pin() {
    local v
    v=$(shellcheck --version 2>/dev/null) || return 1
    grep -qx 'version: 0\.11\.0' <<<"$v"
}

# skip_note: prints the skip line naming the installed version.
skip_note() {
    local v
    v=$(shellcheck --version 2>/dev/null | sed -n 's/^version: //p') || v=""
    printf 'shellcheck test: skipped (shellcheck %s is not the pinned 0.11.0)\n' "${v:-not installed}"
}

# read_scope: populate `scope_out` from tools/shellcheck.sh --list; record a failure (in the parent shell) and return 1 on error.
scope_out=""
read_scope() {
    local rc=0
    scope_out=$(bash "$gate" --list 2>&1) || rc=$?
    if [[ $rc -ne 0 ]]; then
        fail "bash tools/shellcheck.sh --list exited $rc: $scope_out"
        return 1
    fi
}

# is_bash_or_sh_shebang <file>: independent check (not sharing shellcheck.sh's regex) that line 1 invokes sh or bash.
is_bash_or_sh_shebang() {
    local line interp
    IFS= read -r line <"$1" 2>/dev/null || return 1
    [[ $line == '#!'* ]] || return 1
    line=${line#'#!'}
    line=${line#"${line%%[![:space:]]*}"}
    read -r interp line <<<"$line" || true
    case "${interp##*/}" in
        sh | bash) return 0 ;;
        env)
            while [[ $line == -* ]]; do read -r interp line <<<"$line" || true; done
            read -r interp _ <<<"$line" || true
            case "${interp##*/}" in sh | bash) return 0 ;; esac
            ;;
    esac
    return 1
}

scope_lists_each_kind_of_shipped_shell_file() {
    local want
    read_scope || return 0
    for want in scripts/lock.sh lib/container-stamp.sh hooks/home-guard.sh tools/release.sh install.sh \
        .devcontainer/codeo .devcontainer/scripts/home-launch.sh .sbx/codeo-sandbox.sh \
        templates/containers/.devcontainer/codeo-serve.sh; do
        grep -qxF "$want" <<<"$scope_out" || fail "the scope does not list $want"
    done
}

scope_leaves_out_tests_examples_and_non_shell_files() {
    read_scope || return 0
    if grep -E '^(tests/|examples/|\.claude/)' <<<"$scope_out" >/dev/null; then
        fail "the scope holds a path under tests/, examples/ or .claude/"
    fi
    if grep -xE 'hooks/hooks\.json|lib/clock\.jq|lib/config-keys\.tsv' <<<"$scope_out" >/dev/null; then
        fail "the scope holds a non-shell file"
    fi
}

scope_holds_every_tracked_shell_file_under_the_roots() {
    local expected f
    read_scope || return 0
    expected=$(cd "$repo" && git ls-files -- "${roots[@]}" | while IFS= read -r f; do
        if [[ $f == *.sh ]] || is_bash_or_sh_shebang "$f"; then
            printf '%s\n' "$f"
        fi
    done | LC_ALL=C sort)
    [[ $scope_out == "$expected" ]] || fail "the scope differs from the independent list: $(diff <(printf '%s\n' "$expected") <(printf '%s\n' "$scope_out") | head -n 6 | tr '\n' ' ')"
}

scope_ignores_zsh_and_fish_shebangs() {
    local tmp_repo=$scratch/shebang-repo out
    mkdir -p "$tmp_repo/scripts" "$tmp_repo/tools"
    cp "$gate" "$tmp_repo/tools/shellcheck.sh"
    printf '#!/usr/bin/env bash\necho ok\n' >"$tmp_repo/scripts/good-bash"
    printf '#!/bin/sh\necho ok\n' >"$tmp_repo/scripts/good-sh"
    printf '#!/usr/bin/env zsh\necho nope\n' >"$tmp_repo/scripts/not-zsh"
    printf '#!/usr/bin/env fish\necho nope\n' >"$tmp_repo/scripts/not-fish"
    git -C "$tmp_repo" init -q
    git -C "$tmp_repo" add scripts/ tools/shellcheck.sh
    out=$(bash "$tmp_repo/tools/shellcheck.sh" --list 2>&1) || { fail "--list failed on fixture repo: $out"; return 0; }
    grep -qxF 'scripts/good-bash' <<<"$out" || fail "missing bash shebang file: $out"
    grep -qxF 'scripts/good-sh' <<<"$out" || fail "missing sh shebang file: $out"
    ! grep -qxF 'scripts/not-zsh' <<<"$out" || fail "zsh shebang file entered scope: $out"
    ! grep -qxF 'scripts/not-fish' <<<"$out" || fail "fish shebang file entered scope: $out"
}

gate_script_is_executable() {
    [[ -x $gate ]] || fail "tools/shellcheck.sh is not executable"
}

shellcheckrc_disables_exactly_sc1007_with_a_reason() {
    local rc="$repo/.shellcheckrc" n line prev
    [[ -f $rc ]] || { fail ".shellcheckrc is missing"; return 0; }
    n=$(grep -c '^disable=' "$rc") || n=0
    [[ $n -eq 1 ]] || { fail ".shellcheckrc has $n disable= lines, expected 1"; return 0; }
    line=$(grep -n '^disable=' "$rc" | cut -d: -f1)
    [[ $(sed -n "${line}p" "$rc") == "disable=SC1007" ]] || fail "the disable= line is not disable=SC1007"
    prev=$(sed -n "$((line - 1))p" "$rc")
    [[ $prev == '#'* ]] || fail "the line above disable=SC1007 is not a comment"
    grep -qx 'external-sources=true' "$rc" || fail ".shellcheckrc lacks external-sources=true"
}

pin_is_printed() {
    local out
    out=$(bash "$gate" --pin 2>&1) || fail "--pin exited $?"
    [[ $out == "0.11.0" ]] || fail "--pin printed '$out', expected 0.11.0"
}

a_warning_fails_the_gate_and_a_clean_file_passes() {
    local out rc
    at_pin || { skip_note; return 0; }
    printf '#!/usr/bin/env bash\nunused=1\n' >"$scratch/bad.sh"
    printf '#!/usr/bin/env bash\necho ok\n' >"$scratch/good.sh"
    rc=0
    out=$(bash "$gate" "$scratch/bad.sh" 2>&1) || rc=$?
    [[ $rc -eq 1 ]] || fail "a file with a warning exited $rc, expected 1"
    grep -q 'bad\.sh' <<<"$out" || fail "the output does not name bad.sh: $out"
    rc=0
    out=$(bash "$gate" "$scratch/good.sh" 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "a clean file exited $rc, expected 0: $out"
}

shipped_scripts_are_shellcheck_clean() {
    local out rc=0
    at_pin || { skip_note; return 0; }
    out=$(bash "$gate" 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "bash tools/shellcheck.sh exited $rc: $(head -n 20 <<<"$out")"
}

gate_shellcheck_suite_enforces_the_pin() {
    local suite_cmd pin tmp_repo=$scratch/gate-pin-repo stub_bin=$scratch/gate-pin-bin out rc
    suite_cmd=$(jq -r '.suites[] | select(.name == "shellcheck") | .test // ""' "$repo/.codeo/config.json")
    if [[ -z $suite_cmd ]]; then
        fail "could not read shellcheck suite test command from .codeo/config.json"
        return 0
    fi
    pin=$(bash "$gate" --pin)

    mkdir -p "$tmp_repo/scripts" "$tmp_repo/tools" "$stub_bin"
    cp "$gate" "$tmp_repo/tools/shellcheck.sh"
    cp "$repo/.shellcheckrc" "$tmp_repo/.shellcheckrc"
    printf '#!/usr/bin/env bash\necho ok\n' >"$tmp_repo/scripts/ok.sh"
    git -C "$tmp_repo" init -q
    git -C "$tmp_repo" add .shellcheckrc scripts/ok.sh tools/shellcheck.sh

    # 1. Off-pin shellcheck version must fail the suite command naming both versions and never lint.
    cat >"$stub_bin/shellcheck" <<'STUB'
#!/usr/bin/env bash
if [[ ${1:-} == --version ]]; then
    echo "ShellCheck - shell script analysis tool"
    echo "version: 0.99.0"
    exit 0
fi
echo "LINTED $*" >>"$SC_STUB_LOG"
exit 0
STUB
    chmod +x "$stub_bin/shellcheck"
    rm -f "$scratch/sc-stub.log"
    rc=0
    out=$(cd "$tmp_repo" && SC_STUB_LOG="$scratch/sc-stub.log" PATH="$stub_bin:$PATH" bash -c "$suite_cmd" 2>&1) || rc=$?
    [[ $rc -ne 0 ]] || fail "suite command succeeded with off-pin shellcheck 0.99.0 (cmd: $suite_cmd)"
    grep -qF "0.99.0" <<<"$out" || fail "off-pin failure did not name installed version 0.99.0: $out"
    grep -qF "$pin" <<<"$out" || fail "off-pin failure did not name pinned version $pin: $out"
    [[ ! -s "$scratch/sc-stub.log" ]] || fail "shellcheck linter ran despite version mismatch"

    # 2. Pinned shellcheck version must pass and invoke the linter.
    cat >"$stub_bin/shellcheck" <<STUB
#!/usr/bin/env bash
if [[ \${1:-} == --version ]]; then
    echo "ShellCheck - shell script analysis tool"
    echo "version: $pin"
    exit 0
fi
echo "LINTED \$*" >>"\$SC_STUB_LOG"
exit 0
STUB
    chmod +x "$stub_bin/shellcheck"
    rm -f "$scratch/sc-stub.log"
    rc=0
    out=$(cd "$tmp_repo" && SC_STUB_LOG="$scratch/sc-stub.log" PATH="$stub_bin:$PATH" bash -c "$suite_cmd" 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "suite command failed with pinned shellcheck $pin (rc=$rc): $out"
    grep -q '^LINTED ' "$scratch/sc-stub.log" 2>/dev/null || fail "shellcheck linter did not run at pinned version $pin"
}

cases=(scope_lists_each_kind_of_shipped_shell_file scope_leaves_out_tests_examples_and_non_shell_files
    scope_holds_every_tracked_shell_file_under_the_roots scope_ignores_zsh_and_fish_shebangs
    gate_script_is_executable shellcheckrc_disables_exactly_sc1007_with_a_reason
    pin_is_printed a_warning_fails_the_gate_and_a_clean_file_passes shipped_scripts_are_shellcheck_clean
    gate_shellcheck_suite_enforces_the_pin)
for c in "${cases[@]}"; do
    current=$c
    "$c"
done

if [[ $failures -ne 0 ]]; then
    exit 1
fi
echo "all cases passed"
