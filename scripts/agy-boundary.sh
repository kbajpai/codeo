#!/usr/bin/env bash
# Runs a command against agy's throwaway second OS user (lib/agy-boundary.sh): the canary and the
# tests use this; review.sh sources the library directly.
#
#   agy-boundary.sh session <a|b> --checkout <dir> --scratch <dir> [--stage <dir>] [--agy <cmd>] -- <cmd> [args...]
#                               bring the boundary up (profile a: the user reads the checkout;
#                               profile b: it cannot), run <cmd> [args...] <state-path> as the invoking
#                               user, tear the boundary down on every ending (exit, SIGTERM, SIGINT,
#                               SIGHUP) and exit with the command's status. The scratch directory must be
#                               empty; --stage names a directory whose contents are copied into it (links
#                               stay links) and handed to the user. --agy names the agy command
#                               to copy (default agy). When a check fails it prints
#                               `codeo: agy boundary not set up: <check> — <detail>` and exits 3.
#   agy-boundary.sh exec <state> [--cwd <dir>] -- <argv...>
#                               run argv as that run's user (sudo -n runuser, a clean environment, its home)
#   agy-boundary.sh reap        remove every throwaway user whose run has ended without cleaning up
#                               (after SIGKILL, say) and print `reaped: <user>` for each
#   agy-boundary.sh -h | --help
#
# Needs Linux and passwordless sudo; with either missing the first failing check is named. The state
# directory is ${XDG_STATE_HOME:-$HOME/.local/state}/codeo/agy-boundary.
# Exit codes: 0 ok (or the command's status); 2 a usage error; 3 the boundary could not be set up.
# The variables the library sets (boundary_*, _b_*) are not visible to shellcheck here.
# shellcheck disable=SC2154
set -euo pipefail

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../lib/agy-boundary.sh
source "$plugin_root/lib/agy-boundary.sh"

usage() {
    cat <<'EOF'
usage: agy-boundary.sh session <a|b> --checkout <dir> --scratch <dir> [--stage <dir>] [--agy <cmd>] -- <cmd> [args...]
       agy-boundary.sh exec <state> [--cwd <dir>] -- <argv...>
       agy-boundary.sh reap
       agy-boundary.sh -h | --help

ENVIRONMENT
  CODEO_BOUNDARY_BACKEND  auto (default: prefer unprivileged bwrap, fall back to os-user), bwrap, or os-user
EOF
}

die_usage() {
    echo "codeo: $*" >&2
    usage >&2
    exit 2
}

child=
down_and_exit() {
    local status=$1 i
    if [[ -n $child ]] && kill -0 "$child" 2>/dev/null; then
        kill -TERM "$child" 2>/dev/null || true
        for ((i = 0; i < 30; i++)); do
            kill -0 "$child" 2>/dev/null || break
            sleep 0.1
        done
        kill -KILL "$child" 2>/dev/null || true
        wait "$child" 2>/dev/null || true
    fi
    boundary_down
    trap - EXIT
    exit "$status"
}

cmd_session() {
    local profile=${1:-} checkout='' scratch='' stage='' agy=agy rc=0
    [[ $profile == a || $profile == b ]] || die_usage "session takes a profile, a or b"
    shift
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --checkout) [[ $# -ge 2 ]] || die_usage "--checkout takes a directory"; checkout=$2; shift 2 ;;
            --scratch) [[ $# -ge 2 ]] || die_usage "--scratch takes a directory"; scratch=$2; shift 2 ;;
            --stage) [[ $# -ge 2 ]] || die_usage "--stage takes a directory"; stage=$2; shift 2 ;;
            --agy) [[ $# -ge 2 ]] || die_usage "--agy takes a command"; agy=$2; shift 2 ;;
            --) shift; break ;;
            *) die_usage "unknown argument '$1'" ;;
        esac
    done
    [[ -n $checkout && -n $scratch && $# -gt 0 ]] || die_usage "session needs --checkout, --scratch and a command after --"
    trap 'boundary_down' EXIT
    trap 'down_and_exit 143' TERM
    trap 'down_and_exit 130' INT
    trap 'down_and_exit 129' HUP
    boundary_up "$profile" "$checkout" "$scratch" "$agy" "$stage" || rc=$?
    if [[ $rc -eq 2 ]]; then
        echo "codeo: $boundary_failure" >&2
        exit 2
    elif [[ $rc -ne 0 ]]; then
        echo "codeo: agy boundary not set up: $boundary_failure" >&2
        exit 3
    fi
    # In the background so a signal is handled at once; stdin kept; fd 9 (the lock) closed for it.
    exec 7<&0
    "$@" "$boundary_state" <&7 7<&- 9>&- &
    child=$!
    exec 7<&-
    rc=0
    wait "$child" || rc=$?
    child=
    exit "$rc"
}

cmd_exec() {
    local state=${1:-} cwd=''
    [[ -n $state ]] || die_usage "exec takes a state file"
    shift
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --cwd) [[ $# -ge 2 ]] || die_usage "--cwd takes a directory"; cwd=$2; shift 2 ;;
            --) shift; break ;;
            *) die_usage "unknown argument '$1'" ;;
        esac
    done
    [[ $# -gt 0 ]] || die_usage "exec needs a command after --"
    [[ -f $state ]] || { echo "codeo: no state file $state" >&2; exit 2; }
    _b_read_state "$state" || { echo "codeo: $state names no throwaway user" >&2; exit 2; }
    if [[ $_b_backend == bwrap ]]; then
        _b_bwrap_home_ok "$_b_home" "$_b_user" && [[ -d $_b_home && ! -L $_b_home ]] || {
            echo "codeo: $state names no usable home" >&2
            exit 2
        }
        [[ $_b_scratch == /* && $_b_scratch != / && -d $_b_scratch && ! -L $_b_scratch ]] || {
            echo "codeo: $state names no usable scratch directory" >&2
            exit 2
        }
        [[ $_b_agy == /* && -f $_b_agy && -x $_b_agy && ! -L $_b_agy && $_b_agy != */snap ]] || {
            echo "codeo: $state names no usable agy binary" >&2
            exit 2
        }
        [[ $_b_profile == a || $_b_profile == b ]] || {
            echo "codeo: $state names no usable profile" >&2
            exit 2
        }
        if [[ $_b_profile == a ]]; then
            [[ $_b_checkout == /* && -d $_b_checkout && ! -L $_b_checkout ]] || {
                echo "codeo: $state names no usable checkout directory" >&2
                exit 2
            }
        fi
        boundary_prefix_for_bwrap "$_b_home" "$_b_agy" "$_b_scratch" "$_b_profile" "$_b_checkout"
    else
        _b_home_ok "$_b_home" "$_b_user" || { echo "codeo: $state names no usable home" >&2; exit 2; }
        boundary_prefix_for "$_b_user" "$_b_home"
    fi
    if [[ -n $cwd ]]; then
        exec "${boundary_prefix[@]}" bash -c 'cd -- "$1" && shift && exec "$@"' _ "$cwd" "$@"
    fi
    exec "${boundary_prefix[@]}" "$@"
}

[[ $# -gt 0 ]] || { usage >&2; exit 2; }
case "$1" in
    -h | --help) usage ;;
    session) shift; cmd_session "$@" ;;
    exec) shift; cmd_exec "$@" ;;
    reap) boundary_reap ;;
    *) die_usage "unknown command '$1'" ;;
esac
