#!/usr/bin/env bash
# Live run of `codeo update` across a real host pool, run on the pool's controller and recorded in one log.
# Not part of tests/run.sh (the name is not *.test.sh). It steps every worker of pool.conf back to an older
# release, then brings the pool forward with a plain `codeo update`, so it changes real machines.
#
# Needs: a pool controller (the role `codeo` gives this host) with `codeo` on PATH (or CODEO_BIN), ssh, and the
# workers in pool.conf; or, with --pool, any host with `codeo` and ssh that can ssh to the workers. CODEO_RAW_URL
# must be unset.
#
#   bash tests/update-live.sh --from <tag> [--out <file>] [--pool <worker>]... [--no-timeout]
#       --from <tag>   the release to step the workers back to, like v1.14.1; v1.1.0 or later (required)
#       --out <file>   the log (default: update-live.log), appended to; this run is printed too
#       --pool <name>=<user>@<address>[:<port>]
#                      a worker (repeatable). The run then acts as the controller of these workers alone: codeo
#                      gets a temporary CODEO_SERVE_HOME holding role=controller and them, removed after any
#                      restore; the real serve.conf and pool.conf are neither read nor written. The plain
#                      update still updates this host, its helper scripts included
#       --no-timeout   run codeo with a PATH holding neither timeout nor gtimeout, so that it keeps the worker
#                      time limit with its own bash watchdog; a FAIL, with no worker changed, if either is
#                      still found, or if bash, ssh, git, gh, claude, agy or docker is no longer the same file
#       -h, --help     print this help and exit 0
#
# The calls, in order: `codeo update --host <worker> --version <tag>` for each worker, `codeo update --check`
# (must exit 100), `codeo update`, `codeo update --check` (must exit 0). Each worker's version is read over ssh
# before, after the step back and after the update, of the first codeo file on its serve.conf path=, then on its login
# PATH, then in the install directories, as upd_remote finds it; afterwards it must be the controller's release. A
# failing worker does not stop the others.
# From the first step back until a plain `codeo update` succeeds, any exit (Ctrl-C, SIGTERM and SIGHUP included)
# restores the workers with `codeo update` (or `codeo update --host <worker>` for each settled worker when any worker
# is unsettled), verifies with `codeo update --check` (or `--check --host <worker>` per settled worker), then reads every version again; it says "restored" only when
# every worker is settled, printed no failed-step notes, passed `--check`, and reports the controller's release, else
# the log names the workers and gives the command. The restore runs in a process group of its own: a further Ctrl-C,
# SIGTERM or SIGHUP is logged and the run waits for it. Note that a SIGTERM sent to this script alone (rather than
# its process group) waits for the current `codeo` call to finish before running the restore.
# A step back that was cut off or failed after connecting may go on running on its worker (one that never connected
# cannot). So before a restore, and before the plain update when such a step back failed, the run waits, at most
# 300 s total, until `pgrep -f` finds no `update --version <tag>` on any such worker. A worker still busy, or that
# cannot be probed, is a FAIL and is not sent `codeo update` (other workers are still restored via `--host`).
# The command is also logged before the step back, for a run killed outright, and after a failed final check.
# The log names the Bash codeo runs with and the time limit codeo keeps on a worker call.
#
# The log holds host names, user names, addresses, ports and home directory paths, and everything codeo and ssh
# print, login banners included: read it all before posting it anywhere.
#
# Environment (all optional):
#   CODEO_BIN         the codeo command (default: codeo from PATH)
#   CODEO_SERVE_HOME  the directory holding pool.conf, found as codeo finds it (else CODEO_HOME, else legacy
#                     ~/codeo or ${XDG_DATA_HOME:-~/.local/share}/codeo)
#
# Exit status: 0 every check passed; 1 a check failed; 2 a usage error, or a precondition is missing (no codeo,
# no ssh, not a controller, CODEO_RAW_URL set, no worker in pool.conf), with nothing run; 130, 143 or 129 when
# interrupted.
set -euo pipefail

