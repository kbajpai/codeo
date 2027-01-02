#!/usr/bin/env bash
# Regression tests for #746:
#   - inst_spin_stop (install.sh), prog_spin_stop (.devcontainer/codeo),
#     pool_spin_stop (.devcontainer/codeo-pool.sh), cap_spin_stop (.devcontainer/codeo-container.sh)
#     return without hanging when SIGTERM is dropped and leave no spinner/sleep children behind.
#   - All six read -t <> <(:)` tick sites (install.sh, .devcontainer/codeo, scripts/gate.sh x2,
#     scripts/release.sh x2) fall back cleanly when reopening <(:)` is refused and never busy-loop
#     or emit stderr errors.
#   - lib/ui.sh comment does not limit the dropped-TERM hang to Bash 5.2.
#
#   bash tests/spinner-stops.test.sh
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=portable-helpers.sh
source "$repo/tests/portable-helpers.sh"

scratch=$(mktemp -d "${TMPDIR:-/tmp}/codeo-spinner-stops.XXXXXX")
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

# extract_funcs <file> <start-regex> <stop-regex>: print lines from start-regex (inclusive)
# up to stop-regex (exclusive).
extract_funcs() {
    local file=$1 start_re=$2 stop_re=$3
    awk -v s="$start_re" -v e="$stop_re" '
        !on && $0 ~ s { on = 1 }
        on && e != "" && $0 ~ e { exit }
        on { print }
    ' "$file"
}

# Build self-contained helper libraries extracted directly from each production script so tests
# execute the real spinner functions verbatim.
prepare_libs() {
    mkdir -p "$scratch/libs"

    extract_funcs "$repo/install.sh" '^inst_spin_pid=""' '^inst_step_start\(\)' >"$scratch/libs/install.sh"
    extract_funcs "$repo/.devcontainer/codeo" '^prog_text_w=' '^prog_trap_default\(\)' >"$scratch/libs/codeo-a.sh"
    extract_funcs "$repo/.devcontainer/codeo" '^prog_spin_start\(\)' '^prog_step_fail\(\)' >"$scratch/libs/codeo-b.sh"
    {
        printf 'prog_spin_pid=""\nprog_spin_owner=""\nprog_cursor_hidden=0\nprog_cursor_owner=""\nprog_tick=""\nprog_label_file=""\nprog_step_t=0\n'
        cat "$scratch/libs/codeo-a.sh" "$scratch/libs/codeo-b.sh"
    } >"$scratch/libs/codeo.sh"

    {
        printf '_pool_orig_locale=${LC_ALL:-${LC_CTYPE:-${LANG:-}}}\n'
        extract_funcs "$repo/.devcontainer/codeo-pool.sh" '^pool_spin_pid=""' '^# The fixed script run inside'
    } >"$scratch/libs/pool.sh"

    {
        printf 'cap_spin_pid=""\ncap_spin_owner=""\ncap_cursor_hidden=0\ncap_cursor_owner=""\ncap_tick=""\ncap_step_t=0\ncap_step_lbl=""\ncap_file=""\n'
        extract_funcs "$repo/.devcontainer/codeo-container.sh" '^cap_fmt_secs\(\)' '^# cap_step_settle '
    } >"$scratch/libs/container.sh"

    {
        printf 'source "%s/lib/env.sh"\n' "$repo"
        printf 'source "%s/lib/ui.sh"\n' "$repo"
        printf '_rel_watch_pid=""\n'
        printf '_rel_watch_owner=""\n'
        extract_funcs "$repo/scripts/release.sh" '^rel_dry_test_watch_stop\(\)' '^rel_cleanup\(\)'
        extract_funcs "$repo/scripts/release.sh" '^rel_parse_test_progress\(\)' '^# rel_run_gate_cmd '
    } >"$scratch/libs/release.sh"

    {
        printf 'source "%s/lib/env.sh"\n' "$repo"
        printf 'source "%s/lib/ui.sh"\n' "$repo"
        extract_funcs "$repo/scripts/release.sh" '^rel_tmp=""' '^rel_progress_enabled\(\)'
        extract_funcs "$repo/scripts/release.sh" '^rel_parse_test_progress\(\)' '^# rel_run_gate_cmd '
    } >"$scratch/libs/release-traps.sh"

    {
        printf 'source "%s/lib/ui.sh"\n' "$repo"
        printf 'gate_prog_spin_pid=""\ngate_prog_spin_owner=""\ngate_run_file=""\ngate_run_pid=$$\ngate_run_started=""\n'
        printf 'gate_run_write() { :; }\n'
        printf 'gate_prog_is_tty() { ui_is_tty; }\n'
        printf 'gate_prog_use_color() { ui_use_color; }\n'
        printf 'gate_prog_notice() { :; }\n'
        printf 'gate_fmt_secs() { ui_fmt_secs "$1"; }\n'
        printf 'gate_parse_progress() { printf "0\\t0\\t0\\t\\t\\t\\n"; }\n'
        extract_funcs "$repo/scripts/gate.sh" '^gate_kill_group\(\)' '^gate_prog_spin_pid='
        extract_funcs "$repo/scripts/gate.sh" '^gate_prog_spin_stop\(\)' '^# gate_prog_notice '
        extract_funcs "$repo/scripts/gate.sh" '^gate_prog_spin_start\(\)' '^# gate_prog_start '
    } >"$scratch/libs/gate.sh"
}

