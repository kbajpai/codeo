#!/usr/bin/env bash
# Tests for lib/ui.sh and the unified animated terminal progress style across codeo,
# codeo-container.sh, install.sh, and scripts/gate.sh (issue #597).
# Portable across Linux and macOS (uses tests/portable-helpers.sh make_pty_run).
#
#   bash tests/ui.test.sh
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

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
        export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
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
                export TERM=dumb LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
            else
                export TERM=xterm-256color LC_ALL=C LANG=C
            fi
            "$pty_run" "$d/$mode.tty" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
        ) || fail "$mode driver failed"

        if has_utf8_spinner "$d/$mode.tty"; then
            fail "$mode emitted UTF-8 spinner frame instead of ASCII fallback"
        fi
        LC_ALL=C sed $'s/\033\\[[0-9;?]*[A-Za-z]//g' "$d/$mode.tty" \
            | LC_ALL=C grep -qE '(-|\\|\||/) working\.\.\.' \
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
        export NO_COLOR=1 TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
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
child_pid=""
on_sig() {
    ui_cleanup
    [[ -z "\$child_pid" ]] || kill "\$child_pid" 2>/dev/null || true
    printf '%s\n' "$code" >"$d/rc"
    exit "$code"
}
trap 'on_sig' $sig
trap 'ui_cleanup' EXIT
ui_spin_start "long wait..."
printf '%s\n' "\$_ui_spin_pid" >"$d/spin.pid"
printf '%s\n' "\$\$" >"$d/driver.pid"
sleep 10 &
child_pid=\$!
wait "\$child_pid" || true
printf '0\n' >"$d/rc"
DRV
        chmod +x "$d/driver.sh"
        # Restore SIGINT/SIGQUIT to DEFAULT inside the spawned job (POSIX background jobs ignore SIGINT).
        (
            unset NO_COLOR CODEO_PROGRESS
            export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
            perl -e '$SIG{INT} = $SIG{QUIT} = "DEFAULT"; exec @ARGV or die "exec: $!\n"' \
                "$pty_run" "$d/tty" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
        ) &
        local runner_pid=$!
        local tries=0
        while [[ ! -s "$d/driver.pid" && $tries -lt 60 ]]; do
            sleep 0.05
            tries=$((tries + 1))
        done
        if [[ ! -s "$d/driver.pid" ]]; then
            kill "$runner_pid" 2>/dev/null || true
            wait "$runner_pid" 2>/dev/null || true
            fail "$sig driver never started"
            continue
        fi
        sleep 0.25
        local dpid spid got_rc
        dpid=$(cat "$d/driver.pid")
        spid=$(cat "$d/spin.pid" 2>/dev/null || true)
        kill "-$sig" "$dpid" 2>/dev/null || true
        wait "$runner_pid" 2>/dev/null || true

        got_rc=$(cat "$d/rc" 2>/dev/null || true)
        [[ "$got_rc" == "$code" ]] || fail "$sig trap exit code was '${got_rc:-missing}', expected $code"
        LC_ALL=C grep -q $'\033\[?25h' "$d/tty" || fail "$sig did not restore cursor"
        if [[ -n "$spid" ]] && kill -0 "$spid" 2>/dev/null; then
            kill -9 "$spid" 2>/dev/null || true
            fail "$sig left orphan spinner pid $spid"
        fi
    done
}

# Runs twice: with the tick as is, and with timed reads refused, which puts a sleep child under the
# spinner on any Bash (the Bash 3.2 and macOS/BSD path).
t_ui_spin_stop_returns_when_term_is_dropped() {
    local sh d mode n=0 i p
    local shells=("$bash_abs") has_pgrep=1
    [[ /bin/bash -ef "$bash_abs" ]] || shells+=(/bin/bash)
    command -v pgrep >/dev/null 2>&1 || {
        has_pgrep=0
        printf 'SKIP %s: no pgrep, sleep children are not checked\n' "$current"
    }
    for sh in "${shells[@]}"; do
        for mode in read-tick sleep-tick; do
            n=$((n + 1))
            d="$scratch/dropterm-$n"
            mkdir -p "$d"
            cat >"$d/driver.sh" <<DRV
set -euo pipefail
source "$repo/lib/ui.sh"
trap 'exit 143' TERM
# Drop TERM (any signal but KILL, STOP and 0) to the spinner, as Bash 5.2 can do to a TERM sent while
# the subshell starts. Pause after killing any other process, so a spinner still running sees its
# sleep die before it is killed itself.
kill() {
    if [[ "\${!#}" == "\$_ui_spin_pid" ]]; then
        case "\$1" in
            -KILL | -STOP | -0) ;;
            *) return 0 ;;
        esac
        builtin kill "\$@"
    else
        builtin kill "\$@" || return
        [[ "\$1" != -KILL ]] || command sleep 0.05
    fi
}
if [[ $mode == sleep-tick ]]; then
    read() {
        local a
        for a in "\$@"; do
            [[ "\$a" != -t ]] || return 1
        done
        builtin read "\$@"
    }
