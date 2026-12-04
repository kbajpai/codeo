#!/usr/bin/env bash
# codeo-template: 1
# The host service that starts an issue's dev container on request from the home container. The home
# container reaches it over SSH, and the host's authorized_keys pins this script as the forced command
# of that key, so the request arrives in SSH_ORIGINAL_COMMAND and the key can run nothing else. The
# request is one of three fixed phrases; anything else is refused with one line, and a refusal runs
# no docker or git command. No word of the request reaches a shell: each is checked against a strict
# rule and then used only as a quoted argument.
#
#   codeo-serve.sh request
set -euo pipefail
export LC_ALL=C

# die <message> [exit-code]: print the message as one line on stderr and exit (1 by default).
die() {
    echo "serve: $1" >&2
    exit "${2:-1}"
}

# refuse <reason>: print the one refusal line on stderr and exit 2.
refuse() {
    echo "serve: refused: $1" >&2
    exit 2
}

# usage: print the usage on stderr and exit 2.
usage() {
    {
        echo 'usage: codeo-serve.sh request'
        echo "Try 'codeo-serve.sh --help' for more information."
    } >&2
    exit 2
}

# help_text: print the help of the script on stdout.
help_text() {
    cat <<'HELP'
NAME
  codeo-serve.sh - the host service that starts an issue's dev container on request

SYNOPSIS
  codeo-serve.sh request

DESCRIPTION
  Answer one request from the home container. The request is read from SSH_ORIGINAL_COMMAND, which
  sshd sets when this script is the forced command of a key, and never from the arguments. It is
  split on spaces only and must be one of:
    start <N> <branch>   start the dev container of issue N on <branch>
    status <N>           report the dev container of issue N
    ping                 answer "serve: ok"
  <N> is a positive integer without a leading zero; <branch> starts with a letter or digit, holds
  only A-Z a-z 0-9 . _ / - and has no "..". A control character, a missing or empty request, an
  unknown word or an extra word is refused: one "serve: refused: <reason>" line on stderr, exit
  status 2, and no docker or git command is run.

OPTIONS
  -h, --help  print this help and exit

EXIT STATUS
  0  the request was served
  1  the request was valid but could not be served, with one serve: line on stderr
  2  a refused request or a usage error

ENVIRONMENT
  SSH_ORIGINAL_COMMAND  the request, set by sshd for a forced command

EXAMPLES
  SSH_ORIGINAL_COMMAND='ping' codeo-serve.sh request
  SSH_ORIGINAL_COMMAND='start 42 feat/42-help' codeo-serve.sh request
HELP
}

# valid_number <N>: a positive integer without a leading zero. Keep in step with .devcontainer/codeo.
valid_number() {
    [[ "$1" =~ ^[1-9][0-9]*$ ]]
}

# valid_branch <branch>: starts with a letter or digit, holds only A-Za-z0-9._/- and has no "..". Keep in step with .devcontainer/codeo.
valid_branch() {
    [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ && "$1" != *..* ]]
}

# serve_name <N>: the name of the dev container of issue N. The only place in this script that knows it.
serve_name() {
    echo "codeo-$1"
}

conf_repo_url=""
conf_container_script=""

# read_conf: read repo_url and container_script from serve.conf with a line loop (never sourced), or refuse.
read_conf() {
    local conf="${CODEO_SERVE_HOME:-${CODEO_HOME:-$HOME/codeo}}/serve.conf" key value
    [[ -r "$conf" && -f "$conf" ]] || refuse "the service is not installed (no serve.conf)"
    while IFS='=' read -r key value || [[ -n "$key" ]]; do
        case "$key" in
            repo_url) conf_repo_url=$value ;;
            container_script) conf_container_script=$value ;;
        esac
    done <"$conf"
    [[ -n "$conf_repo_url" && "$conf_repo_url" != -* ]] || refuse "serve.conf has no usable repo_url"
    [[ -n "$conf_container_script" && -f "$conf_container_script" ]] || refuse "serve.conf has no usable container_script"
}

tmp_dir=""
cleanup_tmp() {
    [[ -z "$tmp_dir" ]] || rm -rf "$tmp_dir"
}