# run_drop_term_check <name> <lib> <pid_var> <tick_var> <start_fn> <stop_fn> <extra_init>
run_drop_term_check() {
    local name=$1 lib=$2 pid_var=$3 tick_var=$4 start_fn=$5 stop_fn=$6 extra_init=$7
    local sh d mode n=0 i p
    local shells=("$bash_abs") has_pgrep=1
    [[ /bin/bash -ef "$bash_abs" ]] || shells+=(/bin/bash)
    command -v pgrep >/dev/null 2>&1 || has_pgrep=0

    for sh in "${shells[@]}"; do
        for mode in read-tick sleep-tick; do
            n=$((n + 1))
            d="$scratch/drop-$name-$n"
            mkdir -p "$d"
            cat >"$d/driver.sh" <<DRV
set -euo pipefail
source "$lib"
$extra_init
trap 'exit 143' TERM
kill() {
    if [[ "\${!#}" == "\$$pid_var" ]]; then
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
for _ in 1 2 3; do
    $start_fn "quick..."
    $stop_fn
done
$tick_var=30
$start_fn "working..."
printf '%s\n' "\$$pid_var" >"$d/spin.pid"
if [[ $mode == sleep-tick && $has_pgrep == 1 ]]; then
    for ((i = 0; i < 100; i++)); do
        pgrep -P "\$$pid_var" -x sleep >/dev/null && break
        command sleep 0.05
    done
else
    command sleep 0.35
fi
pgrep -P "\$$pid_var" -x sleep >"$d/child.pids" 2>/dev/null || true
$stop_fn
for p in \$(cat "$d/spin.pid" "$d/child.pids"); do
    st=""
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
PATH=/nonexistent
$tick_var=0.12
$start_fn "bare..."
$stop_fn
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
                fail "$name ($sh $mode): $stop_fn did not return"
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
                fail "$name ($sh $mode): process $p survived $stop_fn"
            done
            [[ "$mode" != sleep-tick || "$has_pgrep" == 0 || -s "$d/child.pids" ]] ||
                fail "$name ($sh $mode): no sleep child to stop"
            LC_ALL=C grep -q $'\r\033\[K' "$d/tty" || fail "$name ($sh $mode): spinner line was not erased"
            ! grep -q 'Killed' "$d/tty" || fail "$name ($sh $mode): job-control 'Killed' notice on terminal"
        done
    done
}

t_inst_spin_stop_returns_and_reaps() {
    run_drop_term_check inst "$scratch/libs/install.sh" inst_spin_pid inst_tick inst_spin_start inst_spin_stop ""
}

t_prog_spin_stop_returns_and_reaps() {
    run_drop_term_check prog "$scratch/libs/codeo.sh" prog_spin_pid prog_tick prog_spin_start prog_spin_stop ""
}

t_pool_spin_stop_returns_and_reaps() {
    run_drop_term_check pool "$scratch/libs/pool.sh" pool_spin_pid pool_tick pool_spin_start pool_spin_stop ""
}

t_cap_spin_stop_returns_and_reaps() {
    local capf="$scratch/cap-dummy.log"
    : >"$capf"
    run_drop_term_check cap "$scratch/libs/container.sh" cap_spin_pid cap_tick cap_spin_start cap_spin_stop "cap_file='$capf'"
}

# run_no_busy_loop_check <name> <lib> <setup_and_run_snippet> <marker>
run_no_busy_loop_check() {
    local name=$1 lib=$2 body=$3 marker=$4
    local d="$scratch/tick-$name" frames
    mkdir -p "$d"
    cat >"$d/driver.sh" <<DRV
set -euo pipefail
source "$lib"
read() {
    local a
    for a in "\$@"; do
        [[ "\$a" != -t ]] || return 1
    done
    builtin read "\$@"
}
$body
DRV
    (
        unset NO_COLOR CODEO_PROGRESS
        export TERM=xterm-256color
        "$pty_run" "$d/tty" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
    ) || fail "$name tick driver failed"
    frames=$(LC_ALL=C grep -o "$marker" "$d/tty" | wc -l || true)
    frames=$((frames + 0))
    ((frames >= 2 && frames < 30)) || fail "$name: expected 2..29 frames in 0.5 s when read -t fails, got $frames"
}

t_spinner_ticks_do_not_busy_loop_when_read_refused() {
    run_no_busy_loop_check inst "$scratch/libs/install.sh" \
        'inst_spin_start "inst-tick..."; sleep 0.5; inst_spin_stop' 'inst-tick\.\.\.'
    run_no_busy_loop_check codeo "$scratch/libs/codeo.sh" \
        'prog_spin_start "codeo-tick..."; sleep 0.5; prog_spin_stop' 'codeo-tick\.\.\.'
    run_no_busy_loop_check gate-prog "$scratch/libs/gate.sh" \
        'gate_prog_spin_start "tests" "gate-tick..."; sleep 0.5; gate_prog_spin_stop' 'gate-tick\.\.\.'
    local dummy_log="$scratch/dummy-watch.log"
    : >"$dummy_log"
    run_no_busy_loop_check rel-dry "$scratch/libs/release.sh" \
        "rel_dry_test_watch_start '$dummy_log' '[1/1] dry'; sleep 0.5; rel_dry_test_watch_stop" 'running test suite\.\.\.'
    run_no_busy_loop_check rel-gate "$scratch/libs/release.sh" \
        "rel_gate_watch_start '$dummy_log' '[1/1] gate' 'relgate-tick...' 0; sleep 0.5; rel_dry_test_watch_stop" 'relgate-tick\.\.\.'
}

t_gate_kill_group_waits_when_read_refused() {
    local d="$scratch/gate-kill"
    mkdir -p "$d"
    # Spawn a target that ignores TERM for 0.35s then exits cleanly, with read -t stubbed to fail.
    # If gate_kill_group busy-looped without sleeping, it would SIGKILL immediately instead of waiting.
    cat >"$d/driver.sh" <<DRV
set -euo pipefail
source "$scratch/libs/gate.sh"
read() {
    local a
    for a in "\$@"; do
        [[ "\$a" != -t ]] || return 1
    done
    builtin read "\$@"
}
(
    sp=""
    trap '[ -z "\$sp" ] || kill "\$sp" 2>/dev/null || true; command sleep 0.35; printf "clean\\n" >"$d/exit-state"; exit 0' TERM
    printf "ready\\n" >"$d/ready"
    command sleep 10 &
    sp=\$!
    wait "\$sp" || true
) &
pid=\$!
for ((i = 0; i < 40; i++)); do
    [[ -f "$d/ready" ]] && break
    command sleep 0.05
done
gate_kill_group "\$pid"
wait "\$pid" 2>/dev/null || true
DRV
    "$bash_abs" "$d/driver.sh" || fail "gate_kill_group driver failed"
    [[ "$(cat "$d/exit-state" 2>/dev/null || true)" == "clean" ]] ||
        fail "gate_kill_group did not wait when read -t was refused (killed process before graceful 0.35s exit)"
}

t_all_read_tick_sites_silence_refused_open_and_check_status() {
    local file line count err
    local files=(
        "$repo/lib/ui.sh"
        "$repo/install.sh"
        "$repo/.devcontainer/codeo"
        "$repo/.devcontainer/codeo-pool.sh"
        "$repo/.devcontainer/codeo-container.sh"
        "$repo/scripts/gate.sh"
        "$repo/scripts/release.sh"
    )
    for file in "${files[@]}"; do
        count=0
        while IFS= read -r line; do
            [[ -n "$line" ]] || continue
            count=$((count + 1))
            if [[ "$line" != *'|| rr=$?'* ]]; then
                fail "$file: tick line does not capture rr: $line"
                continue
            fi
            local probe=${line/'<(:)'/"$scratch/no-such-dir/fifo"}
            err=$("$bash_abs" -c "tick=1; rr=0; $probe; ((rr > 0 && rr <= 128))" 2>&1) ||
                fail "$file: refused open was not reported in rr: $line"
            [[ -z "$err" ]] || fail "$file: refused open wrote to stderr ($err): $line"
        done < <(grep -E '^[[:space:]]*read -r -t ' "$file" | grep -F '<(:)' || true)
        ((count > 0)) || fail "$file: expected at least one guarded read -t <> <(:) line"
    done
}

t_lib_ui_comment_not_limited_to_bash_5_2() {
    local comment
    comment=$(sed -n '/^ui_spin_stop()/,/local child/p' "$repo/lib/ui.sh")
    if grep -Fq 'Bash 5.2 can drop' <<<"$comment"; then
        fail "lib/ui.sh comment still limits dropped-TERM hang to Bash 5.2"
    fi
    grep -Fq '4.4' <<<"$comment" && grep -Fq '5.3' <<<"$comment" ||
        fail "lib/ui.sh comment should note multiple Bash versions (e.g., 4.4, 5.2, 5.3)"
}

# run_subshell_owner_check <name> <lib> <pid_var> <start_call> <stop_fn> <extra_init>:
# Verify that calling <stop_fn> and <start_call> inside both a command substitution and a subshell leaves the
# parent shell's active spinner alive, emits zero 'Killed' job-control output, and lets the parent stop cleanly.
run_subshell_owner_check() {
    local name=$1 lib=$2 pid_var=$3 start_call=$4 stop_fn=$5 extra_init=$6
    local d="$scratch/subshell-$name"
    mkdir -p "$d"
    cat >"$d/driver.sh" <<DRV
set -euo pipefail
source "$lib"
$extra_init
$start_call
parent_pid=\$$pid_var
[[ -n "\$parent_pid" ]] || { echo "no parent spinner started" >&2; exit 2; }
out=\$($stop_fn; $start_call; $stop_fn; printf 'sub-ok')
[[ "\$out" == "sub-ok" ]] || { echo "unexpected subshell output: \$out" >&2; exit 3; }
kill -0 "\$parent_pid" 2>/dev/null || { echo "parent spinner died after command substitution" >&2; exit 4; }
( $stop_fn; $start_call; $stop_fn )
kill -0 "\$parent_pid" 2>/dev/null || { echo "parent spinner died after subshell" >&2; exit 5; }
$stop_fn
! kill -0 "\$parent_pid" 2>/dev/null || { echo "parent spinner survived owning stop" >&2; exit 6; }
# A subshell with no active parent spinner can still start and stop its own spinner cleanly.
( $start_call; own_pid=\$$pid_var; [[ -n "\$own_pid" ]] && kill -0 "\$own_pid" 2>/dev/null; $stop_fn; ! kill -0 "\$own_pid" 2>/dev/null )
: >"$d/done"
DRV
    (
        unset NO_COLOR CODEO_PROGRESS
        export TERM=xterm-256color
        "$pty_run" "$d/tty" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
    ) || fail "$name: subshell ownership driver exited non-zero: $(cat "$d/tty" 2>/dev/null || true)"
    [[ -e "$d/done" ]] || fail "$name: subshell ownership driver did not finish: $(cat "$d/tty" 2>/dev/null || true)"
    ! grep -q 'Killed' "$d/tty" || fail "$name: 'Killed' job-control output on terminal: $(cat "$d/tty")"
}

t_subshell_does_not_kill_parent_spinner() {
    local capf="$scratch/cap-subshell.log" relf="$scratch/rel-subshell.log"
    : >"$capf"
    : >"$relf"
    run_subshell_owner_check prog "$scratch/libs/codeo.sh" prog_spin_pid 'prog_spin_start "parent..."' prog_spin_stop ""
    run_subshell_owner_check ui "$repo/lib/ui.sh" _ui_spin_pid 'ui_spin_start "parent..."' ui_spin_stop ""
    run_subshell_owner_check inst "$scratch/libs/install.sh" inst_spin_pid 'inst_spin_start "parent..."' inst_spin_stop ""
    run_subshell_owner_check gate "$scratch/libs/gate.sh" gate_prog_spin_pid 'gate_prog_spin_start "tests" "parent..."' gate_prog_spin_stop ""
    run_subshell_owner_check pool "$scratch/libs/pool.sh" pool_spin_pid 'pool_spin_start "parent..."' pool_spin_stop ""
    run_subshell_owner_check cap "$scratch/libs/container.sh" cap_spin_pid 'cap_spin_start "parent..."' cap_spin_stop "cap_file='$capf'"
    run_subshell_owner_check rel-dry "$scratch/libs/release.sh" _rel_watch_pid "rel_dry_test_watch_start '$relf' '[1/1] dry' 0" rel_dry_test_watch_stop ""
    run_subshell_owner_check rel-gate "$scratch/libs/release.sh" _rel_watch_pid "rel_gate_watch_start '$relf' '[1/1] gate' 'parent...' 0" rel_dry_test_watch_stop ""
}

# Regression test for #788: calling rel_dry_test_watch_stop from a subshell leaves the parent's
# progress watcher running (and does not restore the cursor early), while the parent still stops
# its watcher and restores the cursor via rel_cleanup on both normal exit (EXIT) and interrupt (INT).
t_release_watch_owner_exit_and_interrupt() {
    local relf="$scratch/rel-watch-owner.log"
    : >"$relf"
    local shells=("$bash_abs")
    [[ /bin/bash -ef "$bash_abs" ]] || shells+=(/bin/bash)

    local sh kind mode n=0 d start_call expect_rc runner i dpid wpid rc st
    for sh in "${shells[@]}"; do
        for kind in dry gate; do
            if [[ $kind == dry ]]; then
                start_call="rel_dry_test_watch_start '$relf' '[1/1] dry' 0"
            else
                start_call="rel_gate_watch_start '$relf' '[1/1] gate' 'watching...' 0"
            fi
            for mode in exit interrupt; do
                n=$((n + 1))
                d="$scratch/rel-watch-$kind-$mode-$n"
                mkdir -p "$d"
                if [[ $mode == exit ]]; then
                    expect_rc=0
                else
                    expect_rc=130
                fi

                cat >"$d/driver.sh" <<DRV
set -euo pipefail
source "$scratch/libs/release-traps.sh"
$start_call
parent_pid=\$_rel_watch_pid
[[ -n "\$parent_pid" ]] || { echo "no watcher started" >&2; exit 2; }
printf '%s\n' "\$parent_pid" >"$d/watch.pid"
kill -0 "\$parent_pid" 2>/dev/null || { echo "watcher not alive after start" >&2; exit 3; }

# Subshell, command substitution, and nested subshell stop/start calls must leave parent watcher running.
(
    rel_dry_test_watch_stop
    $start_call
    [[ "\$_rel_watch_pid" == "\$parent_pid" ]] || exit 11
    rel_dry_test_watch_stop
)
kill -0 "\$parent_pid" 2>/dev/null || { echo "watcher died after subshell" >&2; exit 4; }

out=\$(rel_dry_test_watch_stop; $start_call; rel_dry_test_watch_stop; printf 'sub-ok')
[[ "\$out" == "sub-ok" ]] || { echo "unexpected cmdsub output: \$out" >&2; exit 5; }
kill -0 "\$parent_pid" 2>/dev/null || { echo "watcher died after cmdsub" >&2; exit 6; }

( ( rel_dry_test_watch_stop ) )
kill -0 "\$parent_pid" 2>/dev/null || { echo "watcher died after nested subshell" >&2; exit 7; }

printf '\nAFTER_SUBSHELL\n' >&2
if [[ "$mode" == interrupt ]]; then
    sleep 15 </dev/null >/dev/null 2>&1 &
    wait_pid=\$!
    printf '%s\n' "\$wait_pid" >"$d/wait.pid"
    printf '%s\n' "\$\$" >"$d/driver.pid"
    wait "\$wait_pid" || true
    exit 99
fi
exit 0
DRV

                cat >"$d/wrapper.sh" <<WRAP
set -u
rc=0
"$sh" "$d/driver.sh" || rc=\$?
wp=\$(cat "$d/wait.pid" 2>/dev/null || true)
[[ -z "\$wp" ]] || kill -KILL "\$wp" 2>/dev/null || true
printf '%s\n' "\$rc" >"$d/rc"
exit 0
WRAP
                chmod +x "$d/driver.sh" "$d/wrapper.sh"

                (
                    unset NO_COLOR CODEO_PROGRESS
                    export TERM=xterm-256color
                    perl -e '$SIG{INT} = $SIG{QUIT} = "DEFAULT"; exec @ARGV or die "exec: $!\n"' \
                        "$pty_run" "$d/tty" "$sh $d/wrapper.sh" </dev/null >/dev/null 2>&1
                ) &
                runner=$!

                if [[ $mode == interrupt ]]; then
                    for ((i = 0; i < 100; i++)); do
                        [[ -s "$d/driver.pid" ]] && break
                        kill -0 "$runner" 2>/dev/null || break
                        sleep 0.05
                    done
                    dpid=$(cat "$d/driver.pid" 2>/dev/null || true)
                    if [[ -n "$dpid" ]]; then
                        sleep 0.1
                        kill -INT "$dpid" 2>/dev/null || true
                    else
                        fail "rel-watch ($kind/$mode/$sh): driver never recorded pid"
                    fi
                fi

                for ((i = 0; i < 100; i++)); do
                    kill -0 "$runner" 2>/dev/null || break
                    sleep 0.1
                done
                if kill -0 "$runner" 2>/dev/null; then
                    fail "rel-watch ($kind/$mode/$sh): PTY runner hung"
                    kill -KILL "$runner" 2>/dev/null || true
                fi
                wait "$runner" 2>/dev/null || true

                rc=$(cat "$d/rc" 2>/dev/null || echo missing)
                [[ "$rc" == "$expect_rc" ]] || fail "rel-watch ($kind/$mode/$sh): expected exit $expect_rc, got $rc; tty=$(cat "$d/tty" 2>/dev/null || true)"

                wpid=$(cat "$d/watch.pid" 2>/dev/null || true)
                [[ -n "$wpid" ]] || fail "rel-watch ($kind/$mode/$sh): missing watcher pid"
                if [[ -n "$wpid" ]]; then
                    st=""
                    for ((i = 0; i < 20; i++)); do
                        st=$(ps -o stat= -p "$wpid" 2>/dev/null || true)
                        [[ -n "$st" && "$st" != Z* ]] || break
                        sleep 0.05
                    done
                    if [[ -n "$st" && "$st" != Z* ]]; then
                        fail "rel-watch ($kind/$mode/$sh): watcher pid $wpid survived parent $mode"
                        kill -KILL "$wpid" 2>/dev/null || true
                    fi
                fi

                : >"$d/tty.before"
                : >"$d/tty.after"
                awk -v before="$d/tty.before" -v after="$d/tty.after" '
                    {
                        if (!seen) {
                            idx = index($0, "AFTER_SUBSHELL")
                            if (idx > 0) {
                                print substr($0, 1, idx - 1) > before
                                print substr($0, idx + length("AFTER_SUBSHELL")) > after
                                seen = 1
                            } else {
                                print > before
                            }
                        } else {
                            print > after
                        }
                    }
                ' "$d/tty"

                grep -qF 'AFTER_SUBSHELL' "$d/tty" || fail "rel-watch ($kind/$mode/$sh): missing AFTER_SUBSHELL marker"
                LC_ALL=C grep -qF $'\033[?25l' "$d/tty.before" || fail "rel-watch ($kind/$mode/$sh): cursor was not hidden on start"
                ! LC_ALL=C grep -qF $'\033[?25h' "$d/tty.before" || fail "rel-watch ($kind/$mode/$sh): subshell restored cursor prematurely"
                LC_ALL=C grep -qF $'\033[?25h' "$d/tty.after" || fail "rel-watch ($kind/$mode/$sh): parent did not restore cursor on $mode"
                ! grep -q 'Killed' "$d/tty" || fail "rel-watch ($kind/$mode/$sh): emitted 'Killed' on terminal: $(cat "$d/tty")"
            done
        done
    done
}

# Reproduce codeo go [2/7] branch / [6/7] verify: prog_step_start followed by a command substitution calling
# prog_transient_start / prog_transient_clear (as branches_for does), then prog_step_done.
t_codeo_go_subshell_transient_settles_cleanly() {
    local d="$scratch/go-subshell"
    mkdir -p "$d"
    cat >"$d/driver.sh" <<DRV
set -euo pipefail
source "$scratch/libs/codeo.sh"
prog_step_start "[2/7] branch" "checking branches for #760..."
parent_pid=\$prog_spin_pid
[[ -n "\$parent_pid" ]] || { echo "no step spinner started" >&2; exit 2; }
out=\$(prog_transient_start "looking up branches..."; prog_transient_clear; printf 'fix/760-example')
[[ "\$out" == "fix/760-example" ]] || { echo "unexpected branch output: \$out" >&2; exit 3; }
kill -0 "\$parent_pid" 2>/dev/null || { echo "step spinner died during command substitution" >&2; exit 4; }
prog_step_done "[2/7] branch" "fix/760-example"
! kill -0 "\$parent_pid" 2>/dev/null || { echo "step spinner survived prog_step_done" >&2; exit 5; }
: >"$d/done"
DRV
    (
        unset NO_COLOR CODEO_PROGRESS
        export TERM=xterm-256color
        "$pty_run" "$d/tty" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
    ) || fail "codeo go subshell driver exited non-zero: $(cat "$d/tty" 2>/dev/null || true)"
    [[ -e "$d/done" ]] || fail "codeo go subshell driver did not finish: $(cat "$d/tty" 2>/dev/null || true)"
    ! grep -q 'Killed' "$d/tty" || fail "codeo go subshell emitted 'Killed': $(cat "$d/tty")"
    grep -qF '[2/7] branch  fix/760-example' "$d/tty" || fail "step did not settle cleanly: $(cat "$d/tty")"
}

t_install_subshell_say_run_step_no_orphan() {
    local d="$scratch/install-subshell"
    mkdir -p "$d"
    {
        extract_funcs "$repo/install.sh" '^say[(][)]' '^# Progress feedback helpers'
        cat "$scratch/libs/install.sh"
        extract_funcs "$repo/install.sh" '^inst_step_start[(][)]' '^repo_url='
        extract_funcs "$repo/install.sh" '^last_line[(][)]' '^# claude_step '
    } >"$d/lib.sh"
    cat >"$d/driver.sh" <<DRV
set -euo pipefail
source "$d/lib.sh"
inst_spin_start "parent-work..."
parent_pid=\$inst_spin_pid
[[ -n "\$parent_pid" ]] || { echo "no parent spinner" >&2; exit 2; }
(
    say "from subshell"
    run_step "sub-check" agy printf 'sub-cmd-output\n'
    inst_spin_start "orphan-attempt..."
)
kill -0 "\$parent_pid" 2>/dev/null || { echo "parent spinner died after subshell" >&2; exit 3; }
inst_spin_stop
! kill -0 "\$parent_pid" 2>/dev/null || { echo "parent spinner survived inst_spin_stop" >&2; exit 4; }
command sleep 0.2
my_pgid=\$(ps -o pgid= -p \$\$ 2>/dev/null | tr -d ' ')
[[ -n "\$my_pgid" ]] || { echo "could not read pgid" >&2; exit 6; }
ps -Ao pid=,ppid=,pgid=,stat=,comm= >"$d/ps.out" 2>/dev/null || true
awk -v pg="\$my_pgid" -v me="\$\$" '
    {
        pid[NR] = \$1; ppid[\$1] = \$2; pgid[NR] = \$3; stat[NR] = \$4; comm[NR] = \$5
    }
    END {
        a = me
        while (a != "" && a != "0" && !(a in anc)) {
            anc[a] = 1
            a = ppid[a]
        }
        for (i = 1; i <= NR; i++) {
            c = comm[i]
            sub(/^.*\//, "", c)
            if (pgid[i] == pg && !(pid[i] in anc) && substr(stat[i], 1, 1) != "Z" && c != "ps") {
                print pid[i] ":" c
            }
        }
    }
' "$d/ps.out" >"$d/survivors" || true
if [[ -s "$d/survivors" ]]; then
    exit 5
fi
: >"$d/done"
DRV
    (
        unset NO_COLOR CODEO_PROGRESS
        export TERM=xterm-256color
        "$pty_run" "$d/tty" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
    ) || fail "install subshell say/run_step driver failed (survivors=$(cat "$d/survivors" 2>/dev/null || true)): $(cat "$d/tty" 2>/dev/null || true)"
    [[ -e "$d/done" ]] || fail "install subshell say/run_step driver did not finish"
    [[ ! -s "$d/survivors" ]] || fail "orphaned processes survived subshell say/run_step/inst_spin_start: $(cat "$d/survivors")"
    ! grep -q 'Killed' "$d/tty" || fail "install subshell emitted 'Killed': $(cat "$d/tty")"
    grep -qF 'install: from subshell' "$d/tty" || fail "missing say output: $(cat "$d/tty")"
    grep -qF 'sub-cmd-output' "$d/tty" || fail "missing run_step output: $(cat "$d/tty")"
    LC_ALL=C grep -qF $'\033[?25h' "$d/tty" || fail "cursor was not restored"
}

t_install_agy_single_engine_tty_lifecycle() {
    local sp_sha mode d runner i rc p s
    sp_sha=$(awk '/^SUPERPOWERS_SHA=/ { sub(/^SUPERPOWERS_SHA=/, ""); print; exit }' "$repo/install.sh")
    [[ -n "$sp_sha" ]] || { fail "could not read SUPERPOWERS_SHA from install.sh"; return 0; }

    for mode in both codeo-only sp-only fail-codeo fail-sp; do
        d="$scratch/agy-tty-$mode"
        mkdir -p "$d/bin" "$d/home" "$d/agy-plugins" "$d/tmp"
        case "$mode" in
            codeo-only)
                mkdir -p "$d/agy-plugins/superpowers"
                ;;
            sp-only)
                mkdir -p "$d/agy-plugins/codeo"
                printf '{"name":"codeo","version":"1.15.0"}\n' >"$d/agy-plugins/codeo/plugin.json"
                ;;
        esac

        cat >"$d/bin/gh" <<'GHSTUB'
#!/usr/bin/env bash
exit 0
GHSTUB
        chmod +x "$d/bin/gh"

        cat >"$d/bin/git" <<GITSTUB
#!/usr/bin/env bash
set -euo pipefail
if [[ "\${1:-}" == ls-remote ]]; then
    printf '1111111111111111111111111111111111111111\trefs/tags/v1.15.0\n'
    exit 0
fi
if [[ "\${1:-}" == clone ]]; then
    dest=\${!#}
    mkdir -p "\$dest"
    exit 0
fi
if [[ "\${1:-}" == -C ]]; then
    dir=\$2
    case "\$dir" in
        */superpowers) printf '%s\n' "$sp_sha" ;;
        *) printf '1111111111111111111111111111111111111111\n' ;;
    esac
    exit 0