fi
printf '%s\n' "\$\$" >"$d/driver.pid"
# Stops right after the start, the window where Bash 5.2 loses the TERM.
for _ in 1 2 3 4 5; do
    ui_spin_start "quick..."
    ui_spin_stop
done
_ui_tick=30 # a long tick, so a sleep that survives the stop is still there to see
ui_spin_start "working..."
printf '%s\n' "\$_ui_spin_pid" >"$d/spin.pid"
if [[ $mode == sleep-tick && $has_pgrep == 1 ]]; then
    # By name: the spinner also forks a short-lived subshell for each frame.
    for ((i = 0; i < 100; i++)); do
        pgrep -P "\$_ui_spin_pid" -x sleep >/dev/null && break
        command sleep 0.05
    done
else
    command sleep 0.5
fi
pgrep -P "\$_ui_spin_pid" -x sleep >"$d/child.pids" 2>/dev/null || true
ui_spin_stop
# Checked here: once the driver exits, the pty takes a leftover sleep with it.
for p in \$(cat "$d/spin.pid" "$d/child.pids"); do
    for ((i = 0; i < 20; i++)); do
        st=\$(ps -o stat= -p "\$p" 2>/dev/null || true)
        [[ -n "\$st" && "\$st" != Z* ]] || break
        command sleep 0.05
    done
    if [[ -n "\$st" && "\$st" != Z* ]]; then
        printf '%s\n' "\$p" >>"$d/survivors"
        builtin kill -KILL "\$p" 2>/dev/null || true
    fi
done
# With no pgrep (and no other tool) on PATH the stop still returns.
PATH=/nonexistent
_ui_tick=0.12
ui_spin_start "bare..."
ui_spin_stop
: >"$d/done"
DRV
            (
                unset NO_COLOR CODEO_PROGRESS
                export TERM=xterm-256color
                "$pty_run" "$d/tty" "$sh $d/driver.sh" </dev/null >/dev/null 2>&1
            ) &
            local runner=$!
            for ((i = 0; i < 100; i++)); do
                [[ -e "$d/done" ]] && break
                sleep 0.1
            done
            if [[ ! -e "$d/done" ]]; then
                fail "$sh $mode: ui_spin_stop did not return"
                # Stuck in wait: kill the driver and whatever it spawned, so the pty closes.
                p=$(cat "$d/driver.pid" 2>/dev/null || true)
                if [[ -n "$p" ]]; then
                    # shellcheck disable=SC2046
                    kill -KILL $(pgrep -P "$p" 2>/dev/null) "$p" 2>/dev/null || true
                else
                    kill "$runner" 2>/dev/null || true
                fi
                for p in $(cat "$d/spin.pid" "$d/child.pids" 2>/dev/null || true); do
                    kill -KILL "$p" 2>/dev/null || true
                done
            fi
            wait "$runner" 2>/dev/null || true
            for p in $(cat "$d/survivors" 2>/dev/null || true); do
                fail "$sh $mode: process $p survived ui_spin_stop"
            done
            [[ "$mode" != sleep-tick || "$has_pgrep" == 0 || -s "$d/child.pids" ]] ||
                fail "$sh $mode: no sleep child to stop"
            LC_ALL=C grep -q $'\r\033\[K' "$d/tty" || fail "$sh $mode: spinner line was not erased"
            ! grep -q 'Killed' "$d/tty" || fail "$sh $mode: job-control 'Killed' notice on the terminal"
        done
    done
}

