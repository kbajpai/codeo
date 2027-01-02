#!/usr/bin/env bash
# Shared plain-bash terminal progress UI helper for codeo plugin scripts (sourced; safe under
# `set -euo pipefail` and `set -uo pipefail`; bash 3.2 and BSD/macOS portable).
#
# All progress output goes to stderr. stdout and exit codes are never altered.
#
# Environment:
#   NO_COLOR        when non-empty, disables ANSI colour, escape codes, and cursor sequences on TTY
#   CODEO_PROGRESS  0 suppresses all progress; 1 emits plain progress lines on non-TTY stderr
#   TERM            "dumb" or empty selects ASCII spinner frames (-\|/)
#   LC_ALL/LC_CTYPE/LANG  UTF-8 locale selects rotating-square frames (◰ ◳ ◲ ◱), else ASCII

_ui_spin_pid=""
_ui_spin_owner=""
_ui_cursor_hidden=0
_ui_cursor_owner=""
_ui_step_t=0
_ui_step_tag=""
_ui_step_msg=""
_ui_tick=""
_ui_erase_w=96

# ui_fmt_secs <secs>: format non-negative integer seconds as "45s", "1m 48s", or "12m 05s".
ui_fmt_secs() {
    local s=${1:-0}
    case "$s" in
        "" | *[!0-9]*) s=0 ;;
    esac
    s=$((10#$s))
    if ((s >= 60)); then
        printf '%dm %02ds' "$((s / 60))" "$((s % 60))"
    else
        printf '%ds' "$s"
    fi
}

# ui_is_tty: true when stderr is an interactive terminal and progress is not disabled.
ui_is_tty() {
    [[ -t 2 && "${CODEO_PROGRESS:-}" != 0 ]]
}

# ui_use_color: true when stderr is a progress-enabled TTY and NO_COLOR is unset/empty.
ui_use_color() {
    ui_is_tty && [[ -z "${NO_COLOR:-}" ]]
}

# ui_is_utf8: true when TERM is usable (not empty or dumb) and the active locale indicates UTF-8.
ui_is_utf8() {
    local term=${TERM:-} loc=${LC_ALL:-${LC_CTYPE:-${LANG:-}}}
    [[ -n "$term" && "$term" != dumb ]] || return 1
    case "$loc" in
        *[Uu][Tt][Ff]-8* | *[Uu][Tt][Ff]8*) return 0 ;;
        *) return 1 ;;
    esac
}

# ui_tick_init: cache fractional sleep interval (0.12) or 1s fallback in _ui_tick (in-process).
ui_tick_init() {
    if [[ -n "$_ui_tick" ]]; then
        return 0
    fi
    if command -v sleep >/dev/null 2>&1 && sleep 0.05 >/dev/null 2>&1; then
        _ui_tick=0.12
    else
        _ui_tick=1
    fi
}

# ui_tick_interval: print the cached tick interval (0.12 or 1).
ui_tick_interval() {
    ui_tick_init
    printf '%s' "$_ui_tick"
}

# ui_cursor_hide / ui_cursor_show: hide/restore cursor on ANSI-capable TTYs (never emits under NO_COLOR or non-TTY).
ui_cursor_hide() {
    if ui_use_color && [[ "$_ui_cursor_hidden" == 0 ]]; then
        printf '\033[?25l' >&2 2>/dev/null || true
        _ui_cursor_hidden=1
        _ui_cursor_owner=${BASH_SUBSHELL:-0}
    fi
}

ui_cursor_show() {
    if [[ "$_ui_cursor_hidden" == 1 && "${BASH_SUBSHELL:-0}" == "${_ui_cursor_owner:-0}" ]]; then
        _ui_cursor_hidden=0
        _ui_cursor_owner=""
        if ui_use_color; then
            printf '\033[?25h' >&2 2>/dev/null || true
        fi
    fi
}

