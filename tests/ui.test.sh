#!/usr/bin/env bash
# Tests for lib/ui.sh and the unified animated terminal progress style across codeo,
# codeo-container.sh, install.sh, and scripts/gate.sh (issue #597).
# Portable across Linux and macOS (uses tests/portable-helpers.sh make_pty_run).
#
#   bash tests/ui.test.sh
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=portable-helpers.sh
source "$repo/tests/portable-helpers.sh"

scratch=$(mktemp -d "${TMPDIR:-/tmp}/codeo-ui-test.XXXXXX")
trap 'rm -rf "$scratch"' EXIT

bash_abs=$(command -v bash)
pty_run="$scratch/pty_run"
make_pty_run "$pty_run" "$bash_abs"

failures=0
current=""

fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

has_esc() {
    LC_ALL=C grep -q $'\033' "$1"
}

has_cr() {
    LC_ALL=C grep -q $'\r' "$1"
}

has_utf8_spinner() {
    grep -qE '◰|◳|◲|◱' "$1"
}

t_ui_fmt_secs() {
    # shellcheck source=../lib/ui.sh
    source "$repo/lib/ui.sh"
    local got
    got=$(ui_fmt_secs 0)
    [[ "$got" == "0s" ]] || fail "0 -> '$got', expected 0s"
    got=$(ui_fmt_secs 45)
    [[ "$got" == "45s" ]] || fail "45 -> '$got', expected 45s"
    got=$(ui_fmt_secs 08)
    [[ "$got" == "8s" ]] || fail "08 -> '$got', expected 8s"
    got=$(ui_fmt_secs 60)
    [[ "$got" == "1m 00s" ]] || fail "60 -> '$got', expected 1m 00s"
    got=$(ui_fmt_secs 108)
    [[ "$got" == "1m 48s" ]] || fail "108 -> '$got', expected 1m 48s"
    got=$(ui_fmt_secs 725)
    [[ "$got" == "12m 05s" ]] || fail "725 -> '$got', expected 12m 05s"
    got=$(ui_fmt_secs bogus)
    [[ "$got" == "0s" ]] || fail "bogus -> '$got', expected 0s"
}

t_ui_tty_utf8_spinner_and_cursor() {
    local d="$scratch/utf8"
    mkdir -p "$d"
    cat >"$d/driver.sh" <<DRV
#!/usr/bin/env bash
set -euo pipefail
source "$repo/lib/ui.sh"
trap 'ui_cleanup' EXIT
ui_step_start "[1/2] build" "building image..."
printf '%s\n' "\$_ui_spin_pid" >"$d/spin.pid"
sleep 0.45
ui_step_done "[1/2] build" "image ready"
ui_step_start "[2/2] start" "starting..."
ui_step_fail "[2/2] start" "boom"
ui_done_summary 108 "codeo shell 42"
printf 'PAYLOAD_STDOUT\n'
DRV
    chmod +x "$d/driver.sh"
    (
        unset NO_COLOR CODEO_PROGRESS
        export TERM=xterm-256color LC_ALL=C.UTF-8 LANG=C.UTF-8
        "$pty_run" "$d/tty" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
    ) || fail "utf8 tty driver failed"

    has_utf8_spinner "$d/tty" || fail "missing UTF-8 rotating square frame in TTY transcript"
    LC_ALL=C grep -q $'\033\[36m' "$d/tty" || fail "missing cyan spinner ANSI code"
    LC_ALL=C grep -q $'\033\[?25l' "$d/tty" || fail "missing cursor-hide escape"
    LC_ALL=C grep -q $'\033\[?25h' "$d/tty" || fail "missing cursor-show escape"
    grep -Fq '✓' "$d/tty" || fail "missing checkmark symbol"
    grep -Fq '✗' "$d/tty" || fail "missing cross symbol"
    grep -Fq 'Done in 1m 48s · Next: codeo shell 42' "$d/tty" || fail "missing Done summary line"
    grep -Fq 'PAYLOAD_STDOUT' "$d/tty" || fail "stdout payload missing"

    local spid=""
    spid=$(cat "$d/spin.pid" 2>/dev/null || true)
    [[ -n "$spid" ]] || fail "spinner pid was not recorded"
    if [[ -n "$spid" ]] && kill -0 "$spid" 2>/dev/null; then
        fail "spinner process $spid still alive after stop"
    fi
}

