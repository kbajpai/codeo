#!/usr/bin/env bash
# Live run of `codeo update` across a real host pool, run on the pool's controller and recorded in one log.
# Not part of tests/run.sh (the name is not *.test.sh). It steps every worker of pool.conf back to an older
# release, then brings the pool forward with a plain `codeo update`, so it changes real machines.
#
# Needs: a pool controller with `codeo` on PATH (or CODEO_BIN), ssh, and the workers in pool.conf.
#
#   bash tests/update-live.sh --from <tag> [--out <file>]
#       --from <tag>   the release to step the workers back to, like v1.14.1 (required)
#       --out <file>   the log (default: update-live.log); it is printed too
#       -h, --help     print this help and exit 0
#
# The calls, in order: `codeo update --host <worker> --version <tag>` for each worker, `codeo update --check`
# (must exit 100), `codeo update`, `codeo update --check` (must exit 0). Each worker's `codeo --version` is read
# over ssh before, after the step back and after the update; afterwards it must report the controller's release.
# A failing worker does not stop the others. From the first step back until a plain `codeo update` succeeds, any
# exit (Ctrl-C, SIGTERM and SIGHUP included) runs `codeo update`; if that fails too, the log gives the command.
# The command is also logged before the step back, for a run killed outright, and after a failed final check.
#
# The log holds host names and user names: read it before posting it anywhere.
#
# Environment (all optional):
#   CODEO_BIN         the codeo command (default: codeo from PATH)
#   CODEO_SERVE_HOME  the directory holding pool.conf, found as codeo finds it (else CODEO_HOME, else legacy
#                     ~/codeo or ${XDG_DATA_HOME:-~/.local/share}/codeo)
#
# Exit status: 0 every check passed; 1 a check failed; 2 a usage error, or a precondition is missing (no codeo,
# no ssh, no worker in pool.conf), with nothing run; 130, 143 or 129 when interrupted.
set -euo pipefail