# ui_spin_stop: terminate any active spinner, restore the cursor, and erase the transient TTY line.
ui_spin_stop() {
    if [[ -n "$_ui_spin_pid" ]]; then
        [[ "${BASH_SUBSHELL:-0}" == "${_ui_spin_owner:-0}" ]] || return 0
        # SIGKILL, not SIGTERM: Bash (seen on 4.4, 5.2 and 5.3) can drop a TERM sent while the subshell
        # is starting when the caller traps TERM, and wait would never return. KILL skips the spinner's
        # trap, so its children (the sleep tick, on Bash 3.2 or where the timed read is refused) are
        # killed first. STOP freezes it before that, so it cannot report the killed sleep ("Killed") or
        # start another after pgrep has looked.
        local child
        kill -STOP "$_ui_spin_pid" 2>/dev/null || true
        if command -v pgrep >/dev/null 2>&1; then
            for child in $(pgrep -P "$_ui_spin_pid" 2>/dev/null || true); do
                kill -KILL "$child" 2>/dev/null || true
            done
        fi
        kill -KILL "$_ui_spin_pid" 2>/dev/null || true
        wait "$_ui_spin_pid" 2>/dev/null || true
        _ui_spin_pid=""
        _ui_spin_owner=""
        if ui_is_tty; then
            if ui_use_color; then
                ui_cursor_show
                printf '\r\033[K' >&2 2>/dev/null || true
            else
                printf '\r%*s\r' "$_ui_erase_w" '' >&2 2>/dev/null || true
            fi
        fi
    fi
    ui_cursor_show
}

# ui_spin_start <label> [<elapsed-offset>]: animate a spinner on TTY stderr (or emit one plain line when
# non-TTY and CODEO_PROGRESS=1). Always silent when CODEO_PROGRESS=0.
ui_spin_start() {
    local label=$1 offset=${2:-0}
    if [[ -n "$_ui_spin_pid" && "${BASH_SUBSHELL:-0}" != "${_ui_spin_owner:-0}" ]]; then
        return 0
    fi
    ui_spin_stop
    [[ "${CODEO_PROGRESS:-}" != 0 ]] || return 0
    if ! ui_is_tty; then
        if [[ "${CODEO_PROGRESS:-}" == 1 ]]; then
            printf '  %s\n' "$label" >&2 2>/dev/null || true
        fi
        return 0
    fi
    local tick use_utf8=0 use_color=0
    ui_tick_init
    tick=$_ui_tick
    ui_is_utf8 && use_utf8=1
    ui_use_color && use_color=1
    ui_cursor_hide
    (
        sp=""
        trap '[ -z "$sp" ] || kill "$sp" 2>/dev/null || true; exit 0' INT TERM HUP
        local i=0 start_s=$SECONDS elapsed ef f rr
        while :; do
            elapsed=$((offset + SECONDS - start_s))
            ef=$(ui_fmt_secs "$elapsed")
            if [[ "$use_utf8" == 1 ]]; then
                case $((i % 4)) in
                    0) f='◰' ;;
                    1) f='◳' ;;
                    2) f='◲' ;;
                    *) f='◱' ;;
                esac
            else
                case $((i % 4)) in
                    0) f='-' ;;
                    1) f='\' ;;
                    2) f='|' ;;
                    *) f='/' ;;
                esac
            fi
            if [[ "$use_color" == 1 ]]; then
                printf '\r  \033[36m%s\033[0m %s (%s)\033[K' "$f" "$label" "$ef" >&2 2>/dev/null || exit 0
            else
                printf '\r  %s %-74s (%s)   ' "$f" "$label" "$ef" >&2 2>/dev/null || exit 0
            fi
            # Only a status above 128 (the timeout) is a tick: where <> <(:) is refused (macOS/BSD)
            # read fails at once, and the loop would spin without it.
            rr=0
            if [[ ${BASH_VERSINFO[0]:-0} -ge 4 ]]; then
                read -r -t "$tick" _ 2>/dev/null <> <(:) || rr=$?
            fi
            if ((rr <= 128)); then
                command -v sleep >/dev/null 2>&1 || exit 0
                sleep "$tick" &
                sp=$!
                wait "$sp" || exit 0
                sp=""
            fi
            i=$((i + 1))
        done
    ) </dev/null &
    _ui_spin_pid=$!
    _ui_spin_owner=${BASH_SUBSHELL:-0}
}

# ui_step_start <tag> <msg> [<announce:0|1>]: start a named step with live spinner on TTY; on non-TTY
# prints a plain line only when CODEO_PROGRESS=1 or announce=1 (and CODEO_PROGRESS != 0).
ui_step_start() {
    local tag=$1 msg=$2 announce=${3:-0}
    _ui_step_t=$SECONDS
    _ui_step_tag=$tag
    _ui_step_msg=$msg
    [[ "${CODEO_PROGRESS:-}" != 0 ]] || return 0
    if ui_is_tty; then
        ui_spin_start "$tag  $msg"
    elif [[ "${CODEO_PROGRESS:-}" == 1 || "$announce" == 1 ]]; then
        printf '  %s  %s\n' "$tag" "$msg" >&2 2>/dev/null || true
    fi
}