# origin_has_branch <N> <branch>: refuse unless the branch is on origin and holds .codeo/<N>/init.md.
# Read-only: ls-remote, then a blob-less depth-1 fetch into a throwaway bare repository.
origin_has_branch() {
    local n=$1 branch=$2
    git ls-remote --exit-code --heads -- "$conf_repo_url" "refs/heads/$branch" >/dev/null 2>&1 || refuse "branch is not on origin"
    tmp_dir=$(mktemp -d)
    trap cleanup_tmp EXIT
    {
        git init --bare -q "$tmp_dir" &&
            git -C "$tmp_dir" remote add origin "$conf_repo_url" &&
            git -C "$tmp_dir" fetch -q --depth 1 --filter=blob:none origin "refs/heads/$branch"
    } >/dev/null 2>&1 || refuse "branch is not on origin"
    git -C "$tmp_dir" cat-file -e "FETCH_HEAD:.codeo/$n/init.md" >/dev/null 2>&1 || refuse "the branch holds no .codeo/$n/init.md"
    cleanup_tmp
    tmp_dir=""
}

# lock_taken <name>: succeed when the container's workflow lock file is non-empty.
lock_taken() {
    docker exec "$1" test -s "/workspaces/$1/.codeo/active" >/dev/null 2>&1
}

# do_start <N> <branch>: start the dev container of issue N on branch.
do_start() {
    local n=$1 branch=$2 name log rc=0 tries sleep_for i
    name=$(serve_name "$n")
    read_conf
    origin_has_branch "$n" "$branch"
    log=$(mktemp)
    tmp_dir=$log
    trap cleanup_tmp EXIT
    set +e
    bash "$conf_container_script" issue "$n" "$branch" </dev/null 2>&1 | tee "$log"
    rc=${PIPESTATUS[0]}
    set -e
    if ((rc != 0)); then
        local last
        last=$(tail -n 1 "$log")
        die "failed: ${last:-the container script exited $rc}"
    fi
    tries=${CODEO_SERVE_LOCK_TRIES:-30}
    sleep_for=${CODEO_SERVE_LOCK_SLEEP:-2}
    for ((i = 0; i < tries; i++)); do
        if lock_taken "$name"; then
            echo "serve: started $name"
            return 0
        fi
        sleep "$sleep_for"
    done
    die "failed: the container started but its lock was not taken"
}

# do_status <N>: report the dev container of issue N: missing, stopped or running (with its lock).
do_status() {
    local name running
    name=$(serve_name "$1")
    if ! running=$(docker inspect --format '{{.State.Running}}' "$name" 2>/dev/null); then
        echo "serve: $name missing"
    elif [[ "$running" != true ]]; then
        echo "serve: $name stopped"
    elif lock_taken "$name"; then
        echo "serve: $name running lock taken"
    else
        echo "serve: $name running lock not taken"
    fi
}

# request: read the request from SSH_ORIGINAL_COMMAND, validate it and run the one fixed operation it names.
request() {
    local cmd=${SSH_ORIGINAL_COMMAND:-}
    [[ -n "$cmd" ]] || refuse "no request (an interactive login is not served)"
    [[ ! "$cmd" =~ [[:cntrl:]] ]] || refuse "control character in the request"
    local -a words=()
    IFS=' ' read -ra words <<<"$cmd"
    ((${#words[@]} > 0)) || refuse "empty request"
    case "${words[0]}" in
        ping)
            ((${#words[@]} == 1)) || refuse "ping takes no argument"
            echo "serve: ok"
            ;;
        status)
            ((${#words[@]} == 2)) || refuse "usage: status <N>"
            valid_number "${words[1]}" || refuse "bad issue number"
            do_status "${words[1]}"
            ;;
        start)
            ((${#words[@]} == 3)) || refuse "usage: start <N> <branch>"
            valid_number "${words[1]}" || refuse "bad issue number"
            valid_branch "${words[2]}" || refuse "bad branch name"
            do_start "${words[1]}" "${words[2]}"
            ;;
        *) refuse "unknown request" ;;
    esac
}

# wants_help <args...>: succeed when -h or --help appears before any --.
wants_help() {
    local a
    for a in "$@"; do
        case "$a" in
            --) return 1 ;;
            -h | --help) return 0 ;;
        esac
    done
    return 1
}

main() {
    if wants_help "$@"; then
        help_text
        exit 0
    fi
    [[ $# -ge 1 ]] || usage
    case "$1" in
        request)
            [[ $# -eq 1 ]] || usage
            request
            ;;
        *) usage ;;
    esac
}

main "$@"