t_ui_tty_ascii_fallback_dumb_and_c_locale() {
    local d="$scratch/ascii" mode
    mkdir -p "$d"
    cat >"$d/driver.sh" <<DRV
#!/usr/bin/env bash
set -euo pipefail
source "$repo/lib/ui.sh"
ui_spin_start "working..."
sleep 0.45
ui_spin_stop
DRV
    chmod +x "$d/driver.sh"

    for mode in dumb cloc; do
        (
            unset NO_COLOR CODEO_PROGRESS
            if [[ "$mode" == dumb ]]; then
                export TERM=dumb LC_ALL=C.UTF-8 LANG=C.UTF-8
            else
                export TERM=xterm-256color LC_ALL=C LANG=C
            fi
            "$pty_run" "$d/$mode.tty" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
        ) || fail "$mode driver failed"

        if has_utf8_spinner "$d/$mode.tty"; then
            fail "$mode emitted UTF-8 spinner frame instead of ASCII fallback"
        fi
        # Strip ANSI SGR/CSI codes before checking ASCII spinner characters.
        LC_ALL=C sed $'s/\033\\[[0-9;?]*[A-Za-z]//g' "$d/$mode.tty" | LC_ALL=C grep -qE '(-|\\|\||/) working\.\.\.' \
            || fail "$mode missing ASCII spinner frame"
    done
}

t_ui_tty_no_color_zero_escapes() {
    local d="$scratch/nocolor"
    mkdir -p "$d"
    cat >"$d/driver.sh" <<DRV
#!/usr/bin/env bash
set -euo pipefail
source "$repo/lib/ui.sh"
ui_step_start "[1/1] work" "running..."
sleep 0.45
ui_step_done "[1/1] work" "done"
ui_notice warn "heads up"
ui_done_summary 45 "codeo shell home"
DRV
    chmod +x "$d/driver.sh"
    (
        unset CODEO_PROGRESS
        export NO_COLOR=1 TERM=xterm-256color LC_ALL=C.UTF-8 LANG=C.UTF-8
        "$pty_run" "$d/tty" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
    ) || fail "NO_COLOR driver failed"

    if has_esc "$d/tty"; then
        fail "NO_COLOR=1 emitted ANSI escape bytes"
    fi
    has_utf8_spinner "$d/tty" || fail "NO_COLOR=1 did not animate spinner"
    grep -Fq '✓ [1/1] work  done' "$d/tty" || fail "NO_COLOR=1 missing settled step"
    grep -Fq 'Done in 45s · Next: codeo shell home' "$d/tty" || fail "NO_COLOR=1 missing summary"
}

t_ui_tty_signals_restore_cursor_and_reap_spinner() {
    local sig code d
    for sig in INT TERM; do
        code=130
        [[ "$sig" == TERM ]] && code=143
        d="$scratch/sig-$sig"
        mkdir -p "$d"
        cat >"$d/driver.sh" <<DRV
#!/usr/bin/env bash
set -u
source "$repo/lib/ui.sh"
trap 'ui_cleanup; exit $code' $sig
trap 'ui_cleanup' EXIT
ui_spin_start "long wait..."
printf '%s\n' "\$_ui_spin_pid" >"$d/spin.pid"
printf '%s\n' "\$\$" >"$d/driver.pid"
sleep 10 &
wait \$! || true
DRV
        chmod +x "$d/driver.sh"
        (
            unset NO_COLOR CODEO_PROGRESS
            export TERM=xterm-256color LC_ALL=C.UTF-8 LANG=C.UTF-8
            "$pty_run" "$d/tty" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
        ) &
        local runner_pid=$!
        local tries=0
        while [[ ! -s "$d/driver.pid" && $tries -lt 50 ]]; do
            sleep 0.05
            tries=$((tries + 1))
        done
        if [[ ! -s "$d/driver.pid" ]]; then
            kill "$runner_pid" 2>/dev/null || true
            wait "$runner_pid" 2>/dev/null || true
            fail "$sig driver never started"
            continue
        fi
        sleep 0.2
        local dpid spid
        dpid=$(cat "$d/driver.pid")
        spid=$(cat "$d/spin.pid" 2>/dev/null || true)
        kill "-$sig" "$dpid" 2>/dev/null || true
        wait "$runner_pid" 2>/dev/null || true

        LC_ALL=C grep -q $'\033\[?25h' "$d/tty" || fail "$sig did not restore cursor"
        if [[ -n "$spid" ]] && kill -0 "$spid" 2>/dev/null; then
            kill -9 "$spid" 2>/dev/null || true
            fail "$sig left orphan spinner pid $spid"
        fi
    done
}