usage() {
    {
        [[ $# -eq 0 ]] || echo "update-live.sh: $1"
        echo 'usage: update-live.sh --from <tag> [--out <file>] [--pool <name>=<user>@<address>[:<port>]]... [--no-timeout]'
        echo "Try 'update-live.sh --help' for more information."
    } >&2
    exit 2
}

# help_text: print the header comment (everything up to `set -euo pipefail`) without the leading "# ".
help_text() {
    sed -n '2,/^set -euo pipefail/p' "${BASH_SOURCE[0]}" | grep '^#' | sed 's/^# \{0,1\}//'
}

# valid_worker <name> <user> <address> <port>: the checks of upd_pool_entries in .devcontainer/codeo.
valid_worker() {
    [[ "$1" =~ ^[a-z][a-z0-9-]{0,23}$ && "$1" != local ]] &&
        [[ "$2" =~ ^[A-Za-z_][A-Za-z0-9_.-]*$ ]] &&
        [[ "$3" =~ ^[A-Za-z0-9._:-]+$ && "$3" != -* ]] &&
        [[ "$4" =~ ^[1-9][0-9]{0,4}$ ]] && ((10#$4 <= 65535))
}

# add_pool <name>=<user>@<address>[:<port>]: add one --pool worker to pool. An address holding more than one
# colon is an IPv6 address, taken whole.
pool=""  # newline-terminated "<name> <user> <address> <port>"
add_pool() {
    local name user addr port=22
    [[ "$1" =~ ^([^=]+)=([^@]+)@(.+)$ ]] || usage "--pool $1 is not <name>=<user>@<address>[:<port>]"
    name=${BASH_REMATCH[1]} user=${BASH_REMATCH[2]} addr=${BASH_REMATCH[3]}
    if [[ "$addr" =~ ^([^:]*):([^:]*)$ ]]; then
        addr=${BASH_REMATCH[1]} port=${BASH_REMATCH[2]}
    fi
    valid_worker "$name" "$user" "$addr" "$port" || usage "--pool $1 is not a valid worker"
    [[ $'\n'"$pool" != *$'\n'"$name "* ]] || usage "--pool names $name twice"
    pool="$pool$name $user $addr $port"$'\n'
}

from=""
log=update-live.log
no_timeout=0
while (($# > 0)); do
    case "$1" in
        -h | --help) help_text; exit 0 ;;
        --from)
            (($# >= 2)) || usage "--from needs a release"
            [[ "$2" =~ ^v?[0-9]+\.[0-9]+\.[0-9]+$ ]] || usage "--from $2 is not a release like v1.14.1"
            from="v${2#v}"
            # Older releases' codeo update takes no argument, so a worker could not be brought forward again.
            [[ ! "$from" =~ ^v0*(0\.[0-9]+|1\.0+)\. ]] || usage "--from $2 is older than v1.1.0"
            shift 2
            ;;
        --out)
            (($# >= 2)) && [[ -n "$2" ]] || usage "--out needs a file"
            log=$2
            shift 2
            ;;
        --pool)
            (($# >= 2)) || usage "--pool needs a worker"
            add_pool "$2"
            shift 2
            ;;
        --no-timeout) no_timeout=1; shift ;;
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

# serve_role: this host's pool role, decided as serve_role in .devcontainer/codeo decides it.
serve_role() {
    local home conf key value role="" kind="" name=""
    home=$(serve_home)
    conf="$home/serve.conf"
    if [[ ! -r "$conf" || ! -f "$conf" ]]; then echo unconfigured; return 0; fi
    while IFS='=' read -r key value || [[ -n "$key" ]]; do
        value=${value//$'\r'/}
        key=${key//$'\r'/}
        case "$key" in
            role) if [[ -z "$role" && ( "$value" == controller || "$value" == worker ) ]]; then role=$value; fi ;;
            kind) [[ -n "$kind" ]] || kind=$value ;;
            name) [[ -n "$name" ]] || name=$value ;;
        esac
    done <"$conf"
    if [[ -n "$role" ]]; then echo "$role"
    elif [[ "$kind" == installed ]]; then echo controller
    elif [[ "$name" == local ]]; then echo controller
    elif [[ -n "$name" ]]; then echo worker
    elif [[ -e "$home/serve.known_hosts" ]]; then echo controller
    else echo unconfigured
    fi
}

# With CODEO_RAW_URL set codeo leaves the workers alone, and takes no --version.
[[ -z "${CODEO_RAW_URL:-}" ]] || usage "CODEO_RAW_URL is set; unset it for this run"

# The run's temporary files. finish removes them after the restore; this trap covers the exits before it.
scratch=""
remove_scratch() { [[ -z "$scratch" ]] || rm -rf "$scratch"; }
trap remove_scratch EXIT
scratch=$(mktemp -d "${TMPDIR:-/tmp}/update-live.XXXXXX") || usage "cannot create a temporary directory"
if [[ -n "$pool" ]]; then
    mkdir "$scratch/serve"
    printf 'role=controller\n' >"$scratch/serve/serve.conf"
    printf '%s' "$pool" >"$scratch/serve/pool.conf"
    export CODEO_SERVE_HOME="$scratch/serve"
fi

# Elsewhere codeo refuses every step back, yet its plain update would still change this host.
if [[ -z "$pool" ]]; then
    role=$(serve_role)
    [[ "$role" == controller ]] || usage "this host is not a pool controller (role: $role); use --pool"
fi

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
    if ! valid_worker "$name" "$user" "$addr" "$port"; then
        bad_lines="$bad_lines $n"
        continue
    fi
    workers="$workers$name $user $addr $port"$'\n'
done <"$conf"
[[ -n "$workers" ]] || usage "no workers in $conf"
workers=${workers%$'\n'}

# Appended to: after a run killed outright, the earlier log is the only record of its restore command.
{ : >>"$log"; } 2>/dev/null || usage "cannot write $log"

# codeo runs with run_path as its PATH: this one, or under --no-timeout a mirror of it without the two
# commands. It is run by the path found here, and its `env bash` finds the first bash of run_path.
codeo_run=$(command -v "$codeo")
[[ "$codeo_run" == */* ]] || usage "$codeo is not a program"
[[ "$codeo_run" == /* ]] || codeo_run=$PWD/$codeo_run
run_path=$PATH
if ((no_timeout)); then
    # shellcheck source=fixtures/path-without.sh
    source "$(dirname "${BASH_SOURCE[0]}")/fixtures/path-without.sh"
    run_path=$(path_without "$scratch/bin" timeout gtimeout)
fi
# codeo_cmd <args...>: run codeo.
codeo_cmd() { PATH=$run_path "$codeo_run" "$@"; }

passes=0
fails=0
restore_needed=0
rc=0
version=""

# A dead stdout (a closed pipe, a dropped session) must not kill the run before it restores, so PIPE is ignored,
# as cmd_update does.
trap '' PIPE

# say <line>: append to the log, then print; a lost terminal or full log never stops the run or the restore.
say() {
    printf '%s\n' "$1" >>"$log" 2>/dev/null || true
    printf '%s\n' "$1" 2>/dev/null || true
}
pass() { say "ok $1"; passes=$((passes + 1)); }
fail() { say "FAIL $1: $2"; fails=$((fails + 1)); }

# run <args...>: run codeo, its stdout and stderr logged as they come, then its exit status; sets rc.
# Preserves the caller's errexit state so a restore running under set +e never re-enables set -e.
run() {
    local had_e=0
    [[ $- != *e* ]] || had_e=1
    say ""
    say "\$ codeo $*"
    set +e
    : >"$scratch/last.out" 2>/dev/null || true
    codeo_cmd "$@" </dev/null 2>&1 | tee -a -- "$scratch/last.out" "$log"
    rc=${PIPESTATUS[0]}
    ((had_e == 0)) || set -e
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

# The install directories: searched for codeo after a worker's login PATH, and put first on PATH for the run, so that
# codeo finds a new enough bash; the same as upd_remote in .devcontainer/codeo.
# shellcheck disable=SC2016  # $HOME expands on the worker
remote_dirs='$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin'

# Time limits in seconds: on one ssh call that only reads, and on the wait for a step back that is still running,
# with the pause between two looks. They are kept here, as a host need have neither timeout nor gtimeout.
read_limit=60
drain_limit=300
drain_step=5
ssh_pid=""

# worker_ssh <user> <address> <port> <command> [<path>] [<limit>]: run a command that changes nothing on a worker,
# set ssh_out to what it printed and return ssh's status, or 124 past <limit> (default read_limit). There "$c" is
# the first codeo file on <path>, the login PATH and the install directories (exiting 127 when absent), and the
# install directories are first on PATH. The ssh options and the words sent before <command> are those of
# upd_remote in .devcontainer/codeo. <command> must hold no single quote.
worker_ssh() {
    local st=0 began=$SECONDS late=0 body=$4 lim=${6:-$read_limit}
    [[ "$body" != *'"$c"'* ]] || body="if [ -n \"\$c\" ]; then $body; else (exit 127); fi"
    ssh -o BatchMode=yes -o ConnectTimeout=5 -o ServerAliveInterval=30 -o ServerAliveCountMax=3 \
        -o ForwardAgent=no -o ClearAllForwardings=yes -p "$3" -- "$1@$2" \
        "bash -lc 'export CODEO_NO_MAN_PAGE=1 GIT_OPTIONAL_LOCKS=0; d=$remote_dirs; c=\$(PATH=${5:+$5:}\$PATH:\$d; type -P codeo || true); PATH=\$d:\$PATH; export PATH; $body'" \
        </dev/null >"$scratch/ssh.out" 2>&1 &
    ssh_pid=$!
    while kill -0 "$ssh_pid" 2>/dev/null; do
        if ((SECONDS - began >= lim)); then
            late=1
            kill "$ssh_pid" 2>/dev/null || true
            sleep 1
            kill -KILL "$ssh_pid" 2>/dev/null || true
        fi
        sleep 0.1
    done
    wait "$ssh_pid" 2>/dev/null || st=$?
    ssh_pid=""
    ((late == 0)) || st=124
    ssh_out=$(<"$scratch/ssh.out")
    return "$st"
}

# settle: killing the ssh of a step back does not stop the update on its worker, which could then finish after a
# restore and undo it. Wait until no worker that may still be running a step back (maybe_busy + current_step_worker)
# still runs `update --version <from>`, at most drain_limit seconds total. Appends workers not shown to be idle to
# unsettled (each a FAIL line), with a leading space before each name.
unsettled=""
unsettled_reported=0
maybe_busy=""
current_step_worker=""
add_maybe_busy() {
    [[ " $maybe_busy " == *" $1 "* ]] || maybe_busy="$maybe_busy $1"
}
remove_maybe_busy() {
    local out="" w
    for w in $maybe_busy; do
        [[ "$w" == "$1" ]] || out="$out $w"
    done
    maybe_busy=$out
}
settle() {
    local began=$SECONDS name user addr port pending="" left entry="" prev_entry="" st rem lim
    if [[ -n "$current_step_worker" ]]; then
        add_maybe_busy "$current_step_worker"
        current_step_worker=""
    fi
    while read -r name user addr port; do
        [[ " $maybe_busy " == *" $name "* ]] || continue
        [[ " $unsettled " != *" $name "* ]] || continue
        pending="$pending$name $user $addr $port"$'\n'
    done <<<"$workers"
    pending=${pending%$'\n'}
    [[ -n "$pending" ]] || return 0
    # [u] and [.] match themselves, and keep the pattern from matching the shell that carries it.
    local probe="pgrep -f \"[u]pdate --version ${from//./[.]}\" >/dev/null 2>&1; echo update-live-probe=\$?"
    say ""
    say "waiting until no worker still runs the step back to $from"
    while :; do
        left=""
        while read -r -u 4 name user addr port prev_entry; do
            rem=$((drain_limit - (SECONDS - began)))
            if ((rem <= 0)); then
                entry=${prev_entry:-"still not probed within ${drain_limit}s"}
                left="$left$name $user $addr $port $entry"$'\n'
                continue
            fi
            lim=$read_limit
            ((rem >= lim)) || lim=$rem
            st=0
            worker_ssh "$user" "$addr" "$port" "$probe" "" "$lim" || st=$?
            case $'\n'"$ssh_out"$'\n' in
                *$'\n'update-live-probe=1$'\n'*) remove_maybe_busy "$name"; continue ;;
                *$'\n'update-live-probe=0$'\n'*) entry="still runs update --version $from" ;;
                *) entry="cannot be probed for a running update (ssh status $st): ${ssh_out//$'\n'/ / }" ;;
            esac
            left="$left$name $user $addr $port $entry"$'\n'
        done 4<<<"$pending"
        [[ -n "$left" ]] || return 0
        ((SECONDS - began < drain_limit)) || break
        pending=${left%$'\n'}
        sleep "$drain_step"
    done
    while read -r name user addr port entry; do
        fail "worker $name" "$entry"
        [[ " $unsettled " == *" $name "* ]] || unsettled="$unsettled $name"
        remove_maybe_busy "$name"
    done <<<"${left%$'\n'}"
}

# The command that prints a worker's serve.conf, as upd_conf_read in .devcontainer/codeo builds it: it reads and
# writes nothing.
# shellcheck disable=SC2016  # expands on the worker
conf_read='h=${CODEO_SERVE_HOME:-${CODEO_HOME:-}}; if [ -z "$h" ]; then h=${HOME:-}/codeo; if [ -z "${HOME:-}" ] || [ ! -d "$h" ] || [ -e "$h/.git" ]; then case ${XDG_DATA_HOME:-} in /*) h=$XDG_DATA_HOME ;; *) h=${HOME:-}/.local/share ;; esac; h=$h/codeo; fi; fi; [ ! -f "$h/serve.conf" ] || cat "$h/serve.conf"'

# worker_path <serve.conf>: the path= that codeo update puts first on that worker's PATH, else nothing. Read as
# upd_worker_env in .devcontainer/codeo reads the file: the first line of a key wins, and one bad value among
# path=, docker_host= and docker_config= means no settings.
worker_path() {
    local k v seen=" " path=""
    while IFS='=' read -r k v || [[ -n "$k" ]]; do
        case "$k" in path | docker_host | docker_config) ;; *) continue ;; esac
        [[ "$seen" != *" $k "* ]] || continue
        seen="$seen$k "
        [[ -n "$v" ]] || continue
        if [[ "$k" == path ]]; then
            v=${v//$'\r'/}
            [[ "$v" =~ ^/[A-Za-z0-9._/+:-]*$ && "$v" != *::* && "$v" != *:- && "$v" != *:/ && "$v" != *:-* ]] || return 0
            path=$v
        else
            [[ "${v//$'\r'/}" =~ ^[A-Za-z0-9._/+:][A-Za-z0-9._/+:-]*$ ]] || return 0
        fi
    done <<<"$1"
    printf '%s' "$path"
}

# worker_version <name> <user> <address> <port> <when>: log the version of the codeo that codeo update runs on the
# worker, looked up with the path= of its serve.conf ahead of the login PATH and run with that path= first, and set
# version (empty on a failure, which is a FAIL line).
worker_version() {
    local st=0 path
    version=""
    worker_ssh "$2" "$3" "$4" "$conf_read" || st=$?
    if ((st == 0)); then
        path=$(worker_path "$ssh_out")
        worker_ssh "$2" "$3" "$4" "${path:+PATH=$path:\$PATH }\"\$c\" --version" "$path" || st=$?
        ((st != 0)) || version=$(version_of "$ssh_out")
    fi
    if [[ -n "$version" ]]; then
        say "worker $1 $5: codeo $version"
    else
        say "$ssh_out"
        fail "worker $1 $5" "could not read codeo --version over ssh (exit status $st)"
    fi
}

# worker_versions <when> [<expected>]: read every worker's version; with <expected>, judge each one read. Sets
# wrong to the workers that did not report <expected>, with a leading space before each name.
wrong=""
worker_versions() {
    local name user addr port
    wrong=""
    say ""
    while read -r name user addr port; do
        worker_version "$name" "$user" "$addr" "$port" "$1"
        [[ -n "${2:-}" ]] || continue
        [[ "$version" == "$2" ]] || wrong="$wrong $name"
        [[ -n "$version" ]] || continue
        if [[ "$version" == "$2" ]]; then
            pass "worker $name $1: $version"
        else
            fail "worker $name $1" "codeo $version, expected $2"
        fi
    done <<<"$workers"
}

# absolute <path>: the path as one that holds in any directory.
absolute() {
    [[ "$1" == /* ]] && printf '%s' "$1" || printf '%s/%s' "$PWD" "$1"
}

# restore_command: the command that brings the workers forward, with the pool it must be run against, its words
# quoted for a shell and its paths absolute. Preserves CODEO_HOME (even alongside CODEO_SERVE_HOME or --pool) and
# XDG_DATA_HOME when active. The --pool serve home is removed when the run ends, so its command makes one again.
restore_command() {
    local entry entries="" prefix=""
    if [[ -n "${CODEO_HOME:-}" ]]; then
        prefix+="CODEO_HOME=$(printf '%q' "$(absolute "$CODEO_HOME")") "
    elif [[ ! ( -n "${HOME:-}" && -d "$HOME/codeo" && ! -e "$HOME/codeo/.git" ) && "${XDG_DATA_HOME:-}" == /* ]]; then
        prefix+="XDG_DATA_HOME=$(printf '%q' "$XDG_DATA_HOME") "
    fi
    if [[ -n "$pool" ]]; then
        while read -r entry; do entries="$entries $(printf '%q' "$entry")"; done <<<"$workers"
        # shellcheck disable=SC2016  # $d expands where the command is run
        printf 'd=$(mktemp -d) && echo role=controller >"$d/serve.conf" && printf "%%s\\n"%s >"$d/pool.conf" && %sCODEO_SERVE_HOME="$d" %q update' \
            "$entries" "$prefix" "$codeo_run"
        return 0
    fi
    if [[ -n "${CODEO_SERVE_HOME:-}" ]]; then
        prefix+="CODEO_SERVE_HOME=$(printf '%q' "$(absolute "$CODEO_SERVE_HOME")") "
    fi
    printf '%s%q update' "$prefix" "$codeo_run"
}

# controller_release: set controller_out to what the controller's codeo --version prints and expected to the
# release on it, else to nothing.
controller_release() {
    controller_out=$(codeo_cmd --version </dev/null 2>&1) || true
    expected=$(version_of "$controller_out")
}

# restore: bring the settled workers forward (never sending codeo update to an unsettled worker), verify via
# --check and worker notes, and say restored only when every worker is settled, printed no failed-step note,
# passed --check, and reports the controller's release.
restore() {
    local update_rc=0 check_rc=0 name left="" note_workers="" check_failed_workers="" noted_w
    say ""
    say "restoring the workers; if this does not finish, run: $(restore_command)"
    settle
    if [[ -z "$unsettled" ]]; then
        run update
        update_rc=$rc
        while IFS= read -r noted_w; do
            [[ -n "$noted_w" ]] || continue
            [[ " $note_workers " == *" $noted_w "* ]] || note_workers="$note_workers $noted_w"
        done < <(LC_ALL=C sed -n 's/^  \([a-z][a-z0-9-]*\): codeo: .*/\1/p' "$scratch/last.out" 2>/dev/null || true)
        if ((update_rc == 0)); then
            run update --check
            check_rc=$rc
        fi
    else
        while read -r -u 3 name _; do
            [[ " $unsettled " != *" $name "* ]] || continue
            run update --host "$name"
            if ((rc != 0)); then
                update_rc=1
            else
                while IFS= read -r noted_w; do
                    [[ -n "$noted_w" ]] || continue
                    [[ " $note_workers " == *" $noted_w "* ]] || note_workers="$note_workers $noted_w"
                done < <(LC_ALL=C sed -n 's/^  \([a-z][a-z0-9-]*\): codeo: .*/\1/p' "$scratch/last.out" 2>/dev/null || true)
                run update --check --host "$name"
                if ((rc != 0)); then
                    check_rc=1
                    [[ " $check_failed_workers " == *" $name "* ]] || check_failed_workers="$check_failed_workers $name"
                fi
            fi
        done 3<<<"$workers"
    fi
    for noted_w in $note_workers; do
        fail "worker $noted_w restore" "worker reported a failed update step"
    done
    if ((check_rc != 0)); then
        fail "restore check" "codeo update --check exited $check_rc after restore"
    fi
    controller_release
    worker_versions "after restore" "$expected"
    while read -r name _; do
        [[ " $unsettled $wrong $note_workers $check_failed_workers " != *" $name "* ]] || left="$left $name"
    done <<<"$workers"
    [[ -z "$unsettled" ]] || unsettled_reported=1
    if ((update_rc == 0 && check_rc == 0)) && [[ -z "$left" && -n "$expected" ]]; then
        say "restored: codeo update succeeded and every worker reports $expected"
    elif [[ -n "$left" ]]; then
        fail "restore" "restore failed; not restored:$left; workers may still be on $from; run: $(restore_command)"
    else
        fail "restore" "restore failed; workers may still be on $from; run: $(restore_command)"
    fi
}

# shellcheck disable=SC2329  # called from finish
# conclude <status>: restore the workers when a plain update has not succeeded yet, report any unsettled workers
# not yet reported, remove the temporary files, print the summary and exit.
conclude() {
    local status=$1
    if ((restore_needed)); then
        restore_needed=0
        restore
    fi
    if [[ -n "$unsettled" ]] && ((unsettled_reported == 0)); then
        unsettled_reported=1
        fail "restore" "a step back may still finish and undo the update; not restored:$unsettled; run it once no update --version $from is left there; run: $(restore_command)"
    fi
    remove_scratch
    say ""
    say "summary: $passes ok, $fails FAIL"
    if ((status == 0 && fails > 0)); then status=1; fi
    exit "$status"
}

# shellcheck disable=SC2329  # called from the EXIT trap
# finish: runs once, on every exit path. A restore runs as a background job with job control on, which puts it in a
# process group of its own: a second Ctrl-C or a hangup does not reach it, or the codeo and ssh it runs. This shell
# logs the signal and waits on. Nothing is set to ignore INT, TERM or HUP, which the commands would inherit and
# which codeo's time limit on a worker needs.
finish() {
    local status=$? job
    trap - EXIT
    set +e
    trap 'say "received SIGINT during the restore; it goes on, waiting for it"' INT
    trap 'say "received SIGTERM during the restore; it goes on, waiting for it"' TERM
    trap 'say "received SIGHUP during the restore; it goes on, waiting for it"' HUP
    [[ -z "$ssh_pid" ]] || kill "$ssh_pid" 2>/dev/null
    ((restore_needed)) || conclude "$status"
    set -m
    {
        set +m
        # Outside the terminal's foreground group, a command that touched the terminal would otherwise be stopped.
        trap '' TTIN TTOU
        conclude "$status"
    } </dev/null &
    job=$!
    set +m
    # Polled, as a trapped signal ends a wait early with the signal's status in place of the job's.
    while kill -0 "$job" 2>/dev/null; do
        sleep 0.2 &
        wait "$!"
    done
    wait "$job"
    exit $?
}

# interrupted <status>: the first signal. A second one must not end the run before finish has set its own traps.
# shellcheck disable=SC2329  # called from the traps
interrupted() {
    trap '' INT TERM HUP
    exit "$1"
}
trap finish EXIT
trap 'interrupted 130' INT
trap 'interrupted 143' TERM
trap 'interrupted 129' HUP

say "===== codeo update live run, $(date -u '+%Y-%m-%d %H:%M UTC') ====="
say "platform: $(uname -s) $(uname -m)"
say "controller before: $(codeo_cmd --version </dev/null 2>&1)"
say "stepping workers back to: $from"
# The Bash and the time limit codeo gets; the order of the limit is that of upd_remote in .devcontainer/codeo.
# shellcheck disable=SC2016  # expands in the probe
say "bash: $(env PATH="$run_path" bash -c 'echo "$BASH_VERSION"' </dev/null)"
# shellcheck disable=SC2016
say "time limit: $(env PATH="$run_path" bash -c '
    if timeout --foreground 60 "${BASH:-bash}" -c : >/dev/null 2>&1; then echo "timeout --foreground"
    elif command -v gtimeout >/dev/null 2>&1; then echo "gtimeout --foreground"
    elif command -v timeout >/dev/null 2>&1; then echo "timeout (without --foreground)"
    else echo "codeo'\''s bash watchdog"
    fi' </dev/null)"

if ((no_timeout)); then
    # Judged before any worker is changed: a run that keeps another time limit proves nothing about the watchdog.
    found=$(env PATH="$run_path" bash -c 'command -v timeout; command -v gtimeout; true' </dev/null)
    if [[ -n "$found" ]]; then
        fail "--no-timeout" "codeo still finds ${found//$'\n'/ }; nothing changed"
        exit 1
    fi
    for tool in bash ssh git gh claude agy docker; do
        here=$(command -v "$tool") || continue
        there=$(PATH=$run_path command -v "$tool") || there=""
        if [[ -z "$there" || ! "$there" -ef "$here" ]]; then
            fail "--no-timeout" "the masked PATH does not find the same $tool as $here; nothing changed"
            exit 1
        fi
    done
fi

for n in $bad_lines; do
    fail "pool.conf line $n" "not a valid worker entry; codeo update counts it as a failed worker"
done

worker_versions before

# Logged now: after SIGKILL or a reboot nothing else would say how to restore.
say ""
say "to restore the workers if this run is cut short: $(restore_command)"
restore_needed=1
# The worker list is read on fd 3 so that nothing run inside the loop can consume it.
step_failed=0
while read -r -u 3 name _; do
    current_step_worker=$name
    check "update --host $name --version $from" 0 update --host "$name" --version "$from"
    if ((rc != 0)); then
        step_failed=1
        # A step back that never connected cannot still be running on the worker.
        if ! grep -qFx -- "$name: failed: could not connect" "$scratch/last.out" 2>/dev/null; then
            add_maybe_busy "$name"
        fi
    fi
    current_step_worker=""
done 3<<<"$workers"
# A step back that failed after connecting, timed out or lost its connection may still be running on its worker.
((step_failed == 0)) || settle
worker_versions "stepped back" "${from#v}"

check "update --check before the update" 100 update --check
if [[ -z "$unsettled" ]]; then
    check "update" 0 update
    if [[ "$rc" -eq 0 ]]; then restore_needed=0; fi
else
    settled_ok=1
    while read -r -u 3 name _; do
        [[ " $unsettled " != *" $name "* ]] || continue
        check "update --host $name" 0 update --host "$name"
        ((rc == 0)) || settled_ok=0
    done 3<<<"$workers"
    if ((settled_ok)); then restore_needed=0; fi
fi

after_fails=$fails
controller_release
say ""
say "controller after: $controller_out"
if [[ -z "$expected" ]]; then
    fail "controller version" "codeo --version gave no release to expect of the workers"
fi
worker_versions after "$expected"

check "update --check after the update" 0 update --check
if [[ -n "$unsettled" ]]; then
    unsettled_reported=1
    fail "restore" "a step back may still finish and undo the update; not restored:$unsettled; run it once no update --version $from is left there; run: $(restore_command)"
fi
if ((fails > after_fails)); then
    say ""
    say "to restore the workers: $(restore_command)"
fi