t_ui_spin_tick_waits_when_read_cannot() {
    local d="$scratch/noreadtick" frames
    mkdir -p "$d"
    cat >"$d/driver.sh" <<DRV
set -euo pipefail
source "$repo/lib/ui.sh"
# A timed read that fails at once, as where <> <(:) is refused (macOS/BSD). The spinner inherits it.
read() {
    local a
    for a in "\$@"; do
        [[ "\$a" != -t ]] || return 1
    done
    builtin read "\$@"
}
ui_spin_start "ticking..."
sleep 0.5
ui_spin_stop
DRV
    (
        unset NO_COLOR CODEO_PROGRESS
        export TERM=xterm-256color
        "$pty_run" "$d/tty" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
    ) || fail "tick driver failed"
    frames=$(LC_ALL=C grep -o 'ticking\.\.\.' "$d/tty" | wc -l)
    frames=$((frames + 0))
    ((frames >= 2 && frames < 30)) || fail "expected 2..29 spinner frames in 0.5 s, got $frames"
}

t_ui_spin_tick_refused_open_is_silent() {
    local line err
    # Linux cannot be made to refuse <> <(:), so run the source line with an unopenable path in its place.
    line=$(grep -E '^[[:space:]]*read -r -t "\$tick"' "$repo/lib/ui.sh" || true)
    [[ "$line" == *'<(:)'* ]] || {
        fail "tick read line not found in lib/ui.sh"
        return 0
    }
    line=${line/'<(:)'/"$scratch/no-such-dir/fifo"}
    err=$("$bash_abs" -c "tick=1; rr=0; $line; ((rr > 0 && rr <= 128))" 2>&1) || fail "refused open was not reported in rr"
    [[ -z "$err" ]] || fail "refused open wrote to stderr: $err"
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
        export CODEO_PROGRESS=0 TERM=xterm-256color LC_ALL=en_US.UTF-8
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
    mkdir -p "$d/home" "$d/bin" "$d/tmp"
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
    for s in codeo-pool.sh codeo-container.sh codeo-sandbox.sh codeo-host.sh codeo-track.sh; do
        printf '#!/usr/bin/env bash\nexit 0\n' >"$d/home/$s"
        chmod +x "$d/home/$s"
    done
    cp "$repo/.devcontainer/codeo" "$d/codeo"
    chmod +x "$d/codeo"

    # TTY run: spinner animates during slow stub, cursor restored, stdout replayed verbatim.
    cat >"$d/run_tty.sh" <<DRV
#!/usr/bin/env bash
export CODEO_HOME="$d/home" CODEO_SERVE_HOME="$d/home" TMPDIR="$d/tmp"
export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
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

    # Non-TTY sync also executes cleanly.
    (
        export CODEO_HOME="$d/home" CODEO_SERVE_HOME="$d/home" TMPDIR="$d/tmp"
        unset CODEO_PROGRESS
        "$bash_abs" "$d/codeo" serve sync >"$d/sync_out" 2>"$d/sync_err"
    ) || fail "codeo serve sync non-TTY failed"
    grep -Fq 'serve: ok (sync)' "$d/sync_out" || fail "codeo serve sync lost stdout"

    # SIGPIPE under CODEO_PROGRESS=1 must not emit unbound variable or leak temp files.
    (
        set +o pipefail
        export CODEO_HOME="$d/home" CODEO_SERVE_HOME="$d/home" TMPDIR="$d/tmp" CODEO_PROGRESS=1
        "$bash_abs" "$d/codeo" serve check 2>"$d/pipe_err" | true
    ) || true
    if grep -Fq 'unbound variable' "$d/pipe_err"; then
        fail "serve SIGPIPE hit unbound variable: $(cat "$d/pipe_err")"
    fi
    if ls "$d/tmp"/codeo-serve-* >/dev/null 2>&1; then
        fail "serve SIGPIPE leaked temp files in $d/tmp"
    fi

    # Non-TTY run (pass & fail): exact stdout and exit code preserved, no ANSI/CR.
    (
        export CODEO_HOME="$d/home" CODEO_SERVE_HOME="$d/home" TMPDIR="$d/tmp"
        unset CODEO_PROGRESS
        "$bash_abs" "$d/codeo" serve check >"$d/out" 2>"$d/err"
    ) || fail "codeo serve check non-TTY failed"
    [[ "$(cat "$d/out")" == $'role: controller\nserve: ok (check)' ]] || fail "non-TTY stdout changed: $(cat "$d/out")"
    ! has_esc "$d/err" || fail "codeo serve check emitted ANSI on non-TTY"
    ! has_cr "$d/err" || fail "codeo serve check emitted CR on non-TTY"

    local rc=0
    (
        export CODEO_HOME="$d/home" CODEO_SERVE_HOME="$d/home" TMPDIR="$d/tmp" STUB_FAIL=1
        unset CODEO_PROGRESS
        "$bash_abs" "$d/codeo" serve check >"$d/outf" 2>"$d/errf"
    ) || rc=$?
    [[ "$rc" -eq 1 ]] || fail "codeo serve check failure exit code was $rc, expected 1"
    grep -Fq 'serve: simulated error' "$d/errf" || fail "codeo serve check lost stderr on failure"
}