t_ui_nontty_clean_and_progress_flags() {
    local d="$scratch/nontty"
    mkdir -p "$d"
    cat >"$d/driver.sh" <<DRV
#!/usr/bin/env bash
set -euo pipefail
source "$repo/lib/ui.sh"
ui_step_start "[1/2] one" "first..."
ui_step_done "[1/2] one" "ok"
ui_step_start "[2/2] two" "second..." 1
ui_step_done "[2/2] two" "ok" 1
ui_done_summary 12 "next"
printf 'STDOUT_OK\n'
DRV
    chmod +x "$d/driver.sh"

    # Default non-TTY: no ANSI, no CR, silent except announced steps, stdout intact.
    (unset CODEO_PROGRESS NO_COLOR; "$bash_abs" "$d/driver.sh" >"$d/out1" 2>"$d/err1") || fail "non-TTY default failed"
    [[ "$(cat "$d/out1")" == "STDOUT_OK" ]] || fail "non-TTY default altered stdout"
    ! has_esc "$d/err1" || fail "non-TTY default emitted ANSI escape"
    ! has_cr "$d/err1" || fail "non-TTY default emitted carriage return"
    ! grep -Fq '[1/2] one' "$d/err1" || fail "non-TTY default emitted unannounced step"
    grep -Fq '[2/2] two' "$d/err1" || fail "non-TTY default missed announced step"

    # CODEO_PROGRESS=0: completely silent on both non-TTY and TTY.
    (export CODEO_PROGRESS=0; "$bash_abs" "$d/driver.sh" >"$d/out0" 2>"$d/err0") || fail "CODEO_PROGRESS=0 failed"
    [[ ! -s "$d/err0" ]] || fail "CODEO_PROGRESS=0 wrote stderr: $(cat "$d/err0")"
    (
        export CODEO_PROGRESS=0 TERM=xterm-256color LC_ALL=C.UTF-8
        "$pty_run" "$d/tty0" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
    ) || fail "CODEO_PROGRESS=0 TTY failed"
    if has_utf8_spinner "$d/tty0" || grep -Fq 'Done in' "$d/tty0"; then
        fail "CODEO_PROGRESS=0 emitted progress on TTY"
    fi

    # CODEO_PROGRESS=1 on non-TTY: plain text lines, zero ANSI/CR.
    (export CODEO_PROGRESS=1; "$bash_abs" "$d/driver.sh" >"$d/outp" 2>"$d/errp") || fail "CODEO_PROGRESS=1 failed"
    ! has_esc "$d/errp" || fail "CODEO_PROGRESS=1 emitted ANSI on non-TTY"
    ! has_cr "$d/errp" || fail "CODEO_PROGRESS=1 emitted CR on non-TTY"
    grep -Fq '[1/2] one' "$d/errp" || fail "CODEO_PROGRESS=1 missing plain step line"
    grep -Fq 'Done in 12s · Next: next' "$d/errp" || fail "CODEO_PROGRESS=1 missing Done summary"
}

