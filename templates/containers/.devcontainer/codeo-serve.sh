#!/usr/bin/env bash
# codeo-template: 88
# The host service that starts an issue's dev container on request from the home container. The home
# container reaches it over SSH, and the host's authorized_keys pins this script as the forced command
# of that key, so the request arrives in SSH_ORIGINAL_COMMAND and the key can run nothing else. The
# request is one of five fixed phrases; anything else is refused with one line. A malformed request runs no docker or git command, and
# a request for a branch the checks cannot find runs only the read-only git checks: a branch not on origin is a
# refusal, an origin that cannot be reached is a failure. No word of the request
# reaches a shell: each is checked against a strict rule and then used only as a quoted argument.
#
#   codeo-serve.sh request
#   codeo-serve.sh install | uninstall | check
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
        echo 'usage: codeo-serve.sh request|install|uninstall|check'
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
  codeo-serve.sh install
  codeo-serve.sh uninstall
  codeo-serve.sh check
  codeo-serve.sh authorize <key-type> <key-blob> <name> [<login>]
  codeo-serve.sh deauthorize <key-type> <key-blob>
  codeo-serve.sh holds <N>
  codeo-serve.sh env

DESCRIPTION
  Answer one request from the home container. The request is read from SSH_ORIGINAL_COMMAND, which
  sshd sets when this script is the forced command of a key, and never from the arguments. It is
  split on spaces only and must be one of:
    start <N> <branch> [<project>] [--engine claude|agy] [--verbose]
                                             start the dev container of issue N on <branch>
    start-worktree <N> <branch> [<project>] [--engine claude|agy] [--verbose]
                                             start a native git worktree of issue N on <branch> (disabled unless allow_start_worktree=1 is set in serve.conf)
    status <N> [<project>]                   report the dev container or worktree of issue N
    info                                     report read-only host status (docker, containers, platform, codeo)
    ping                                     answer "serve: ok"
  <N> is a positive integer without a leading zero; <branch> starts with a letter or digit, holds
  only A-Z a-z 0-9 . _ / - and has no "..". A control character, a missing or empty request, an
  unknown word or an extra word is refused: one "serve: refused: <reason>" line on stderr, exit
  status 2. A malformed request runs no docker or git command.

  A host has one of three roles in a pool: unconfigured, controller (it ran install) or worker (it ran
  authorize for a controller's key). install refuses on a worker; authorize refuses on a controller.

  install    (on the Linux, macOS or WSL2 host, as the engineer) generate a key pair, add one forced-command line to
             authorized_keys, write serve.conf, and put the private key, known_hosts and client.conf on
             the docker volume @CODENAME@-serve-<owner>; a second run changes nothing
  uninstall  remove that authorized_keys line, serve.conf and the volume (or, when a container still
             uses the volume, the key files on it); nothing else is touched
  check      print whether the line, serve.conf and the volume are present, and the volume it expects
             (the volume is per owner and per serve home); exit 1 if any is missing
  authorize    (used over SSH by "codeo serve add") add the forced-command line for a pool key, record <name> in
               serve.conf and print the platform and host key; a second run changes nothing. The optional <login> is
               recorded when this host has none, and refused when this host records another
  deauthorize  (used over SSH by "codeo serve remove") remove the line of that key and no other
  holds        (used over SSH by the pool) print "serve: holds <container>" when this host's docker lists issue N's
               container, else "serve: none"; exit 1 when docker cannot answer

OPTIONS
  -h, --help  print this help and exit

EXIT STATUS
  0  the request was served
  1  the request was valid but could not be served, with one serve: line on stderr
  2  a refused request or a usage error

ENVIRONMENT
  SSH_ORIGINAL_COMMAND  the request, set by sshd for a forced command
  CODEO_SERVE_HOME      where serve.conf lives (default $CODEO_HOME, else ~/@CODENAME@ when that already exists and is not a git checkout, else ${XDG_DATA_HOME:-~/.local/share}/@CODENAME@)
  CODEO_SSH_DIR         the directory of authorized_keys (default ~/.ssh)
  CODEO_SSHD_KEY        the host public key (default /etc/ssh/ssh_host_ed25519_key.pub)
  CODEO_SERVE_PORT      the sshd port the home container connects to (default 22)
  CODEO_REPO_URL        the repository written to serve.conf (default https://github.com/@REPO_SLUG@.git)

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

# valid_pool_name <name>: a host's name in the pool: a lowercase letter, then lowercase letters, digits and -, at most 24 characters.
valid_pool_name() {
    [[ "$1" =~ ^[a-z][a-z0-9-]{0,23}$ ]]
}

# valid_login <word>: a GitHub login: a letter or digit, then letters, digits, . _ and -, at most 39 characters.
# Keep in step with codeo-pool.sh and the codeo dispatcher (serve_valid_login).
valid_login() {
    [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,38}$ ]]
}

