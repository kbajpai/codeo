#!/usr/bin/env bash
# A stand-in for timeout or gtimeout, named by the symlink it is called through. Never bounds anything.
#
#   TIMEOUT_STUB_LOG   a file that gets one line per call: the name it was called as, then its arguments
#   TIMEOUT_STUB_EXIT  when set, exit with that code without running the command (124 replays a timeout, 137 a kill)
#
# Otherwise it drops a leading `-k <n>` and the duration and runs the rest, with that command's exit status.
set -uo pipefail
[[ -z "${TIMEOUT_STUB_LOG:-}" ]] || printf '%s %s\n' "${0##*/}" "$*" >> "$TIMEOUT_STUB_LOG"
[[ -z "${TIMEOUT_STUB_EXIT:-}" ]] || exit "$TIMEOUT_STUB_EXIT"
[[ "${1:-}" != -k ]] || shift 2
shift
exec "$@"