usage() {
    {
        [[ $# -eq 0 ]] || echo "update-live.sh: $1"
        echo 'usage: update-live.sh --from <tag> [--out <file>]'
        echo "Try 'update-live.sh --help' for more information."
    } >&2
    exit 2
}

# help_text: print the header comment (everything up to `set -euo pipefail`) without the leading "# ".
help_text() {
    sed -n '2,/^set -euo pipefail/p' "${BASH_SOURCE[0]}" | grep '^#' | sed 's/^# \{0,1\}//'
}

from=""
log=update-live.log
while (($# > 0)); do
    case "$1" in
        -h | --help) help_text; exit 0 ;;
        --from)
            (($# >= 2)) || usage "--from needs a release"
            [[ "$2" =~ ^v?[0-9]+\.[0-9]+\.[0-9]+$ ]] || usage "--from $2 is not a release like v1.14.1"
            from="v${2#v}"
            shift 2
            ;;
        --out)
            (($# >= 2)) && [[ -n "$2" ]] || usage "--out needs a file"
            log=$2
            shift 2
            ;;
        *) usage "unknown option $1" ;;
    esac
done
[[ -n "$from" ]] || usage "--from is required"

codeo=${CODEO_BIN:-codeo}
command -v "$codeo" >/dev/null 2>&1 || usage "$codeo is not found"
command -v ssh >/dev/null 2>&1 || usage "ssh is not installed"

# serve_home: the directory holding pool.conf; keep in step with serve_home and default_home_for in
# .devcontainer/codeo (codeo update reads it under the built-in codename).
serve_home() {
    local xdg
    if [[ -n "${CODEO_SERVE_HOME:-}" ]]; then
        printf '%s\n' "$CODEO_SERVE_HOME"
    elif [[ -n "${CODEO_HOME:-}" ]]; then
        printf '%s\n' "$CODEO_HOME"
    elif [[ -n "${HOME:-}" && -d "$HOME/codeo" && ! -e "$HOME/codeo/.git" ]]; then
        printf '%s\n' "$HOME/codeo"
    elif [[ "${XDG_DATA_HOME:-}" == /* ]]; then
        xdg=$XDG_DATA_HOME
        while [[ "$xdg" == */ && "$xdg" != / ]]; do xdg=${xdg%/}; done
        printf '%s\n' "${xdg%/}/codeo"
    else
        printf '%s\n' "${HOME:-}/.local/share/codeo"
    fi
}

# Read pool.conf as upd_pool_entries in .devcontainer/codeo does: "name user address [port]".
conf="$(serve_home)/pool.conf"
[[ -f "$conf" && -r "$conf" ]] || usage "no workers: cannot read $conf"
workers=""    # newline-separated "<name> <user> <address> <port>"
bad_lines=""  # line numbers of the entries codeo would refuse
n=0
while IFS= read -r line || [[ -n "$line" ]]; do
    n=$((n + 1))
    line=${line//$'\r'/}
    [[ -n "${line//[[:space:]]/}" && "$line" != \#* ]] || continue
    name="" user="" addr="" port=""
    read -r name user addr port _ <<<"$line" || true
    port=${port:-22}
    if [[ ! "$name" =~ ^[a-z][a-z0-9-]{0,23}$ || "$name" == local ]] ||
        [[ ! "$user" =~ ^[A-Za-z_][A-Za-z0-9_.-]*$ ]] ||
        [[ ! "$addr" =~ ^[A-Za-z0-9._:-]+$ || "$addr" == -* ]] ||
        [[ ! "$port" =~ ^[1-9][0-9]{0,4}$ ]] || ((10#$port > 65535)); then
        bad_lines="$bad_lines $n"
        continue
    fi
    workers="$workers$name $user $addr $port"$'\n'
done <"$conf"
[[ -n "$workers" ]] || usage "no workers in $conf"
workers=${workers%$'\n'}

{ : >"$log"; } 2>/dev/null || usage "cannot write $log"

passes=0
fails=0
restore_needed=0
rc=0
version=""

# A dead stdout (a closed pipe, a dropped session) must not kill the run before it restores, so PIPE is ignored,
# as cmd_update does.
trap '' PIPE

# say <line>: append to the log, then print; a lost terminal never stops the run or the restore.
say() {
    printf '%s\n' "$1" >>"$log"
    printf '%s\n' "$1" 2>/dev/null || true
}
pass() { say "ok $1"; passes=$((passes + 1)); }
fail() { say "FAIL $1: $2"; fails=$((fails + 1)); }

# run <args...>: run codeo, its stdout and stderr logged as they come, then its exit status; sets rc.
run() {
    say ""
    say "\$ codeo $*"
    set +e
    "$codeo" "$@" </dev/null 2>&1 | tee -a "$log"
    rc=${PIPESTATUS[0]}
    set -e
    say "exit status: $rc"
}

# check <what> <expected-rc> <args...>: run codeo and judge its exit status.
check() {
    local what=$1 want=$2
    shift 2
    run "$@"
    if [[ "$rc" -eq "$want" ]]; then
        pass "$what"
    else
        fail "$what" "exit $rc, expected $want"
    fi
}

# version_of <output>: the version on the first "codeo <version>" line, without a leading v, else nothing.
version_of() {
    local v
    v=$(LC_ALL=C sed -n 's/^codeo v\{0,1\}\([0-9][0-9A-Za-z._+-]*\).*/\1/p' <<<"$1")
    printf '%s' "${v%%$'\n'*}"
}

# The directories a worker is searched for codeo in, before its own; the same as upd_remote in .devcontainer/codeo.
# shellcheck disable=SC2016  # $HOME expands on the worker
remote_dirs='$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin'

# worker_version <name> <user> <address> <port> <when>: log the worker's codeo version and set version (empty on
# a failure, which is a FAIL line). The ssh options and the remote PATH are those of upd_remote in
# .devcontainer/codeo.
worker_version() {
    local out st=0
    out=$(ssh -o BatchMode=yes -o ConnectTimeout=5 -o ServerAliveInterval=30 -o ServerAliveCountMax=3 \
        -o ForwardAgent=no -o ClearAllForwardings=yes -p "$4" -- "$2@$3" \
        "bash -lc 'PATH=$remote_dirs:\$PATH; export PATH CODEO_NO_MAN_PAGE=1 GIT_OPTIONAL_LOCKS=0; codeo --version'" \
        </dev/null 2>&1) || st=$?
    version=""
    [[ "$st" -ne 0 ]] || version=$(version_of "$out")
    if [[ -n "$version" ]]; then
        say "worker $1 $5: codeo $version"
    else
        say "$out"
        fail "worker $1 $5" "could not read codeo --version over ssh (exit status $st)"
    fi
}

# worker_versions <when> [<expected>]: read every worker's version; with <expected>, judge each one read.
worker_versions() {
    local name user addr port
    say ""
    while read -r name user addr port; do
        worker_version "$name" "$user" "$addr" "$port" "$1"
        [[ -n "${2:-}" && -n "$version" ]] || continue
        if [[ "$version" == "$2" ]]; then
            pass "worker $name $1: $version"
        else
            fail "worker $name $1" "codeo $version, expected $2"
        fi
    done <<<"$workers"
}

# restore_command: the command that brings the workers forward, with the pool it must be run against.
restore_command() {
    local prefix=""
    if [[ -n "${CODEO_SERVE_HOME:-}" ]]; then
        prefix="CODEO_SERVE_HOME=$CODEO_SERVE_HOME "
    elif [[ -n "${CODEO_HOME:-}" ]]; then
        prefix="CODEO_HOME=$CODEO_HOME "
    fi
    printf '%s%s update' "$prefix" "$codeo"
}

# shellcheck disable=SC2329  # called from the EXIT trap
# finish: runs once, on every exit path. Restores the workers when a plain update has not succeeded yet, then
# prints the summary.
finish() {
    local status=$?
    trap - EXIT
    set +e
    if ((restore_needed)); then
        restore_needed=0
        say ""
        say "restoring the workers; if this does not finish, run: $(restore_command)"
        run update
        if [[ "$rc" -eq 0 ]]; then
            say "restored: codeo update succeeded"
        else
            fail "restore" "restore failed; workers may still be on $from; run: $(restore_command)"
        fi
    fi
    say ""
    say "summary: $passes ok, $fails FAIL"
    if ((status == 0 && fails > 0)); then status=1; fi
    exit "$status"
}
trap finish EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

say "codeo update live run, $(date -u '+%Y-%m-%d %H:%M UTC')"
say "platform: $(uname -s) $(uname -m)"
say "controller before: $("$codeo" --version </dev/null 2>&1)"
say "stepping workers back to: $from"
for n in $bad_lines; do
    fail "pool.conf line $n" "not a valid worker entry; codeo update counts it as a failed worker"
done

worker_versions before

# Logged now: after SIGKILL or a reboot nothing else would say how to restore.
say ""
say "to restore the workers if this run is cut short: $(restore_command)"
restore_needed=1
# The worker list is read on fd 3 so that nothing run inside the loop can consume it.
while read -r -u 3 name _; do
    check "update --host $name --version $from" 0 update --host "$name" --version "$from"
done 3<<<"$workers"
worker_versions "stepped back" "${from#v}"

check "update --check before the update" 100 update --check
check "update" 0 update
if [[ "$rc" -eq 0 ]]; then restore_needed=0; fi

after_fails=$fails
out=$("$codeo" --version </dev/null 2>&1) || true
expected=$(version_of "$out")
say ""
say "controller after: $out"
if [[ -z "$expected" ]]; then
    fail "controller version" "codeo --version gave no release to expect of the workers"
fi
worker_versions after "$expected"

check "update --check after the update" 0 update --check
if ((fails > after_fails)); then
    say ""
    say "to restore the workers: $(restore_command)"
fi