# valid_codename <name>: 2-30 lowercase letters, digits and single hyphens, starting with a letter.
valid_codename() {
    [[ "$1" =~ ^[a-z][a-z0-9]*(-[a-z0-9]+)*$ && ${#1} -ge 2 && ${#1} -le 30 ]]
}

# valid_repo_slug <owner/name>: GitHub owner/name, rejecting TODO-set-me and dot/dotdot path segments.
valid_repo_slug() {
    local name=${1#*/}
    [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*/[A-Za-z0-9._-]+$ && "$1" != *TODO-set-me* ]] || return 1
    [[ "$name" != . && "$name" != .. && "$1" != *..* ]]
}

# valid_base_branch <branch>: a valid branch name, rejecting TODO-set-me.
valid_base_branch() {
    valid_branch "$1" && [[ "$1" != TODO-set-me ]]
}

req_codename=@CODENAME@
proj_base_branch=@BASE_BRANCH@

serve_projects_file() {
    printf '%s/serve-projects.conf\n' "$(serve_home)"
}

default_home_for() {
    local cn=$1 xdg
    if [[ -n "${HOME:-}" && -d "$HOME/$cn" && ! -e "$HOME/$cn/.git" ]]; then
        printf '%s\n' "$HOME/$cn"
        return 0
    fi
    if [[ "${XDG_DATA_HOME:-}" == /* ]]; then
        xdg=$XDG_DATA_HOME
        while [[ "$xdg" == */ && "$xdg" != / ]]; do xdg=${xdg%/}; done
        printf '%s\n' "${xdg%/}/$cn"
        return 0
    fi
    printf '%s\n' "${HOME:-}/.local/share/$cn"
}

# caller_login: the login owner_raw has already read, so the commands ask gh once (set by a command's first
# `caller_login=$(owner_raw)`, never taken from the environment).
caller_login=''

# owner_raw: print who the caller is: the GitHub login that gh api user answers; die when it cannot say. CODEO_OWNER is
# not read, so no one can name another owner by setting it.
owner_raw() {
    local o=$caller_login
    if [[ -z "$o" ]]; then o=$(gh api user -q .login 2>/dev/null </dev/null) || o=''; fi
    o=${o//$'\r'/}
    [[ -n "$o" && "$o" != *[[:space:]]* && "$o" != *[[:cntrl:]]* ]] || die 'cannot tell who you are: gh could not answer. Sign in with gh auth login; on a macOS host reached over ssh the token must not sit in the locked login keychain (gh auth login --insecure-storage)'
    printf '%s\n' "$o"
}

# owner_slug <raw>: print the owner as a collision-free name part: lowercase sanitized prefix (at most 15 characters)
# plus "-" and the first 8 hex characters of SHA-256 of the full lowercased login (at most 24 characters total); die
# when nothing is left or no SHA-256 tool is installed.
owner_slug() {
    local lower s sum
    lower=$(printf '%s' "$1" | LC_ALL=C tr '[:upper:]' '[:lower:]') || lower=''
    s=$(printf '%s' "$lower" | LC_ALL=C tr -cs '[:lower:][:digit:]' '-') || s=''
    s=${s#-}
    s=${s%-}
    [[ -n "$s" ]] || die "the login '$1' has no letters or digits to name a container with"
    if command -v sha256sum >/dev/null 2>&1; then
        sum=$(printf '%s' "$lower" | sha256sum) || sum=''
    elif command -v shasum >/dev/null 2>&1; then
        sum=$(printf '%s' "$lower" | shasum -a 256) || sum=''
    else
        sum=''
    fi
    sum=${sum%% *}
    [[ -n "$sum" ]] || die "need sha256sum or shasum to name a container for '$1'"
    s=${s:0:15}
    s=${s%-}
    printf '%s-%s\n' "$s" "${sum:0:8}"
}

# legacy_owner_slug <raw>: prior unhashed owner slug (lowercase, sanitized, at most 24 chars) for backward-compatible lookup.
legacy_owner_slug() {
    local s
    s=$(printf '%s' "$1" | LC_ALL=C tr '[:upper:]' '[:lower:]' | LC_ALL=C tr -cs '[:lower:][:digit:]' '-') || s=''
    s=${s#-}
    s=${s%-}
    s=${s:0:24}
    s=${s%-}
    [[ -n "$s" ]] || return 1
    printf '%s\n' "$s"
}

# conf_value <key>: the value of <key> in serve.conf read with a line loop (never sourced); empty when there is none.
conf_value() {
    local conf key value
    conf="$(serve_home)/serve.conf"
    [[ -r "$conf" && -f "$conf" ]] || return 0
    while IFS='=' read -r key value || [[ -n "$key" ]]; do
        if [[ "$key" == "$1" ]]; then
            printf '%s\n' "$value"
            return 0
        fi
    done <"$conf"
}

# request_login: print the GitHub login `install` recorded in serve.conf's owner=, read with conf_value; die when there is
# none or it is not a usable login. A request runs under sshd's forced command, where gh cannot read a macOS keychain, so it
# never asks gh: only install, check and the terminal verbs do (owner_raw).
request_login() {
    local o
    o=$(conf_value owner)
    o=${o//$'\r'/}
    [[ -n "$o" ]] || die 'no login recorded: run codeo serve install'
    [[ "$o" != *[[:space:]]* && "$o" != *[[:cntrl:]]* ]] || die 'the login recorded in serve.conf is not usable: run codeo serve install'
    printf '%s\n' "$o"
}

# serve_name <N> [<codename>]: the name of the dev container of issue N: <codename>-<owner slug>-<N>, the owner being the
# login serve.conf records. Keep in step with container_name in .devcontainer/codeo-container.sh, which cannot be sourced
# here. The only place in this script that knows it.
serve_name() {
    local raw slug cn=${2:-$req_codename}
    raw=$(request_login) || exit 1
    slug=$(owner_slug "$raw") || exit 1
    echo "$cn-$slug-$1"
}

conf_repo_url=""
conf_container_script=""

# read_conf: read repo_url and container_script from serve.conf with a line loop (never sourced), or refuse.
read_conf() {
    local conf key value
    conf="$(serve_home)/serve.conf"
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

# project_lookup <codename>: resolve a trusted project entry from serve-projects.conf (or serve.conf when <codename> is
# @CODENAME@) and set req_codename, proj_repo_slug, proj_base_branch, conf_repo_url and conf_container_script; refuses
# any unregistered codename so an untrusted request can never direct a worker to an arbitrary repository. Always keeps
# conf_container_script pointing at the host's own verified codeo-container.sh (never a per-project copy downloaded from
# an adopter repository).
project_lookup() {
    local want=$1 pf line cn repo base extra found=0 bundled=""
    valid_codename "$want" || refuse "bad project codename"
    read_conf
    bundled=$conf_container_script
    pf=$(serve_projects_file)
    if [[ -r "$pf" && -f "$pf" ]]; then
        while IFS= read -r line || [[ -n "$line" ]]; do
            line=${line//$'\r'/}
            [[ -n "${line//[[:space:]]/}" && "$line" != '#'* ]] || continue
            cn="" repo="" base="" extra=""
            read -r cn repo base extra <<<"$line" || true
            if [[ "$cn" == "$want" ]]; then
                [[ -z "$extra" ]] && valid_repo_slug "$repo" && valid_base_branch "$base" ||
                    refuse "serve-projects.conf has an invalid entry for $want"
                req_codename=$cn
                proj_base_branch=$base
                conf_repo_url="https://github.com/$repo.git"
                conf_container_script=$bundled
                found=1
                break
            fi
        done <"$pf"
    fi
    if ((found)); then return 0; fi
    if [[ "$want" == "@CODENAME@" ]]; then
        req_codename="@CODENAME@"
        proj_base_branch="@BASE_BRANCH@"
        return 0
    fi
    refuse "unknown project $want"
}

# valid_conf_path <value>: a non-empty, colon-separated list of absolute paths of A-Za-z0-9._/+- (no leading dash).
valid_conf_path() {
    [[ "$1" =~ ^/[A-Za-z0-9._/+:-]*$ && "$1" != *::* && "$1" != *:- && "$1" != *:/ && "$1" != *:-* ]] || return 1
}

# valid_conf_setting <value>: a docker host or directory: A-Za-z0-9._/+:- only, so no control character and no leading dash.
valid_conf_setting() {
    [[ "$1" =~ ^[A-Za-z0-9._/+:][A-Za-z0-9._/+:-]*$ ]]
}

# apply_host_env: set PATH, DOCKER_HOST and DOCKER_CONFIG from serve.conf only (sshd runs this without the engineer's
# environment, and nothing the client or sshd passes may decide them): what serve.conf does not hold is dropped.
apply_host_env() {
    local v
    v=$(conf_value path)
    if [[ -n "$v" ]]; then
        valid_conf_path "$v" || refuse "serve.conf has a bad path"
        PATH="$v:$PATH"
    fi
    unset DOCKER_HOST DOCKER_CONFIG
    v=$(conf_value docker_host)
    if [[ -n "$v" ]]; then
        valid_conf_setting "$v" || refuse "serve.conf has a bad docker_host"
        export DOCKER_HOST=$v
    fi
    v=$(conf_value docker_config)
    if [[ -n "$v" ]]; then
        valid_conf_setting "$v" || refuse "serve.conf has a bad docker_config"
        export DOCKER_CONFIG=$v
    fi
}

tmp_dir=""
cleanup_tmp() {
    [[ -z "$tmp_dir" ]] || rm -rf "$tmp_dir" "$tmp_dir.rc"
}

# A start holds $(serve_home)/.start-<N>.lock (a directory with the holder's pid in it) for its whole run, so a second
# start for the same issue does not race it. cleanup_exit, the EXIT trap, removes it on every way out (also die and refuse).
start_lock=""
release_start_lock() {
    [[ -z "$start_lock" ]] || rm -rf "$start_lock"
    start_lock=""
}
cleanup_exit() {
    cleanup_tmp
    release_start_lock
}

# take_start_lock <n>: take the start lock of issue n, or fail when a live start holds it. The lock is a directory with the
# holder's pid in it; the pid is the service's own, so a SIGKILL of the service can leave its container script running.
# A lock with no pid is held for a short wait (its owner writes the pid right after mkdir) before it counts as stale; a
# stale lock (dead pid, or none after the wait) is taken over by an mv, which only one request wins, and the moved
# lock is checked to be the stale one still (not a live lock another request made in between) before it is removed.
# start_lock is set only once this request made the lock and wrote its pid, so no request releases a lock it does not own.
take_start_lock() {
    local lock holder="" again="" i nap=${CODEO_SERVE_LOCK_SLEEP:-1} moved key="$1"
    [[ -z "${2:-}" || "${2:-}" == "@CODENAME@" ]] || key="$2-$1"
    lock="$(serve_home)/.start-$key.lock"
    moved="$(serve_home)/.start-$key.lock.stale.$$"
    [[ "$nap" =~ ^[0-9]+$ ]] || nap=1
    nap=$((10#$nap))
    if ! mkdir "$lock" 2>/dev/null; then
        [[ -d "$lock" ]] || die "failed: cannot create the start lock"
        for ((i = 0; i < 4; i++)); do
            holder=""
            [[ ! -r "$lock/pid" ]] || read -r holder <"$lock/pid" || true
            if [[ "$holder" =~ ^[0-9]+$ ]] && kill -0 "$holder" 2>/dev/null; then die "failed: a start for #$1 is already running"; fi
            [[ -z "$holder" ]] || break
            ((i == 3)) || sleep "$nap"
        done
        mv "$lock" "$moved" 2>/dev/null || die "failed: a start for #$1 is already running"
        [[ ! -r "$moved/pid" ]] || read -r again <"$moved/pid" || true
        if [[ "$again" != "$holder" ]] || { [[ -n "$again" ]] && kill -0 "$again" 2>/dev/null; }; then
            mv "$moved" "$lock" 2>/dev/null || rm -rf "$moved"
            die "failed: a start for #$1 is already running"
        fi
        rm -rf "$moved"
        mkdir "$lock" 2>/dev/null || die "failed: a start for #$1 is already running"
    fi
    echo "$$" >"$lock/pid" || {
        rm -rf "$lock"
        die "failed: cannot record the start lock"
    }
    start_lock=$lock
    trap cleanup_exit EXIT
}

# git_t <git args>: git, bounded by timeout 60, or gtimeout 60 when timeout is absent, and unbounded with neither; never asks for credentials.
git_t() {
    local t=""
    if command -v timeout >/dev/null 2>&1; then t=timeout; elif command -v gtimeout >/dev/null 2>&1; then t=gtimeout; fi
    if [[ -n "$t" ]]; then "$t" 60 git "$@"; else git "$@"; fi
}

# redact_stream_sed: sed pass of codeo-track.sh's redact_credentials rules.
# redact_stream: copy stdin to stdout redacting credentials using codeo-track.sh's rules (self-contained).
redact_stream() {
    local sed_prog
    sed_prog='
        s/-----BEGIN ([A-Za-z0-9 ]+ )?PRIVATE KEY-----/<redacted>/g
        s/(ghp_|gho_|ghu_|ghs_|ghr_|github_pat_)[A-Za-z0-9_]*/<redacted>/g
        s/(^|[^A-Za-z0-9])(AKIA|ASIA)[0-9A-Z]{16}([^A-Za-z0-9]|$)/\1<redacted>\3/g
        s/(^|[^A-Za-z0-9])(AKIA|ASIA)[0-9A-Z]{16}([^A-Za-z0-9]|$)/\1<redacted>\3/g
        s/(sk_live_|rk_live_)[A-Za-z0-9_]{8,}/<redacted>/g
        s/sk-ant-[A-Za-z0-9_-]{8,}/<redacted>/g
        s/(^|[^A-Za-z0-9_-])sk-(proj-)?[A-Za-z0-9_-]{20,}/\1<redacted>/g
        s/xox[baprs]-[0-9A-Za-z-]{10,}/<redacted>/g
        s/npm_[A-Za-z0-9]{10,}/<redacted>/g
        s/pypi-[A-Za-z0-9_-]{10,}/<redacted>/g
        s/(^|[^A-Za-z0-9_-])eyJ[A-Za-z0-9_-]{6,}\.eyJ[A-Za-z0-9_-]{6,}\.[A-Za-z0-9_=-]{6,}/\1<redacted>/g
        s/([Bb][Ee][Aa][Rr][Ee][Rr]) +[^ ]+/\1 <redacted>/g
        /[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn].*[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn]/b header
        /[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn] ?: ?(bearer|basic|token) /b header
        /[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn] ?: ?([a-z]+ +){2,}[a-z]+( \(HTTP [0-9]{3}\))?$/b rest
        :header
        s/([Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn]["'"'"']? *: *["'"'"']?)(([Bb][Ee][Aa][Rr][Ee][Rr]|[Bb][Aa][Ss][Ii][Cc]|[Tt][Oo][Kk][Ee][Nn]) +)?[^ ].*/\1\2<redacted>/
        :rest
        s#([Tt][Oo][Kk][Ee][Nn])([ =:"'"'"']+)[A-Za-z0-9_+-][A-Za-z0-9_.~+/=-]{19,}#\1\2<redacted>#g
        s#(^|[^A-Za-z0-9])([Cc][Oo][Oo][Kk][Ii][Ee]\\?["'"'"']? *: *\\?["'"'"']?)[^ ].*#\1\2<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?\\"(\\\\\\"|\\\\\\\\|\\\\[^\\]|\\[^"\\]|[^\\])+\\"#\1\\"<redacted>\\"#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?\\"(\\\\\\"|\\\\\\\\|\\\\[^\\]|\\[^"\\]|[^\\])+$#\1\\"<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?"([^"\\]|\\.)+"#\1"<redacted>"#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?"([^"\\]|\\.)+$#\1"<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?(\\?'"'"')[^'"'"']+'"'"'#\1\5<redacted>'"'"'#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?(\\?'"'"')[^'"'"']+$#\1\5<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)(\\[^"'"'"']|>[^[:space:]"'"'"'&]|[^[:space:]"'"'"'&=:>\\])[^[:space:]"'"'"'&]*#\1<redacted>#g
        s#(([?&#]|\\[Uu]0026|[&][Aa][Mm][Pp];|%26)([Cc][Oo][Dd][Ee]|[Aa][Cc][Cc][Ee][Ss][Ss][_-]?[Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-]?[Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-]?[Tt][Oo][Kk][Ee][Nn]|[Kk][Ee][Yy])=)[^& #"'"'"'<>\\]+#\1<redacted>#g
        s#://[^/[:space:]]*@#://<redacted>@#g
        s/[0-9A-Fa-f]{40,}/<redacted>/g'
    if command -v awk >/dev/null 2>&1; then
        awk '
            BEGIN { in_pem = 0 }
            {
                line = $0
                if (in_pem) {
                    if (match(line, /-----END ([A-Za-z0-9 ]+ )?PRIVATE KEY-----/)) {
                        line = substr(line, RSTART + RLENGTH)
                        in_pem = 0
                        if (line == "" || line == "\r") next
                    } else {
                        next
                    }
                }
                while (match(line, /-----BEGIN ([A-Za-z0-9 ]+ )?PRIVATE KEY-----/)) {
                    pre = substr(line, 1, RSTART - 1)
                    rest = substr(line, RSTART + RLENGTH)
                    if (match(rest, /-----END ([A-Za-z0-9 ]+ )?PRIVATE KEY-----/)) {
                        line = pre "<redacted>" substr(rest, RSTART + RLENGTH)
                    } else {
                        print pre "<redacted>"
                        in_pem = 1
                        next
                    }
                }
                print line
            }
        ' | sed -E "$sed_prog"
    else
        sed -E "$sed_prog"
    fi
}

# origin_fail <status> <stderr file>: a git status of 2 is a refusal (the branch is not on origin); any other status,
# a timeout's 124 included, is a failure that carries the last non-empty line of git's stderr.
origin_fail() {
    local st=$1 f=$2 last="" line
    [[ "$st" != 2 ]] || refuse "branch is not on origin"
    if [[ -r "$f" ]]; then
        while IFS= read -r line || [[ -n "$line" ]]; do
            [[ -z "$line" ]] || last=$line
        done <"$f"
    fi
    last=$(printf '%s\n' "$last" | redact_stream)
    die "failed: could not reach origin${last:+: $last}"
}

# origin_has_branch <N> <branch>: refuse unless the branch is on origin and holds .codeo/<N>/init.md.
# Read-only: ls-remote, then a blob-less depth-1 fetch into a throwaway bare repository. Only ls-remote's exit 2
# (no such ref) is a refusal; any other status of the checks is a failure to reach origin.
origin_has_branch() {
    local n=$1 branch=$2 st=0
    export GIT_TERMINAL_PROMPT=0
    tmp_dir=$(mktemp -d)
    trap cleanup_exit EXIT
    git_t ls-remote --exit-code --heads -- "$conf_repo_url" "refs/heads/$branch" >/dev/null 2>"$tmp_dir/err" || st=$?
    [[ "$st" == 0 ]] || origin_fail "$st" "$tmp_dir/err"
    mkdir "$tmp_dir/repo"
    {
        git_t init --bare -q "$tmp_dir/repo" &&
            git_t -C "$tmp_dir/repo" remote add origin "$conf_repo_url" &&
            git_t -C "$tmp_dir/repo" fetch -q --depth 1 --filter=blob:none origin "refs/heads/$branch"
    } >/dev/null 2>"$tmp_dir/err" || st=$?
    [[ "$st" == 0 ]] || origin_fail 1 "$tmp_dir/err"
    git_t -C "$tmp_dir/repo" cat-file -e "FETCH_HEAD:.codeo/$n/init.md" >/dev/null 2>&1 || refuse "the branch holds no .codeo/$n/init.md"
    cleanup_tmp
    tmp_dir=""
}

# lock_taken <name> <N>: succeed when the container's workflow lock file names issue <N> (an `issue:` line; a lock of another issue
# is not this one's). The clone folder is @CODENAME@-<N>,
# not the container's name (which carries the owner).
lock_taken() {
    docker exec "$1" grep -Eq "^issue: +#?$2[[:space:]]*\$" "/workspaces/$req_codename-$2/.codeo/active" >/dev/null 2>&1
}

# do_start <N> <branch> [<codename>]: start the dev container of issue N on branch.
do_start() {
    local n=$1 branch=$2 proj=${3:-} name log rc=0 tries sleep_for i track_host
    if [[ -n "$proj" ]]; then
        project_lookup "$proj"
        apply_host_env
    else
        req_codename=@CODENAME@
        proj_base_branch=@BASE_BRANCH@
        read_conf
        apply_host_env
    fi
    name=$(serve_name "$n" "$req_codename") # no recorded login refuses, touching nothing
    track_host=$(conf_value name)
    if [[ -n "$track_host" ]]; then valid_pool_name "$track_host" || refuse "serve.conf has a bad name"; fi
    # `install` names a machine local, which would make every installed machine one host in the shared tracking comment:
    # a machine called local tracks under its own hostname (the same one the tracker falls back to).
    if [[ "$track_host" == local ]]; then track_host=$({ hostname || uname -n; } 2>/dev/null || true); fi
    # The hostname is exported as the tracker computes it (not held to the pool-name pattern: Kunals-MacBook-Pro.local is
    # a fine host); only a value that could break the shell or the comment table (a space, |, a glob) is dropped.
    if [[ "$track_host" != "$(conf_value name)" ]]; then
        [[ "$track_host" =~ ^[A-Za-z0-9._-]{1,255}$ ]] || track_host=
    fi
    take_start_lock "$n" "$proj"
    origin_has_branch "$n" "$branch"
    log=$(mktemp)
    tmp_dir=$log
    trap cleanup_exit EXIT
    # A lost client (the ssh connection cut off, a tool call that timed out) must not stop the start: the
    # container script writes to the log file only, so no closed pipe can reach it, and HUP and PIPE are ignored.
    trap '' HUP PIPE
    set +e
    # The repository is the one serve.conf names (the one the branch was checked against); anything inherited that could
    # redirect the build, the tracking or the engine is dropped.
    # CODEO_TRACK_HOST is the pool name serve.conf gives this host, or the hostname when that is local (validated: no space
    # or glob); unset when there is none, and the tracker then names the host by its serve.conf pool name, else its hostname.
    # shellcheck disable=SC2086 # the optional words are validated tokens
    local rc_file="$log.rc"
    (
        env -u CODEO_CONTEXT -u CODEO_CHECKOUT -u CODEO_TRACK -u CODEO_HOST -u CODEO_TRACK_HOST -u CODEO_OWNER -u CODEO_HOST_MODE -u CODEO_VERBOSE -u CODEO_ALLOW_BRANCH_CONTAINER \
            ${track_host:+CODEO_TRACK_HOST=$track_host} ${req_engine:+CODEO_HOST_MODE=$req_engine} ${req_verbose:+CODEO_VERBOSE=1} \
            CODEO_PROJECT_CODENAME="$req_codename" CODEO_BASE_BRANCH="$proj_base_branch" \
            CODEO_REPO_URL="$conf_repo_url" CODEO_SERVE_HOME="$(serve_home)" \
            bash "$conf_container_script" issue "$n" "$branch" --login-from-serve </dev/null 2>&1
        printf '%s\n' "$?" >"$rc_file"
    ) | redact_stream >"$log" &
    local pid=$! tail_pid
    tail -n +1 -f "$log" 2>/dev/null &
    tail_pid=$!
    wait "$pid"
    rc=$(cat "$rc_file" 2>/dev/null || echo 1)
    rm -f "$rc_file"
    # BSD tail has no --pid: give the tail a second to print what is left, then stop it.
    sleep 1
    kill "$tail_pid" 2>/dev/null
    wait "$tail_pid" 2>/dev/null
    set -e
    if ((rc != 0)); then
        local last
        last=$(tail -n 1 "$log" | redact_stream)
        die "failed: ${last:-the container script exited $rc}"
    fi
    # Both land in bash arithmetic: only plain digits are taken, anything else falls back to the default.
    tries=${CODEO_SERVE_LOCK_TRIES:-30}
    sleep_for=${CODEO_SERVE_LOCK_SLEEP:-2}
    [[ "$tries" =~ ^[0-9]+$ ]] || tries=30
    [[ "$sleep_for" =~ ^[0-9]+$ ]] || sleep_for=2
    tries=$((10#$tries)) sleep_for=$((10#$sleep_for)) # "08" is not an octal number
    for ((i = 0; i < tries; i++)); do
        if lock_taken "$name" "$n"; then
            echo "serve: started $name" || true
            return 0
        fi
        sleep "$sleep_for"
    done
    die "failed: the container started but its lock was not taken"
}

# label_is_mine <label>: succeed when an owner label is the login serve.conf records, in any case; an empty label is no one's.
# The rule `owner_is_mine` in .devcontainer/codeo uses; keep in step.
label_is_mine() {
    local a b
    [[ -n "$1" ]] || return 1
    b=$(request_login) || exit 1
    a=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
    b=$(printf '%s' "$b" | tr '[:upper:]' '[:lower:]')
    [[ "$a" == "$b" ]]
}

# legacy_container_is_mine <container-name>: for a legacy container that exists: 0 when its codeo.owner label is
# the caller's, 1 when it is empty or another owner's, 2 when docker could not read the label.
legacy_container_is_mine() {
    local label
    label=$(docker inspect --type container --format '{{ index .Config.Labels "codeo.owner" }}' "$1" 2>/dev/null </dev/null) || return 2
    label=${label//$'\r'/}
    label=${label//$'\n'/}
    if [[ "$label" == '<no value>' ]]; then label=''; fi
    label_is_mine "$label"
}

legacy_is_mine() {
    local cn=${2:-$req_codename}
    legacy_container_is_mine "$cn-$1"
}

# inspect_state <name>: set state_rc, state_running and state_err (lowercased stderr) from docker inspect of the container.
# --type container: the issue's volume carries the container's name, and a leftover one is not an answer. stderr goes to a
# file: a warning beside a successful answer is not part of the answer.
state_rc=0
state_running=''
state_gone=0
inspect_state() {
    local errf lowered
    errf=$(mktemp) || die "failed: could not create a temporary file"
    state_rc=0
    state_running=$(docker inspect --type container --format '{{.State.Running}}' "$1" 2>"$errf") || state_rc=$?
    lowered=$(tr '[:upper:]' '[:lower:]' <"$errf")
    rm -f "$errf"
    state_gone=0
    if ((state_rc == 1)) && [[ "$lowered" == *"no such object"* || "$lowered" == *"no such container"* ]]; then state_gone=1; fi
}

# worktree_script_path: locate codeo-worktree.sh for the current request's project, or beside this script.
worktree_script_path() {
    local d
    if [[ -n "$conf_container_script" ]]; then
        d=$(dirname -- "$conf_container_script")
        if [[ -f "$d/codeo-worktree.sh" ]]; then
            printf '%s\n' "$d/codeo-worktree.sh"
            return 0
        fi
    fi
    d=$(dirname -- "$self")
    if [[ -f "$d/codeo-worktree.sh" ]]; then
        printf '%s\n' "$d/codeo-worktree.sh"
        return 0
    fi
    return 1
}

# do_start_worktree <N> <branch> [<codename>]: start a native git worktree of issue N on branch.
# Refused unless allow_start_worktree=1 (or true) is explicitly set in serve.conf on this host.
do_start_worktree() {
    local n=$1 branch=$2 proj=${3:-} wt_script track_host log rc=0 st_line allow_wt=""
    if [[ -n "$proj" ]]; then
        project_lookup "$proj"
        apply_host_env
    else
        req_codename=@CODENAME@
        proj_base_branch=@BASE_BRANCH@
        read_conf
        apply_host_env
    fi
    allow_wt=$(conf_value allow_start_worktree)
    allow_wt=${allow_wt//$'\r'/}
    [[ "$allow_wt" == 1 || "$allow_wt" == true ]] ||
        refuse "start-worktree is disabled on this host (add allow_start_worktree=1 to $(serve_home)/serve.conf to enable it)"
    request_login >/dev/null || exit 1
    wt_script=$(worktree_script_path) || die "failed: codeo-worktree.sh is not installed on this host"
    track_host=$(conf_value name)
    if [[ -n "$track_host" ]]; then valid_pool_name "$track_host" || refuse "serve.conf has a bad name"; fi
    if [[ "$track_host" == local ]]; then track_host=$({ hostname || uname -n; } 2>/dev/null || true); fi
    if [[ "$track_host" != "$(conf_value name)" ]]; then
        [[ "$track_host" =~ ^[A-Za-z0-9._-]{1,255}$ ]] || track_host=
    fi
    take_start_lock "$n" "$proj"
    origin_has_branch "$n" "$branch"
    log=$(mktemp)
    tmp_dir=$log
    trap cleanup_exit EXIT
    trap '' HUP PIPE
    set +e
    # shellcheck disable=SC2086 # optional validated env words
    env -u CODEO_CONTEXT -u CODEO_CHECKOUT -u CODEO_TRACK -u CODEO_HOST -u CODEO_TRACK_HOST -u CODEO_OWNER -u CODEO_HOST_MODE -u CODEO_VERBOSE -u CODEO_ALLOW_BRANCH_CONTAINER \
        ${track_host:+CODEO_TRACK_HOST=$track_host} ${req_engine:+CODEO_HOST_MODE=$req_engine} ${req_verbose:+CODEO_VERBOSE=1} \
        CODEO_PROJECT_CODENAME="$req_codename" \
        CODEO_REPO_URL="$conf_repo_url" CODEO_SERVE_HOME="$(serve_home)" \
        bash "$wt_script" issue "$n" "$branch" --login-from-serve </dev/null >"$log" 2>&1
    rc=$?
    set -e
    redact_stream <"$log" 2>/dev/null || true
    if ((rc != 0)); then
        local last
        last=$(tail -n 1 "$log" | redact_stream)
        die "failed: ${last:-the worktree script exited $rc}"
    fi
    st_line=$(CODEO_PROJECT_CODENAME="$req_codename" CODEO_REPO_URL="$conf_repo_url" CODEO_SERVE_HOME="$(serve_home)" bash "$wt_script" status "$n" --login-from-serve </dev/null 2>/dev/null) || st_line=""
    if [[ "$st_line" == "serve: "*" running lock taken" ]]; then
        local wt_started=${st_line#serve: }
        wt_started=${wt_started%% *}
        echo "serve: started $wt_started" || true
        return 0
    fi
    die "failed: the worktree was created but its lock was not taken"
}

# do_status <N> [<codename>]: report the first dev container or worktree of issue N that is the caller's.
do_status() {
    local n=$1 proj=${2:-} name lslug="" lcand="" cand rc wt_script wt_st
    if [[ -n "$proj" ]]; then
        project_lookup "$proj"
    else
        req_codename=@CODENAME@
    fi
    apply_host_env
    if wt_script=$(worktree_script_path 2>/dev/null); then
        local rurl=${conf_repo_url:-}
        [[ -n "$rurl" ]] || rurl=$(conf_value repo_url)
        if [[ -n "$rurl" ]]; then
            wt_st=$(CODEO_PROJECT_CODENAME="$req_codename" CODEO_REPO_URL="$rurl" CODEO_SERVE_HOME="$(serve_home)" bash "$wt_script" status "$n" --login-from-serve </dev/null 2>/dev/null) || wt_st=""
        else
            wt_st=$(CODEO_PROJECT_CODENAME="$req_codename" CODEO_SERVE_HOME="$(serve_home)" bash "$wt_script" status "$n" --login-from-serve </dev/null 2>/dev/null) || wt_st=""
        fi
        if [[ "$wt_st" == "serve: "*" running "* ]]; then
            echo "$wt_st"
            return 0
        fi
    fi
    name=$(serve_name "$n" "$req_codename")
    lslug=$(legacy_owner_slug "$(request_login)" 2>/dev/null) || lslug=""
    if [[ -n "$lslug" && "$req_codename-$lslug-$n" != "$name" ]]; then lcand="$req_codename-$lslug-$n"; fi
    for cand in "$name" ${lcand:+"$lcand"} "$req_codename-$n"; do
        [[ -n "$cand" ]] || continue
        inspect_state "$cand"
        if ((state_rc != 0)); then
            if ((state_gone == 1)); then continue; fi
            echo "serve: $cand docker unavailable"
            return 0
        fi
        if [[ "$cand" != "$name" ]]; then
            # a legacy container: its label is read only now that it exists
            rc=0
            legacy_container_is_mine "$cand" || rc=$?
            if ((rc == 2)); then
                echo "serve: $cand docker unavailable"
                return 0
            fi
            if ((rc != 0)); then continue; fi
        fi
        if [[ "$state_running" != true ]]; then
            echo "serve: $cand stopped"
        elif lock_taken "$cand" "$n"; then
            echo "serve: $cand running lock taken"
        else
            echo "serve: $cand running lock not taken"
        fi
        return 0
    done
    echo "serve: $name missing"
}

# host_load_metrics: set host_cores, host_load1 and host_load_norm portably across Linux and macOS (never fails).
host_cores="-"
host_load1="-"
host_load_norm="-"
host_load_metrics() {
    local c="" l="" la_file="${CODEO_PROC_LOADAVG:-/proc/loadavg}"
    host_cores="-" host_load1="-" host_load_norm="-"
    case "$(uname -s 2>/dev/null || true)" in
        Darwin)
            c=$(sysctl -n hw.ncpu 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || true)
            l=$(sysctl -n vm.loadavg 2>/dev/null | awk '{ gsub(/[{}]/, ""); print $1 }' 2>/dev/null || true)
            ;;
        *)
            c=$(nproc 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || grep -c '^processor' /proc/cpuinfo 2>/dev/null || true)
            if [[ -r "$la_file" ]]; then
                read -r l _ <"$la_file" 2>/dev/null || l=""
            fi
            ;;
    esac
    c=${c//$'\r'/}
    l=${l//$'\r'/}
    [[ "$c" =~ ^[1-9][0-9]*$ ]] && host_cores=$c
    [[ "$l" =~ ^[0-9]+(\.[0-9]+)?$ ]] && host_load1=$l
    if [[ "$host_cores" != "-" && "$host_load1" != "-" ]] && command -v awk >/dev/null 2>&1; then
        host_load_norm=$(LC_ALL=C awk -v l="$host_load1" -v c="$host_cores" 'BEGIN { printf "%.2f", l / c }' 2>/dev/null || echo "-")
        [[ "$host_load_norm" =~ ^[0-9]+(\.[0-9]+)?$ ]] || host_load_norm="-"
    fi
}

# do_info: read-only host status for `codeo serve hosts` and load-aware scheduling (never calls gh, never mutates anything).
do_info() {
    local os arch plat cver="unknown" cand v docker_st="ok" c_run="-" c_stop="-" owner ps_out counts
    apply_host_env
    case "$(uname -s 2>/dev/null || true)" in
        Darwin) os=macos ;;
        Linux) os=linux ;;
        *) os=$(uname -s 2>/dev/null | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9_-') || os=unknown; [[ -n "$os" ]] || os=unknown ;;
    esac
    case "$(uname -m 2>/dev/null || true)" in
        x86_64 | amd64) arch=amd64 ;;
        aarch64 | arm64) arch=arm64 ;;
        *) arch=$(uname -m 2>/dev/null | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9_-') || arch=unknown; [[ -n "$arch" ]] || arch=unknown ;;
    esac
    plat="$os/$arch"
    for cand in "$(dirname -- "$self")/codeo" "${HOME:-}/.local/bin/codeo" "$(command -v codeo 2>/dev/null || true)"; do
        [[ -n "$cand" && -r "$cand" && -f "$cand" ]] || continue
        v=$(sed -n -e '/^CODEO_VERSION=/{s///p;q;}' "$cand" 2>/dev/null) || v=""
        v=${v//$'\r'/}
        v=${v#\"}; v=${v%\"}; v=${v#\'}; v=${v%\'}
        if [[ "$v" =~ ^[0-9A-Za-z._-]+$ ]]; then
            cver=$v
            break
        fi
    done
    if ! command -v docker >/dev/null 2>&1; then
        docker_st=missing
    elif ! docker info >/dev/null 2>&1 </dev/null; then
        docker_st=unavailable
    else
        owner=$(conf_value owner)
        owner=${owner//$'\r'/}
        if ps_out=$(docker ps -a --filter 'label=codeo.owner' --filter 'label=codeo.kind' --format $'{{.Label "codeo.owner"}}\t{{.State}}' 2>/dev/null </dev/null); then
            if [[ -n "$owner" ]]; then
                counts=$(awk -F'\t' -v want="$owner" '
                    BEGIN { w = tolower(want); r = 0; s = 0 }
                    NF >= 2 && tolower($1) == w {
                        if (tolower($2) == "running") r++; else s++
                    }
                    END { printf "%d %d\n", r, s }
                ' <<<"$ps_out")
                c_run=${counts%% *}
                c_stop=${counts#* }
            fi
        else
            docker_st=unavailable
        fi
    fi
    host_load_metrics
    printf 'serve: info\ndocker=%s\nrunning=%s\nstopped=%s\nplatform=%s\ncodeo=%s\ncores=%s\nload1=%s\nload_norm=%s\n' \
        "$docker_st" "$c_run" "$c_stop" "$plat" "$cver" "$host_cores" "$host_load1" "$host_load_norm"
}

# parse_start_request <verb> <N> <branch> [<project>] [--engine claude|agy] [--verbose]: validate a start or
# start-worktree request and set req_proj, req_engine and req_verbose. Refuses any unknown, repeated or bad word.
req_proj=""
req_engine=""
req_verbose=""
parse_start_request() {
    local verb=$1
    shift
    req_proj="" req_engine="" req_verbose=""
    (($# >= 2)) || refuse "usage: $verb <N> <branch> [<project>] [--engine claude|agy] [--verbose]"
    valid_number "$1" || refuse "bad issue number"
    valid_branch "$2" || refuse "bad branch name"
    shift 2
    if (($# > 0)) && [[ "$1" != -* ]]; then
        valid_codename "$1" || refuse "bad project codename"
        req_proj=$1
        shift
    fi
    while (($# > 0)); do
        case "$1" in
            --engine)
                (($# >= 2)) && [[ -z "$req_engine" ]] || refuse "usage: $verb <N> <branch> [<project>] [--engine claude|agy] [--verbose]"
                [[ "$2" == claude || "$2" == agy ]] || refuse "bad engine"
                req_engine=$2
                shift 2
                ;;
            --verbose)
                [[ -z "$req_verbose" ]] || refuse "usage: $verb <N> <branch> [<project>] [--engine claude|agy] [--verbose]"
                req_verbose=1
                shift
                ;;
            *)
                refuse "usage: $verb <N> <branch> [<project>] [--engine claude|agy] [--verbose]"
                ;;
        esac
    done
}

# request: read the request from SSH_ORIGINAL_COMMAND, validate it and run the one fixed operation it names.
request() {
    local cmd=${SSH_ORIGINAL_COMMAND:-}
    [[ -n "$cmd" ]] || refuse "no request (an interactive login is not served)"
    [[ ! "$cmd" =~ [[:cntrl:]] ]] || refuse "control character in the request"
    local words
    IFS=' ' read -ra words <<<"$cmd"
    ((${#words[@]} > 0)) || refuse "empty request"
    case "${words[0]}" in
        ping)
            ((${#words[@]} == 1)) || refuse "ping takes no argument"
            echo "serve: ok"
            ;;
        info)
            ((${#words[@]} == 1)) || refuse "info takes no argument"
            do_info
            ;;
        status)
            ((${#words[@]} == 2 || ${#words[@]} == 3)) || refuse "usage: status <N> [<project>]"
            valid_number "${words[1]}" || refuse "bad issue number"
            if ((${#words[@]} == 3)); then
                valid_codename "${words[2]}" || refuse "bad project codename"
                do_status "${words[1]}" "${words[2]}"
            else
                do_status "${words[1]}"
            fi
            ;;
        start)
            parse_start_request "${words[@]}"
            do_start "${words[1]}" "${words[2]}" "$req_proj"
            ;;
        start-worktree)
            parse_start_request "${words[@]}"
            do_start_worktree "${words[1]}" "${words[2]}" "$req_proj"
            ;;
        *) refuse "unknown request" ;;
    esac
}

# serve_volume, home_image, serve_util_image: the volume the home container mounts, the home image (queried only
# for dev UID when present), and the minimal digest-pinned utility image used for all serve SSH key volume writes,
# checks, copies, and wipes so project-built images never touch the controller's private key.
serve_volume=""
legacy_serve_volume=""
serve_owner=""
serve_volume_is_legacy=0
home_image=""
legacy_slug_home_image=""
legacy_home_image="@CODENAME@-dev:@CODENAME@-home"
serve_util_image="ubuntu:26.04@sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd"
# serve_suffix <serve home>: empty for a standard default home ($HOME/@CODENAME@ or $HOME/.local/share/@CODENAME@), else
# "-" and the first 8 hex characters of the SHA-256 of the home's path, so installs with different homes keep separate
# volumes. The same text is in codeo-serve.sh, codeo-pool.sh and codeo-container.sh (the home container's mount): they must agree.
serve_suffix_for() {
    local cn=$1 home=$2 sum
    # Trailing slashes name the same directory (a lone / stays).
    while [[ "$home" == ?*/ ]]; do home=${home%/}; done
    [[ "$home" != "$HOME/$cn" && "$home" != "$HOME/.local/share/$cn" ]] || return 0
    if command -v shasum >/dev/null 2>&1; then
        sum=$(printf '%s' "$home" | shasum -a 256) || sum=''
    elif command -v sha256sum >/dev/null 2>&1; then
        sum=$(printf '%s' "$home" | sha256sum) || sum=''
    else
        sum=''
    fi
    # Callers run this in a command substitution and must test its status: an empty hash would share one volume.
    [[ -n "$sum" ]] || { echo 'need shasum or sha256sum to name the volume' >&2; return 1; }
    printf -- '-%s' "${sum:0:8}"
}
serve_suffix() {
    serve_suffix_for "@CODENAME@" "$1"
}
init_names() {
    local slug lslug="" raw sfx
    raw=$(owner_raw) || exit 1
    serve_owner=$raw
    serve_volume_is_legacy=0
    slug=$(owner_slug "$raw") || exit 1
    lslug=$(legacy_owner_slug "$raw" 2>/dev/null) || lslug=""
    sfx=$(serve_suffix "$(serve_home)") || exit 1
    serve_volume="@CODENAME@-serve-$slug$sfx"
    home_image="@CODENAME@-dev:@CODENAME@-$slug-home"
    if [[ -n "$lslug" && "$lslug" != "$slug" ]]; then
        legacy_serve_volume="@CODENAME@-serve-$lslug$sfx"
        legacy_slug_home_image="@CODENAME@-dev:@CODENAME@-$lslug-home"
    else
        legacy_serve_volume=""
        legacy_slug_home_image=""
    fi
}

# choose_image: set home_image to the owner-named home image, or to a legacy home image when only that exists.
choose_image() {
    docker image inspect "$home_image" >/dev/null 2>&1 && return 0
    if [[ -n "$legacy_slug_home_image" ]] && docker image inspect "$legacy_slug_home_image" >/dev/null 2>&1; then
        home_image=$legacy_slug_home_image
        return 0
    fi
    if docker image inspect "$legacy_home_image" >/dev/null 2>&1; then home_image=$legacy_home_image; return 0; fi
    return 1
}
self="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/$(basename -- "${BASH_SOURCE[0]}")"

# The fixed script the volume writer runs inside the minimal digest-pinned utility image. A constant: key material
# and paths reach it only on stdin. Stdin holds six lines (user, port, known_hosts host spec, host key as "type blob",
# the image user's numeric id, public key as "type blob") and then the private key.
# shellcheck disable=SC2016 # the dollar signs are for the container's shell
volume_script='set -e; umask 077; IFS= read -r user; IFS= read -r port; IFS= read -r hostspec; IFS= read -r hostkey; IFS= read -r uid; IFS= read -r pubkey
printf "%s %s\n" "$hostspec" "$hostkey" >/d/known_hosts
printf "user=%s\nhost=host.docker.internal\nport=%s\n" "$user" "$port" >/d/client.conf
printf "%s\n" "$pubkey" >/d/id_ed25519.pub
cat >/d/id_ed25519
chmod 600 /d/id_ed25519 /d/id_ed25519.pub /d/known_hosts /d/client.conf
chown "$uid:$uid" /d /d/id_ed25519 /d/id_ed25519.pub /d/known_hosts /d/client.conf'

# ssh_dir, default_home, serve_home: where authorized_keys and serve.conf live.
# default_home: legacy $HOME/@CODENAME@ when it already exists as a directory and is not a git checkout, else
# ${XDG_DATA_HOME:-$HOME/.local/share}/@CODENAME@ (honouring XDG_DATA_HOME when absolute). Keep in step with codeo-pool.sh,
# codeo-container.sh, codeo-host.sh and codeo.
ssh_dir() { echo "${CODEO_SSH_DIR:-$HOME/.ssh}"; }
default_home() {
    local xdg
    if [[ -n "${HOME:-}" && -d "$HOME/@CODENAME@" && ! -e "$HOME/@CODENAME@/.git" ]]; then
        printf '%s\n' "$HOME/@CODENAME@"
        return 0
    fi
    if [[ "${XDG_DATA_HOME:-}" == /* ]]; then
        xdg=$XDG_DATA_HOME
        while [[ "$xdg" == */ && "$xdg" != / ]]; do xdg=${xdg%/}; done
        printf '%s\n' "${xdg%/}/@CODENAME@"
        return 0
    fi
    printf '%s\n' "${HOME:-}/.local/share/@CODENAME@"
}
serve_home() {
    if [[ -n "${CODEO_SERVE_HOME:-}" ]]; then printf '%s\n' "$CODEO_SERVE_HOME"
    elif [[ -n "${CODEO_HOME:-}" ]]; then printf '%s\n' "$CODEO_HOME"
    else default_home
    fi
}

# forced_command: the exact forced command install writes for this script and this serve home. sshd runs it without
# the engineer's environment, so the serve home travels in the command.
forced_command() {
    echo "CODEO_SERVE_HOME=$(serve_home) bash $self request"
}

# our_line <line>: succeed when the authorized_keys line is the one install writes for this script and this serve
# home: it ends in the codeo-serve comment and holds exactly this forced command. A line of another project
# (another script path or serve home) is not ours.
our_line() {
    [[ "$1" == *' codeo-serve' && "$1" == *"command=\"$(forced_command)\""* ]]
}

# has_line: succeed when authorized_keys holds our line.
has_line() {
    local f line
    f="$(ssh_dir)/authorized_keys"
    [[ -r "$f" ]] || return 1
    while IFS= read -r line || [[ -n "$line" ]]; do
        ! our_line "$line" || return 0
    done <"$f"
    return 1
}

# has_key_line <key-type> <key-blob>: succeed when authorized_keys holds our line for that key.
has_key_line() {
    local f line
    f="$(ssh_dir)/authorized_keys"
    [[ -r "$f" ]] || return 1
    while IFS= read -r line || [[ -n "$line" ]]; do
        if our_line "$line" && [[ "$line" == *" $1 $2 codeo-serve" ]]; then return 0; fi
    done <"$f"
    return 1
}

# our_line_count: print how many lines of authorized_keys our_line accepts (0 when there is no file).
our_line_count() {
    local f line n=0
    f="$(ssh_dir)/authorized_keys"
    if [[ -r "$f" ]]; then
        while IFS= read -r line || [[ -n "$line" ]]; do
            ! our_line "$line" || n=$((n + 1))
        done <"$f"
    fi
    printf '%s\n' "$n"
}

# machine_role: print this host's role in a pool: unconfigured, controller or worker; always succeeds. First match wins: no
# serve.conf is unconfigured without a line of ours in authorized_keys, a controller with one and a serve.known_hosts
# file, and a worker with one alone; role=controller or role=worker is that role (any other role= value is ignored);
# kind=installed or a serve.known_hosts file is a controller; name=local is a controller; any other name= is a worker;
# with no name, a worker when authorized_keys still holds a line of ours and unconfigured otherwise (install refuses a named
# worker only; an unnamed one is completed as a controller when the key volume is intact). The file is read
# with a line loop, a trailing CR dropped, and never rewritten. Keep in step with codeo-pool.sh and the codeo dispatcher
# (which do not read authorized_keys: with no name they say unconfigured).
machine_role() {
    local home conf key value role="" kind="" name=""
    home=$(serve_home)
    conf="$home/serve.conf"
    if [[ ! -r "$conf" || ! -f "$conf" ]]; then
        # A lost serve.conf with a key of ours in authorized_keys: serve.known_hosts (written only by install, and kept by
        # uninstall) marks a controller whose record was deleted, which install can repair; without it the key is a
        # worker's, and reading that as unconfigured would let install drop the controller's key. No key is unconfigured.
        if [[ $(our_line_count) -eq 0 ]]; then echo unconfigured
        elif [[ -e "$home/serve.known_hosts" ]]; then echo controller
        else echo worker
        fi
        return 0
    fi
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
    elif [[ $(our_line_count) -gt 0 ]]; then echo worker
    else echo unconfigured
    fi
}

# machine_name: print the name= of serve.conf (CR dropped), or unnamed when there is none.
machine_name() {
    local n
    n=$(conf_value name)
    n=${n//$'\r'/}
    printf '%s\n' "${n:-unnamed}"
}

# add_key_line <key-type> <key-blob>: append the forced-command line for that key to authorized_keys (mode 600, directory 700).
add_key_line() {
    local ssh_d ak
    ssh_d=$(ssh_dir)
    ak="$ssh_d/authorized_keys"
    (umask 077 && mkdir -p "$ssh_d")
    chmod 700 "$ssh_d"
    if [[ -s "$ak" && -n "$(tail -c 1 "$ak")" ]]; then echo >>"$ak"; fi
    (umask 077 && printf 'restrict,command="%s" %s %s codeo-serve\n' "$(forced_command)" "$1" "$2" >>"$ak")
    chmod 600 "$ak"
}

# volume_exists: succeed when the owner's serve volume (@CODENAME@-serve-<owner>, plus -<h> for a home other than ~/@CODENAME@) exists.
volume_exists() {
    docker volume inspect "$serve_volume" >/dev/null 2>&1
}

# The fixed read-only check that the volume holds the files the home container needs. A constant.
files_script='test -s /d/client.conf && test -s /d/id_ed25519'

# The fixed script that migrates a verified legacy pre-#611 serve volume into the hashed serve volume while
# preserving permissions, ownership, keypair, known_hosts, client.conf, and pool.conf. A constant.
# shellcheck disable=SC2016 # the dollar signs are for the container's shell
migrate_script='set -e; umask 077; IFS= read -r pubkey
cp -a /src/. /dst/
if [ -n "$pubkey" ] && [ ! -s /dst/id_ed25519.pub ]; then
    printf "%s\n" "$pubkey" >/dst/id_ed25519.pub
    chmod 600 /dst/id_ed25519.pub
    u=$(ls -ln /dst/id_ed25519 2>/dev/null | awk "{print \$3}")
    case "$u" in "" | *[!0-9]*) u=1000 ;; esac
    chown "$u:$u" /dst/id_ed25519.pub
fi'

# volume_has_files <vol>: succeed when <vol> exists and holds client.conf and the private key.
volume_has_files() {
    docker volume inspect "$1" >/dev/null 2>&1 &&
        docker run --rm -v "$1":/d:ro --entrypoint bash "$serve_util_image" -c "$files_script" </dev/null >/dev/null 2>&1
}

# has_volume: succeed when the serve volume exists and still holds client.conf and the private key.
has_volume() {
    volume_has_files "$serve_volume"
}

# volume_pubkey <vol>: set vol_pk_type and vol_pk_blob from /d/id_ed25519.pub on <vol> (falling back to
# ssh-keygen -y in $home_image only for older volumes predating id_ed25519.pub).
vol_pk_type="" vol_pk_blob=""
volume_pubkey() {
    local vol=$1 out="" _rest=""
    vol_pk_type="" vol_pk_blob=""
    out=$(docker run --rm -v "$vol":/d:ro --entrypoint cat "$serve_util_image" /d/id_ed25519.pub </dev/null 2>/dev/null) || out=""
    read -r vol_pk_type vol_pk_blob _rest <<<"$out" || true
    if [[ ! "$vol_pk_type" =~ ^[a-z0-9@.-]+$ || ! "$vol_pk_blob" =~ ^[A-Za-z0-9+/=]+$ ]]; then
        vol_pk_type="" vol_pk_blob=""
        if choose_image; then
            out=$(docker run --rm -v "$vol":/d:ro --entrypoint ssh-keygen "$home_image" -y -f /d/id_ed25519 </dev/null 2>/dev/null) || out=""
            read -r vol_pk_type vol_pk_blob _rest <<<"$out" || true
        fi
    fi
    [[ "$vol_pk_type" =~ ^[a-z0-9@.-]+$ && "$vol_pk_blob" =~ ^[A-Za-z0-9+/=]+$ ]]
}

# legacy_volume_owned <vol> [<expected_owner>] [<prior_conf_owner>]: succeed only when <vol> exists, its optional
# codeo.owner label and optional recorded serve.conf owner do not conflict with <expected_owner>, and its public key
# matches our forced-command line in authorized_keys (preventing multi-user collision adoption).
legacy_volume_owned() {
    local vol=$1 expected=${2:-$serve_owner} recorded=${3:-} vowner="" exp_lc="" rec_lc="" vo_lc=""
    [[ -n "$vol" ]] || return 1
    docker volume inspect "$vol" >/dev/null 2>&1 || return 1
    if [[ -n "$expected" ]]; then
        exp_lc=$(printf '%s' "$expected" | LC_ALL=C tr '[:upper:]' '[:lower:]')
        if [[ -n "$recorded" ]]; then
            rec_lc=$(printf '%s' "$recorded" | LC_ALL=C tr '[:upper:]' '[:lower:]')
            [[ "$rec_lc" == "$exp_lc" ]] || return 1
        fi
        vowner=$(docker volume inspect --format '{{index .Labels "codeo.owner"}}' "$vol" 2>/dev/null) || vowner=""
        vowner=${vowner//$'\r'/}
        if [[ -n "$vowner" && "$vowner" != "<no value>" ]]; then
            vo_lc=$(printf '%s' "$vowner" | LC_ALL=C tr '[:upper:]' '[:lower:]')
            [[ "$vo_lc" == "$exp_lc" ]] || return 1
        fi
    fi
    volume_pubkey "$vol" || return 1
    has_key_line "$vol_pk_type" "$vol_pk_blob"
}

# choose_serve_volume [<prior_conf_owner>]: keep $serve_volume when it holds valid files; else fall back to a
# verified legacy unhashed serve volume ($legacy_serve_volume) and mark serve_volume_is_legacy=1.
choose_serve_volume() {
    local recorded=${1:-}
    serve_volume_is_legacy=0
    has_volume && return 0
    if [[ -n "$legacy_serve_volume" ]] && legacy_volume_owned "$legacy_serve_volume" "$serve_owner" "$recorded" && volume_has_files "$legacy_serve_volume"; then
        serve_volume=$legacy_serve_volume
        serve_volume_is_legacy=1
        return 0
    fi
    return 1
}

# resolve_link <path>: print the file a symlink chain ends at (the path itself when it is not a link). No readlink -f: it is
# GNU-only, so the chain is followed with plain readlink, a relative target taken against the link's directory.
resolve_link() {
    local p=$1 t n=0
    while [[ -L "$p" && $n -lt 40 ]]; do
        t=$(readlink "$p") || break
        case "$t" in /*) p=$t ;; *) p="$(dirname -- "$p")/$t" ;; esac
        n=$((n + 1))
    done
    printf '%s\n' "$p"
}

# file_mode <path>: print the octal permission bits of a file (setuid/setgid/sticky left out). Parsed from ls -ld, which reads
# the same on macOS and Linux, because stat takes different flags on BSD and GNU (and GNU's stat -f succeeds with other output).
file_mode() {
    local l perm i c digit mode=""
    l=$(ls -ld "$1") || return 1
    perm=${l:1:9}
    for i in 0 3 6; do
        digit=0
        c=${perm:$i:1}
        [[ "$c" != r ]] || digit=$((digit + 4))
        c=${perm:$((i + 1)):1}
        [[ "$c" != w ]] || digit=$((digit + 2))
        c=${perm:$((i + 2)):1}
        case "$c" in x | s | t) digit=$((digit + 1)) ;; esac
        mode="$mode$digit"
    done
    printf '%s\n' "$mode"
}

# drop_line [<key-type> <key-blob>]: remove our line from authorized_keys (only the one that holds that key, when given) and
# leave every other line and the mode as they are. When authorized_keys is a symlink (dotfiles managers do that) the new
# content goes to the file it points at and the link stays; the mode is the original's, not a fixed 600.
drop_line() {
    local f line new mode key=""
    [[ $# -ne 2 ]] || key=" $1 $2 codeo-serve"
    f=$(resolve_link "$(ssh_dir)/authorized_keys")
    [[ -f "$f" ]] || return 0
    mode=$(file_mode "$f") || mode=600
    # A temporary file next to the target, moved over it: a crash leaves the old file whole.
    new=$(mktemp "$f.XXXXXX")
    tmp_dir=$new
    trap cleanup_tmp EXIT
    while IFS= read -r line || [[ -n "$line" ]]; do
        if our_line "$line" && [[ -z "$key" || "$line" == *"$key" ]]; then continue; fi
        printf '%s\n' "$line" >>"$new"
    done <"$f"
    chmod "$mode" "$new"
    mv -f "$new" "$f"
    tmp_dir=""
}

# platform: print linux, wsl1, wsl2 or macos for this host; wsl1 is Microsoft in /proc/version without WSL2 or
# microsoft-standard; fail on anything else. CODEO_PROC_VERSION is the file read for
# "microsoft" (default /proc/version).
platform() {
    case "$(uname -s)" in
        Darwin) echo macos ;;
        Linux)
            local pv=${CODEO_PROC_VERSION:-/proc/version}
            if ! grep -qi microsoft "$pv" 2>/dev/null; then
                echo linux
            elif grep -qiE 'wsl2|microsoft-standard' "$pv" 2>/dev/null; then
                echo wsl2
            else
                echo wsl1
            fi
            ;;
        *) return 1 ;;
    esac
}

# need_platform: set host_platform, or refuse (writing nothing) unless this is Linux, macOS or WSL2.
host_platform=""
need_platform() {
    host_platform=$(platform) || die "unsupported host: the host service runs on Linux, macOS and WSL2"
}

# warn_docker_desktop: on WSL2 with Docker Desktop's engine, warn that containers would reach Windows, not this distribution.
warn_docker_desktop() {
    if [[ "$host_platform" == wsl2 ]] && [[ "$(docker info --format '{{.OperatingSystem}}' 2>/dev/null)" == *"Docker Desktop"* ]]; then
        echo "serve: warning: containers reach Windows, not this distribution, through Docker Desktop's WSL integration; use an engine installed in the distribution" >&2
    fi
}

# tool_dirs: the directories of docker, git and gh as found now, de-duplicated, colon-separated.
tool_dirs() {
    local t p d acc=""
    for t in docker git gh; do
        p=$(command -v "$t" 2>/dev/null) || continue
        [[ "$p" == /* ]] || continue
        d=$(dirname -- "$p")
        case ":$acc:" in *":$d:"*) ;; *) acc="${acc:+$acc:}$d" ;; esac
    done
    printf '%s\n' "$acc"
}

# docker_cli_plugin_dirs: print each Docker CLI plugin directory that exists, one per line (the user's, Docker Desktop's, Homebrew's); one that serve.conf cannot record is left out with a warning. CODEO_HOST_ROOT prefixes the system ones (a test seam; empty in real use).
docker_cli_plugin_dirs() {
    local root=${CODEO_HOST_ROOT:-} d
    for d in "$HOME/.docker/cli-plugins" "$root/Applications/Docker.app/Contents/Resources/cli-plugins" \
        "$HOME/Applications/Docker.app/Contents/Resources/cli-plugins" "$root/opt/homebrew/lib/docker/cli-plugins"; do
        [[ -d "$d" ]] || continue
        if valid_conf_setting "$d"; then
            printf '%s\n' "$d"
        else
            echo "serve: warning: $d has characters that cannot be recorded; its Docker plugins are not available to the service" >&2
        fi
    done
    return 0
}

# write_docker_config <dir>: write <dir>/config.json (mode 0600, dir 0700) with no credential helper, a placeholder auths entry (a config with no credsStore, credHelpers or auths makes the Docker CLI fall back to docker-credential-osxkeychain) and the existing Docker CLI plugin directories.
write_docker_config() {
    local dir=$1 d list="" sep=""
    while IFS= read -r d; do
        [[ -n "$d" ]] || continue
        list="$list$sep\"$d\""
        sep=,
    done < <(docker_cli_plugin_dirs)
    (
        umask 077
        mkdir -p "$dir"
        chmod 700 "$dir" 2>/dev/null || true
        if [[ -n "$list" ]]; then printf '{"auths":{"codeo.invalid":{}},"cliPluginsExtraDirs":[%s]}\n' "$list" >"$dir/config.json"; else printf '{"auths":{"codeo.invalid":{}}}\n' >"$dir/config.json"; fi
        chmod 600 "$dir/config.json" 2>/dev/null || true
    )
}

# write_conf <home> <repo_url> <container_script> <user> <port> <name> <owner> <role>: write serve.conf in the serve home (dir 0700, file 0600); the role is controller (which also records kind=installed) or worker. Everything recorded is validated here and again when read.
write_conf() {
    local home_d=$1 repo_url=$2 container_script=$3 user=$4 port=$5 name=$6 owner=$7 role=${8:-} kind="" tools dhost="" dcfg="" ctx existing_caps="" existing_allow_wt="" existing_crole="" existing_prio="" existing_maxc="" existing_maxl=""
    existing_caps=$(conf_value capabilities)
    existing_caps=${existing_caps//$'\r'/}
    existing_allow_wt=$(conf_value allow_start_worktree)
    existing_allow_wt=${existing_allow_wt//$'\r'/}
    existing_crole=$(conf_value controller_role)
    existing_crole=${existing_crole//$'\r'/}
    existing_prio=$(conf_value priority)
    existing_prio=${existing_prio//$'\r'/}
    existing_maxc=$(conf_value max_containers)
    existing_maxc=${existing_maxc//$'\r'/}
    existing_maxl=$(conf_value max_load)
    existing_maxl=${existing_maxl//$'\r'/}
    [[ "$role" == controller || "$role" == worker ]] || die "no role to record"
    [[ "$role" != controller ]] || kind=installed
    [[ -n "$owner" && "$owner" != *[[:space:]]* && "$owner" != *[[:cntrl:]]* ]] || die "no login to record: run codeo serve install"
    tools=$(tool_dirs)
    if [[ -n "$tools" ]]; then valid_conf_path "$tools" || die "the directories of docker, git and gh ($tools) have characters that cannot be recorded; use A-Z a-z 0-9 . _ / + - only"; fi
    ctx=$(docker context show 2>/dev/null) || ctx=default
    if [[ -n "$ctx" && "$ctx" != default ]]; then
        dhost=$(docker context inspect --format '{{.Endpoints.docker.Host}}' 2>/dev/null) || dhost=""
        [[ -z "$dhost" ]] || valid_conf_setting "$dhost" || die "the docker host of the context $ctx has characters that cannot be recorded"
    fi
    (umask 077 && mkdir -p "$home_d" && chmod 700 "$home_d") || die "cannot create $home_d"
    if [[ "$host_platform" == macos ]]; then
        # A config with no credential helper (and the CLI plugin directories that exist): a build under sshd must not need the locked keychain.
        dcfg="$home_d/docker-config"
        valid_conf_setting "$dcfg" || die "the docker config directory $dcfg has characters that cannot be recorded"
        write_docker_config "$dcfg"
    fi
    (
        umask 077
        {
            printf 'repo_url=%s\ncontainer_script=%s\nuser=%s\nport=%s\nowner=%s\nname=%s\n' "$repo_url" "$container_script" "$user" "$port" "$owner" "$name"
            printf 'role=%s\n' "$role"
            [[ -z "$kind" ]] || printf 'kind=%s\n' "$kind"
            [[ -z "$tools" ]] || printf 'path=%s\n' "$tools"
            [[ -z "$dhost" ]] || printf 'docker_host=%s\n' "$dhost"
            [[ -z "$dcfg" ]] || printf 'docker_config=%s\n' "$dcfg"
            [[ -z "$existing_caps" ]] || printf 'capabilities=%s\n' "$existing_caps"
            [[ -z "$existing_allow_wt" ]] || printf 'allow_start_worktree=%s\n' "$existing_allow_wt"
            [[ -z "$existing_crole" ]] || printf 'controller_role=%s\n' "$existing_crole"
            [[ -z "$existing_prio" ]] || printf 'priority=%s\n' "$existing_prio"
            [[ -z "$existing_maxc" ]] || printf 'max_containers=%s\n' "$existing_maxc"
            [[ -z "$existing_maxl" ]] || printf 'max_load=%s\n' "$existing_maxl"
        } >"$home_d/serve.conf"
        chmod 600 "$home_d/serve.conf" 2>/dev/null || true
    )
}

# read_hostkey: set hk_type and hk_blob from the host's public key file (CODEO_SSHD_KEY), or die.
hk_type="" hk_blob=""
read_hostkey() {
    local hostkey_file=${CODEO_SSHD_KEY:-/etc/ssh/ssh_host_ed25519_key.pub} _rest
    [[ -r "$hostkey_file" && -f "$hostkey_file" ]] || die "the host key $hostkey_file is not readable; is sshd installed and has it run once?"
    read -r hk_type hk_blob _rest <"$hostkey_file" || true
    [[ "$hk_type" =~ ^[a-z0-9@.-]+$ && "$hk_blob" =~ ^[A-Za-z0-9+/=]+$ ]] || die "the host key $hostkey_file is not a public key"
}

# conf_inputs: set container_script, user, port and repo_url (what serve.conf records) from this script and the environment, or die.
container_script="" user="" port="" repo_url=""
conf_inputs() {
    container_script="$(dirname -- "$self")/codeo-container.sh"
    [[ -f "$container_script" ]] || die "codeo-container.sh is missing beside this script"
    [[ "$self" =~ ^[A-Za-z0-9._/+-]+$ ]] || die "the path of this script has characters that cannot go in a forced command"
    [[ "$(serve_home)" =~ ^/[A-Za-z0-9._/+-]*$ ]] || die "the serve home $(serve_home) must be an absolute path of A-Z a-z 0-9 . _ / + - to go in a forced command"
    user=$(id -un)
    [[ "$user" =~ ^[A-Za-z_][A-Za-z0-9_.-]*$ ]] || die "the user name $user is not usable"
    port=${CODEO_SERVE_PORT:-22}
    [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] || die "CODEO_SERVE_PORT must be a port number"
    repo_url=${CODEO_REPO_URL:-https://github.com/@REPO_SLUG@.git}
    [[ "$repo_url" != *[[:cntrl:]]* && "$repo_url" != -* ]] || die "CODEO_REPO_URL is not usable"
}

# cmd_install: put the key, the forced command, serve.conf and the volume in place; a second run changes nothing.
cmd_install() {
    need_platform
    [[ "$host_platform" != wsl1 ]] || die "WSL1 is not supported: the host service needs WSL2, Linux or macOS"
    [[ -f "$(dirname -- "$self")/codeo-pool.sh" ]] || die "codeo-pool.sh is missing beside this script"
    local role
    role=$(machine_role)
    # A worker with a name belongs to another controller's pool; one with no name (a lost serve.conf) may be a controller
    # whose record was damaged, which the volume tells apart below.
    [[ "$role" != worker || -z "$(conf_value name)" ]] || die "this host is a worker ($(machine_name)) of another controller's pool: run codeo serve remove $(machine_name) on that controller, or codeo serve uninstall here, before codeo serve install"
    init_names
    local prior_owner=""
    prior_owner=$(conf_value owner)
    prior_owner=${prior_owner//$'\r'/}
    command -v ssh-keygen >/dev/null 2>&1 || die "ssh-keygen is missing; install the OpenSSH client first"
    if [[ "$role" == worker ]]; then
        command -v docker >/dev/null 2>&1 && {
            has_volume || {
                [[ -n "$legacy_serve_volume" ]] &&
                    legacy_volume_owned "$legacy_serve_volume" "$serve_owner" "$prior_owner" &&
                    volume_has_files "$legacy_serve_volume"
            }
        } || die "this host holds a codeo-serve key and no record of its pool: run codeo serve uninstall here, then codeo serve install"
    else
        command -v docker >/dev/null 2>&1 || die "docker is missing; install it first"
    fi
    read_hostkey
    conf_inputs
    local home_d hostspec=host.docker.internal
    [[ "$port" == 22 ]] || hostspec="[host.docker.internal]:$port"
    home_d=$(serve_home)
    # serve.conf and serve.known_hosts come first: an install that stops half way is then a controller the next install completes.
    write_conf "$home_d" "$repo_url" "$container_script" "$user" "$port" local "$serve_owner" controller
    # The line install trusts for this host goes to serve.known_hosts (mode 0600); the pool script puts it on the volume with the
    # pool's own, so a second install or a later pool change keeps both.
    (umask 077 && printf '%s %s %s\n' "$hostspec" "$hk_type" "$hk_blob" >"$home_d/serve.known_hosts" && chmod 600 "$home_d/serve.known_hosts")
    if has_line && has_volume; then
        echo "serve: already installed"
    elif has_line && [[ -n "$legacy_serve_volume" ]] && legacy_volume_owned "$legacy_serve_volume" "$serve_owner" "$prior_owner" && volume_has_files "$legacy_serve_volume"; then
        # Migrate the verified legacy pre-#611 serve volume into the hashed serve volume without rotating the SSH
        # keypair, so every enrolled pool worker remains authorized.
        if ! printf '%s %s\n' "$vol_pk_type" "$vol_pk_blob" |
            docker run --rm -i -u 0 -v "$legacy_serve_volume":/src:ro -v "$serve_volume":/dst --entrypoint bash "$serve_util_image" -c "$migrate_script" >/dev/null; then
            die "could not migrate legacy serve volume $legacy_serve_volume to $serve_volume"
        fi
        echo "serve: migrated $legacy_serve_volume to $serve_volume"
    else
        # A line without its volume cannot be completed (the private key is gone): start over.
        drop_line
        tmp_dir=$(umask 077 && mktemp -d)
        trap cleanup_tmp EXIT
        ssh-keygen -q -t ed25519 -N '' -C codeo-serve -f "$tmp_dir/id_ed25519" >/dev/null || die "ssh-keygen failed"
        local pub_type pub_blob
        read -r pub_type pub_blob _rest <"$tmp_dir/id_ed25519.pub" || true
        [[ -n "$pub_type" && -n "$pub_blob" ]] || die "ssh-keygen wrote no public key"
        # The key's owner is the home image's dev UID when built (queried with no volume mounted), else 1000.
        local img_uid=""
        if choose_image; then
            img_uid=$(docker run --rm --entrypoint id "$home_image" -u dev 2>/dev/null) || img_uid=""
        fi
        [[ "$img_uid" =~ ^[0-9]+$ ]] || img_uid=1000
        if ! {
            printf '%s\n' "$user" "$port" "$hostspec" "$hk_type $hk_blob" "$img_uid" "$pub_type $pub_blob"
            cat "$tmp_dir/id_ed25519"
        } | docker run --rm -i -u 0 -v "$serve_volume":/d --entrypoint bash "$serve_util_image" -c "$volume_script" >/dev/null; then
            die "could not write the key to the volume $serve_volume"
        fi
        add_key_line "$pub_type" "$pub_blob"
        cleanup_tmp
        tmp_dir=""
        echo "serve: installed"
    fi
    warn_docker_desktop
    bash "$(dirname -- "$self")/codeo-pool.sh" sync || die "could not write the pool to the volume $serve_volume"
}

# cmd_authorize <key-type> <key-blob> <name> [<login>]: add the forced-command line for a pool key (once), record the host's name in
# serve.conf and print what the engineer's client needs. Needs no volume and no home image.
cmd_authorize() {
    local ktype=$1 kblob=$2 name=$3 sent=${4:-}
    [[ "$ktype" =~ ^[a-z0-9@.-]+$ ]] || die "bad key type"
    [[ "$kblob" =~ ^[A-Za-z0-9+/=]+$ ]] || die "bad key"
    valid_pool_name "$name" || die "bad name: a lowercase letter, then lowercase letters, digits and -, at most 24 characters"
    [[ "$name" != local ]] || die "bad name: local is reserved for the controller"
    if [[ $# -ge 4 ]]; then valid_login "$sent" || die "bad login"; fi
    need_platform
    local role cur
    role=$(machine_role)
    if [[ "$role" == controller ]]; then
        die "this host is the controller: it cannot also be a pool worker; run codeo serve uninstall here first"
    elif [[ "$role" == worker ]]; then
        cur=$(machine_name)
        if has_key_line "$ktype" "$kblob"; then
            [[ "$cur" == unnamed || "$cur" == "$name" ]] || die "this host is already in the pool as $cur: run codeo serve remove $cur on the controller, or codeo serve uninstall here, first"
        elif [[ $(our_line_count) -gt 0 ]]; then
            if [[ "$cur" == unnamed ]]; then
                die "this host is already a worker for another controller's key: run codeo serve uninstall here first"
            fi
            die "this host is already a worker for another controller's key: run codeo serve remove $cur on that controller, or codeo serve uninstall here, first"
        fi
    fi
    # Only install writes owner= (from gh); authorize runs over a non-interactive ssh login where gh may not answer, so it
    # takes the login from serve.conf, or from the one the caller sent when the host has none, and refuses, writing
    # nothing, when the two differ or there is neither.
    local recorded
    recorded=$(conf_value owner)
    recorded=${recorded//$'\r'/}
    if [[ -n "$recorded" ]]; then
        [[ "$recorded" != *[[:space:]]* && "$recorded" != *[[:cntrl:]]* ]] || die 'the login recorded in serve.conf is not usable: run codeo serve install'
        if [[ -n "$sent" && "$sent" != "$recorded" ]]; then
            die "this host records the login $recorded but the key belongs to $sent: run codeo serve uninstall here first"
        fi
    elif [[ -n "$sent" ]]; then
        recorded=$sent
    else
        die 'no login recorded and none sent: run codeo serve add from the home machine, or codeo serve install here'
    fi
    read_hostkey
    conf_inputs
    # docker is judged as the service will see it (serve.conf's PATH), in a subshell so nothing of that environment stays.
    (apply_host_env && command -v docker >/dev/null 2>&1) || die "docker was not found on the recorded PATH"
    if ! has_key_line "$ktype" "$kblob"; then add_key_line "$ktype" "$kblob"; fi
    write_conf "$(serve_home)" "$repo_url" "$container_script" "$user" "$port" "$name" "$recorded" worker
    (apply_host_env && warn_docker_desktop)
    echo "serve: platform $host_platform"
    echo "serve: hostkey $hk_type $hk_blob"
    echo "serve: authorized $name"
}

# forget_worker: remove serve.conf and the docker config this host holds, which returns a worker to unconfigured.
forget_worker() {
    rm -f "$(serve_home)/serve.conf" "$(serve_home)/docker-config/config.json"
    rmdir "$(serve_home)/docker-config" 2>/dev/null || true
}

# cmd_deauthorize <key-type> <key-blob>: remove the line of that key, and no other. A worker whose last line goes is
# unconfigured again; a controller refuses; an unconfigured host has nothing to remove.
cmd_deauthorize() {
    [[ "$1" =~ ^[a-z0-9@.-]+$ ]] || die "bad key type"
    [[ "$2" =~ ^[A-Za-z0-9+/=]+$ ]] || die "bad key"
    case $(machine_role) in
        controller) die "this host is the controller: deauthorize is for workers; run codeo serve uninstall to remove the service here" ;;
        worker)
            drop_line "$1" "$2"
            if [[ $(our_line_count) -eq 0 ]]; then forget_worker; fi
            ;;
    esac
    echo "serve: deauthorized"
}

# cmd_register <codename> <owner/repo> <baseBranch>: record a trusted project mapping in serve-projects.conf.
cmd_register() {
    local cn=$1 repo=$2 base=$3 pf dir tmp line old_cn
    valid_codename "$cn" || die "bad project codename"
    valid_repo_slug "$repo" || die "bad repo slug"
    valid_base_branch "$base" || die "bad base branch"
    pf=$(serve_projects_file)
    [[ ! -L "$pf" ]] || die "serve-projects.conf ($pf) is a symbolic link; refusing to write"
    dir=$(dirname -- "$pf")
    (umask 077 && mkdir -p "$dir" && chmod 700 "$dir") || die "cannot create $dir"
    tmp_dir=$(umask 077 && mktemp -d "$dir/.serve-projects.XXXXXX") || die "cannot create temporary directory in $dir"
    trap cleanup_exit EXIT
    tmp="$tmp_dir/serve-projects.conf"
    (
        umask 077
        : >"$tmp"
        if [[ -r "$pf" && -f "$pf" ]]; then
            while IFS= read -r line || [[ -n "$line" ]]; do
                old_cn=${line%% *}
                [[ "$old_cn" == "$cn" ]] || printf '%s\n' "$line" >>"$tmp"
            done <"$pf"
        fi
        printf '%s %s %s\n' "$cn" "$repo" "$base" >>"$tmp"
        chmod 600 "$tmp" 2>/dev/null || true
    )
    mv -f "$tmp" "$pf" || die "cannot write $pf"
    cleanup_tmp
    tmp_dir=""
    echo "serve: registered $cn"
}

# worker_serve_cmd <words>: print the bash -lc command string that runs `codeo serve <words>` on a pool worker using
# the unified lookup order (serve.conf path=, login PATH, then ~/.local/bin, /opt/homebrew/bin, /usr/local/bin). Keep
# in step with worker_cmd in codeo-pool.sh. No single quote may appear in <words>.
worker_serve_cmd() {
    # shellcheck disable=SC2016 # variables expand in the worker's login shell
    local p_snip='h=${CODEO_SERVE_HOME:-${CODEO_HOME:-}}; if [ -z "$h" ]; then h=${HOME:-}/@CODENAME@; if [ -z "${HOME:-}" ] || [ ! -d "$h" ] || [ -e "$h/.git" ]; then case ${XDG_DATA_HOME:-} in /*) h=$XDG_DATA_HOME ;; *) h=${HOME:-}/.local/share ;; esac; h=$h/@CODENAME@; fi; fi; p=; if [ -r "$h/serve.conf" ] && [ -f "$h/serve.conf" ]; then while IFS="=" read -r _k _v || [ -n "$_k" ]; do if [ "$_k" = path ]; then p=$_v; break; fi; done <"$h/serve.conf"; fi; case $p in /*) case $p in *[!A-Za-z0-9._/+:-]* | *::* | *:- | *:/ | *:-*) p= ;; esac ;; *) p= ;; esac'
    # shellcheck disable=SC2016 # variables expand in the worker's login shell
    printf 'bash -lc '\''d=$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin; %s; case $(type -t codeo 2>/dev/null || true) in function|alias) PATH=${p:+$p:}$PATH:$d; export PATH; codeo serve %s ;; *) c=$(PATH=${p:+$p:}$PATH:$d; type -P codeo || true); PATH=${p:+$p:}$d:$PATH; export PATH; "${c:-codeo}" serve %s ;; esac'\''' \
        "$p_snip" "$1" "$1"
}

# cmd_sync <codename> <owner/repo> <baseBranch>: on a controller, register <codename> locally and on all enrolled pool
# workers, and copy the controller's shared key/known_hosts/client.conf/pool.conf into <codename>-serve-<owner> with
# a `project` marker so the project's home container reuses the single host service and pool.
cmd_sync() {
    local cn=$1 repo=$2 base=$3 role slug tsfx target_vol src_vol pc line wname wuser waddr wport img_uid
    valid_codename "$cn" || die "bad project codename"
    valid_repo_slug "$repo" || die "bad repo slug"
    valid_base_branch "$base" || die "bad base branch"
    role=$(machine_role)
    [[ "$role" == controller ]] || die "sync runs only on the controller (run codeo serve install first)"
    cmd_register "$cn" "$repo" "$base" >/dev/null
    init_names
    local recorded_owner=""
    recorded_owner=$(conf_value owner)
    recorded_owner=${recorded_owner//$'\r'/}
    slug=$(owner_slug "$serve_owner") || exit 1
    tsfx=$(serve_suffix_for "$cn" "$(default_home_for "$cn")") || exit 1
    target_vol="$cn-serve-$slug$tsfx"
    if [[ "$cn" != "@CODENAME@" ]]; then
        command -v docker >/dev/null 2>&1 || die "docker is missing; install it first"
        choose_serve_volume "$recorded_owner" || die "controller serve volume $serve_volume is missing; run codeo serve install first"
        src_vol=$serve_volume
        img_uid=""
        if choose_image; then
            img_uid=$(docker run --rm --entrypoint id "$home_image" -u dev 2>/dev/null) || img_uid=""
        fi
        [[ "$img_uid" =~ ^[0-9]+$ ]] || img_uid=1000
        # shellcheck disable=SC2016 # variables expand inside the container
        if ! docker run --rm -u 0 -v "$src_vol":/src:ro -v "$target_vol":/dst --entrypoint bash "$serve_util_image" -c \
            'set -e; umask 077; cp -f /src/id_ed25519 /src/known_hosts /src/client.conf /dst/; [ ! -f /src/id_ed25519.pub ] || cp -f /src/id_ed25519.pub /dst/; [ ! -f /src/pool.conf ] || cp -f /src/pool.conf /dst/; printf "%s\n" "$1" >/dst/project; chmod 600 /dst/id_ed25519 /dst/known_hosts /dst/client.conf /dst/project; [ ! -f /dst/id_ed25519.pub ] || chmod 600 /dst/id_ed25519.pub; [ ! -f /dst/pool.conf ] || chmod 600 /dst/pool.conf; chown -R "$2:$2" /dst' \
            sync "$cn" "$img_uid" >/dev/null; then
            die "could not populate shared serve volume $target_vol from $src_vol"
        fi
    else
        bash "$(dirname -- "$self")/codeo-pool.sh" sync || die "could not write the pool to the volume $serve_volume"
    fi
    pc="$(serve_home)/pool.conf"
    if [[ -r "$pc" && -f "$pc" ]]; then
        local wrc=0
        while IFS= read -r line || [[ -n "$line" ]]; do
            line=${line//$'\r'/}
            [[ -n "${line//[[:space:]]/}" && "$line" != '#'* ]] || continue
            wname="" wuser="" waddr="" wport=""
            read -r wname wuser waddr wport _ <<<"$line" || true
            [[ -n "$wname" && -n "$wuser" && -n "$waddr" ]] || continue
            wport=${wport:-22}
            [[ "$wuser" =~ ^[A-Za-z_][A-Za-z0-9_.-]*$ && "$waddr" =~ ^[A-Za-z0-9._:-]+$ && "$waddr" != -* && "$wport" =~ ^[1-9][0-9]{0,4}$ ]] || continue
            local wrcmd
            wrcmd=$(worker_serve_cmd "register $cn $repo $base")
            if [[ "$wport" == 22 ]]; then
                ssh -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes -- "$wuser@$waddr" "$wrcmd" </dev/null >/dev/null || {
                    echo "serve: warning: could not register $cn on pool worker $wname" >&2
                    wrc=1
                }
            else
                ssh -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes -p "$wport" -- "$wuser@$waddr" "$wrcmd" </dev/null >/dev/null || {
                    echo "serve: warning: could not register $cn on pool worker $wname" >&2
                    wrc=1
                }
            fi
        done <"$pc"
        if ((wrc != 0)); then
            echo "serve: synced $cn (some pool workers did not answer; rerun codeo --project $cn serve sync once reachable)"
            return 1
        fi
    fi
    echo "serve: synced $cn"
}

# cmd_holds <N> [<codename>]: print the container or worktree of issue N on this host, or none; fail when docker cannot answer.
cmd_holds() {
    valid_number "$1" || die "bad issue number"
    local cn=${2:-@CODENAME@} name found cand rc wt_script
    [[ -z "${2:-}" ]] || valid_codename "$2" || die "bad project codename"
    req_codename=$cn
    apply_host_env
    local rurl="" pf pline pcn prepo pbase pextra
    if [[ "$cn" != "@CODENAME@" ]]; then
        pf=$(serve_projects_file)
        if [[ -r "$pf" && -f "$pf" ]]; then
            while IFS= read -r pline || [[ -n "$pline" ]]; do
                pline=${pline//$'\r'/}
                [[ -n "${pline//[[:space:]]/}" && "$pline" != '#'* ]] || continue
                pcn="" prepo="" pbase="" pextra=""
                read -r pcn prepo pbase pextra <<<"$pline" || true
                if [[ "$pcn" == "$cn" && -z "$pextra" ]] && valid_repo_slug "$prepo" && valid_base_branch "$pbase"; then
                    rurl="https://github.com/$prepo.git"
                    conf_container_script="$(default_home_for "$cn")/codeo-container.sh"
                    break
                fi
            done <"$pf"
        fi
    else
        rurl=${conf_repo_url:-}
        [[ -n "$rurl" ]] || rurl=$(conf_value repo_url)
    fi
    if wt_script=$(worktree_script_path 2>/dev/null); then
        local wt_held=""
        if [[ -n "$rurl" ]]; then
            if wt_held=$(CODEO_PROJECT_CODENAME="$cn" CODEO_REPO_URL="$rurl" CODEO_SERVE_HOME="$(serve_home)" bash "$wt_script" holds "$1" --login-from-serve 2>/dev/null </dev/null) && [[ -n "$wt_held" ]]; then
                echo "serve: holds $wt_held worktree"
                return 0
            fi
        elif [[ "$cn" == "@CODENAME@" ]] && wt_held=$(CODEO_PROJECT_CODENAME="$cn" CODEO_SERVE_HOME="$(serve_home)" bash "$wt_script" holds "$1" --login-from-serve 2>/dev/null </dev/null) && [[ -n "$wt_held" ]]; then
            echo "serve: holds $wt_held worktree"
            return 0
        fi
    fi
    if ! command -v docker >/dev/null 2>&1; then
        echo "serve: none"
        return 0
    fi
    name=$(serve_name "$1" "$cn")
    local lslug="" lcand=""
    lslug=$(legacy_owner_slug "$(request_login)" 2>/dev/null) || lslug=""
    if [[ -n "$lslug" && "$cn-$lslug-$1" != "$name" ]]; then lcand="$cn-$lslug-$1"; fi
    for cand in "$name" ${lcand:+"$lcand"} "$cn-$1"; do
        [[ -n "$cand" ]] || continue
        found=$(docker ps -a --filter "name=^/$cand\$" --format '{{.Names}}' 2>/dev/null) || die "docker cannot answer"
        [[ -n "$found" ]] || continue
        if [[ "$cand" != "$name" ]]; then
            rc=0
            legacy_container_is_mine "$cand" || rc=$?
            if ((rc == 2)); then die "docker cannot answer"; fi
            if ((rc != 0)); then continue; fi
        fi
        echo "serve: holds $found"
        return 0
    done
    echo "serve: none"
}

# cmd_env: print the docker settings serve.conf records, one "path=", "docker_host=" and "docker_config=" line each (empty
# when none), after the checks apply_host_env makes; die when one is not valid. A local verb run over the engineer's own
# login (the pool client reads it for codeo rm and shell): it is not a request verb, so the forced-command key cannot ask.
cmd_env() {
    local v
    v=$(conf_value path)
    [[ -z "$v" ]] || valid_conf_path "$v" || die "serve.conf has a bad path"
    echo "path=$v"
    v=$(conf_value docker_host)
    [[ -z "$v" ]] || valid_conf_setting "$v" || die "serve.conf has a bad docker_host"
    echo "docker_host=$v"
    v=$(conf_value docker_config)
    [[ -z "$v" ]] || valid_conf_setting "$v" || die "serve.conf has a bad docker_config"
    echo "docker_config=$v"
}

# The fixed script that empties a serve volume when a container still uses it. A constant: nothing from the
# environment or a request reaches it.
empty_script='rm -f /d/id_ed25519 /d/id_ed25519.pub /d/known_hosts /d/client.conf /d/pool.conf /d/project'

# controller_pubkey: extract the controller's public key ("<type> <blob>") from our authorized_keys line (first),
# else from /d/id_ed25519.pub on $serve_volume via the digest-pinned utility image.
controller_pubkey() {
    local f line tail_k ktype kblob
    f="$(ssh_dir)/authorized_keys"
    if [[ -r "$f" ]]; then
        while IFS= read -r line || [[ -n "$line" ]]; do
            if our_line "$line"; then
                tail_k=${line% codeo-serve}
                kblob=${tail_k##* }
                tail_k=${tail_k% "$kblob"}
                ktype=${tail_k##* }
                if [[ "$ktype" =~ ^[a-z0-9@.-]+$ && "$kblob" =~ ^[A-Za-z0-9+/=]+$ ]]; then
                    printf '%s %s\n' "$ktype" "$kblob"
                    return 0
                fi
            fi
        done <"$f"
    fi
    if [[ -n "$serve_volume" ]] && command -v docker >/dev/null 2>&1 && volume_exists; then
        local out _rest
        out=$(docker run --rm -v "$serve_volume":/d:ro --entrypoint cat "$serve_util_image" /d/id_ed25519.pub </dev/null 2>/dev/null) || out=""
        read -r ktype kblob _rest <<<"$out" || true
        if [[ "$ktype" =~ ^[a-z0-9@.-]+$ && "$kblob" =~ ^[A-Za-z0-9+/=]+$ ]]; then
            printf '%s %s\n' "$ktype" "$kblob"
            return 0
        fi
    fi
    return 1
}

# wipe_or_remove_volume <volume> <required:0|1>: remove <volume> or empty it with the digest-pinned utility image
# when a container still mounts it.
wipe_or_remove_volume() {
    local vol=$1 req=${2:-0}
    docker volume inspect "$vol" >/dev/null 2>&1 || return 0
    if ! docker volume rm "$vol" >/dev/null 2>&1; then
        if ! docker run --rm -u 0 -v "$vol":/d --entrypoint bash "$serve_util_image" -c "$empty_script" </dev/null >/dev/null 2>&1; then
            if ((req == 1)); then
                die "could not remove or empty the volume $vol; the private key may still be on the volume"
            fi
            echo "serve: warning: could not remove or empty secondary serve volume $vol; remove it manually with 'docker volume rm $vol'" >&2
            return 1
        fi
        echo "serve: the volume $vol is still used by a container and has been emptied; remove it with 'docker volume rm $vol' after removing the home container"
    fi
    return 0
}

# cmd_uninstall: remove our authorized_keys line, serve.conf, pool/project records, deauthorize the controller key
# on reachable pool workers, and remove or empty primary and secondary project serve volumes.
cmd_uninstall() {
    need_platform
    local role unnamed=0 home_d pool_f proj_f pool_snapshot="" proj_snapshot="" pubkey="" pk_type="" pk_blob=""
    role=$(machine_role)
    if [[ "$role" == worker && -z "$(conf_value name | tr -d '\r')" ]]; then unnamed=1; fi
    if [[ "$role" == worker && $unnamed == 0 ]]; then
        local wname
        wname=$(machine_name)
        drop_line
        forget_worker
        echo "serve: uninstalled"
        echo "serve: this host was the worker $wname: if its controller is reachable, run codeo serve remove $wname there"
        return 0
    fi
    home_d=$(serve_home)
    pool_f="$home_d/pool.conf"
    proj_f=$(serve_projects_file)
    if [[ -r "$pool_f" && -f "$pool_f" ]]; then pool_snapshot=$(cat "$pool_f" 2>/dev/null) || pool_snapshot=""; fi
    if [[ -r "$proj_f" && -f "$proj_f" ]]; then proj_snapshot=$(cat "$proj_f" 2>/dev/null) || proj_snapshot=""; fi
    pubkey=$(controller_pubkey 2>/dev/null) || pubkey=""
    if [[ -n "$pubkey" ]]; then
        pk_type=${pubkey%% *}
        pk_blob=${pubkey#* }
    fi
    # Deauthorize the controller key on every reachable pool worker before dropping local records.
    if [[ -n "$pool_snapshot" ]]; then
        local pline wname wuser waddr wport seen_targets=" " target_key=""
        while IFS= read -r pline || [[ -n "$pline" ]]; do
            pline=${pline//$'\r'/}
            [[ -n "${pline//[[:space:]]/}" && "$pline" != '#'* ]] || continue
            wname="" wuser="" waddr="" wport=""
            read -r wname wuser waddr wport _ <<<"$pline" || true
            [[ -n "$wname" && -n "$wuser" && -n "$waddr" ]] || continue
            wport=${wport:-22}
            [[ "$wuser" =~ ^[A-Za-z_][A-Za-z0-9_.-]*$ && "$waddr" =~ ^[A-Za-z0-9._:-]+$ && "$waddr" != -* && "$wport" =~ ^[1-9][0-9]{0,4}$ ]] || continue
            target_key="$(printf '%s' "$waddr" | tr 'A-Z' 'a-z'):$wport"
            case "$seen_targets" in *" $target_key "*) continue ;; esac
            seen_targets="$seen_targets$target_key "
            if [[ -z "$pk_type" || -z "$pk_blob" ]]; then
                echo "serve: warning: could not read controller public key to deauthorize pool worker $wname ($wuser@$waddr:$wport); run 'codeo serve uninstall' on $wname if it is no longer needed" >&2
                continue
            fi
            local deauth_rc=0 wrcmd
            wrcmd=$(worker_serve_cmd "deauthorize $pk_type $pk_blob")
            if [[ "$wport" == 22 ]]; then
                ssh -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes -- "$wuser@$waddr" "$wrcmd" </dev/null >/dev/null 2>&1 || deauth_rc=$?
            else
                ssh -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes -p "$wport" -- "$wuser@$waddr" "$wrcmd" </dev/null >/dev/null 2>&1 || deauth_rc=$?
            fi
            if ((deauth_rc == 0)); then
                echo "serve: deauthorized controller key on pool worker $wname"
            else
                echo "serve: warning: pool worker $wname ($wuser@$waddr:$wport) was unreachable or refused deauthorization; run there: codeo serve deauthorize $pk_type $pk_blob" >&2
            fi
        done <<<"$pool_snapshot"
    fi
    drop_line
    forget_worker
    rm -f "$pool_f" "$home_d/pool.known_hosts" "$proj_f"
    # The key and serve.conf are gone before this asks gh. init_names exits when gh gives no login; only an unnamed worker
    # carries on then, so a subshell probes it.
    if [[ $unnamed == 1 ]] && ! (init_names) >/dev/null 2>&1; then
        echo "serve: could not name the volume (gh gave no login?); the volume was not checked: run codeo serve uninstall again once gh answers"
        echo "serve: uninstalled"
        return 0
    fi
    init_names
    if ! command -v docker >/dev/null 2>&1; then
        echo "serve: docker not found; the volume $serve_volume was not checked"
    else
        local slug lslug="" sfx legacy_vol=""
        slug=$(owner_slug "$(owner_raw)") || exit 1
        lslug=$(legacy_owner_slug "$(owner_raw)" 2>/dev/null) || lslug=""
        sfx=$(serve_suffix "$home_d") || exit 1
        wipe_or_remove_volume "$serve_volume" 1
        if [[ -n "$lslug" && "$lslug" != "$slug" ]]; then
            legacy_vol="@CODENAME@-serve-$lslug$sfx"
            wipe_or_remove_volume "$legacy_vol" 0 || true
        fi
        # Wipe/remove all secondary project serve volumes recorded in serve-projects.conf.
        if [[ -n "$proj_snapshot" ]]; then
            local line pcn prepo pbase pextra psfx pvol plegacy
            while IFS= read -r line || [[ -n "$line" ]]; do
                line=${line//$'\r'/}
                [[ -n "${line//[[:space:]]/}" && "$line" != '#'* ]] || continue
                pcn="" prepo="" pbase="" pextra=""
                read -r pcn prepo pbase pextra <<<"$line" || true
                [[ -z "$pextra" ]] && valid_codename "$pcn" && valid_repo_slug "$prepo" && valid_base_branch "$pbase" && [[ "$pcn" != "@CODENAME@" ]] || continue
                psfx=$(serve_suffix_for "$pcn" "$(default_home_for "$pcn")" 2>/dev/null) || continue
                pvol="$pcn-serve-$slug$psfx"
                wipe_or_remove_volume "$pvol" 0 || true
                if [[ -n "$lslug" && "$lslug" != "$slug" ]]; then
                    plegacy="$pcn-serve-$lslug$psfx"
                    wipe_or_remove_volume "$plegacy" 0 || true
                fi
            done <<<"$proj_snapshot"
        fi
    fi
    echo "serve: uninstalled"
}

# service_path: the PATH sshd gives the service: serve.conf's path= ahead of the four system directories (just those when
# path= is absent or unusable). Prints it.
service_path() {
    local p
    p=$(conf_value path)
    p=${p//$'\r'/}
    if [[ -n "$p" ]] && valid_conf_path "$p"; then printf '%s:/usr/bin:/bin:/usr/sbin:/sbin\n' "$p"; else printf '/usr/bin:/bin:/usr/sbin:/sbin\n'; fi
}

# service_docker <docker args...>: run docker as the service would under sshd: the absolute docker found on service_path, in a
# subshell with that PATH, DOCKER_HOST and DOCKER_CONFIG from serve.conf only and nothing else from the terminal, bounded by 20 s
# through timeout or gtimeout (found on the terminal's PATH, absolute) when there is one. Returns docker's status, 124 or 137 when
# the bound struck, 127 when there is no docker; stdout and stderr are the caller's.
service_docker() {
    local bound="" sp
    sp=$(service_path)
    bound=$(command -v timeout 2>/dev/null || command -v gtimeout 2>/dev/null) || bound=""
    [[ "$bound" == /* ]] || bound=""
    (
        local v d
        PATH=$sp
        unset DOCKER_HOST DOCKER_CONFIG DOCKER_CONTEXT DOCKER_TLS_VERIFY DOCKER_CERT_PATH
        v=$(conf_value docker_host)
        v=${v//$'\r'/}
        if [[ -n "$v" ]] && valid_conf_setting "$v"; then export DOCKER_HOST=$v; fi
        v=$(conf_value docker_config)
        v=${v//$'\r'/}
        if [[ -n "$v" ]] && valid_conf_setting "$v"; then export DOCKER_CONFIG=$v; fi
        d=$(command -v docker 2>/dev/null) || exit 127
        [[ "$d" == /* ]] || exit 127
        if [[ -n "$bound" ]]; then exec "$bound" 20 "$d" "$@"; fi
        exec "$d" "$@"
    )
}

# check_docker <fix>: print the docker: line (and, on macOS once docker answered, the docker buildx: line) for the service's
# environment; return 1 when any is a failure. <fix> is the advice that names the way out. Writes nothing.
check_docker() {
    local fix=$1 errs rc=0 line last="" cfg key v bad=0
    # A recorded value the service itself refuses (apply_host_env) is a failure here, never a reason to fall back.
    for key in path docker_host docker_config; do
        v=$(conf_value "$key")
        v=${v//$'\r'/}
        [[ -n "$v" ]] || continue
        if [[ "$key" == path ]]; then valid_conf_path "$v" && continue; else valid_conf_setting "$v" && continue; fi
        echo "docker: serve.conf has a bad $key; $fix"
        bad=1
    done
    [[ "$bad" == 0 ]] || return 1
    errs=$(service_docker info 2>&1 >/dev/null) || rc=$?
    if [[ "$rc" == 127 ]]; then
        echo "docker: not found on the service's PATH ($(service_path)); $fix"
        return 1
    elif [[ "$rc" == 124 || "$rc" == 137 ]]; then
        echo "docker: Docker did not answer in 20 s; start Docker Desktop (or the engine) and run codeo serve check again"
        return 1
    elif [[ "$rc" != 0 ]]; then
        while IFS= read -r line || [[ -n "$line" ]]; do
            line=${line//$'\r'/}
            [[ -z "${line//[[:space:]]/}" ]] || last=$line
        done <<<"$errs"
        echo "docker: Docker does not answer under the PATH, DOCKER_HOST and DOCKER_CONFIG serve.conf records: ${last:-no output}; start Docker Desktop (or the engine) and run codeo serve check again"
        return 1
    fi
    echo "docker: answers"
    if [[ "$host_platform" == macos ]]; then
        if service_docker buildx version >/dev/null 2>&1; then
            echo "docker buildx: found"
        else
            cfg=$(conf_value docker_config)
            echo "docker buildx: not found under the service's Docker config (${cfg:-unset}); $fix"
            return 1
        fi
    fi
    return 0
}

# check_docker_config <fix>: print the docker config: line (macOS only); return 1 unless the Docker config serve.conf records holds
# "auths", without which the Docker CLI asks the macOS keychain (which sshd cannot unlock). Reads only; writes nothing.
check_docker_config() {
    local fix=$1 dir
    dir=$(conf_value docker_config)
    dir=${dir//$'\r'/}
    if [[ -z "$dir" ]]; then
        echo "docker config: serve.conf records no docker_config; $fix"
        return 1
    fi
    # check_docker has already printed the bad docker_config line; say nothing again.
    valid_conf_setting "$dir" || return 1
    if [[ ! -f "$dir/config.json" ]]; then
        echo "docker config: $dir/config.json is missing; $fix"
        return 1
    fi
    if ! grep -q '"auths"' "$dir/config.json" 2>/dev/null; then
        echo "docker config: $dir/config.json has no \"auths\", so Docker may ask the keychain under sshd; $fix"
        return 1
    fi
    echo "docker config: has auths, so Docker does not ask the keychain"
}

# gh_hosts_file: print the path of gh's hosts file as gh itself would find it (GH_CONFIG_DIR, else XDG_CONFIG_HOME/gh, else ~/.config/gh).
gh_hosts_file() {
    printf '%s/hosts.yml\n' "${GH_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/gh}"
}

# check_gh_token: print the gh token: line; return 1 when gh's hosts file holds no token a session under sshd could read (a token
# kept only in the macOS keychain, or only in GH_TOKEN, is not readable there). Never calls gh; writes nothing.
check_gh_token() {
    local f
    f=$(gh_hosts_file)
    if [[ -f "$f" ]] && grep -Eq "^[[:space:]]+oauth_token:[[:space:]]*[^[:space:]\"']" "$f" 2>/dev/null; then
        echo "gh token: stored in gh's hosts file"
        return 0
    fi
    echo "gh token: not in gh's hosts file ($f), so a session under sshd cannot read it; run gh auth login --insecure-storage"
    return 1
}

# cmd_check: print one line per part and succeed only when all are present.
cmd_check() {
    need_platform
    local ok=0 conf role n="" lines fix="run codeo serve install" nofix="run codeo serve install"
    conf="$(serve_home)/serve.conf"
    role=$(machine_role)
    echo "platform: $host_platform"
    if [[ "$role" == worker ]]; then
        n=$(conf_value name)
        n=${n//$'\r'/}
        if [[ -n "$n" ]]; then echo "role: worker ($n)"; else echo "role: worker (unnamed)"; fi
    else
        echo "role: $role"
    fi
    caller_login=$(owner_raw) || exit 1
    init_names
    lines=$(our_line_count)
    if ((lines > 1)) && [[ "$role" == controller ]]; then
        echo "authorized_keys line: present, and $((lines - 1)) other codeo-serve line(s): another controller's key; run codeo serve uninstall, then codeo serve install, or delete the other line from authorized_keys by hand"
        ok=1
    elif has_line; then echo "authorized_keys line: present"; else echo "authorized_keys line: missing"; ok=1; fi
    if [[ -f "$conf" ]]; then echo "serve.conf: present"; else echo "serve.conf: missing"; ok=1; fi
    if [[ "$role" == worker && -z "$n" ]]; then
        echo "serve.conf name: missing; run codeo serve uninstall here, then codeo serve install"
        ok=1
    fi
    if [[ -f "$conf" ]]; then
        local recorded gh_login
        if [[ "$role" == worker ]]; then
            fix="run codeo serve uninstall here, then codeo serve remove ${n:-<name>} and codeo serve add on the controller"
            nofix="run codeo serve remove ${n:-<name>}, then codeo serve add, on the controller"
        fi
        if [[ "$role" == worker && -z "$n" ]]; then
            fix="run codeo serve uninstall here, then codeo serve install"
            nofix=$fix
        fi
        recorded=$(conf_value owner)
        gh_login=$caller_login
        if [[ -z "$recorded" ]]; then
            echo "serve.conf login: no login recorded; $nofix"
            ok=1
        elif [[ "$recorded" != "$gh_login" ]]; then
            echo "serve.conf login: records $recorded but gh says $gh_login; $fix"
            ok=1
        fi
        check_docker "$fix" || ok=1
        if [[ "$host_platform" == macos ]]; then
            check_docker_config "$fix" || ok=1
            check_gh_token || ok=1
        fi
    fi
    if [[ "$role" == worker ]]; then return "$ok"; fi
    if command -v docker >/dev/null 2>&1 && choose_serve_volume "${recorded:-}"; then
        if ((serve_volume_is_legacy == 1)); then
            echo "volume $serve_volume: present (legacy; run @CODENAME@ serve install to migrate)"
        else
            echo "volume $serve_volume: present"
        fi
    else
        echo "volume $serve_volume: missing"
        ok=1
    fi
    if command -v docker >/dev/null 2>&1; then
        local hname="" cand mounts cslug clslug=""
        cslug=$(owner_slug "$caller_login")
        clslug=$(legacy_owner_slug "$caller_login" 2>/dev/null) || clslug=""
        for cand in "@CODENAME@-$cslug-home" ${clslug:+"@CODENAME@-$clslug-home"} "@CODENAME@-home"; do
            if mounts=$(docker inspect --format '{{range .Mounts}}{{.Name}} {{end}}' "$cand" 2>/dev/null); then hname=$cand; break; fi
        done
        if [[ -z "$hname" ]]; then
            echo "home container: not found"
        elif [[ " $mounts" == *" $serve_volume "* ]]; then
            echo "home container $hname: mounts $serve_volume"
        else
            echo "home container $hname: does not mount $serve_volume; run @CODENAME@ home --rebuild"
            ok=1
        fi
    fi
    return "$ok"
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
        install | uninstall | check)
            [[ $# -eq 1 ]] || usage
            "cmd_$1"
            ;;
        authorize)
            [[ $# -eq 4 || $# -eq 5 ]] || usage
            cmd_authorize "${@:2}"
            ;;
        deauthorize)
            [[ $# -eq 3 ]] || usage
            cmd_deauthorize "$2" "$3"
            ;;
        register)
            [[ $# -eq 4 ]] || usage
            cmd_register "$2" "$3" "$4"
            ;;
        sync)
            [[ $# -eq 4 ]] || usage
            cmd_sync "$2" "$3" "$4"
            ;;
        holds)
            [[ $# -eq 2 || $# -eq 3 ]] || usage
            cmd_holds "${@:2}"
            ;;
        env)
            [[ $# -eq 1 ]] || usage
            cmd_env
            ;;
        *) usage ;;
    esac
}

main "$@"