fi
exit 0
GITSTUB
        chmod +x "$d/bin/git"

        cat >"$d/bin/agy" <<AGYSTUB
#!/usr/bin/env bash
set -euo pipefail
command sleep 0.25
src=\${!#}
name=\$(basename "\$src")
if [[ "\${STUB_AGY_FAIL:-}" == "\$name" ]]; then
    printf '  [err]   %s install failed\n' "\$name" >&2
    exit 1
fi
mkdir -p "\$CODEO_AGY_PLUGINS_DIR/\$name"
if [[ "\$name" == codeo ]]; then
    printf '{"name":"codeo","version":"1.15.0"}\n' >"\$CODEO_AGY_PLUGINS_DIR/codeo/plugin.json"
fi
printf '  [ok]    %s\n' "\$name"
printf '          Installed to %s/%s\n' "\$CODEO_AGY_PLUGINS_DIR" "\$name"
AGYSTUB
        chmod +x "$d/bin/agy"

        local fail_target="" expect_rc=0
        case "$mode" in
            fail-codeo) fail_target=codeo; expect_rc=1; mkdir -p "$d/agy-plugins/superpowers" ;;
            fail-sp) fail_target=superpowers; expect_rc=1 ;;
        esac

        cat >"$d/wrapper.sh" <<WRAP