t_codeo_container_step_counter_and_summary() {
    local d="$scratch/cont"
    mkdir -p "$d/bin" "$d/ctx"
    printf 'FROM scratch\n' >"$d/ctx/Dockerfile"
    printf '{"name":"test"}\n' >"$d/ctx/devcontainer.json"
    cat >"$d/bin/gh" <<'STUB'
#!/usr/bin/env bash
if [[ "${1:-}" == api && "${2:-}" == user ]]; then
    printf 'alice\n'
    exit 0
fi
exit 1
STUB
    cat >"$d/bin/docker" <<STUB
#!/usr/bin/env bash
case "\${1:-}" in
    info) exit 0 ;;
    ps) exit 0 ;;
    inspect) exit 1 ;;
    image)
        if [[ "\${2:-}" == inspect ]]; then
            if [[ -f "$d/built" ]]; then printf 'alice\n'; exit 0; fi
            exit 1
        fi
        exit 0
        ;;
    volume)
        if [[ "\${2:-}" == inspect ]]; then
            [[ -f "$d/vol_exists" ]] || exit 1
            case "\$*" in
                *codeo.owner*codeo.repo*codeo.branch*) printf 'alice\001kbajpai/codeo\001main\n' ;;
                *codeo.owner*) printf 'alice\n' ;;
                *codeo.repo*) printf 'kbajpai/codeo\n' ;;
                *codeo.branch*) printf 'main\n' ;;
            esac
            exit 0
        fi
        touch "$d/vol_exists"
        exit 0
        ;;
    build)
        sleep 0.2
        touch "$d/built"
        exit 0
        ;;
    run)
        sleep 0.2
        printf 'cid-123\n'
        exit 0
        ;;
    exec)
        shift
        while [[ "\${1:-}" == -* ]]; do
            case "\$1" in -u|-w|-e) shift 2 ;; *) shift ;; esac
        done
        shift # container name
        case "\${1:-}" in
            test) [[ -f "$d/cloned" ]] && exit 0; exit 1 ;;
            git) sleep 0.2; touch "$d/cloned"; exit 0 ;;
            bash) sleep 0.2; exit 0 ;;
            *) exit 0 ;;
        esac
        ;;
    rm) exit 0 ;;
    *) exit 0 ;;
esac
STUB
    chmod +x "$d/bin/gh" "$d/bin/docker"

    # Fresh home creation (no volume yet): exact [1/4]..[4/4] + Done in ... · Next: codeo shell home.
    cat >"$d/run_fresh.sh" <<DRV
#!/usr/bin/env bash
export PATH="$d/bin:\$PATH"
export CODEO_CONTEXT="$d/ctx" CODEO_SERVE_HOME="$d/shome" CODEO_NO_GH_AUTH=1
export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
unset NO_COLOR CODEO_PROGRESS CODEO_VERBOSE
"$bash_abs" "$repo/.devcontainer/codeo-container.sh" home
DRV
    chmod +x "$d/run_fresh.sh"
    "$pty_run" "$d/fresh.tty" "$bash_abs $d/run_fresh.sh" </dev/null >/dev/null 2>&1 || fail "codeo-container fresh home failed"
    has_utf8_spinner "$d/fresh.tty" || fail "codeo-container missing UTF-8 spinner"
    LC_ALL=C grep -q $'\033\[?25h' "$d/fresh.tty" || fail "codeo-container did not restore cursor"
    grep -Fq '[1/4] building image...' "$d/fresh.tty" || fail "codeo-container missing [1/4] building image..."
    grep -Fq '[2/4] starting container...' "$d/fresh.tty" || fail "codeo-container missing [2/4] starting container..."
    grep -Fq '[3/4] cloning repository...' "$d/fresh.tty" || fail "codeo-container missing [3/4] cloning repository..."
    grep -Fq '[4/4] configuring container...' "$d/fresh.tty" || fail "codeo-container missing [4/4] configuring container..."
    grep -Fq 'Done in ' "$d/fresh.tty" || fail "codeo-container missing Done summary"
    grep -Fq 'Next: codeo shell home' "$d/fresh.tty" || fail "codeo-container missing Next hint"

    # Rebuild with existing volume & clone: exact [1/3]..[3/3] (no clone step).
    cat >"$d/run_rebuild.sh" <<DRV