# ui_step_done <tag> <msg> [<announce:0|1>]: settle a completed step with ✓ and formatted elapsed time.
ui_step_done() {
    local tag=${1:-$_ui_step_tag} msg=${2:-$_ui_step_msg} announce=${3:-0} ef
    ef=$(ui_fmt_secs "$((SECONDS - _ui_step_t))")
    ui_spin_stop
    _ui_step_tag=""
    _ui_step_msg=""
    [[ "${CODEO_PROGRESS:-}" != 0 ]] || return 0
    if ui_use_color; then
        printf '  \033[32m✓\033[0m %s  %s (%s)\n' "$tag" "$msg" "$ef" >&2 2>/dev/null || true
    elif ui_is_tty; then
        printf '  ✓ %s  %s (%s)\n' "$tag" "$msg" "$ef" >&2 2>/dev/null || true
    elif [[ "${CODEO_PROGRESS:-}" == 1 || "$announce" == 1 ]]; then
        printf '  %s  %s (%s)\n' "$tag" "$msg" "$ef" >&2 2>/dev/null || true
    fi
}

# ui_step_fail <tag> <msg> [<announce:0|1>]: settle a failed step with ✗ and formatted elapsed time.
ui_step_fail() {
    local tag=${1:-$_ui_step_tag} msg=${2:-$_ui_step_msg} announce=${3:-0} ef
    ef=$(ui_fmt_secs "$((SECONDS - _ui_step_t))")
    ui_spin_stop
    _ui_step_tag=""
    _ui_step_msg=""
    [[ "${CODEO_PROGRESS:-}" != 0 ]] || return 0
    if ui_use_color; then
        printf '  \033[31m✗\033[0m %s  %s (%s)\n' "$tag" "$msg" "$ef" >&2 2>/dev/null || true
    elif ui_is_tty; then
        printf '  ✗ %s  %s (%s)\n' "$tag" "$msg" "$ef" >&2 2>/dev/null || true
    elif [[ "${CODEO_PROGRESS:-}" == 1 || "$announce" == 1 ]]; then
        printf '  %s  %s (%s)\n' "$tag" "$msg" "$ef" >&2 2>/dev/null || true
    fi
}

# ui_notice <kind:warn|pass|fail> <text>: emit a lasting notice line on stderr (clearing any TTY spinner first).
ui_notice() {
    local kind=$1 text=$2 mark='!' code=33
    [[ "${CODEO_PROGRESS:-}" != 0 ]] || return 0
    case "$kind" in
        pass) mark='✓' code=32 ;;
        fail) mark='✗' code=31 ;;
        *) mark='!' code=33 ;;
    esac
    if ui_use_color; then
        printf '\r\033[K  \033[%sm%s\033[0m %s\n' "$code" "$mark" "$text" >&2 2>/dev/null || true
    elif ui_is_tty; then
        printf '\r%*s\r  %s %s\n' "$_ui_erase_w" '' "$mark" "$text" >&2 2>/dev/null || true
    elif [[ "${CODEO_PROGRESS:-}" == 1 ]]; then
        printf '  %s %s\n' "$mark" "$text" >&2 2>/dev/null || true
    fi
}

# ui_done_summary <total_secs> [<next_cmd>]: print a closing summary line on TTY stderr (or non-TTY when CODEO_PROGRESS=1).
ui_done_summary() {
    local total=${1:-0} next=${2:-} ef
    [[ "${CODEO_PROGRESS:-}" != 0 ]] || return 0
    ui_is_tty || [[ "${CODEO_PROGRESS:-}" == 1 ]] || return 0
    ef=$(ui_fmt_secs "$total")
    if [[ -n "$next" ]]; then
        printf 'Done in %s · Next: %s\n' "$ef" "$next" >&2 2>/dev/null || true
    else
        printf 'Done in %s\n' "$ef" >&2 2>/dev/null || true
    fi
}

# ui_cleanup: safe EXIT/INT/TERM handler that stops any spinner and restores cursor visibility.
ui_cleanup() {
    ui_spin_stop
}