#!/usr/bin/env bash
set -u
export HOME="$d/home"
export TMPDIR="$d/tmp"
export CODEO_AGY_PLUGINS_DIR="$d/agy-plugins"
export CODEO_NO_GH_AUTH=1
export STUB_AGY_FAIL="$fail_target"
export PATH="$d/bin:\$PATH"
printf '%s\n' "\$\$" >"$d/wrapper.pid"
rc=0
"$bash_abs" "$repo/install.sh" --plugin-only --version v1.15.0 --engine agy || rc=\$?
printf '%s\n' "\$rc" >"$d/rc"
command sleep 0.25
my_pgid=\$(ps -o pgid= -p \$\$ 2>/dev/null | tr -d ' ')
if [[ -z "\$my_pgid" ]]; then
    printf 'missing-pgid\n' >"$d/survivors"
else
    ps -Ao pid=,ppid=,pgid=,stat=,comm= >"$d/ps.out" 2>/dev/null || true
    awk -v pg="\$my_pgid" -v me="\$\$" '
        {
            pid[NR] = \$1; ppid[\$1] = \$2; pgid[NR] = \$3; stat[NR] = \$4; comm[NR] = \$5
        }
        END {
            a = me
            while (a != "" && a != "0" && !(a in anc)) {
                anc[a] = 1
                a = ppid[a]
            }
            for (i = 1; i <= NR; i++) {
                c = comm[i]
                sub(/^.*\//, "", c)
                if (pgid[i] == pg && !(pid[i] in anc) && substr(stat[i], 1, 1) != "Z" && c != "ps") {
                    print pid[i] ":" c
                }
            }
        }
    ' "$d/ps.out" >"$d/survivors" || true
fi
: >"$d/done"
exit 0
WRAP
        chmod +x "$d/wrapper.sh"

        (
            unset NO_COLOR CODEO_PROGRESS
            export TERM=xterm-256color
            "$pty_run" "$d/tty" "$bash_abs $d/wrapper.sh" </dev/null >/dev/null 2>&1
        ) &
        runner=$!
        for ((i = 0; i < 100; i++)); do
            kill -0 "$runner" 2>/dev/null || break
            sleep 0.1
        done
        if kill -0 "$runner" 2>/dev/null; then
            fail "agy-tty ($mode): PTY runner did not exit (possible orphaned spinner holding PTY)"
            for s in $(cat "$d/survivors" 2>/dev/null || true); do
                kill -KILL "${s%%:*}" 2>/dev/null || true
            done
            p=$(cat "$d/wrapper.pid" 2>/dev/null || true)
            if [[ -n "$p" ]]; then
                # shellcheck disable=SC2046
                kill -KILL $(pgrep -P "$p" 2>/dev/null) "$p" 2>/dev/null || true
            fi
            kill -KILL "$runner" 2>/dev/null || true
        fi
        wait "$runner" 2>/dev/null || true

        [[ -e "$d/done" ]] || fail "agy-tty ($mode): wrapper did not reach completion"
        rc=$(cat "$d/rc" 2>/dev/null || echo missing)
        [[ "$rc" == "$expect_rc" ]] || fail "agy-tty ($mode): expected exit $expect_rc, got $rc; tty=$(cat "$d/tty" 2>/dev/null || true)"
        [[ ! -s "$d/survivors" ]] || fail "agy-tty ($mode): lingering background process(es): $(cat "$d/survivors")"
        ! grep -q 'Killed' "$d/tty" || fail "agy-tty ($mode): emitted 'Killed': $(cat "$d/tty")"
        LC_ALL=C grep -qF $'\033[?25h' "$d/tty" || fail "agy-tty ($mode): terminal cursor was not restored"
        if [[ "$expect_rc" == 0 ]]; then
            case "$mode" in
                both)
                    grep -qF '[ok]    superpowers' "$d/tty" || fail "agy-tty ($mode): missing superpowers output"
                    grep -qF '[ok]    codeo' "$d/tty" || fail "agy-tty ($mode): missing codeo output"
                    ;;
                codeo-only)
                    grep -qF '[ok]    codeo' "$d/tty" || fail "agy-tty ($mode): missing codeo output"
                    ;;
                sp-only)
                    grep -qF '[ok]    superpowers' "$d/tty" || fail "agy-tty ($mode): missing superpowers output"
                    ;;
            esac
            if LC_ALL=C grep -E '\[ok\].*installing plugins\.\.\.|installing plugins\.\.\..*\[ok\]' <(tr '\r' '\n' <"$d/tty") >/dev/null; then
                fail "agy-tty ($mode): agy plugin install output overlapped with spinner text"
            fi
        else
            grep -qF 'install failed' "$d/tty" || fail "agy-tty ($mode): missing expected failure message: $(cat "$d/tty")"
        fi
        local leaked
        leaked=$(find "$d/tmp" -maxdepth 1 -name 'codeo-agy*' 2>/dev/null || true)
        [[ -z "$leaked" ]] || fail "agy-tty ($mode): leaked temp dir(s): $leaked"
    done
}

prepare_libs

for fn in \
    t_inst_spin_stop_returns_and_reaps \
    t_prog_spin_stop_returns_and_reaps \
    t_pool_spin_stop_returns_and_reaps \
    t_cap_spin_stop_returns_and_reaps \
    t_spinner_ticks_do_not_busy_loop_when_read_refused \
    t_gate_kill_group_waits_when_read_refused \
    t_all_read_tick_sites_silence_refused_open_and_check_status \
    t_lib_ui_comment_not_limited_to_bash_5_2 \
    t_subshell_does_not_kill_parent_spinner \
    t_release_watch_owner_exit_and_interrupt \
    t_codeo_go_subshell_transient_settles_cleanly \
    t_install_subshell_say_run_step_no_orphan \
    t_install_agy_single_engine_tty_lifecycle; do
    current=$fn
    "$fn"
done

if ((failures > 0)); then
    printf '%d failure(s)\n' "$failures"
    exit 1
fi
echo "ok: spinner-stops.test.sh"