#!/usr/bin/env bash
export PATH="$d/bin:\$PATH"
export CODEO_CONTEXT="$d/ctx" CODEO_SERVE_HOME="$d/shome" CODEO_NO_GH_AUTH=1
export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
unset NO_COLOR CODEO_PROGRESS CODEO_VERBOSE
"$bash_abs" "$repo/.devcontainer/codeo-container.sh" home --rebuild
DRV
    chmod +x "$d/run_rebuild.sh"
    "$pty_run" "$d/rebuild.tty" "$bash_abs $d/run_rebuild.sh" </dev/null >/dev/null 2>&1 || fail "codeo-container rebuild failed"
    grep -Fq '[1/3] building image...' "$d/rebuild.tty" || fail "rebuild missing [1/3] building image..."
    grep -Fq '[2/3] starting container...' "$d/rebuild.tty" || fail "rebuild missing [2/3] starting container..."
    grep -Fq '[3/3] configuring container...' "$d/rebuild.tty" || fail "rebuild missing [3/3] configuring container..."
}

t_install_sh_progress_and_syntax() {
    if [[ -x /bin/bash ]]; then
        /bin/bash -n "$repo/lib/ui.sh" || fail "/bin/bash -n lib/ui.sh failed"
        /bin/bash -n "$repo/install.sh" || fail "/bin/bash -n install.sh failed"
    fi

    local d="$scratch/inst"
    mkdir -p "$d"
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
        export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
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
    # Extract gate's progress functions from scripts/gate.sh and exercise them on a real PTY.
    sed -n '/^gate_fmt_secs() {/,/^gate_prog_settle() {/p' "$repo/scripts/gate.sh" | sed '$d' >"$d/gate_prog.sh"
    cat >"$d/driver.sh" <<DRV
#!/usr/bin/env bash
set -euo pipefail
source "$repo/lib/ui.sh"
gate_prog_spin_pid=""
gate_run_write() { :; }
source "$d/gate_prog.sh"
trap 'gate_prog_spin_stop' EXIT
[[ "\$(gate_fmt_secs 108)" == "1m 48s" ]]
gate_prog_spin_start "tests" "running test suites..."
sleep 0.45
gate_prog_spin_stop
ui_done_summary 108
DRV
    chmod +x "$d/driver.sh"

    # UTF-8 TTY run: rotating square, cursor hide/restore, Done in 1m 48s.
    (
        unset NO_COLOR CODEO_PROGRESS
        export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
        "$pty_run" "$d/tty" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
    ) || fail "gate progress TTY driver failed"
    has_utf8_spinner "$d/tty" || fail "gate spinner did not emit UTF-8 rotating square"
    LC_ALL=C grep -q $'\033\[?25l' "$d/tty" || fail "gate spinner missing cursor hide"
    LC_ALL=C grep -q $'\033\[?25h' "$d/tty" || fail "gate spinner missing cursor restore"
    grep -Fq 'Done in 1m 48s' "$d/tty" || fail "gate missing Done summary"

    # NO_COLOR=1 on TTY: zero escapes while still animating.
    (
        unset CODEO_PROGRESS
        export NO_COLOR=1 TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
        "$pty_run" "$d/nocolor.tty" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
    ) || fail "gate progress NO_COLOR driver failed"
    ! has_esc "$d/nocolor.tty" || fail "gate NO_COLOR emitted ANSI escapes"
    has_utf8_spinner "$d/nocolor.tty" || fail "gate NO_COLOR did not animate spinner"
}

cases=(
    t_ui_fmt_secs
    t_ui_tty_utf8_spinner_and_cursor
    t_ui_tty_ascii_fallback_dumb_and_c_locale
    t_ui_tty_no_color_zero_escapes
    t_ui_tty_signals_restore_cursor_and_reap_spinner
    t_ui_spin_stop_returns_when_term_is_dropped
    t_ui_spin_tick_waits_when_read_cannot
    t_ui_spin_tick_refused_open_is_silent
    t_ui_nontty_clean_and_progress_flags
    t_codeo_serve_live_progress_and_stdout_exit
    t_codeo_container_step_counter_and_summary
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