t_codeo_serve_live_progress_and_stdout_exit() {
    local d="$scratch/serve"
    mkdir -p "$d/home" "$d/bin"
    cat >"$d/home/codeo-serve.sh" <<'STUB'
#!/usr/bin/env bash
sleep 0.35
printf 'role: controller\nserve: ok (%s)\n' "$1"
if [[ "${STUB_FAIL:-0}" == 1 ]]; then
    printf 'serve: simulated error\n' >&2
    exit 1
fi
exit 0
STUB
    chmod +x "$d/home/codeo-serve.sh"
    printf '#!/usr/bin/env bash\nexit 0\n' >"$d/home/codeo-pool.sh"
    chmod +x "$d/home/codeo-pool.sh"
    cp "$repo/.devcontainer/codeo" "$d/codeo"
    chmod +x "$d/codeo"

    # TTY run: spinner animates during slow stub, cursor restored, stdout replayed verbatim.
    cat >"$d/run_tty.sh" <<DRV
#!/usr/bin/env bash
export CODEO_HOME="$d/home" CODEO_SERVE_HOME="$d/home"
export TERM=xterm-256color LC_ALL=C.UTF-8 LANG=C.UTF-8
unset NO_COLOR CODEO_PROGRESS
"$bash_abs" "$d/codeo" serve check
DRV
    chmod +x "$d/run_tty.sh"
    "$pty_run" "$d/tty" "$bash_abs $d/run_tty.sh" </dev/null >/dev/null 2>&1 || fail "codeo serve check TTY failed"
    has_utf8_spinner "$d/tty" || fail "codeo serve check did not animate spinner on TTY"
    grep -Fq 'running serve check...' "$d/tty" || fail "codeo serve check missing progress label"
    LC_ALL=C grep -q $'\033\[?25h' "$d/tty" || fail "codeo serve check did not restore cursor"
    grep -Fq 'role: controller' "$d/tty" || fail "codeo serve check lost stdout on TTY"
    grep -Fq 'serve: ok (check)' "$d/tty" || fail "codeo serve check lost second stdout line"

    # Non-TTY sync also executes cleanly (verifies sync wrapper does not invoke shell function via env).
    (
        export CODEO_HOME="$d/home" CODEO_SERVE_HOME="$d/home"
        unset CODEO_PROGRESS
        "$bash_abs" "$d/codeo" serve sync >"$d/sync_out" 2>"$d/sync_err"
    ) || fail "codeo serve sync non-TTY failed"
    grep -Fq 'serve: ok (sync)' "$d/sync_out" || fail "codeo serve sync lost stdout"

    # Non-TTY run (pass & fail): exact stdout and exit code preserved, no ANSI/CR.
    (
        export CODEO_HOME="$d/home" CODEO_SERVE_HOME="$d/home"
        unset CODEO_PROGRESS
        "$bash_abs" "$d/codeo" serve check >"$d/out" 2>"$d/err"
    ) || fail "codeo serve check non-TTY failed"
    [[ "$(cat "$d/out")" == $'role: controller\nserve: ok (check)' ]] || fail "non-TTY stdout changed: $(cat "$d/out")"
    ! has_esc "$d/err" || fail "codeo serve check emitted ANSI on non-TTY"
    ! has_cr "$d/err" || fail "codeo serve check emitted CR on non-TTY"

    local rc=0
    (
        export CODEO_HOME="$d/home" CODEO_SERVE_HOME="$d/home" STUB_FAIL=1
        unset CODEO_PROGRESS
        "$bash_abs" "$d/codeo" serve check >"$d/outf" 2>"$d/errf"
    ) || rc=$?
    [[ "$rc" -eq 1 ]] || fail "codeo serve check failure exit code was $rc, expected 1"
    grep -Fq 'serve: simulated error' "$d/errf" || fail "codeo serve check lost stderr on failure"
}

t_install_sh_progress_and_syntax() {
    # Bash 3.2 parse check on both lib/ui.sh and install.sh when /bin/bash exists.
    if [[ -x /bin/bash ]]; then
        /bin/bash -n "$repo/lib/ui.sh" || fail "/bin/bash -n lib/ui.sh failed"
        /bin/bash -n "$repo/install.sh" || fail "/bin/bash -n install.sh failed"
    fi

    local d="$scratch/inst"
    mkdir -p "$d"
    # Extract the inst_* progress functions + say() from install.sh and exercise them on a PTY.
    sed -n '/^say() {/,/^die() {/p' "$repo/install.sh" | sed '$d' >"$d/inst_ui.sh"
    cat >"$d/driver.sh" <<DRV
#!/usr/bin/env bash
set -euo pipefail
source "$d/inst_ui.sh"
trap 'inst_spin_stop' EXIT
inst_t0=\$SECONDS
inst_step_cur=0
inst_step_tot=2
inst_step_start "release" "resolving release..."
sleep 0.35
say "release v9.9.9"
inst_step_done "v9.9.9"
inst_step_start "plugins" "installing plugins..."
sleep 0.35
inst_step_done "installed"
inst_done_summary 65 "codeo --help"
DRV
    chmod +x "$d/driver.sh"
    (
        unset NO_COLOR CODEO_PROGRESS
        export TERM=xterm-256color LC_ALL=C.UTF-8 LANG=C.UTF-8
        "$pty_run" "$d/tty" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
    ) || fail "install.sh UI TTY driver failed"

    has_utf8_spinner "$d/tty" || fail "install.sh did not animate UTF-8 spinner"
    LC_ALL=C grep -q $'\033\[?25l' "$d/tty" || fail "install.sh missing cursor hide"
    LC_ALL=C grep -q $'\033\[?25h' "$d/tty" || fail "install.sh missing cursor restore"
    grep -Fq '[1/2] release' "$d/tty" || fail "install.sh missing [1/2] step"
    grep -Fq '[2/2] plugins' "$d/tty" || fail "install.sh missing [2/2] step"
    grep -Fq 'install: release v9.9.9' "$d/tty" || fail "install.sh say() output missing"
    grep -Fq 'Done in 1m 05s · Next: codeo --help' "$d/tty" || fail "install.sh missing Done summary"

    # Non-TTY default must emit zero progress stderr (only say() on stdout).
    (unset CODEO_PROGRESS; "$bash_abs" "$d/driver.sh" >"$d/out" 2>"$d/err") || fail "install.sh non-TTY failed"
    [[ "$(cat "$d/out")" == "install: release v9.9.9" ]] || fail "install.sh non-TTY stdout changed"
    [[ ! -s "$d/err" ]] || fail "install.sh wrote stderr on plain non-TTY: $(cat "$d/err")"
}

t_gate_sh_spinner_alignment() {
    local d="$scratch/gate"
    mkdir -p "$d"
    cat >"$d/driver.sh" <<DRV
#!/usr/bin/env bash
set -euo pipefail
source "$repo/lib/ui.sh"
# Verify gate.sh sources lib/ui.sh and delegates gate_fmt_secs to ui_fmt_secs.
grep -Fq 'lib/ui.sh' "$repo/scripts/gate.sh"
grep -Fq 'ui_fmt_secs' "$repo/scripts/gate.sh"
grep -Fq 'ui_done_summary' "$repo/scripts/gate.sh"
grep -Fq 'ui_cursor_hide' "$repo/scripts/gate.sh"
grep -Fq 'ui_cursor_show' "$repo/scripts/gate.sh"
DRV
    chmod +x "$d/driver.sh"
    "$bash_abs" "$d/driver.sh" || fail "scripts/gate.sh does not wire lib/ui.sh helpers"
}

cases=(
    t_ui_fmt_secs
    t_ui_tty_utf8_spinner_and_cursor
    t_ui_tty_ascii_fallback_dumb_and_c_locale
    t_ui_tty_no_color_zero_escapes
    t_ui_tty_signals_restore_cursor_and_reap_spinner
    t_ui_nontty_clean_and_progress_flags
    t_codeo_serve_live_progress_and_stdout_exit
    t_install_sh_progress_and_syntax
    t_gate_sh_spinner_alignment
)

for c in "${cases[@]}"; do
    current=$c
    "$c"
done

if [[ "$failures" -gt 0 ]]; then
    printf 'ui.test: %d failure(s)\n' "$failures"
    exit 1
fi
printf 'ui.test: all %d cases passed\n' "${#cases[@]}"
