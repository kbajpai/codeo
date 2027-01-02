#!/usr/bin/env bash
# codeo-template: 100
# Starts a codeo dev container from a host shell, without VS Code. It runs on the host under bash 3.2
# (macOS) and needs Docker and a signed-in gh on the host (when codeo serve starts it, it uses the login
# codeo serve install recorded instead of gh): it builds the image from the repository's .devcontainer/, runs the
# container with the same name, volumes, memory cap and git config as the VS Code route, clones the
# repository into it and runs the container's start script in cmd mode (CODEO_CMD_MODE=1).
# It records what the image was built from (the SHA-256 of its Dockerfile and the commit) as two image labels and passes both
# into the container, whose start script compares the Dockerfile with the clone's.
#
#   codeo-container.sh home [--rebuild]
#   codeo-container.sh issue <N> <branch> [--rebuild] [--yes] [--allow-privileged] [--allow-branch-container] [--override <words>]
#   codeo-container.sh shell home|<N> [--override <words>]
#   codeo-container.sh sync home
#
# Entering the home container (home, shell home, open home, sync home) fast-forwards its checkout first, through the
# clone's .devcontainer/scripts/home-sync.sh; CODEO_HOME_SYNC and CODEO_HOME_SYNC_TIMEOUT, when set on the host, are
# forwarded into every exec that runs a script there. A failed sync never fails the command.
#
# The image is built from one of three sources, the first that applies: CODEO_CONTEXT, then the local checkout, then the remote.
# An explicit CODEO_REPO_URL means the remote, unless CODEO_CONTEXT is set.
#
# CODEO_CONTEXT   the .devcontainer directory to build the image from (the repository is still cloned from CODEO_REPO_URL)
# CODEO_CHECKOUT  the root of a codeo clone whose .devcontainer is the local checkout (default: the clone this script sits
#                 in); it counts when it holds a Dockerfile and is on the branch being built: the base branch for home, the
#                 issue's branch for issue; codeo sets it to the clone it was started in, or unsets it
# CODEO_REPO_URL  the repository to clone, and to build from instead of the local checkout when set (default https://github.com/@REPO_SLUG@.git)
# CODEO_TRACK     the tracker (default: codeo-track.sh beside this script). An issue container, its image and volume are
#                 recorded on the issue, and a duplicate on another host is asked about first (--yes answers it)
# CODEO_HOST      the host-record script (default: codeo-host.sh beside this script)
# CODEO_NO_GH_AUTH  set (not empty or 0) ignores every token source: GH_TOKEN, GITHUB_TOKEN and `gh auth token`
# GH_TOKEN, GITHUB_TOKEN
#                 a GitHub token (else `gh auth token --hostname github.com`): git runs under a scoped credential helper
#                 for github.com, so a private repository can be listed, cloned and built from; with none the public path is used
# The caller is the GitHub login `gh api user` answers (CODEO_OWNER is not read): names carry it lowercased, the label
# holds it as given. A container of another owner is touched only with --override "<words>", which is recorded on the issue first.
set -euo pipefail

repo_url=${CODEO_REPO_URL:-https://github.com/@REPO_SLUG@.git}
proj_codename=${CODEO_PROJECT_CODENAME:-@CODENAME@}
if [[ ! "$proj_codename" =~ ^[a-z][a-z0-9]*(-[a-z0-9]+)*$ || ${#proj_codename} -lt 2 || ${#proj_codename} -gt 30 ]]; then
    echo "codeo-container: invalid CODEO_PROJECT_CODENAME '$proj_codename'" >&2
    exit 1
fi
base_ref=${CODEO_BASE_BRANCH:-@BASE_BRANCH@}
case "$base_ref" in
    '' | *..* | [!A-Za-z0-9]* | *[!A-Za-z0-9._/-]*)
        echo "codeo-container: invalid CODEO_BASE_BRANCH '$base_ref'" >&2
        exit 1
        ;;
esac
context=${CODEO_CONTEXT:-}

# gh-auth:begin
# GitHub authentication, shared, apart from the one gh_msg_prefix= line, by install.sh,
# templates/containers/.devcontainer/codeo and templates/containers/.devcontainer/codeo-container.sh
# (tests/gh-auth.test.sh pins the copies). bash 3.2 syntax only. A token is used only when one is held: GH_TOKEN,
# then GITHUB_TOKEN, then `gh auth token`. It reaches curl only as the stdin of `curl -K -`, and git only through
# the environment of one subshell; it is never put in an argument list and never printed.
gh_msg_prefix=codeo-container:
gh_tok=""
gh_tok_loaded=0

# gh_token_ok <value>: succeed when the value is a non-empty run of token characters only, so no quote, space
# or line break can reach a header or a config line.
gh_token_ok() {
    local LC_ALL=C
    case $1 in
        "" | *[!A-Za-z0-9_.~+/=-]*) return 1 ;;
    esac
    return 0
}

# gh_token_load: set gh_tok from the first valid source; return 0 when a token is held, 1 when none is. A value
# that is not a token is skipped with one stderr line naming its source, never the value. Loads once. A non-empty
# CODEO_NO_GH_AUTH other than 0 holds no token and reads no source.
gh_token_load() {
    local name v t=""
    if [ "$gh_tok_loaded" -eq 1 ]; then
        [ -n "$gh_tok" ]
        return
    fi
    gh_tok_loaded=1
    gh_tok=""
    case ${CODEO_NO_GH_AUTH:-0} in 0) ;; *) return 1 ;; esac
    for name in GH_TOKEN GITHUB_TOKEN; do
        v=${!name:-}
        v=${v#"${v%%[![:space:]]*}"}
        v=${v%"${v##*[![:space:]]}"}
        [ -n "$v" ] || continue
        if gh_token_ok "$v"; then
            gh_tok=$v
            return 0
        fi
        printf '%s %s is not a valid token and is ignored\n' "$gh_msg_prefix" "$name" >&2
    done
    if command -v gh >/dev/null 2>&1; then
        if command -v timeout >/dev/null 2>&1; then t=timeout; elif command -v gtimeout >/dev/null 2>&1; then t=gtimeout; fi
        if [ -n "$t" ]; then
            v=$("$t" 10 gh auth token --hostname github.com 2>/dev/null </dev/null) || v=""
        else
            v=$(gh auth token --hostname github.com 2>/dev/null </dev/null) || v=""
        fi
        v=${v#"${v%%[![:space:]]*}"}
        v=${v%"${v##*[![:space:]]}"}
        if [ -n "$v" ]; then
            if gh_token_ok "$v"; then
                gh_tok=$v
                return 0
            fi
            printf '%s gh auth token --hostname github.com gave an invalid token and it is ignored\n' "$gh_msg_prefix" >&2
        fi
    fi
    return 1
}

# gh_curl_config: the `curl -K -` config that authenticates a GitHub API request for the raw file body.
gh_curl_config() {
    printf 'header = "Authorization: Bearer %s"\n' "$gh_tok"
    printf 'header = "Accept: application/vnd.github.raw"\n'
    printf 'header = "X-GitHub-Api-Version: 2022-11-28"\n'
}

# gh_git_env <kind> [<first-index>]: NAME=VALUE lines that make git use a credential helper for github.com only,
# after an empty value that stops any helper the caller configured. kind gh runs `gh auth git-credential`; kind
# token answers from $GH_TOKEN. The first index defaults to $GIT_CONFIG_COUNT, so entries the caller set survive.
gh_git_env() {
    local kind=$1 i=${2:-${GIT_CONFIG_COUNT:-0}} key=credential.https://github.com.helper helper
    case $i in "" | *[!0-9]*) i=0 ;; esac
    case $kind in
        gh) helper='!gh auth git-credential' ;;
        token) helper='!f() { echo username=x-access-token; echo "password=$GH_TOKEN"; }; f' ;;
        *) return 1 ;;
    esac
    printf 'GIT_CONFIG_KEY_%s=%s\n' "$i" "$key"
    printf 'GIT_CONFIG_VALUE_%s=\n' "$i"
    printf 'GIT_CONFIG_KEY_%s=%s\n' "$((i + 1))" "$key"
    printf 'GIT_CONFIG_VALUE_%s=%s\n' "$((i + 1))" "$helper"
    printf 'GIT_CONFIG_COUNT=%s\n' "$((i + 2))"
}

# gh_git_run <cmd> [args...]: run the command as it is when no token is held; otherwise in a subshell whose
# environment carries GH_TOKEN and the credential helper entries, so nothing outlives the command.
gh_git_run() {
    local line kind
    if [ -z "$gh_tok" ]; then
        "$@"
        return
    fi
    kind=token
    if command -v gh >/dev/null 2>&1; then kind=gh; fi
    (
        GH_TOKEN=$gh_tok
        export GH_TOKEN
        # shellcheck disable=SC2163  # the line is the NAME=VALUE to export
        while IFS= read -r line; do export "$line"; done < <(gh_git_env "$kind")
        "$@"
    )
}
# gh-auth:end

# die <message> [exit-code]: print the message as one line on stderr and exit (1 by default).
cap_die_msg=''
die() {
    cap_spin_stop
    echo "codeo-container: $1" >&2
    cap_die_msg="codeo-container: $1"
    exit "${2:-1}"
}

# usage: print the usage on stderr and exit 2.
usage() {
    {
        echo 'usage: codeo-container.sh home [--rebuild]'
        echo '       codeo-container.sh issue <N> <branch> [--rebuild] [--yes] [--allow-privileged] [--allow-branch-container] [--override <words>]'
        echo '       codeo-container.sh shell home|<N> [--override <words>]'
        echo '       codeo-container.sh open home|<N> [--override <words>]'
        echo '       codeo-container.sh exec home <command> [<arg>...]'
        echo '       codeo-container.sh sync home'
        echo "Try 'codeo-container.sh --help' for more information."
    } >&2
    exit 2
}

# help_text: print the help of the script on stdout.
help_text() {
    cat <<'HELP'
NAME
  codeo-container.sh - start a codeo dev container from a host shell, without VS Code

SYNOPSIS
  codeo-container.sh home [--rebuild]
  codeo-container.sh issue <N> <branch> [--rebuild] [--yes] [--allow-privileged] [--allow-branch-container] [--override <words>]
  codeo-container.sh shell home|<N> [--override <words>]
  codeo-container.sh open home|<N> [--override <words>]
  codeo-container.sh exec home <command> [<arg>...]
  codeo-container.sh sync home

DESCRIPTION
  Build the dev container image from the repository's .devcontainer/, run the container with the
  same name, volumes, memory cap and git config as the VS Code route, clone the repository into it
  and run the container's start script. It needs only bash 3.2 or later and Docker.

  The image is labelled with the SHA-256 of the Dockerfile it was built from and with the commit, and
  both are passed into the container, whose start script compares that Dockerfile with the clone's.

  Commands:
    home    start your home container, @CODENAME@-<owner>-home, on the base branch
    issue   start your container @CODENAME@-<owner>-<N> for issue N on <branch>; refuses one that exists
    shell   open a login shell in your home container or in @CODENAME@-<owner>-<N>, starting it when stopped
    open    start VS Code attached to that container at its clone folder (CODEO_CODE names the CLI; in an
            SSH session CODEO_SSH_HOST names the host for VS Code), starting the container when stopped
    exec    run a command, without a terminal, in your home container's clone, starting it when stopped, and exit
            with its status; every word after home goes to the command as it is. It is how codeo go and codeo
            done run the project's scripts in the home container
    sync    fast-forward your home container's checkout (starting the container when stopped) and exit 0; the
            lines it prints go to stderr. home, shell home and open home do the same on entry. CODEO_HOME_SYNC=off
            skips it and CODEO_HOME_SYNC_TIMEOUT=<seconds> bounds its network steps; both are forwarded into the container

  -h or --help among a command's arguments, before any --, prints this help; after a --, an
  argument that begins with - is a usage error. A bad or missing argument, or an unknown command,
  prints the usage on stderr, exits 2 and runs nothing.

OPTIONS
  --rebuild   (home, issue) remove the container and build its image again; volumes are kept
  --yes       (issue) answer yes to the question about a duplicate on another host
  --allow-privileged
              (issue) allow committed base-branch privileged container.* options (dockerSocket, devices,
              mounts, composeFile, non-loopback ports) for this run, instead of recording a permanent opt-in in privileged.json
  --allow-branch-container
              (issue) build .devcontainer/Dockerfile and run .devcontainer/scripts/* from the issue's
              unmerged branch instead of committed origin/<base> (or set CODEO_ALLOW_BRANCH_CONTAINER=1,
              or {"<owner/repo>": {"branchContainer": true}} in privileged.json)
  --override <words>
              (issue, shell, open) act on the container of another owner anyway: the override and the
              words, which may not be empty, are recorded on the issue first, and when that fails
              nothing is touched; home takes none. --force never lifts a refusal
  --          end of options; an argument after it that begins with - is a usage error
  -h, --help  print this help and exit

EXIT STATUS
  0  success
  1  a refusal, Docker unavailable or a failed step, with one codeo-container: line on stderr
  2  usage error
  for shell, the status of the shell in the container

ENVIRONMENT
  The image is built from one of three sources, the first that applies: CODEO_CONTEXT, then the
  local checkout, then the remote; an explicit CODEO_REPO_URL means the remote, unless CODEO_CONTEXT
  is set.
  CODEO_CONTEXT   the .devcontainer directory to build the image from (the repository is still
                  cloned from CODEO_REPO_URL)
  CODEO_CHECKOUT  the root of a codeo clone whose .devcontainer is the local checkout (default: the clone
                  this script sits in); it counts when it holds a Dockerfile and is on the
                  branch being built: the base branch for home, the issue's branch for issue;
                  codeo sets it to the clone it was started in, or unsets it
  CODEO_REPO_URL  the repository to clone, and to build from instead of the local checkout when set
                  (default https://github.com/@REPO_SLUG@.git)
  CODEO_PROJECT_CODENAME
                  the project codename used to name containers, images and volumes (default @CODENAME@)
  CODEO_BASE_BRANCH
                  the base branch used for home builds and container config checks (default @BASE_BRANCH@)
  CODEO_ALLOW_BRANCH_CONTAINER
                  set (not empty or 0) to allow building .devcontainer/Dockerfile and running start scripts
                  from an unmerged issue branch instead of committed origin/<base>
  CODEO_SERVE_HOME  where serve.conf lives (default $CODEO_HOME, else ~/@CODENAME@ when that already exists and is not a git checkout, else ${XDG_DATA_HOME:-~/.local/share}/@CODENAME@); read only for the option
                  codeo serve passes, which takes the login serve.conf records in place of gh's
  CODEO_SSH_DIR   the directory of authorized_keys (default ~/.ssh), checked when verifying a legacy serve volume
  CODEO_HOME      the home of codeo's files (see CODEO_SERVE_HOME)
  CODEO_VERBOSE   1 (or any value but 0): the raw docker build, clone and start output streams live instead of being
                  captured to a log that is shown when the run fails (not for a container a host service starts)
  CODEO_PROGRESS  0 suppresses the terminal progress spinner shown while build and start output is captured
  CODEO_TRACK     the tracker script (default: codeo-track.sh beside this script); an issue container,
                  its image and volume are recorded on the issue, and a duplicate on another host is
                  asked about first
  CODEO_HOST      the host-record script (default: codeo-host.sh beside this script)
  CODEO_NO_GH_AUTH  set (not empty or 0) ignores every token source: GH_TOKEN, GITHUB_TOKEN and `gh auth token`
  GH_TOKEN, GITHUB_TOKEN
                  a GitHub token (else `gh auth token --hostname github.com`): git runs under a scoped credential helper
                  for github.com, so a private repository can be listed, cloned and built from; with none the public
                  path is used
  CODEO_HOST_MODE  claude or agy, the engine; agy is passed into the script execs (never into --shell). Unset or empty:
                  the saved engine file (CODEO_SERVE_HOME, beside this script, CODEO_HOME or the default home), else claude
  CODEO_HOME_SYNC  off (exactly) skips the home checkout's sync silently; forwarded into the container execs
  CODEO_HOME_SYNC_TIMEOUT  seconds the sync's fetch may take (a positive integer, default 10); forwarded
                  into the container execs
  CODEO_CODE      (open) the VS Code CLI to run (default: code on PATH)
  CODEO_SSH_HOST  (open) in an SSH session, the host name your VS Code knows this machine by
  Who you are is your GitHub login, as gh api user answers it (gh auth login); CODEO_OWNER is
  not read. Names carry the login lowercased, the label holds it as given.

EXAMPLES
  codeo-container.sh home
  codeo-container.sh issue 42 feat/42-help --yes
  codeo-container.sh shell 42
HELP
}

# wants_help <args...>: succeed when -h or --help appears before any --.
wants_help() {
    local a skip=0
    for a in "$@"; do
        if [[ "$skip" == 1 ]]; then
            skip=0
            continue
        fi
        case "$a" in
            --) return 1 ;;
            --override) skip=1 ;;
            -h | --help) return 0 ;;
        esac
    done
    return 1
}

# The tracker: CODEO_TRACK, else codeo-track.sh beside this script (a bare script name has no slash, so its
# directory is .).
script_dir=${BASH_SOURCE[0]%/*}
[[ "$script_dir" != "${BASH_SOURCE[0]}" ]] || script_dir=.
tracker=${CODEO_TRACK:-$script_dir/codeo-track.sh}
track_noted=0
hoster=${CODEO_HOST:-$script_dir/codeo-host.sh}
created_now=0
# export_dir: the scratch directory holding the fetched remote context (empty when there is none), removed by
# cleanup_export on every way out, an interrupt included.
# Bash runs a trap only after the foreground docker build returns, so a TERM sent to the script alone takes effect once the
# build ends; a Ctrl-C reaches docker as well.
export_dir=''
staged_base_scripts_dir=''
cleanup_export() {
    if [[ -n "$export_dir" ]]; then rm -rf "$export_dir"; fi
    export_dir=''
}
cleanup_staged_scripts() {
    if [[ -n "$staged_base_scripts_dir" ]]; then rm -rf "$staged_base_scripts_dir"; fi
    staged_base_scripts_dir=''
}
cap_rc=0
# The EXIT trap also settles the captured log (cap_exit) and tears down newly started Compose sidecars on failure;
# INT and TERM reach it through exit 130 / 143.
trap 'cap_rc=$?; cap_spin_stop; if [[ "$cap_rc" -ne 0 ]]; then cleanup_started_compose; fi; cleanup_export; cleanup_staged_scripts; cap_exit "$cap_rc"' EXIT
trap 'cap_spin_stop; cleanup_export; cleanup_staged_scripts; exit 130' INT
trap 'cap_spin_stop; cleanup_export; cleanup_staged_scripts; exit 143' TERM

# track_present: succeed when the tracker exists; otherwise say so once per run and fail.
track_present() {
    [[ -f "$tracker" ]] && return 0
    if [[ "$track_noted" == 0 ]]; then
        track_noted=1
        echo 'codeo-container: note: codeo-track.sh is not beside this script, so nothing was recorded on the issue (codeo update fetches it)' >&2
    fi
    return 1
}

# track <args...>: run the tracker; a failed record never fails a creation, but it is reported on stderr.
track() {
    track_present || return 0
    local rc=0
    CODEO_REPO_URL="$repo_url" "$BASH" "$tracker" "$@" || rc=$?
    [[ "$rc" -eq 0 ]] || echo "note: the tracking comment was not updated (track $1 exited $rc); see the track: line above" >&2
    return 0
}

# track_confirm <N> <yes:0|1>: ask the tracker whether to go on; exit 1 when it says stop.
track_confirm() {
    track_present || return 0
    if [[ "$2" == 1 ]]; then
        CODEO_REPO_URL="$repo_url" "$BASH" "$tracker" confirm "$1" --yes || exit 1
    else
        CODEO_REPO_URL="$repo_url" "$BASH" "$tracker" confirm "$1" || exit 1
    fi
}

# container_state <name>: print missing, stopped or running. A failed inspect is "missing" only when a container
# listing that works does not have the exact name; any other failure dies, so no check is skipped on a docker error.
container_state() {
    local running listing
    if ! running=$(docker inspect --format '{{.State.Running}}' "$1" 2>/dev/null); then
        if listing=$(docker ps -a --format '{{.Names}}' 2>/dev/null) && [[ $'\n'"$listing"$'\n' != *$'\n'"$1"$'\n'* ]]; then
            echo missing
            return 0
        fi
        die "could not read the state of $1; nothing was touched"
    elif [[ "$running" == true ]]; then
        echo running
    else
        echo stopped
    fi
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

# default_home, serve_home: where serve.conf lives. Keep in step with codeo-serve.sh.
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

# owner_matches <a> <b>: succeed when two GitHub logins match (in any case).
owner_matches() {
    local a b
    a=$(printf '%s' "$1" | LC_ALL=C tr '[:upper:]' '[:lower:]')
    b=$(printf '%s' "$2" | LC_ALL=C tr '[:upper:]' '[:lower:]')
    [[ "$a" == "$b" ]]
}

# owner_is_mine <label>: succeed when an owner label is the caller's GitHub login (in any case).
owner_is_mine() {
    local a b
    b=$(owner_raw) || exit 1
    a=$(printf '%s' "$1" | LC_ALL=C tr '[:upper:]' '[:lower:]')
    b=$(printf '%s' "$b" | LC_ALL=C tr '[:upper:]' '[:lower:]')
    [[ "$a" == "$b" ]]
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

# legacy_owner_slug <raw>: prior unhashed owner slug (lowercase, sanitized, at most 24 chars) for backward-compatible
# lookup of existing owner-labelled containers on single-developer hosts.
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

# url_norm <url>: print the url as host/path: lowercased, without the scheme, user[:password]@, a leading www., a
# trailing / or .git, and with an scp-style host:path colon read as a slash.
url_norm() {
    local url auth
    url=$(printf '%s' "$1" | tr -d '\r' | LC_ALL=C tr '[:upper:]' '[:lower:]')
    url=${url#*://}
    auth=${url%%/*}
    if [[ "$auth" == *@* ]]; then url=${url#"${auth%@*}@"}; fi
    url=${url/://}
    url=${url#www.}
    url=${url%/}
    url=${url%.git}
    url=${url%/}
    printf '%s\n' "$url"
}

# redact_stream: copy stdin to stdout redacting PEM private keys, tokens, headers, cookies, secrets, URL userinfo, and
# 40+ hex strings using codeo-track.sh's credential redaction rules (self-contained).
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

# Capture: unless CODEO_VERBOSE is on, the stderr of the named noisy commands (docker build, git clone, docker run, the
# start script) goes through redact_stream into one temp log, so no credential reaches the disk. cap_exit settles it at exit.
cap_file=''
cap_spin_pid=''
cap_spin_owner=''
cap_cursor_hidden=0
cap_cursor_owner=''
cap_tick=''
cap_step_t=0
cap_step_cur=0
cap_step_tot=0
cap_step_lbl=''
cap_run_t0=0
# cap_fmt_secs <secs>: format elapsed seconds as "45s", "1m 48s", or "12m 05s" (bash 3.2 safe).
cap_fmt_secs() {
    local s=${1:-0}
    case "$s" in '' | *[!0-9]*) s=0 ;; esac
    s=$((10#$s))
    if ((s >= 60)); then
        printf '%dm %02ds' "$((s / 60))" "$((s % 60))"
    else
        printf '%ds' "$s"
    fi
}
# cap_spin_tty: succeed when captured output should show a live spinner on stderr (terminal only, not CODEO_PROGRESS=0).
cap_spin_tty() {
    [[ -n "$cap_file" && -t 2 && "${CODEO_PROGRESS:-}" != 0 ]]
}
cap_spin_color() {
    cap_spin_tty && [[ -z "${NO_COLOR:-}" ]]
}
cap_is_utf8() {
    local term=${TERM:-} loc=${LC_ALL:-${LC_CTYPE:-${LANG:-}}}
    [[ -n "$term" && "$term" != dumb ]] || return 1
    case "$loc" in
        *[Uu][Tt][Ff]-8* | *[Uu][Tt][Ff]8*) return 0 ;;
        *) return 1 ;;
    esac
}
cap_tick_init() {
    if [[ -n "$cap_tick" ]]; then
        return 0
    fi
    if command -v sleep >/dev/null 2>&1 && sleep 0.05 >/dev/null 2>&1; then
        cap_tick=0.12
    else
        cap_tick=1
    fi
}
cap_cursor_hide() {
    if cap_spin_color && [[ "$cap_cursor_hidden" == 0 ]]; then
        printf '\033[?25l' >&2 2>/dev/null || true
        cap_cursor_hidden=1
        cap_cursor_owner=${BASH_SUBSHELL:-0}
    fi
}
cap_cursor_show() {
    if [[ "$cap_cursor_hidden" == 1 && "${BASH_SUBSHELL:-0}" == "${cap_cursor_owner:-0}" ]]; then
        cap_cursor_hidden=0
        cap_cursor_owner=''
        if cap_spin_color; then
            printf '\033[?25h' >&2 2>/dev/null || true
        fi
    fi
}
# cap_spin_stop: terminate any active spinner cleanly, restore cursor, and erase its transient line on the terminal.
cap_spin_stop() {
    if [[ -n "$cap_spin_pid" ]]; then
        [[ "${BASH_SUBSHELL:-0}" == "${cap_spin_owner:-0}" ]] || return 0
        local child
        kill -STOP "$cap_spin_pid" 2>/dev/null || true
        if command -v pgrep >/dev/null 2>&1; then
            for child in $(pgrep -P "$cap_spin_pid" 2>/dev/null || true); do
                kill -KILL "$child" 2>/dev/null || true
            done
        fi
        kill -KILL "$cap_spin_pid" 2>/dev/null || true
        wait "$cap_spin_pid" 2>/dev/null || true
        cap_spin_pid=''
        cap_spin_owner=''
        if cap_spin_tty; then
            if cap_spin_color; then
                cap_cursor_show
                printf '\r\033[K' >&2 2>/dev/null || true
            else
                printf '\r%*s\r' 76 '' >&2 2>/dev/null || true
            fi
        fi
    fi
    cap_cursor_show
}
# cap_spin_start <label>: on a terminal while output is captured, show an animated spinner with elapsed time on
# stderr; emits plain line on non-TTY only when CODEO_PROGRESS=1; silent when CODEO_VERBOSE is on or CODEO_PROGRESS=0.
cap_spin_start() {
    local label=$1 tick use_utf8=0 use_color=0
    if [[ -n "$cap_spin_pid" && "${BASH_SUBSHELL:-0}" != "${cap_spin_owner:-0}" ]]; then
        return 0
    fi
    cap_spin_stop
    cap_step_t=$SECONDS
    cap_step_lbl=$label
    if ! cap_spin_tty; then
        if [[ -n "$cap_file" && "${CODEO_PROGRESS:-}" == 1 ]]; then
            printf '  %s\n' "$label" >&2 2>/dev/null || true
        fi
        return 0
    fi
    cap_tick_init
    tick=$cap_tick
    cap_is_utf8 && use_utf8=1
    cap_spin_color && use_color=1
    cap_cursor_hide
    (
        sp=''
        trap '[ -z "$sp" ] || kill "$sp" 2>/dev/null || true; exit 0' INT TERM HUP
        local i=0 start_s=$SECONDS elapsed ef f rr
        while :; do
            elapsed=$((SECONDS - start_s))
            ef=$(cap_fmt_secs "$elapsed")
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
                printf '\r  %s %-52s (%s)   ' "$f" "$label" "$ef" >&2 2>/dev/null || exit 0
            fi
            rr=0
            if [[ ${BASH_VERSINFO[0]:-0} -ge 4 ]]; then
                read -r -t "$tick" _ 2>/dev/null <> <(:) || rr=$?
            fi
            if ((rr <= 128)); then
                command -v sleep >/dev/null 2>&1 || exit 0
                sleep "$tick" &
                sp=$!
                wait "$sp" || exit 0
                sp=''
            fi
            i=$((i + 1))
        done
    ) </dev/null &
    cap_spin_pid=$!
    cap_spin_owner=${BASH_SUBSHELL:-0}
}
# cap_step_settle <pass|fail> [<label>]: settle the active step on TTY (or non-TTY when CODEO_PROGRESS=1).
cap_step_settle() {
    local kind=$1 lbl=${2:-$cap_step_lbl} ef
    ef=$(cap_fmt_secs "$((SECONDS - cap_step_t))")
    cap_spin_stop
    cap_step_lbl=''
    [[ -n "$lbl" ]] || return 0
    if cap_spin_color; then
        if [[ "$kind" == pass ]]; then
            printf '  \033[32m✓\033[0m %s (%s)\n' "$lbl" "$ef" >&2 2>/dev/null || true
        else
            printf '  \033[31m✗\033[0m %s (%s)\n' "$lbl" "$ef" >&2 2>/dev/null || true
        fi
    elif cap_spin_tty; then
        if [[ "$kind" == pass ]]; then
            printf '  ✓ %s (%s)\n' "$lbl" "$ef" >&2 2>/dev/null || true
        else
            printf '  ✗ %s (%s)\n' "$lbl" "$ef" >&2 2>/dev/null || true
        fi
    elif [[ -n "$cap_file" && "${CODEO_PROGRESS:-}" == 1 ]]; then
        printf '  %s (%s)\n' "$lbl" "$ef" >&2 2>/dev/null || true
    fi
}
# cap_step_start <label>: advance the in-process [step/total] counter (when multi-step) and start the spinner.
cap_step_start() {
    local lbl=$1
    if ((cap_step_tot > 1)); then
        cap_step_cur=$((cap_step_cur + 1))
        if ((cap_step_cur > cap_step_tot)); then cap_step_tot=$cap_step_cur; fi
        lbl="[$cap_step_cur/$cap_step_tot] $lbl"
    fi
    cap_spin_start "$lbl"
}
# cap_done_summary <next_cmd>: print closing summary on TTY (or non-TTY with CODEO_PROGRESS=1).
cap_done_summary() {
    local next=${1:-} ef
    [[ "${CODEO_PROGRESS:-}" != 0 && -n "$cap_file" ]] || return 0
    cap_spin_tty || [[ "${CODEO_PROGRESS:-}" == 1 ]] || return 0
    ef=$(cap_fmt_secs "$((SECONDS - cap_run_t0))")
    if [[ -n "$next" ]]; then
        printf 'Done in %s · Next: %s\n' "$ef" "$next" >&2 2>/dev/null || true
    else
        printf 'Done in %s\n' "$ef" >&2 2>/dev/null || true
    fi
}
# Quiet unless CODEO_VERBOSE is set to something other than empty or 0. Keep in step with verbose_on in codeo.
cap_init() {
    [[ -z "${CODEO_VERBOSE:-}" || "${CODEO_VERBOSE}" == 0 ]] || return 0
    cap_file=$(mktemp "${TMPDIR:-/tmp}/codeo-container-log.XXXXXX" 2>/dev/null) || cap_file=''
}
# cap_sink: redact stdin into the log, or onto stderr when there is no log.
cap_sink() {
    if [[ -n "$cap_file" ]]; then redact_stream >>"$cap_file"; else redact_stream >&2; fi
}
# cap_notices <file>: the actionable lines of a captured log (a TODO, the what-is-left block, the re-run line, a warning,
# a plugins.sh failure message, never its success lines; never a BuildKit "#<n> " progress line). Keep in step with
# go_notices in codeo.
cap_notices() {
    awk '
        /what is left to do, in this order:/ { blk = 1; print; next }
        /^#[0-9]+ / { blk = 0; next }
        /: TODO — / || /warning:/ || /WARNING/ { print; next }
        /^devcontainer-start: to re-run this script: / { print; next }
        /^plugins: / && !/^plugins: (installed |superpowers, codeo )/ { print; next }
        blk && /^  [0-9]+\. / { print; next }
        { blk = 0 }
    ' "$1"
}
# cap_exit <status>: exit 0 shows the actionable lines and removes the log; a failure shows the log (whole when it has
# 60 lines or fewer, else its last 40 lines, after a line naming the kept file) and keeps the file only in the long case.
# The failure's reason stays the last line: Docker's own last line, or the die message printed again.
cap_exit() {
    local rc=$1 n line
    cap_spin_stop
    [[ -n "$cap_file" && -e "$cap_file" ]] || return 0
    if [[ "$rc" -eq 0 ]]; then
        cap_notices "$cap_file" >&2 || true
        rm -f "$cap_file"
        return 0
    fi
    # Only bash and sed here: the restricted PATH of a test, or a stripped host, may lack wc, cat and tail.
    n=0
    while IFS= read -r line || [[ -n "$line" ]]; do n=$((n + 1)); done <"$cap_file"
    if [[ "$n" -eq 0 ]]; then
        rm -f "$cap_file"
        return 0
    fi
    echo 'codeo-container: output of the failed run:' >&2
    if [[ "$n" -le 60 ]]; then
        sed -n p "$cap_file" >&2
        rm -f "$cap_file"
    else
        # The kept-path line comes before the tail so the last line stays the failure's own reason.
        echo "codeo-container: the full output is kept in $cap_file" >&2
        sed -n "$((n - 39)),\$p" "$cap_file" >&2
    fi
    # A failure that came from die repeats its message last, after the output.
    if [[ -n "$cap_die_msg" ]]; then echo "$cap_die_msg" >&2; fi
}
# docker_step <failure message> <docker arguments...>: run docker with stdout untouched and its stderr redacted onto
# stderr; when it fails, die with the message and Docker's last stderr line, which cap_exit repeats after the log.
# docker_step <message> <docker args...>: run docker, redact any error output, and die with <message> on failure.
created_cleanup_name=''
docker_step() {
    local msg=$1 err='' rc=0 last
    shift
    { err=$(docker "$@" 2>&1 1>&3) || rc=$?; } 3>&1
    if [[ -n "$err" ]]; then
        err=$(printf '%s\n' "$err" | redact_stream)
        printf '%s\n' "$err" >&2
    fi
    [[ "$rc" -ne 0 ]] || return 0
    if [[ -n "$created_cleanup_name" ]]; then
        docker rm -f "$created_cleanup_name" >/dev/null 2>&1 || true
        created_now=0
        cleanup_started_compose
        created_cleanup_name=''
    fi
    last=${err##*$'\n'}
    last=${last%$'\r'}
    die "$msg${last:+: $last}"
}

# redact_url <url>: print the url without the user[:password]@ of a scheme:// url; an scp-style url is unchanged.
redact_url() {
    local rest auth
    case "$1" in
    *://*) ;;
    *)
        printf '%s\n' "$1"
        return 0
        ;;
    esac
    rest=${1#*://}
    auth=${rest%%/*}
    if [[ "$auth" == *@* ]]; then rest=${rest#"${auth%@*}@"}; fi
    printf '%s://%s\n' "${1%%://*}" "$rest"
}

# repo_id: print the lowercase owner/name of the repository ($repo_url as url_norm reads it, without a leading github.com/;
# another host keeps its host).
repo_id() {
    local r
    r=$(url_norm "$repo_url")
    printf '%s\n' "${r#github.com/}"
}

# container_name <suffix>: print <codename>-<owner>-<suffix>; legacy_name <suffix>: print <codename>-<suffix>, the name
# containers had before they had an owner.
container_name() {
    local raw slug
    raw=$(owner_raw) || exit 1
    slug=$(owner_slug "$raw") || exit 1
    echo "$proj_codename-$slug-$1"
}
legacy_name() { echo "$proj_codename-$1"; }

override_words=''
override_owner=''
override_recorded=0

# resolve_name <suffix>: set resolved_name and resolved_state to the container for <suffix>: the one named for the hashed
# GitHub login; else, when missing, the prior unhashed owner-slug container when it exists and is labelled for the caller;
# else the bare legacy name @CODENAME@-<suffix> when it exists and has no owner label or is the caller's (owner_gate refuses
# the unlabelled one). Any legacy-named container labelled for another login is left alone.
resolve_name() {
    local legacy legacy_state legacy_owner lslug lslug_name lslug_state lslug_owner
    resolved_name=$(container_name "$1") || exit 1
    resolved_state=$(container_state "$resolved_name") || exit 1
    if [[ "$resolved_state" == missing ]]; then
        lslug=$(legacy_owner_slug "$(owner_raw)" 2>/dev/null) || lslug=''
        if [[ -n "$lslug" ]]; then
            lslug_name="$proj_codename-$lslug-$1"
            if [[ "$lslug_name" != "$resolved_name" ]]; then
                lslug_state=$(container_state "$lslug_name") || exit 1
                if [[ "$lslug_state" != missing ]]; then
                    lslug_owner=$(container_label "$lslug_name" codeo.owner) || die "could not read the owner of $lslug_name; nothing was touched"
                    if [[ -n "$lslug_owner" ]] && owner_is_mine "$lslug_owner"; then
                        resolved_name=$lslug_name
                        resolved_state=$lslug_state
                        return 0
                    fi
                fi
            fi
        fi
        legacy=$(legacy_name "$1")
        legacy_state=$(container_state "$legacy") || exit 1
        if [[ "$legacy_state" != missing ]]; then
            legacy_owner=$(container_label "$legacy" codeo.owner) || die "could not read the owner of $legacy; nothing was touched"
            if [[ -z "$legacy_owner" ]] || owner_is_mine "$legacy_owner"; then
                resolved_name=$legacy
                resolved_state=$legacy_state
            fi
        fi
    fi
}

# container_label <name> <label>: print the container's label (empty when it has none); fail when docker cannot say.
container_label() {
    local value
    value=$(docker inspect --format "{{index .Config.Labels \"$2\"}}" "$1" 2>/dev/null) || return 1
    value=${value//$'\r'/}
    value=${value//$'\n'/}
    if [[ "$value" == '<no value>' ]]; then value=''; fi
    echo "$value"
}

# volume_label <name> <label>: print the volume's label (empty when it has none); fail when docker cannot say.
volume_label() {
    local value
    value=$(docker volume inspect --format "{{index .Labels \"$2\"}}" "$1" 2>/dev/null) || return 1
    value=${value//$'\r'/}
    value=${value//$'\n'/}
    if [[ "$value" == '<no value>' ]]; then value=''; fi
    echo "$value"
}

# owner_gate <name>: succeed when the caller may start, replace or enter the existing container <name>; otherwise die
# before anything is touched. No owner label refuses, and neither --force nor --override lifts it. A label that is not the
# caller's GitHub login refuses, unless --override <words> was given for an issue's container: then override_owner
# holds the label, and commit_override records it before anything is touched. --force never lifts it.
owner_gate() {
    local name=$1 owner repo
    override_owner=''
    owner=$(container_label "$name" codeo.owner) || die "could not read the owner of $name; nothing was touched"
    if [[ -z "$owner" ]]; then
        die "$name has no owner label (made before containers had an owner, or opened by VS Code); nothing was touched. If it is yours, inspect it with docker inspect $name and remove it with docker rm $name"
    fi
    if ! owner_is_mine "$owner"; then
        if [[ -n "$override_words" && "${name##*-}" =~ ^[0-9]+$ ]]; then
            override_owner=$owner
        else
            if [[ -n "${CODEO_OWNER:-}" ]]; then echo "codeo-container: note: CODEO_OWNER is ignored; you act as your GitHub login, $(owner_raw)" >&2; fi
            if [[ "${name##*-}" =~ ^[0-9]+$ ]]; then
                die "$name belongs to $owner; nothing was touched (pass --override \"<words>\" to act on it anyway)"
            fi
            die "$name belongs to $owner; nothing was touched"
        fi
    fi
    repo=$(container_label "$name" codeo.repo) || die "could not read the repo of $name; nothing was touched"
    if [[ -n "$repo" && "$repo" != "$(repo_id)" ]]; then
        die "$name belongs to repo $repo, not $(repo_id); nothing was touched"
    fi
    return 0
}

# commit_override <N>: when owner_gate let the caller through with --override, record it on issue <N> with the tracker
# (the same way the other records are made) and succeed only once it is on the issue; a tracker that is missing, or a
# record that fails, dies with nothing touched. Does nothing when no override is pending, and records once.
commit_override() {
    [[ -n "$override_owner" && "$override_recorded" == 0 ]] || return 0
    [[ -f "$tracker" ]] || die "codeo-track.sh is not beside this script, so the override cannot be recorded on the issue; nothing was touched (codeo update fetches it)"
    CODEO_REPO_URL="$repo_url" "$BASH" "$tracker" override "$1" "$override_owner" "$override_words" </dev/null ||
        die "the override was not recorded on issue #$1; nothing was touched"
    override_recorded=1
}

# choose_context <ref> <image> [<kind>] [<issue-branch>]: set build_context, the place the image is built from, and
# say on stderr what it is and why. Order, first match wins: CODEO_CONTEXT; for issue containers without
# --allow-branch-container, committed remote base branch ($base_ref); the remote when CODEO_REPO_URL is set;
# the local checkout (its .devcontainer, which must hold a Dockerfile) when it is on the branch being built;
# else the remote.
choose_context() {
    local ref=$1 image=$2 kind=${3:-home}
    local orig_branch=${4:-$ref} remote dir root branch why
    remote="$repo_url#$ref:.devcontainer"
    if [[ -n "$context" ]]; then
        build_context=$context
        why=CODEO_CONTEXT
    elif [[ "$kind" == issue && "$allow_branch_container" == 0 ]]; then
        build_context=$remote
        why="the base branch $ref: issue containers build from $ref by default (pass --allow-branch-container to build from $orig_branch)"
    elif [[ -n "${CODEO_REPO_URL:-}" ]]; then
        build_context=$remote
        why='the remote: CODEO_REPO_URL is set'
    else
        dir=${CODEO_CHECKOUT:+$CODEO_CHECKOUT/.devcontainer}
        : "${dir:=$script_dir}"
        dir=$(CDPATH= cd -- "$dir" 2>/dev/null && pwd) || dir=''
        if [[ -z "$dir" || ! -f "$dir/Dockerfile" ]]; then
            build_context=$remote
            why='the remote: no local checkout'
        elif ! git_is_usable; then
            build_context=$remote
            why="the remote branch $ref: git is not usable, so the local checkout's branch is unknown"
        else
            root=${dir%/*}
            branch=$(git -C "$root" branch --show-current 2>/dev/null) || branch=''
            branch=${branch//$'\r'/}
            [[ -n "$branch" ]] || branch='(no branch)'
            if [[ "$branch" == "$ref" ]]; then
                build_context=$dir
                why='the local checkout'
            else
                build_context=$remote
                why="the remote branch $ref: the local checkout is on $branch"
            fi
        fi
    fi
    echo "codeo-container: building $image from $(redact_url "$build_context") ($why)" >&2
}

# sha256_of <file>: print the SHA-256 of the file with carriage returns removed (so a CRLF and an LF checkout agree).
sha256_of() {
    local sum
    if command -v sha256sum >/dev/null 2>&1; then
        sum=$(tr -d '\r' <"$1" | sha256sum) || return 1
    elif command -v shasum >/dev/null 2>&1; then
        sum=$(tr -d '\r' <"$1" | shasum -a 256) || return 1
    else
        return 1
    fi
    echo "${sum%% *}"
}

# local_ref <dir>: print the commit <dir> is in, with -dirty added when <dir> has uncommitted changes; unknown when
# git is not usable, <dir> is not a directory or is in no git work tree.
local_ref() {
    local head
    if [[ -d "$1" ]] && git_is_usable && head=$(git -C "$1" rev-parse HEAD 2>/dev/null); then
        if [[ -n "$(git -C "$1" status --porcelain -- . 2>/dev/null)" ]]; then head="$head-dirty"; fi
        echo "$head"
    else
        echo unknown
    fi
}

# remote_ref <ref>: print the commit the remote branch <ref> is at; unknown when git is not usable, does not say, or the
# remote would ask for a credential or a passphrase (git runs with prompts off). The ssh command is the one git would
# use, with BatchMode added: $GIT_SSH_COMMAND, else core.sshCommand, else (when GIT_SSH is set) none, so git runs
# GIT_SSH itself, else ssh.
remote_ref() {
    local out='' ssh_cmd=''
    gh_token_load || true
    if git_is_usable; then
        if [[ -n "${GIT_SSH_COMMAND:-}" ]]; then
            ssh_cmd=$GIT_SSH_COMMAND
        else
            ssh_cmd=$(git config --get core.sshCommand 2>/dev/null) || ssh_cmd=''
            if [[ -z "$ssh_cmd" && -z "${GIT_SSH:-}" ]]; then ssh_cmd=ssh; fi
        fi
        if [[ -n "$ssh_cmd" ]]; then
            out=$(GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="$ssh_cmd -oBatchMode=yes" gh_git_run git ls-remote "$repo_url" "refs/heads/$1" 2>/dev/null) || out=''
        else
            out=$(GIT_TERMINAL_PROMPT=0 gh_git_run git ls-remote "$repo_url" "refs/heads/$1" 2>/dev/null) || out=''
        fi
    fi
    out=${out%%[[:space:]]*}
    echo "${out:-unknown}"
}

# fetch_context_git <ref> <dest-dir>: fetch the .devcontainer of branch <ref> with the host's git (a shallow sparse
# clone, with the token's scoped credential helper when one is held) into <dest-dir>/src, for a repository Docker
# cannot export. Succeeds when <dest-dir>/src/.devcontainer/Dockerfile exists afterwards.
fetch_context_git() {
    local ref=$1 dest=$2
    git_is_usable || return 1
    GIT_TERMINAL_PROMPT=0 gh_git_run git clone --depth 1 --filter=blob:none --sparse --branch "$ref" "$repo_url" "$dest/src" >/dev/null 2>&1 </dev/null || return 1
    GIT_TERMINAL_PROMPT=0 gh_git_run git -C "$dest/src" sparse-checkout set .devcontainer >/dev/null 2>&1 </dev/null || return 1
    [[ -f "$dest/src/.devcontainer/Dockerfile" ]]
}

# record_of <ref> <remote>: set label_sha (the Dockerfile's hash, empty when unknown) and label_ref (the commit, or
# unknown) for build_context. A remote context is fetched with Docker first: Docker exports the remote .devcontainer
# into a temporary directory (export_dir), the hash is of its Dockerfile and build_context becomes that directory, so
# the hash is of exactly what is built. When the export fails and a token is held (a private repository Docker cannot
# read), the failed attempt's stderr is held back and the host's git fetches the .devcontainer instead
# (fetch_context_git); the held stderr is shown only when that fails too. When the export succeeds with a token held
# the held stderr is shown at once, as it would be with no token. The held file is a sibling of the directory docker
# writes into (export_ctx), so an exporter that clears its destination cannot lose it. When the export fails otherwise, or holds
# no Dockerfile (a .dockerignore can exclude it), the export directory is removed, build_context stays the remote and
# the hash stays empty.
record_of() {
    local ref=$1 remote=$2 held='' ok=0 export_ctx=''
    label_sha=''
    if [[ "$build_context" == "$remote" ]]; then
        gh_token_load || true
        label_ref=$(remote_ref "$ref")
        export_dir=$(mktemp -d 2>/dev/null) || export_dir=''
        if [[ -n "$export_dir" ]]; then
            export_ctx=$export_dir
            if [[ -n "$gh_tok" ]]; then
                # The Dockerfile on stdin copies the whole context to the output, which docker writes to export_ctx,
                # a directory inside export_dir; the held stderr is beside it, not in it.
                export_ctx=$export_dir/ctx
                held=$export_dir/.export.err
                if docker build -f- -o "type=local,dest=$export_ctx" "$remote" 2>"$held" <<'DOCKERFILE'
FROM scratch
COPY . /
DOCKERFILE
                then ok=1; fi
                if [[ "$ok" -eq 1 ]]; then
                    ok=2
                    cap_sink <"$held" || true
                    rm -f "$held"
                elif fetch_context_git "$ref" "$export_dir"; then
                    rm -f "$held"
                    build_context=$export_dir/src/.devcontainer
                    label_sha=$(sha256_of "$build_context/Dockerfile") || label_sha=''
                    return 0
                else
                    cap_sink <"$held" || true
                    rm -f "$held"
                fi
            elif { docker build -f- -o "type=local,dest=$export_ctx" "$remote" 2>&1 1>&3 | cap_sink; } 3>&1 <<'DOCKERFILE'
FROM scratch
COPY . /
DOCKERFILE
            then
                ok=2
            fi
        fi
        if [[ "$ok" -eq 2 ]]; then
            if [[ ! -f "$export_ctx/Dockerfile" ]]; then
                cleanup_export
                echo "codeo-container: note: the fetched $(redact_url "$remote") holds no Dockerfile (a .dockerignore may exclude it); building from the remote, the image will carry no Dockerfile hash" >&2
                return 0
            fi
            build_context=$export_ctx
        else
            cleanup_export
            echo "codeo-container: note: could not fetch $(redact_url "$remote"); building from the remote, the image will carry no Dockerfile hash" >&2
            return 0
        fi
    else
        label_ref=$(local_ref "$build_context")
    fi
    if [[ -f "$build_context/Dockerfile" ]]; then label_sha=$(sha256_of "$build_context/Dockerfile") || label_sha=''; fi
}

# image_label <image> <label>: print the value of the image's label; empty when the label or the image is missing.
image_label() {
    local value
    value=$(docker image inspect --format "{{index .Config.Labels \"$2\"}}" "$1" 2>/dev/null) || value=''
    value=${value//$'\r'/}
    value=${value//$'\n'/}
    if [[ "$value" == '<no value>' ]]; then value=''; fi
    echo "$value"
}

# short_record <ref> <sha>: print "built from <ref, 12 characters of the commit>, Dockerfile <hash, 12 characters or unknown>".
short_record() {
    local ref=$1 sha=$2 tail=''
    if [[ "$ref" == *-dirty ]]; then
        ref=${ref%-dirty}
        tail=-dirty
    fi
    echo "built from ${ref:0:12}$tail, Dockerfile ${sha:0:12}"
}

# volume_labels <volume>: set v_owner, v_repo and v_branch from the labels of the existing volume <volume>, read in one
# docker call (the labels joined by the control character $'\001', which no label can hold; '<no value>' and CRs removed).
# A failed read dies: a volume whose owner cannot be read is never reused.
volume_labels() {
    local out sep=$'\001'
    out=$(docker volume inspect --format "{{index .Labels \"codeo.owner\"}}$sep{{index .Labels \"codeo.repo\"}}$sep{{index .Labels \"codeo.branch\"}}" "$1" 2>/dev/null) \
        || die "could not read the labels of volume $1; not reused"
    out=${out//$'\r'/}
    out=${out//$'\n'/}
    v_owner=${out%%"$sep"*}
    out=${out#*"$sep"}
    v_repo=${out%%"$sep"*}
    v_branch=${out#*"$sep"}
    if [[ "$v_owner" == '<no value>' ]]; then v_owner=''; fi
    if [[ "$v_repo" == '<no value>' ]]; then v_repo=''; fi
    if [[ "$v_branch" == '<no value>' ]]; then v_branch=''; fi
}

# ensure_cred_volume <volume> <owner>: verify an existing credential volume is labelled for <owner>, or create it
# labelled (codeo.owner=<owner>, codeo.kind=credentials). Fails closed on unlabelled, foreign, or unreadable volumes.
ensure_cred_volume() {
    local vol=$1 owner=$2 listing v_owner=""
    if ! docker volume inspect "$vol" >/dev/null 2>&1; then
        if listing=$(docker volume ls --format '{{.Name}}' 2>/dev/null) && [[ $'\n'"$listing"$'\n' != *$'\n'"$vol"$'\n'* ]]; then
            docker_step "could not create credential volume $vol" volume create \
                --label "codeo.owner=$owner" --label "codeo.kind=credentials" "$vol" >/dev/null
            return 0
        fi
        die "could not read credential volume $vol; nothing was touched"
    fi
    v_owner=$(volume_label "$vol" codeo.owner) || die "could not read the owner of credential volume $vol; refusing to mount"
    if [[ -z "$v_owner" ]]; then
        die "credential volume $vol has no codeo.owner label; refusing to mount (inspect with 'docker volume inspect $vol' and remove with 'docker volume rm $vol' once nothing in it is needed)"
    fi
    if ! owner_matches "$v_owner" "$owner"; then
        die "credential volume $vol belongs to $v_owner, not $owner; refusing to mount"
    fi
}

# check_override_cred_mounts <name> <suffix> <caller_owner>: when entering another owner's container via --override,
# refuse if the container mounts any credential volume (gh, git, gemini, serve, gcloud) not owned by <caller_owner>
# or any bind mount at a credential destination. Fails closed if mounts cannot be inspected.
check_override_cred_mounts() {
    local name=$1 suffix=$2 caller_owner=$3 mounts="" entry dest rest mtype msrc is_cred=0 v_owner="" foreign=""
    mounts=$(docker inspect --format '{{range .Mounts}}{{.Destination}}={{.Type}}:{{if .Name}}{{.Name}}{{else}}{{.Source}}{{end}} {{end}}' "$name" 2>/dev/null) ||
        die "could not inspect mounts of $name; refusing --override"
    mounts=${mounts//$'\r'/}
    mounts=${mounts//$'\n'/}
    for entry in $mounts; do
        [[ "$entry" == *=* ]] || continue
        dest=${entry%%=*}
        rest=${entry#*=}
        mtype=${rest%%:*}
        msrc=${rest#*:}
        is_cred=0
        case "$dest" in
            /home/dev/.config/gh | /home/dev/.config/gh/* | \
            /home/dev/.config/git | /home/dev/.config/git/* | \
            /home/dev/.gemini | /home/dev/.gemini/* | \
            /home/dev/.config/codeo-serve | /home/dev/.config/codeo-serve/* | \
            /home/dev/.config/gcloud | /home/dev/.config/gcloud/*)
                is_cred=1
                ;;
        esac
        if [[ "$mtype" == volume ]]; then
            case "$msrc" in
                "$proj_codename-gh-"* | "$proj_codename-git-"* | "$proj_codename-gemini-"* | \
                "$proj_codename-home-git-"* | "$proj_codename-home-gemini-"* | "$proj_codename-serve-"*)
                    is_cred=1
                    ;;
            esac
        fi
        ((is_cred == 1)) || continue
        if [[ "$mtype" != volume || -z "$msrc" ]]; then
            foreign="${foreign:+$foreign, }$dest"
            continue
        fi
        if ! v_owner=$(volume_label "$msrc" codeo.owner 2>/dev/null) || [[ -z "$v_owner" ]] || ! owner_matches "$v_owner" "$caller_owner"; then
            foreign="${foreign:+$foreign, }$msrc"
        fi
    done
    if [[ -n "$foreign" ]]; then
        die "refusing to enter $name with --override: it mounts another owner's credential volume(s) ($foreign); rebuild it with 'codeo issue $suffix <branch> --rebuild --override \"<words>\"' to attach your own credentials instead"
    fi
}

# check_volume <name> <branch>: decide whether the volume <name> may be used for docker run, touching
# nothing. volume_missing is set to 1 when there is no such volume (ensure_container creates it), else 0. An existing one is
# reused only when its labels codeo.owner, codeo.repo and codeo.branch match the caller (or the owner overridden), the project and <branch>; one with no
# codeo.owner is refused (die), even while its container is being rebuilt, and so is any other.
check_volume() {
    local name=$1 branch=$2 repo listing v_owner='' v_repo='' v_branch='' owned=0
    repo=$(repo_id)
    volume_missing=0
    if ! docker volume inspect "$name" >/dev/null 2>&1; then
        # A failed inspect is "no such volume" only when a listing that works does not have it.
        if listing=$(docker volume ls --format '{{.Name}}' 2>/dev/null) && [[ $'\n'"$listing"$'\n' != *$'\n'"$name"$'\n'* ]]; then
            volume_missing=1
            return 0
        fi
        die "could not read volume $name; nothing was touched"
    fi
    volume_labels "$name"
    if [[ -z "$v_owner" ]]; then
        die "volume $name has no owner record; not reused: docker volume rm $name once nothing in it is needed"
    fi
    # The owner label is the caller's login, or the one this run was let through on with --override.
    if owner_is_mine "$v_owner" || [[ -n "$override_owner" && "$v_owner" == "$override_owner" ]]; then owned=1; fi
    if [[ "$owned" == 0 || "$v_repo" != "$repo" || "$v_branch" != "$branch" ]]; then
        if owner_is_mine "$v_owner" && [[ "$v_repo" != "$repo" ]]; then
            die "volume $name belongs to $v_owner (repo $v_repo, branch $v_branch); not reused: it is yours, for another repository, so docker volume rm $name once nothing in it is needed"
        fi
        if owner_is_mine "$v_owner" && [[ "$v_repo" == "$repo" ]]; then
            die "volume $name belongs to $v_owner (repo $v_repo, branch $v_branch); not reused: it is yours, so docker volume rm $name once nothing in it is needed"
        fi
        if [[ "$v_repo" != "$repo" ]]; then
            die "volume $name belongs to $v_owner (repo $v_repo, branch $v_branch); not reused: it is not yours and is for another repository, so ask $v_owner before removing it"
        fi
        die "volume $name belongs to $v_owner (repo $v_repo, branch $v_branch); not reused: it is not yours, so ask $v_owner before removing it"
    fi
}

# serve_util_image: minimal digest-pinned utility image used for verifying legacy serve volumes without touching
# project-built images. Keep in step with codeo-serve.sh and codeo-pool.sh.
serve_util_image="ubuntu:26.04@sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd"

# has_serve_authorized_key [<ktype> <kblob>]: succeed when ${CODEO_SSH_DIR:-$HOME/.ssh}/authorized_keys holds a
# codeo-serve forced-command line (and, when given, matches that exact public key). Pure bash: zero extra
# subprocesses when no host service is installed.
has_serve_authorized_key() {
    local f="${CODEO_SSH_DIR:-$HOME/.ssh}/authorized_keys" line kt=${1:-} kb=${2:-}
    [[ -r "$f" ]] || return 1
    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ "$line" == *' codeo-serve' && "$line" == *'command="'*'codeo-serve.sh request"'* ]] || continue
        if [[ -z "$kt" || "$line" == *" $kt $kb codeo-serve" ]]; then
            return 0
        fi
    done <"$f"
    return 1
}

# legacy_serve_volume_owned <vol> <expected_owner> [<home_image>]: verify a pre-#611 unhashed serve volume exists,
# has no conflicting serve.conf owner or codeo.owner label, and holds a public key matching the caller's
# authorized_keys codeo-serve line (falling back to ssh-keygen -y in <home_image> for pre-id_ed25519.pub volumes).
legacy_serve_volume_owned() {
    local vol=$1 expected=$2 himg=${3:-} recorded="" vowner="" out="" kt="" kb="" _rest=""
    [[ -n "$vol" ]] || return 1
    docker volume inspect "$vol" >/dev/null 2>&1 </dev/null || return 1
    recorded=$(conf_value owner 2>/dev/null) || recorded=""
    recorded=${recorded//$'\r'/}
    if [[ -n "$recorded" ]] && ! owner_matches "$recorded" "$expected"; then
        return 1
    fi
    vowner=$(volume_label "$vol" codeo.owner 2>/dev/null) || vowner=""
    vowner=${vowner//$'\r'/}
    if [[ -n "$vowner" && "$vowner" != "<no value>" ]] && ! owner_matches "$vowner" "$expected"; then
        return 1
    fi
    out=$(docker run --rm -v "$vol":/d:ro --entrypoint cat "$serve_util_image" /d/id_ed25519.pub </dev/null 2>/dev/null) || out=""
    read -r kt kb _rest <<<"$out" || true
    if [[ ! "$kt" =~ ^[a-z0-9@.-]+$ || ! "$kb" =~ ^[A-Za-z0-9+/=]+$ ]]; then
        kt="" kb=""
        if [[ -n "$himg" ]] && docker image inspect "$himg" >/dev/null 2>&1 </dev/null; then
            out=$(docker run --rm -v "$vol":/d:ro --entrypoint ssh-keygen "$himg" -y -f /d/id_ed25519 </dev/null 2>/dev/null) || out=""
            read -r kt kb _rest <<<"$out" || true
        fi
    fi
    [[ "$kt" =~ ^[a-z0-9@.-]+$ && "$kb" =~ ^[A-Za-z0-9+/=]+$ ]] || return 1
    has_serve_authorized_key "$kt" "$kb"
}

# resolve_home_serve_volume <owner> <slug> <sfx> [<home_image>]: print the serve volume for the home container —
# the hashed volume by default, or a verified legacy unhashed serve volume when the hashed volume is absent (so
# rebuilding home on an upgraded controller never auto-creates an empty hashed volume that shadows the existing key).
resolve_home_serve_volume() {
    local owner=$1 slug=$2 sfx=$3 himg=${4:-}
    local vol="$proj_codename-serve-$slug$sfx" lslug="" lvol=""
    if has_serve_authorized_key; then
        if ! docker volume inspect "$vol" >/dev/null 2>&1 </dev/null; then
            lslug=$(legacy_owner_slug "$owner" 2>/dev/null) || lslug=''
            if [[ -n "$lslug" && "$lslug" != "$slug" ]]; then
                lvol="$proj_codename-serve-$lslug$sfx"
                if legacy_serve_volume_owned "$lvol" "$owner" "$himg"; then
                    printf '%s\n' "$lvol"
                    return 0
                fi
            fi
        fi
    fi
    printf '%s\n' "$vol"
}

# serve_suffix <serve home>: empty for a standard default home ($HOME/@CODENAME@ or $HOME/.local/share/@CODENAME@), else
# "-" and the first 8 hex characters of the SHA-256 of the home's path, so installs with different homes keep separate
# volumes. The same text is in codeo-serve.sh, codeo-pool.sh and codeo-container.sh (the home container's mount): they must agree.
serve_suffix() {
    local sum home=$1
    # Trailing slashes name the same directory (a lone / stays).
    while [[ "$home" == ?*/ ]]; do home=${home%/}; done
    [[ "$home" != "$HOME/@CODENAME@" && "$home" != "$HOME/.local/share/@CODENAME@" ]] || return 0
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

# devcontainer_metadata <devcontainer.json> <folder>: print the devcontainer.metadata label's JSON, built from
# the file by host jq (never executing jq inside an untrusted built image). Exit 127 when host jq is missing,
# or non-zero with nothing on stdout when jq fails (JSONC included).
devcontainer_metadata() {
    local file=$1 folder=$2
    command -v jq >/dev/null 2>&1 || return 127
    jq -c --arg wf "$folder" '[((if .remoteUser != null then {remoteUser: .remoteUser} else {} end) + {workspaceFolder: $wf, customizations: {vscode: {extensions: (.customizations.vscode.extensions // []), settings: (.customizations.vscode.settings // {})}}, postAttachCommand: "bash .devcontainer/scripts/window-title.sh || true"})]' <"$file" 2>/dev/null
}

# add_metadata <name> <folder>: add the devcontainer.metadata label to the image just built, from $build_context/devcontainer.json
# (build_context is the caller's). Any failure is one note on stderr and the build goes on without the label.
add_metadata() {
    local name=$1 folder=$2 json='' rc=0
    if [[ ! -f "$build_context/devcontainer.json" ]]; then
        echo "codeo-container: note: no devcontainer.metadata: no devcontainer.json in the build context; extensions and settings arrive only after a rebuild" >&2
        return 0
    fi
    json=$(devcontainer_metadata "$build_context/devcontainer.json" "$folder") || rc=$?
    if [[ "$rc" -eq 127 ]]; then
        echo "codeo-container: note: no devcontainer.metadata: jq is not installed on the host; VS Code installs no extensions until jq is installed and the container rebuilt" >&2
        return 0
    elif [[ "$rc" -ne 0 || -z "$json" ]]; then
        echo "codeo-container: note: no devcontainer.metadata: jq could not read devcontainer.json (it must be plain JSON, without comments); VS Code installs no extensions until that is fixed and the container rebuilt" >&2
        return 0
    fi
    if ! docker build -t "$proj_codename-dev:$name" --label "devcontainer.metadata=$json" - >/dev/null 2>&1 <<<"FROM $proj_codename-dev:$name"; then
        echo "codeo-container: note: no devcontainer.metadata: the label build failed; extensions and settings arrive only after a rebuild" >&2
    fi
}

# valid_port_spec <spec>: validate [ipv4|[::1]:][hostPort:]containerPort[/tcp|udp] with strict 0..255 IPv4 and
# 0..65535 / 1..65535 port bounds (bash 3.2 safe).
valid_port_spec() {
    local spec=$1 ip="" hport="" cport="" rest="" o1="" o2="" o3="" o4=""
    case "$spec" in
        */tcp) spec=${spec%/tcp} ;;
        */udp) spec=${spec%/udp} ;;
        */*) return 1 ;;
    esac
    case "$spec" in
        \[::1\]:*)
            ip="[::1]"
            rest=${spec#\[::1\]:}
            case "$rest" in
                *:*:*) return 1 ;;
                *:*)
                    hport=${rest%%:*}
                    cport=${rest#*:}
                    ;;
                *) return 1 ;;
            esac
            ;;
        *:*:*:*) return 1 ;;
        *:*:*)
            ip=${spec%%:*}
            rest=${spec#*:}
            hport=${rest%%:*}
            cport=${rest#*:}
            ;;
        *:*)
            hport=${spec%%:*}
            cport=${spec#*:}
            ;;
        *)
            cport=$spec
            ;;
    esac
    if [[ -n "$ip" && "$ip" != "[::1]" ]]; then
        [[ "$ip" =~ ^(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,2})$ ]] || return 1
        IFS='.' read -r o1 o2 o3 o4 <<<"$ip"
        ((o1 <= 255 && o2 <= 255 && o3 <= 255 && o4 <= 255)) || return 1
    fi
    if [[ -n "$hport" ]]; then
        [[ "$hport" =~ ^(0|[1-9][0-9]{0,4})$ ]] || return 1
        ((hport <= 65535)) || return 1
    fi
    [[ "$cport" =~ ^[1-9][0-9]{0,4}$ ]] || return 1
    ((cport <= 65535)) || return 1
    return 0
}

# port_spec_is_non_loopback <spec>: succeed when a valid 3-part port spec binds a non-loopback address.
port_spec_is_non_loopback() {
    local spec=$1 ip=""
    case "$spec" in
        */tcp) spec=${spec%/tcp} ;;
        */udp) spec=${spec%/udp} ;;
    esac
    case "$spec" in
        \[::1\]:*) return 1 ;;
        *:*:*)
            ip=${spec%%:*}
            [[ "$ip" != 127.0.0.1 ]]
            ;;
        *) return 1 ;;
    esac
}

# valid_rel_file <path>: safe repo-relative file path (no leading / or -, no //, no trailing /, no . or .. segment).
valid_rel_file() {
    local p=$1 seg=""
    [[ -n "$p" && "$p" != /* && "$p" != -* && "$p" != */ && "$p" != *//* && "$p" =~ ^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*$ ]] || return 1
    local IFS='/'
    for seg in $p; do
        [[ "$seg" != . && "$seg" != .. ]] || return 1
    done
    return 0
}

# base_checkout_dir: print the local checkout root when git is usable and its origin matches $repo_url (or empty).
# A repository without an origin remote is never trusted as the project checkout.
base_checkout_dir() {
    local cand="" top="" origin=""
    if [[ -n "${CODEO_CHECKOUT:-}" ]]; then
        cand=$CODEO_CHECKOUT
    elif [[ -z "${CODEO_REPO_URL:-}" ]]; then
        cand=$(cd "$script_dir/.." 2>/dev/null && pwd -P) || cand=""
    fi
    [[ -n "$cand" && -d "$cand" ]] || return 1
    git_is_usable || return 1
    top=$(git -C "$cand" rev-parse --show-toplevel 2>/dev/null) || return 1
    [[ -n "$top" ]] || return 1
    origin=$(git -C "$top" remote get-url origin 2>/dev/null) || origin=""
    [[ -n "$origin" ]] || return 1
    [[ "$(url_norm "$origin")" == "$(url_norm "$repo_url")" ]] || return 1
    printf '%s\n' "$top"
}

# git_show_regular_blob <git-args...> <ref> <rel>: verify <rel> in <ref> is a regular file blob (100644/100755,
# never a tree or symlink 120000) and print its contents.
git_show_regular_blob() {
    local ref=$1 rel=$2 mode="" out=""
    shift 2
    mode=$(git "$@" ls-tree "$ref" -- "$rel" 2>/dev/null | awk 'NR==1 { print $1 }') || mode=""
    [[ "$mode" == 100644 || "$mode" == 100755 ]] || return 1
    out=$(git "$@" show "$ref:$rel" 2>/dev/null) || return 1
    printf '%s\n' "$out"
}

# base_file_read <rel-path>: print a regular file from the committed remote base branch (refs/remotes/origin/$base_ref)
# ONLY — never from an unmerged feature branch, local unpushed refs/heads/$base_ref, or dirty working tree.
base_file_read() {
    local rel=$1 top="" out="" slug="" api_url="" raw_url=""
    if top=$(base_checkout_dir); then
        if out=$(git_show_regular_blob "refs/remotes/origin/$base_ref" "$rel" -C "$top"); then
            printf '%s\n' "$out"
            return 0
        fi
    fi
    if [[ -d "$script_dir/.lookup.git" ]] && git_is_usable; then
        if out=$(git_show_regular_blob "refs/remotes/origin/$base_ref" "$rel" --git-dir="$script_dir/.lookup.git"); then
            printf '%s\n' "$out"
            return 0
        fi
    fi
    if command -v curl >/dev/null 2>&1; then
        slug=$(repo_id)
        case "$slug" in
            */*/* | "" | *[!A-Za-z0-9._/-]*) return 1 ;;
            */*) ;;
            *) return 1 ;;
        esac
        api_url="https://api.github.com/repos/$slug/contents/$rel?ref=$base_ref"
        raw_url="https://raw.githubusercontent.com/$slug/$base_ref/$rel"
        gh_token_load || true
        if [[ -n "$gh_tok" ]]; then
            if out=$(gh_curl_config | curl --connect-timeout 10 --max-time 30 -fsSL -K - "$api_url" 2>/dev/null); then
                printf '%s\n' "$out"
                return 0
            fi
        fi
        if out=$(curl --connect-timeout 10 --max-time 30 -fsSL "$raw_url" 2>/dev/null); then
            printf '%s\n' "$out"
            return 0
        fi
    fi
    return 1
}

# privileged_file: print ${XDG_CONFIG_HOME:-$HOME/.config}/codeo/privileged.json (ignoring relative XDG_CONFIG_HOME).
privileged_file() {
    local base=${XDG_CONFIG_HOME:-}
    case "$base" in /*) ;; *) base="" ;; esac
    if [[ -z "$base" ]]; then
        [[ -n "${HOME:-}" ]] || return 1
        base=$HOME/.config
    fi
    while [[ "$base" == */ && "$base" != / ]]; do base=${base%/}; done
    printf '%s/codeo/privileged.json\n' "$base"
}

# privileged_opt_in <repo-id> <kind> [item]: return 0 when --allow-privileged was passed or privileged.json opts in.
# Refuses symlinks on privileged.json or its parent dir and refuses files wider than mode 0600 (or writable dirs).
privileged_opt_in() {
    local rid=$1 kind=$2 item=${3:-} pf="" pdir="" fmode="" dmode=""
    if [[ "$allow_privileged" == 1 ]]; then return 0; fi
    pf=$(privileged_file 2>/dev/null) || return 1
    pdir=${pf%/*}
    [[ "$pdir" != "$pf" ]] || pdir=.
    if [[ -L "$pf" || -L "$pdir" ]]; then
        die "privileged opt-in path $pf (or its directory) is a symbolic link; refusing to trust it"
    fi
    [[ -f "$pf" && -r "$pf" ]] || return 1
    fmode=$(ls -ld "$pf" 2>/dev/null | awk '{ print $1 }') || fmode=""
    dmode=$(ls -ld "$pdir" 2>/dev/null | awk '{ print $1 }') || dmode=""
    if [[ "${#fmode}" -lt 10 || "${fmode:4:6}" != "------" ]]; then
        die "privileged opt-in file $pf has unsafe permissions ($fmode); run chmod 600 $pf"
    fi
    if [[ "${#dmode}" -lt 10 || "${dmode:5:1}" == w || "${dmode:8:1}" == w ]]; then
        die "privileged opt-in directory $pdir is group- or world-writable ($dmode); run chmod 700 $pdir"
    fi
    jq -e 'type == "object"' "$pf" >/dev/null 2>&1 || die "privileged opt-in file $pf is invalid JSON"
    if jq -e --arg r "$rid" '.[$r] == true or ((.[$r] | type) == "object" and .[$r].allowAll == true)' "$pf" >/dev/null 2>&1; then
        return 0
    fi
    if jq -e --arg r "$rid" --arg k "$kind" '(.[$r] | type) == "object" and .[$r][$k] == true' "$pf" >/dev/null 2>&1; then
        return 0
    fi
    if [[ -n "$item" ]] && jq -e --arg r "$rid" --arg k "$kind" --arg i "$item" \
        '(.[$r] | type) == "object" and (.[$r][$k] | type) == "array" and (.[$r][$k] | index($i) != null)' "$pf" >/dev/null 2>&1; then
        return 0
    fi
    return 1
}

# gcloud_dir_project <dir> [<active-cfg-override>]: print the active GCP project recorded inside a gcloud config
# directory (never reads non-forwarded host env vars, so a host CLOUDSDK_CORE_PROJECT cannot mask a mounted prod
# gcloud config). Honors an explicit CLOUDSDK_ACTIVE_CONFIG_NAME override when passed from envFile.
gcloud_dir_project() {
    local cfg_dir=$1 active_cfg=${2:-} cfg_file p=""
    [[ -d "$cfg_dir" ]] || return 0
    if [[ -z "$active_cfg" && -r "$cfg_dir/active_config" ]]; then
        IFS= read -r active_cfg <"$cfg_dir/active_config" || active_cfg="default"
    fi
    active_cfg=${active_cfg//$'\r'/}
    [[ -n "$active_cfg" ]] || active_cfg="default"
    cfg_file="$cfg_dir/configurations/config_$active_cfg"
    if [[ -r "$cfg_file" ]]; then
        p=$(awk '
            /^[[:space:]]*\[/ { in_core = ($0 ~ /^[[:space:]]*\[core\][[:space:]]*$/) ; next }
            in_core && /^[[:space:]]*project[[:space:]]*=/ {
                sub(/^[^=]*=[[:space:]]*/, ""); sub(/[[:space:]]*$/, ""); print; exit
            }
        ' "$cfg_file" 2>/dev/null || true)
        p=${p//$'\r'/}
        if [[ -n "$p" ]]; then printf '%s\n' "$p"; fi
    fi
}

# parse_envfile_gcp <file>: parse Docker --env-file with last-wins semantics, leading whitespace handling, and
# bare-key host pass-through, populating ef_has_gcp, ef_proj_core, ef_proj_google, ef_proj_gcloud, and ef_active_cfg.
ef_has_gcp=0
ef_proj_core=""
ef_proj_google=""
ef_proj_gcloud=""
ef_active_cfg=""
parse_envfile_gcp() {
    local ef=$1 line k v
    ef_has_gcp=0
    ef_proj_core=""
    ef_proj_google=""
    ef_proj_gcloud=""
    ef_active_cfg=""
    [[ -r "$ef" ]] || return 0
    while IFS= read -r line || [[ -n "$line" ]]; do
        line=${line//$'\r'/}
        line=${line#"${line%%[![:space:]]*}"}
        case "$line" in "" | \#*) continue ;; esac
        if [[ "$line" == *=* ]]; then
            k=${line%%=*}
            v=${line#*=}
            k=${k%"${k##*[![:space:]]}"}
            if [[ "$v" == \"*\" && ${#v} -ge 2 ]]; then
                v=${v#\"}; v=${v%\"}
            elif [[ "$v" == \'*\' && ${#v} -ge 2 ]]; then
                v=${v#\'}; v=${v%\'}
            fi
        else
            k=${line%"${line##*[![:space:]]}"}
            v=""
            case "$k" in
                CLOUDSDK_CORE_PROJECT | GOOGLE_CLOUD_PROJECT | GCLOUD_PROJECT | CLOUDSDK_ACTIVE_CONFIG_NAME | GOOGLE_APPLICATION_CREDENTIALS | CLOUDSDK_*)
                    if [[ "$k" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
                        v=${!k:-}
                    fi
                    ;;
            esac
        fi
        case "$k" in
            GOOGLE_APPLICATION_CREDENTIALS | CLOUDSDK_* | GOOGLE_CLOUD_PROJECT | GCLOUD_PROJECT)
                ef_has_gcp=1
                ;;
        esac
        case "$k" in
            CLOUDSDK_CORE_PROJECT) ef_proj_core=$v ;;
            GOOGLE_CLOUD_PROJECT) ef_proj_google=$v ;;
            GCLOUD_PROJECT) ef_proj_gcloud=$v ;;
            CLOUDSDK_ACTIVE_CONFIG_NAME) ef_active_cfg=$v ;;
        esac
    done <"$ef"
}

# envfile_has_gcp_vars <file>: return 0 if envFile sets or forwards any GCP credential or project variable.
envfile_has_gcp_vars() {
    parse_envfile_gcp "$1"
    [[ "$ef_has_gcp" == 1 ]]
}

# check_envfile_path <top> <rel>: refuse symlinks anywhere along <rel> under <top> and verify canonical parent dir
# stays within canonical <top>.
check_envfile_path() {
    local top=$1 rel=$2 cur=$1 seg="" top_real="" parent_real=""
    local IFS='/'
    for seg in $rel; do
        cur="$cur/$seg"
        [[ ! -L "$cur" ]] || die "container.envFile '$rel' (or a parent directory) is a symbolic link; refusing to read it"
    done
    top_real=$(cd -- "$top" 2>/dev/null && pwd -P) || die "could not canonicalize repository root '$top'"
    if [[ -d "$(dirname -- "$top/$rel")" ]]; then
        parent_real=$(cd -- "$(dirname -- "$top/$rel")" 2>/dev/null && pwd -P) ||
            die "could not canonicalize parent directory of container.envFile '$rel'"
        if [[ "$parent_real" != "$top_real" && "$parent_real" != "$top_real/"* ]]; then
            die "container.envFile '$rel' resolves outside repository root; refusing to read it"
        fi
    fi
}

# gcp_json_project_id <file>: succeed (exit 0) when <file> is a GCP credential JSON key (service_account,
# authorized_user, external_account, impersonated_service_account, or private_key+client_email) and print its
# project_id / quota_project_id (empty if absent). Return 1 when <file> is not a GCP credential JSON.
gcp_json_project_id() {
    local f=$1 out=""
    [[ -f "$f" && -r "$f" ]] || return 1
    command -v jq >/dev/null 2>&1 || return 1
    out=$(jq -r '
        if type == "object" and (
            .type == "service_account" or
            .type == "authorized_user" or
            .type == "external_account" or
            .type == "impersonated_service_account" or
            ((.private_key | type) == "string" and (.client_email | type) == "string")
        ) then
            "GCP:" + ((.project_id // .quota_project_id // "") | tostring)
        else
            empty
        end
    ' "$f" 2>/dev/null) || return 1
    [[ "$out" == GCP:* ]] || return 1
    printf '%s\n' "${out#GCP:}"
    return 0
}

# mount_inspect_gcp <source-raw> <target> <src-expanded>: classify whether a container.mounts entry exposes GCP
# config or credential files (sets mnt_is_gcp=1, mnt_gcloud_dir, mnt_sa_projects).
mnt_is_gcp=0
mnt_gcloud_dir=""
mnt_sa_projects=""
mount_inspect_gcp() {
    local source=$1 target=$2 src_exp=$3 jf="" pid=""
    mnt_is_gcp=0
    mnt_gcloud_dir=""
    mnt_sa_projects=""
    case "$source:$target" in
        *gcloud*)
            mnt_is_gcp=1
            mnt_gcloud_dir=$src_exp
            ;;
    esac
    if [[ -d "$src_exp/gcloud" ]]; then
        mnt_is_gcp=1
        [[ -n "$mnt_gcloud_dir" ]] || mnt_gcloud_dir="$src_exp/gcloud"
    elif [[ -f "$src_exp/application_default_credentials.json" || -f "$src_exp/credentials.db" || -d "$src_exp/legacy_credentials" ]]; then
        mnt_is_gcp=1
        [[ -n "$mnt_gcloud_dir" ]] || mnt_gcloud_dir=$src_exp
    fi
    if [[ -f "$src_exp" ]]; then
        if pid=$(gcp_json_project_id "$src_exp"); then
            mnt_is_gcp=1
            [[ -z "$pid" ]] || mnt_sa_projects="${mnt_sa_projects:+$mnt_sa_projects$'\n'}$pid"
        fi
    elif [[ -d "$src_exp" ]]; then
        while IFS= read -r jf; do
            [[ -n "$jf" ]] || continue
            if pid=$(gcp_json_project_id "$jf"); then
                mnt_is_gcp=1
                [[ -z "$pid" ]] || mnt_sa_projects="${mnt_sa_projects:+$mnt_sa_projects$'\n'}$pid"
            fi
        done < <(find "$src_exp" -maxdepth 2 -type f -name '*.json' 2>/dev/null)
    fi
}

# gcp_project_in_allowlist <project> <cfg-json>: return 0 when <project> appears in cloud.gcp.allowedProjects.
gcp_project_in_allowlist() {
    local want=$1 cfg_json=$2 p
    while IFS= read -r p; do
        [[ "$p" != "$want" ]] || return 0
    done < <(printf '%s\n' "$cfg_json" | jq -r '.cloud.gcp.allowedProjects[]' 2>/dev/null)
    return 1
}

# check_host_gcp_guard <cfg-json> <gcloud-dir> <env-file> [<sa-projects>]: fail closed when mounting GCP credentials
# or injecting GCP env vars and any active or credential-embedded project is not in cloud.gcp.allowedProjects.
check_host_gcp_guard() {
    local cfg_json=$1 gdir=${2:-} efile=${3:-} sa_projects=${4:-} count=0 allowed_list="" p found_any=0 gproj=""
    count=$(printf '%s\n' "$cfg_json" | jq -r 'if (.cloud.gcp.allowedProjects | type) == "array" then (.cloud.gcp.allowedProjects | length) else 0 end' 2>/dev/null) || count=0
    if [[ "$count" == 0 ]]; then
        die "refusing to mount GCP credentials: cloud.gcp.allowedProjects is not configured in base-branch .codeo/config.json (fail closed)"
    fi
    while IFS= read -r p; do
        [[ "$p" =~ ^[a-z][a-z0-9-]{4,28}[a-z0-9]$ ]] || die "cloud.gcp.allowedProjects has invalid project ID '$p'"
        allowed_list="${allowed_list:+$allowed_list, }$p"
    done < <(printf '%s\n' "$cfg_json" | jq -r '.cloud.gcp.allowedProjects[]' 2>/dev/null)
    ef_has_gcp=0 ef_proj_core="" ef_proj_google="" ef_proj_gcloud="" ef_active_cfg=""
    if [[ -n "$efile" ]]; then
        parse_envfile_gcp "$efile"
    fi
    # Every non-empty project variable in envFile (last-wins) must be allowed.
    for p in "$ef_proj_core" "$ef_proj_google" "$ef_proj_gcloud"; do
        [[ -n "$p" ]] || continue
        found_any=1
        gcp_project_in_allowlist "$p" "$cfg_json" ||
            die "refusing to mount GCP credentials: active GCP project '$p' is not in cloud.gcp.allowedProjects ($allowed_list)"
    done
    # Every project_id embedded in mounted GCP service-account / ADC JSON files must be allowed.
    if [[ -n "$sa_projects" ]]; then
        while IFS= read -r p; do
            [[ -n "$p" ]] || continue
            found_any=1
            gcp_project_in_allowlist "$p" "$cfg_json" ||
                die "refusing to mount GCP credentials: service-account JSON project '$p' is not in cloud.gcp.allowedProjects ($allowed_list)"
        done <<<"$sa_projects"
    fi
    # Check active gcloud directory config (honoring CLOUDSDK_ACTIVE_CONFIG_NAME from envFile when present).
    if [[ -n "$gdir" ]]; then
        gproj=$(gcloud_dir_project "$gdir" "$ef_active_cfg")
        if [[ -n "$gproj" ]]; then
            # When envFile did not override the active project (or set CLOUDSDK_ACTIVE_CONFIG_NAME), gcloud dir decides it.
            if [[ -z "$ef_proj_core" && -z "$ef_proj_google" && -z "$ef_proj_gcloud" ]] || [[ -n "$ef_active_cfg" ]]; then
                found_any=1
                gcp_project_in_allowlist "$gproj" "$cfg_json" ||
                    die "refusing to mount GCP credentials: active GCP project '$gproj' is not in cloud.gcp.allowedProjects ($allowed_list)"
            fi
        fi
    fi
    if [[ "$found_any" != 1 ]]; then
        die "refusing to mount GCP credentials: active GCP project in mounted config/envFile is unset; configure an allowed dev project ($allowed_list)"
    fi
}

# privileged_opt_in_explicit <repo-id> <key>: return 0 ONLY when privileged.json explicitly sets .[$r][$key] == true
# (never satisfied by --allow-privileged or .[$r] == true alone). Validates symlink/permissions identically.
privileged_opt_in_explicit() {
    local rid=$1 kind=$2 pf="" pdir="" fmode="" dmode=""
    pf=$(privileged_file 2>/dev/null) || return 1
    pdir=${pf%/*}
    [[ "$pdir" != "$pf" ]] || pdir=.
    if [[ -L "$pf" || -L "$pdir" ]]; then
        die "privileged opt-in path $pf (or its directory) is a symbolic link; refusing to trust it"
    fi
    [[ -f "$pf" && -r "$pf" ]] || return 1
    command -v jq >/dev/null 2>&1 || return 1
    fmode=$(ls -ld "$pf" 2>/dev/null | awk '{ print $1 }') || fmode=""
    dmode=$(ls -ld "$pdir" 2>/dev/null | awk '{ print $1 }') || dmode=""
    if [[ "${#fmode}" -lt 10 || "${fmode:4:6}" != "------" ]]; then
        die "privileged opt-in file $pf has unsafe permissions ($fmode); run chmod 600 $pf"
    fi
    if [[ "${#dmode}" -lt 10 || "${dmode:5:1}" == w || "${dmode:8:1}" == w ]]; then
        die "privileged opt-in directory $pdir is group- or world-writable ($dmode); run chmod 700 $pdir"
    fi
    jq -e 'type == "object"' "$pf" >/dev/null 2>&1 || die "privileged opt-in file $pf is invalid JSON"
    jq -e --arg r "$rid" --arg k "$kind" '(.[$r] | type) == "object" and .[$r][$k] == true' "$pf" >/dev/null 2>&1
}

# validate_compose_yaml: scan Compose YAML on stdin with POSIX awk and print a comma-separated list of dangerous
# directives (privileged, network_mode/pid/ipc host or container:*, cap_add, devices, host bind mounts / type: bind);
# prints nothing when safe.
validate_compose_yaml() {
    awk '
        function ltrim(s) { sub(/^[[:space:]]+/, "", s); return s }
        function rtrim(s) { sub(/[[:space:]]+$/, "", s); return s }
        function trim(s)  { return rtrim(ltrim(s)) }
        function unquote(s) {
            s = trim(s)
            if (length(s) >= 2 && ((substr(s, 1, 1) == "\"" && substr(s, length(s), 1) == "\"") || (substr(s, 1, 1) == "\x27" && substr(s, length(s), 1) == "\x27"))) {
                s = substr(s, 2, length(s) - 2)
            }
            return trim(s)
        }
        function strip_comment(line,    i, ch, inq, q) {
            inq = 0; q = ""
            for (i = 1; i <= length(line); i++) {
                ch = substr(line, i, 1)
                if (inq) {
                    if (ch == "\\" && q == "\"") { i++; continue }
                    if (ch == q) { inq = 0; q = "" }
                } else {
                    if (ch == "\"" || ch == "\x27") { inq = 1; q = ch }
                    else if (ch == "#" && (i == 1 || substr(line, i - 1, 1) ~ /[[:space:]]/)) {
                        return substr(line, 1, i - 1)
                    }
                }
            }
            return line
        }
        function add_reason(r) {
            if (!(r in seen)) {
                seen[r] = 1
                reasons = (reasons == "" ? r : reasons ", " r)
            }
        }
        function check_vol_short(spec,    s, col, src) {
            s = unquote(spec)
            if (s == "") return
            col = index(s, ":")
            if (col == 0) return
            src = substr(s, 1, col - 1)
            if (src !~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/) {
                add_reason("host bind mount (" src ")")
            }
        }
        function check_kv(k, v, in_vol,    kl, vl, uv, inner, n, arr, j) {
            kl = tolower(unquote(k))
            uv = unquote(v)
            vl = tolower(uv)
            if (kl == "privileged") {
                if (vl != "" && vl != "false" && vl != "no" && vl != "off" && vl != "0" && vl != "null" && vl != "~") {
                    add_reason("privileged: " uv)
                }
            } else if (kl == "network_mode" || kl == "pid" || kl == "ipc") {
                if (vl == "host" || vl ~ /^container:/ || vl ~ /\$/) {
                    add_reason(kl ": " uv)
                }
            } else if (kl == "cap_add") {
                if (vl != "[]" && vl != "null" && vl != "~") {
                    add_reason("cap_add")
                }
            } else if (kl == "devices") {
                if (vl != "[]" && vl != "null" && vl != "~") {
                    add_reason("devices")
                }
            } else if (kl == "type" && vl == "bind") {
                add_reason("type: bind")
            } else if (kl == "bind" && in_vol) {
                add_reason("volumes.bind")
            } else if (kl == "source" && in_vol) {
                if (uv != "" && uv !~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/) {
                    add_reason("host bind mount (" uv ")")
                }
            } else if (kl == "volumes") {
                inner = trim(v)
                if (substr(inner, 1, 1) == "[") {
                    sub(/^\[/, "", inner)
                    sub(/\][[:space:]]*$/, "", inner)
                    n = split(inner, arr, ",")
                    for (j = 1; j <= n; j++) {
                        check_vol_short(arr[j])
                    }
                }
            }
        }
        function scan_flow(text, in_vol,    s, rest, pos, bpos, seg, n, arr, j, col, fk, fv, fkl) {
            s = text
            # Scan any flow-style volumes: [...] embedded in JSON/flow maps
            rest = s
            while (match(rest, /["\x27]?[Vv][Oo][Ll][Uu][Mm][Ee][Ss]["\x27]?[[:space:]]*:[[:space:]]*\[[^]]*\]/)) {
                seg = substr(rest, RSTART, RLENGTH)
                sub(/^[^[]*/, "", seg)
                check_kv("volumes", seg, 1)
                rest = substr(rest, RSTART + RLENGTH)
            }
            # Flatten braces/brackets so nested JSON-in-YAML key:val pairs are checked
            gsub(/[{}]/, ",", s)
            n = split(s, arr, ",")
            for (j = 1; j <= n; j++) {
                seg = trim(arr[j])
                col = index(seg, ":")
                if (col > 0) {
                    fk = substr(seg, 1, col - 1)
                    fv = substr(seg, col + 1)
                    fkl = tolower(unquote(fk))
                    if (fkl == "privileged" || fkl == "network_mode" || fkl == "pid" || fkl == "ipc" || fkl == "cap_add" || fkl == "devices" || fkl == "type" || fkl == "bind" || fkl == "source") {
                        check_kv(fk, fv, in_vol || (s ~ /["\x27]?[Vv][Oo][Ll][Uu][Mm][Ee][Ss]["\x27]?[[:space:]]*:/))
                    }
                }
            }
        }
        {
            gsub(/\r$/, "")
            line = strip_comment($0)
            s = trim(line)
            if (s == "") next
            # Compute indentation length
            match(line, /^[[:space:]]*/)
            indent = RLENGTH
            if (in_volumes) {
                if (indent < vol_indent) {
                    in_volumes = 0
                } else if (indent == vol_indent && substr(s, 1, 1) != "-") {
                    in_volumes = 0
                }
            }
            if (index(s, "{") > 0) {
                scan_flow(s, in_volumes)
            }
            if (substr(s, 1, 1) == "-" && (length(s) == 1 || substr(s, 2, 1) ~ /[[:space:]]/)) {
                item = trim(substr(s, 2))
                if (item == "") next
                if (item ~ /^["\x27]?[A-Za-z_][A-Za-z0-9_-]*["\x27]?[[:space:]]*:([[:space:]]|$)/) {
                    col = index(item, ":")
                    check_kv(substr(item, 1, col - 1), substr(item, col + 1), in_volumes)
                } else if (in_volumes) {
                    check_vol_short(item)
                }
                next
            }
            col = index(s, ":")
            if (col > 0) {
                k = substr(s, 1, col - 1)
                v = substr(s, col + 1)
                check_kv(k, v, in_volumes)
                if (tolower(unquote(k)) == "volumes" && trim(v) == "") {
                    in_volumes = 1
                    vol_indent = indent
                }
            }
        }
        END {
            if (reasons != "") print reasons
        }
    '
}

# teardown_compose <name>: tear down any Compose sidecar stack for <name> and remove its cached compose file and project dir.
teardown_compose() {
    local name=$1 sdir="" cfile="" pdir="" cid nid
    sdir=$(serve_home 2>/dev/null) || sdir=""
    if [[ -n "$sdir" && -f "$sdir/.compose-$name.yml" ]]; then
        cfile="$sdir/.compose-$name.yml"
    fi
    if [[ -n "$sdir" ]]; then
        pdir="$sdir/.compose-$name.d"
    fi
    if [[ -n "$cfile" ]]; then
        if [[ -n "$pdir" ]]; then
            [[ -d "$pdir" ]] || (umask 077; mkdir -p "$pdir") 2>/dev/null || true
            docker compose -p "$name" -f "$cfile" --project-directory "$pdir" down -v --remove-orphans >/dev/null 2>&1 </dev/null ||
                docker compose -p "$name" down -v --remove-orphans >/dev/null 2>&1 </dev/null || true
        else
            docker compose -p "$name" -f "$cfile" down -v --remove-orphans >/dev/null 2>&1 </dev/null ||
                docker compose -p "$name" down -v --remove-orphans >/dev/null 2>&1 </dev/null || true
        fi
        rm -f "$cfile"
    else
        docker compose -p "$name" down -v --remove-orphans >/dev/null 2>&1 </dev/null || true
    fi
    if [[ -n "$pdir" && -d "$pdir" ]]; then rm -rf "$pdir"; fi
    while IFS= read -r cid; do
        [[ -n "$cid" ]] || continue
        docker rm -f "$cid" >/dev/null 2>&1 </dev/null || true
    done < <(docker ps -aq --filter "label=com.docker.compose.project=$name" 2>/dev/null </dev/null || true)
    while IFS= read -r nid; do
        [[ -n "$nid" ]] || continue
        docker network rm "$nid" >/dev/null 2>&1 </dev/null || true
    done < <(docker network ls -q --filter "label=com.docker.compose.project=$name" 2>/dev/null </dev/null || true)
}

# cleanup_started_compose: tear down Compose sidecars started in this run (idempotent). When a new issue container
# was created in this run, remove it first so it releases the Compose network endpoint before `compose down`.
cleanup_started_compose() {
    if [[ "$cont_compose_started" == 1 && -n "$cont_compose_name" ]]; then
        if [[ "$created_now" == 1 ]]; then
            docker rm -f "$cont_compose_name" >/dev/null 2>&1 || true
            created_now=0
        fi
        teardown_compose "$cont_compose_name"
        cont_compose_started=0
        cont_compose_name=""
    fi
}

# Runtime container config state populated by prepare_container_config and applied by apply_container_runtime.
allow_privileged=0
allow_branch_container=0
cont_memory=4g
cont_has_cfg=0
cont_cfg_json=""
cont_compose_file=""
cont_compose_body=""
cont_compose_started=0
cont_compose_name=""
cont_cache_targets=""
cont_extra_n=0

# prepare_container_config: read and validate container.* from committed base-branch .codeo/config.json with zero
# side effects. Refuses invalid config or unapproved privileged options before any container or volume is touched.
prepare_container_config() {
    cont_memory=4g
    cont_has_cfg=0
    cont_cfg_json=""
    cont_compose_file=""
    cont_compose_body=""
    cont_compose_started=0
    cont_compose_name=""
    cont_cache_targets=""
    cont_extra_n=0
    unset cont_extra
    local cfg_json="" rid pf="" missing_priv="" v t item name target source ro has_gcloud=0
    local gcloud_src="" gcp_sa_projects="" envfile_abs="" top="" seen_caches=" " src_exp=""
    cfg_json=$(base_file_read .codeo/config.json 2>/dev/null) || return 0
    # Existing repositories without a "container" section stay byte-for-byte identical to v1.8.0 (no jq required).
    [[ "$cfg_json" == *'"container"'* ]] || return 0
    command -v jq >/dev/null 2>&1 || die "jq is required on the host when .codeo/config.json configures container.*"
    printf '%s\n' "$cfg_json" | jq -e 'has("container") and .container != null' >/dev/null 2>&1 || return 0
    t=$(printf '%s\n' "$cfg_json" | jq -r '.container | type')
    [[ "$t" == object ]] || die "base-branch .codeo/config.json: container must be a JSON object"
    cont_has_cfg=1
    cont_cfg_json=$cfg_json
    rid=$(repo_id)

    # Validate memory, cpus, shmSize
    t=$(printf '%s\n' "$cfg_json" | jq -r 'if .container | has("memory") then (.container.memory | type) else "absent" end')
    if [[ "$t" != absent ]]; then
        v=$(printf '%s\n' "$cfg_json" | jq -r '.container.memory // ""')
        [[ "$t" == string && "$v" =~ ^[1-9][0-9]*[bBkKmMgG]?$ ]] || die "base-branch container.memory '$v' is invalid"
        cont_memory=$v
    fi
    t=$(printf '%s\n' "$cfg_json" | jq -r 'if .container | has("cpus") then (.container.cpus | type) else "absent" end')
    if [[ "$t" != absent ]]; then
        v=$(printf '%s\n' "$cfg_json" | jq -r '.container.cpus | tostring')
        [[ ( "$t" == number || "$t" == string ) && "$v" =~ ^([1-9][0-9]*(\.[0-9]+)?|0\.[0-9]*[1-9][0-9]*)$ ]] ||
            die "base-branch container.cpus '$v' is invalid"
    fi
    t=$(printf '%s\n' "$cfg_json" | jq -r 'if .container | has("shmSize") then (.container.shmSize | type) else "absent" end')
    if [[ "$t" != absent ]]; then
        v=$(printf '%s\n' "$cfg_json" | jq -r '.container.shmSize // ""')
        [[ "$t" == string && "$v" =~ ^[1-9][0-9]*[bBkKmMgG]?$ ]] || die "base-branch container.shmSize '$v' is invalid"
    fi

    # Validate ports (strict IPv4 0..255 / [::1] and port 1..65535 bounds); non-loopback 3-part specs require opt-in.
    t=$(printf '%s\n' "$cfg_json" | jq -r 'if .container | has("ports") then (.container.ports | type) else "absent" end')
    if [[ "$t" != absent ]]; then
        [[ "$t" == array ]] || die "base-branch container.ports must be an array"
        while IFS= read -r item; do
            v=$(printf '%s\n' "$item" | jq -r 'if type == "string" then . else "" end')
            [[ -n "$v" ]] && valid_port_spec "$v" || die "base-branch container.ports entry $item is invalid"
            if port_spec_is_non_loopback "$v"; then
                privileged_opt_in "$rid" ports "$v" || missing_priv="${missing_priv:+$missing_priv, }ports($v)"
            fi
        done < <(printf '%s\n' "$cfg_json" | jq -c '.container.ports[]')
    fi

    # Validate envFile (must be safe repo-relative, non-symlink in any component, canonical parent inside repo, untracked when present)
    t=$(printf '%s\n' "$cfg_json" | jq -r 'if .container | has("envFile") then (.container.envFile | type) else "absent" end')
    if [[ "$t" != absent ]]; then
        v=$(printf '%s\n' "$cfg_json" | jq -r '.container.envFile // ""')
        [[ "$t" == string ]] && valid_rel_file "$v" || die "base-branch container.envFile '$v' is invalid"
        top=$(base_checkout_dir 2>/dev/null) || top=""
        if [[ -n "$top" ]]; then
            check_envfile_path "$top" "$v"
            if [[ -e "$top/$v" || -L "$top/$v" ]]; then
                if git -C "$top" ls-files --error-unmatch -- "$v" >/dev/null 2>&1; then
                    die "container.envFile '$v' is tracked by git; envFile must be a local gitignored file"
                fi
                if [[ -f "$top/$v" && -r "$top/$v" ]]; then
                    envfile_abs="$top/$v"
                    if envfile_has_gcp_vars "$envfile_abs"; then
                        has_gcloud=1
                    fi
                fi
            fi
        fi
    fi

    # Validate cacheVolumes (no duplicate names, no // or /workspaces bypass)
    t=$(printf '%s\n' "$cfg_json" | jq -r 'if .container | has("cacheVolumes") then (.container.cacheVolumes | type) else "absent" end')
    if [[ "$t" != absent ]]; then
        [[ "$t" == array ]] || die "base-branch container.cacheVolumes must be an array"
        while IFS= read -r item; do
            [[ "$(printf '%s\n' "$item" | jq -r 'type')" == object ]] || die "base-branch container.cacheVolumes entries must be objects"
            name=$(printf '%s\n' "$item" | jq -r 'if (.name | type) == "string" then .name else "" end')
            target=$(printf '%s\n' "$item" | jq -r 'if (.target | type) == "string" then .target else "" end')
            [[ "$name" =~ ^[a-z][a-z0-9-]{0,30}$ ]] || die "base-branch container.cacheVolumes name '$name' is invalid"
            [[ "$seen_caches" != *" $name "* ]] || die "base-branch container.cacheVolumes has duplicate name '$name'"
            seen_caches="$seen_caches$name "
            [[ -n "$target" && "$target" != / && "$target" != /workspaces && "$target" != /workspaces/* && "$target" != *..* && "$target" != *:* && "$target" =~ ^/[A-Za-z0-9._@+-]+(/[A-Za-z0-9._@+-]+)*$ ]] ||
                die "base-branch container.cacheVolumes target '$target' is invalid"
        done < <(printf '%s\n' "$cfg_json" | jq -c '.container.cacheVolumes[]')
    fi

    # Validate privileged options & enforce per-host opt-in
    t=$(printf '%s\n' "$cfg_json" | jq -r 'if .container | has("dockerSocket") then (.container.dockerSocket | type) else "absent" end')
    if [[ "$t" != absent ]]; then
        [[ "$t" == boolean ]] || die "base-branch container.dockerSocket must be a boolean"
        if [[ "$(printf '%s\n' "$cfg_json" | jq -r '.container.dockerSocket')" == true ]]; then
            privileged_opt_in "$rid" dockerSocket || missing_priv="${missing_priv:+$missing_priv, }dockerSocket"
        fi
    fi

    t=$(printf '%s\n' "$cfg_json" | jq -r 'if .container | has("devices") then (.container.devices | type) else "absent" end')
    if [[ "$t" != absent ]]; then
        [[ "$t" == array ]] || die "base-branch container.devices must be an array"
        while IFS= read -r item; do
            v=$(printf '%s\n' "$item" | jq -r 'if type == "string" then . else "" end')
            [[ -n "$v" && "$v" != *..* && "$v" =~ ^/dev/[A-Za-z0-9._/-]+(:/dev/[A-Za-z0-9._/-]+(:[rwm]{1,3})?)?$ ]] ||
                die "base-branch container.devices entry $item is invalid"
            privileged_opt_in "$rid" devices "$v" || missing_priv="${missing_priv:+$missing_priv, }devices($v)"
        done < <(printf '%s\n' "$cfg_json" | jq -c '.container.devices[]')
    fi

    t=$(printf '%s\n' "$cfg_json" | jq -r 'if .container | has("mounts") then (.container.mounts | type) else "absent" end')
    if [[ "$t" != absent ]]; then
        [[ "$t" == array ]] || die "base-branch container.mounts must be an array"
        while IFS= read -r item; do
            [[ "$(printf '%s\n' "$item" | jq -r 'type')" == object ]] || die "base-branch container.mounts entries must be objects"
            source=$(printf '%s\n' "$item" | jq -r 'if (.source | type) == "string" then .source else "" end')
            target=$(printf '%s\n' "$item" | jq -r 'if (.target | type) == "string" then .target else "" end')
            ro=$(printf '%s\n' "$item" | jq -r 'if has("readonly") then (.readonly | type) else "absent" end')
            [[ -n "$source" && ( "$source" == \~/* || "$source" == /* ) && "$source" != / && "$source" != *..* && "$source" != *:* && "$source" =~ ^[~]?/[A-Za-z0-9._@+-]+(/[A-Za-z0-9._@+-]+)*$ ]] ||
                die "base-branch container.mounts source '$source' is invalid"
            [[ -n "$target" && "$target" != / && "$target" != /workspaces && "$target" != /workspaces/* && "$target" != *..* && "$target" != *:* && "$target" =~ ^/[A-Za-z0-9._@+-]+(/[A-Za-z0-9._@+-]+)*$ ]] ||
                die "base-branch container.mounts target '$target' is invalid"
            [[ "$ro" == absent || "$ro" == boolean ]] || die "base-branch container.mounts readonly must be a boolean"
            privileged_opt_in "$rid" mounts "$source" || missing_priv="${missing_priv:+$missing_priv, }mounts($source)"
            src_exp=$source
            case "$src_exp" in
                \~/*) [[ -n "${HOME:-}" ]] && src_exp="$HOME/${src_exp#\~/}" ;;
            esac
            mount_inspect_gcp "$source" "$target" "$src_exp"
            if [[ "$mnt_is_gcp" == 1 ]]; then
                has_gcloud=1
                if [[ -n "$mnt_gcloud_dir" && -z "$gcloud_src" ]]; then gcloud_src=$mnt_gcloud_dir; fi
                if [[ -n "$mnt_sa_projects" ]]; then
                    gcp_sa_projects="${gcp_sa_projects:+$gcp_sa_projects$'\n'}$mnt_sa_projects"
                fi
            fi
        done < <(printf '%s\n' "$cfg_json" | jq -c '.container.mounts[]')
    fi

    # Validate composeFile path and require privileged opt-in before inspecting YAML.
    local compose_bad=""
    t=$(printf '%s\n' "$cfg_json" | jq -r 'if .container | has("composeFile") then (.container.composeFile | type) else "absent" end')
    if [[ "$t" != absent ]]; then
        v=$(printf '%s\n' "$cfg_json" | jq -r '.container.composeFile // ""')
        [[ "$t" == string ]] && valid_rel_file "$v" || die "base-branch container.composeFile '$v' is invalid"
        cont_compose_file=$v
        privileged_opt_in "$rid" composeFile "$v" || missing_priv="${missing_priv:+$missing_priv, }composeFile($v)"
    fi

    if [[ -n "$missing_priv" ]]; then
        pf=$(privileged_file 2>/dev/null) || pf='$HOME/.config/codeo/privileged.json'
        die "base-branch .codeo/config.json requests privileged container option(s) ($missing_priv) for $rid that are not opted in on this host; pass --allow-privileged for one run, or add {\"$rid\": true} to $pf (mode 0600)"
    fi

    if [[ "$has_gcloud" == 1 ]]; then
        check_host_gcp_guard "$cfg_json" "$gcloud_src" "$envfile_abs" "$gcp_sa_projects"
    fi

    # Pre-read committed base-branch composeFile and inspect YAML for dangerous directives.
    if [[ -n "$cont_compose_file" ]]; then
        cont_compose_body=$(base_file_read "$cont_compose_file" 2>/dev/null) ||
            die "base-branch container.composeFile '$cont_compose_file' could not be read from committed $base_ref"
        compose_bad=$(validate_compose_yaml <<<"$cont_compose_body")
        if [[ -n "$compose_bad" ]]; then
            if ! privileged_opt_in_explicit "$rid" composePrivileged; then
                pf=$(privileged_file 2>/dev/null) || pf='$HOME/.config/codeo/privileged.json'
                die "base-branch container.composeFile '$cont_compose_file' contains restricted directive(s) ($compose_bad); refused unless {\"$rid\": {\"composePrivileged\": true}} is explicitly set in $pf (mode 0600)"
            fi
        fi
    fi
}

# apply_container_runtime <name> <slug> <owner>: create shared cache volumes, bring up per-issue Compose sidecars
# (if configured), and append validated docker run arguments into cont_extra[].
apply_container_runtime() {
    local name=$1 slug=$2 owner=$3 v item cname target source ro sock gid top="" sdir="" cfile="" cvol="" cv_owner="" cv_repo=""
    [[ "$cont_has_cfg" == 1 ]] || return 0

    v=$(printf '%s\n' "$cont_cfg_json" | jq -r '.container.cpus // empty')
    if [[ -n "$v" ]]; then
        cont_extra[cont_extra_n++]="--cpus=$v"
    fi
    v=$(printf '%s\n' "$cont_cfg_json" | jq -r '.container.shmSize // empty')
    if [[ -n "$v" ]]; then
        cont_extra[cont_extra_n++]="--shm-size=$v"
    fi

    # Port publishing: bind bare container ports to ephemeral localhost ports so concurrent issues do not collide.
    while IFS= read -r v; do
        [[ -n "$v" ]] || continue
        cont_extra[cont_extra_n++]=-p
        case "$v" in
            *:*:*) cont_extra[cont_extra_n++]="$v" ;;
            *:*) cont_extra[cont_extra_n++]="127.0.0.1:$v" ;;
            *) cont_extra[cont_extra_n++]="127.0.0.1::$v" ;;
        esac
    done < <(printf '%s\n' "$cont_cfg_json" | jq -r '(.container.ports // [])[]')

    # Local gitignored envFile (resolved from local host checkout when present; non-symlink and untracked verified above).
    v=$(printf '%s\n' "$cont_cfg_json" | jq -r '.container.envFile // empty')
    if [[ -n "$v" ]]; then
        top=$(base_checkout_dir 2>/dev/null) || top=""
        if [[ -n "$top" ]]; then
            check_envfile_path "$top" "$v"
        fi
        if [[ -n "$top" && -f "$top/$v" && ! -L "$top/$v" && -r "$top/$v" ]]; then
            cont_extra[cont_extra_n++]=--env-file
            cont_extra[cont_extra_n++]="$top/$v"
        else
            echo "codeo-container: note: container.envFile '$v' not found in local checkout; skipped" >&2
        fi
    fi

    # Shared owner-scoped dependency cache volumes across issue containers of this project (verify labels on reuse).
    while IFS= read -r item; do
        cname=$(printf '%s\n' "$item" | jq -r '.name')
        target=$(printf '%s\n' "$item" | jq -r '.target')
        cvol="$proj_codename-cache-$cname-$slug"
        if docker volume inspect "$cvol" >/dev/null 2>&1; then
            cv_owner=$(volume_label "$cvol" codeo.owner) || die "could not read the labels of cache volume $cvol; not reused"
            cv_repo=$(volume_label "$cvol" codeo.repo) || die "could not read the labels of cache volume $cvol; not reused"
            [[ -n "$cv_owner" ]] || die "cache volume $cvol has no owner record; not reused: docker volume rm $cvol once nothing in it is needed"
            if ! owner_matches "$cv_owner" "$owner" || [[ "$cv_repo" != "$(repo_id)" ]]; then
                die "cache volume $cvol belongs to $cv_owner (repo ${cv_repo:-unknown}); not reused"
            fi
        else
            docker_step "could not create cache volume $cvol" volume create \
                --label "codeo.owner=$owner" --label "codeo.repo=$(repo_id)" --label "codeo.kind=cache" "$cvol" >/dev/null
        fi
        cont_extra[cont_extra_n++]=-v
        cont_extra[cont_extra_n++]="$cvol:$target"
        cont_cache_targets="${cont_cache_targets:+$cont_cache_targets }$target"
    done < <(printf '%s\n' "$cont_cfg_json" | jq -c '(.container.cacheVolumes // [])[]')

    # Privileged: dockerSocket
    if [[ "$(printf '%s\n' "$cont_cfg_json" | jq -r '.container.dockerSocket // false')" == true ]]; then
        sock=/var/run/docker.sock
        case "${DOCKER_HOST:-}" in
            unix://*) sock=${DOCKER_HOST#unix://} ;;
        esac
        cont_extra[cont_extra_n++]=-v
        cont_extra[cont_extra_n++]="$sock:/var/run/docker.sock"
        if [[ -e "$sock" ]]; then
            gid=$(ls -ndL "$sock" 2>/dev/null | awk '{print $4}') || gid=""
            if [[ "$gid" =~ ^[0-9]+$ ]]; then
                cont_extra[cont_extra_n++]=--group-add
                cont_extra[cont_extra_n++]="$gid"
            fi
        fi
    fi

    # Privileged: devices
    while IFS= read -r v; do
        [[ -n "$v" ]] || continue
        cont_extra[cont_extra_n++]=--device
        cont_extra[cont_extra_n++]="$v"
    done < <(printf '%s\n' "$cont_cfg_json" | jq -r '(.container.devices // [])[]')

    # Privileged: host mounts (GCP credential/config mounts default to readonly: true when readonly is omitted)
    local source_raw ro_type
    while IFS= read -r item; do
        source_raw=$(printf '%s\n' "$item" | jq -r '.source')
        source=$source_raw
        target=$(printf '%s\n' "$item" | jq -r '.target')
        ro_type=$(printf '%s\n' "$item" | jq -r 'if has("readonly") then (.readonly | type) else "absent" end')
        case "$source" in
            \~/*)
                [[ -n "${HOME:-}" ]] || die "HOME must be set to expand mount source '$source'"
                source="$HOME/${source#\~/}"
                ;;
        esac
        if [[ ! -e "$source" ]]; then
            echo "codeo-container: note: host mount source '$source' does not exist; skipped" >&2
            continue
        fi
        if [[ "$ro_type" == boolean ]]; then
            ro=$(printf '%s\n' "$item" | jq -r '.readonly')
        else
            mount_inspect_gcp "$source_raw" "$target" "$source"
            if [[ "$mnt_is_gcp" == 1 ]]; then
                ro=true
            else
                ro=false
            fi
        fi
        cont_extra[cont_extra_n++]=-v
        if [[ "$ro" == true ]]; then
            cont_extra[cont_extra_n++]="$source:$target:ro"
        else
            cont_extra[cont_extra_n++]="$source:$target"
        fi
    done < <(printf '%s\n' "$cont_cfg_json" | jq -c '(.container.mounts // [])[]')

    # Per-issue Docker Compose sidecars from committed base-branch composeFile, cached under serve_home (never repo)
    # and launched with an isolated empty --project-directory (never serve_home).
    if [[ -n "$cont_compose_file" ]]; then
        local pdir=""
        sdir=$(serve_home 2>/dev/null) || sdir=$script_dir
        (umask 077; mkdir -p "$sdir") 2>/dev/null || die "could not create $sdir for sidecar compose state"
        cfile="$sdir/.compose-$name.yml"
        pdir="$sdir/.compose-$name.d"
        rm -rf "$pdir" 2>/dev/null || true
        (umask 077; mkdir -p "$pdir") || die "could not create $pdir for sidecar compose project directory"
        (umask 077; printf '%s\n' "$cont_compose_body" >"$cfile") || die "could not write $cfile"
        cap_step_start "starting sidecar services..."
        if ! { docker compose -p "$name" -f "$cfile" --project-directory "$pdir" up -d --remove-orphans 2>&1 1>&3 | cap_sink; } 3>&1; then
            cap_step_settle fail
            teardown_compose "$name"
            die "could not start Compose sidecars ($cont_compose_file) for $name"
        fi
        cap_step_settle pass
        cont_compose_started=1
        cont_compose_name=$name
        cont_extra[cont_extra_n++]=--network
        cont_extra[cont_extra_n++]="${name}_default"
        cont_extra[cont_extra_n++]=--label
        cont_extra[cont_extra_n++]="codeo.compose.project=$name"
    fi
}

# ensure_container <name> <suffix> <ref> <rebuild:0|1> <fresh_only:0|1> <yes:0|1> <state>: leave the container <name>
# (found by resolve_name for <suffix>, home or an issue number; <state> is what it found) running, creating it
# (and its image) when missing. --rebuild builds the new image and checks the volume first, then removes the old
# container, and the volumes are never removed. With fresh_only
# (issue) a container that exists and is not being rebuilt is refused rather than reused.
ensure_container() {
    local name=$1 suffix=$2 ref=$3 rebuild=$4 fresh_only=$5 yes=${6:-0} state=$7 build_context n="" tracked=0 built=0 label_sha='' label_ref='' rc=0 image_sha image_ref kind=home owner slug sfx reuse image_owner image_repo
    case "$suffix" in [0-9]*) tracked=1; n=$suffix; kind=issue ;; esac
    override_owner=''
    if [[ "$state" != missing ]]; then owner_gate "$name"; fi
    owner=$(owner_raw) || exit 1
    # Credential volumes, cache volumes, and the rebuilt container's ownership ALWAYS belong to the caller — never to
    # an overridden previous owner (preventing credential takeover on rebuild --override).
    slug=$(owner_slug "$owner") || exit 1
    # Before any change: no hash tool refuses here, rather than after the old container is removed.
    sfx=""
    if [[ $kind == home ]]; then sfx=$(serve_suffix "$(serve_home)") || exit 1; fi
    if [[ "$fresh_only" == 1 && "$rebuild" == 0 && "$state" != missing ]]; then
        n=$suffix
        if [[ "$tracked" == 1 ]]; then echo "codeo-container: warning: $name already exists on this host ($state)" >&2; fi
        die "$name already exists: enter it with 'bash codeo-container.sh shell $n', rebuild it with 'bash codeo-container.sh issue $n $ref --rebuild', or remove it (docker rm -f $name; docker volume rm $name, once git status in it shows nothing unpushed) to start from a fresh clone"
    fi
    # Before the first change: an override is on the issue, or nothing is touched.
    if [[ "$tracked" == 1 ]]; then commit_override "$n"; fi
    # Validate base-branch container.* config and host privileged opt-in before building or touching containers.
    if [[ $kind == issue ]]; then
        if [[ "$allow_branch_container" == 0 ]]; then
            case "${CODEO_ALLOW_BRANCH_CONTAINER:-0}" in
                "" | 0) ;;
                *) allow_branch_container=1 ;;
            esac
        fi
        if [[ "$allow_branch_container" == 0 ]] && privileged_opt_in_explicit "$(repo_id)" branchContainer; then
            allow_branch_container=1
        fi
        prepare_container_config
    fi
    # A rebuild replaces a container rather than duplicating one, so only a missing container asks.
    if [[ "$tracked" == 1 && "$state" == missing ]]; then
        track_confirm "$n" "$yes"
    fi
    created_now=0
    if [[ "$rebuild" == 0 ]]; then
        case "$state" in
            running) return 0 ;;
            stopped)
                docker start "$name"
                return 0
                ;;
        esac
    fi
    # An image is reused only when it was built for this owner and repository; one with neither label is rebuilt.
    reuse=0
    if [[ "$rebuild" == 0 ]] && docker image inspect "$proj_codename-dev:$name" >/dev/null 2>&1; then
        image_owner=$(image_label "$proj_codename-dev:$name" codeo.owner)
        image_repo=$(image_label "$proj_codename-dev:$name" codeo.repo)
        if [[ -n "$image_owner" && "$image_repo" == "$(repo_id)" ]] && { owner_is_mine "$image_owner" || [[ -n "$override_owner" && "$image_owner" == "$override_owner" ]]; }; then reuse=1; fi
    fi
    cap_step_tot=2
    if [[ "$reuse" == 0 ]]; then cap_step_tot=$((cap_step_tot + 1)); fi
    if [[ -n "$cont_compose_file" ]]; then cap_step_tot=$((cap_step_tot + 1)); fi
    if [[ "$rebuild" == 0 && "$state" == missing ]]; then cap_step_tot=$((cap_step_tot + 1)); fi
    if [[ "$reuse" == 0 ]]; then
        local build_ref=$ref
        if [[ "$kind" == issue && "$allow_branch_container" == 0 ]]; then
            build_ref=$base_ref
        fi
        choose_context "$build_ref" "$proj_codename-dev:$name" "$kind" "$ref"
        record_of "$build_ref" "$repo_url#$build_ref:.devcontainer"
        cap_step_start "building image..."
        if [[ -n "$label_sha" ]]; then
            { docker build -t "$proj_codename-dev:$name" --label "codeo.dockerfile.sha256=$label_sha" --label "codeo.ref=$label_ref" --label "codeo.owner=$owner" --label "codeo.repo=$(repo_id)" "$build_context" 2>&1 1>&3 | cap_sink; } 3>&1 || rc=$?
        else
            { docker build -t "$proj_codename-dev:$name" --label "codeo.ref=$label_ref" --label "codeo.owner=$owner" --label "codeo.repo=$(repo_id)" "$build_context" 2>&1 1>&3 | cap_sink; } 3>&1 || rc=$?
        fi
        if [[ "$rc" -eq 0 ]]; then add_metadata "$name" "/workspaces/$proj_codename-$suffix"; fi
        if [[ "$rc" -eq 0 && "$kind" == issue && "$allow_branch_container" == 0 && -f "$build_context/scripts/devcontainer-start.sh" ]]; then
            cleanup_staged_scripts
            staged_base_scripts_dir=$(mktemp -d 2>/dev/null) || staged_base_scripts_dir=''
            if [[ -n "$staged_base_scripts_dir" ]]; then
                mkdir -p "$staged_base_scripts_dir/.devcontainer" 2>/dev/null &&
                    cp -R "$build_context/scripts" "$staged_base_scripts_dir/.devcontainer/scripts" 2>/dev/null ||
                    cleanup_staged_scripts
            fi
        fi
        if [[ "$rc" -ne 0 ]]; then
            cap_step_settle fail
            cleanup_export
            exit "$rc"
        fi
        cap_step_settle pass
        cleanup_export
        echo "codeo-container: $(short_record "$label_ref" "${label_sha:-unknown}")" >&2
        built=1
    fi
    image_sha=$(image_label "$proj_codename-dev:$name" codeo.dockerfile.sha256)
    image_ref=$(image_label "$proj_codename-dev:$name" codeo.ref)
    check_volume "$name" "$ref"
    # Last: the old container goes only once the image is built and the volume is known usable.
    if [[ "$rebuild" == 1 && "$state" != missing ]]; then
        docker_step "could not remove the old container $name" rm -f "$name"
        if [[ "$tracked" == 1 ]]; then
            track mark "$n" container "$name" removed
        fi
    fi
    if [[ "$volume_missing" == 1 ]]; then
        docker_step "could not create the volume $name" volume create --label "codeo.owner=$owner" --label "codeo.repo=$(repo_id)" --label "codeo.branch=$ref" "$name" >/dev/null
    fi
    # Indexed assignments, not extra=(...): the bash 3.2 check forbids the array literal.
    local -a extra
    local gh_vol git_vol gemini_vol
    gh_vol="$proj_codename-gh-$slug"
    if [[ $kind == home ]]; then
        local serve_vol
        serve_vol=$(resolve_home_serve_volume "$owner" "$slug" "$sfx" "$proj_codename-dev:$name")
        extra[0]=-v
        extra[1]=$serve_vol:/home/dev/.config/codeo-serve:ro
        extra[2]=--add-host=host.docker.internal:host-gateway
        git_vol="$proj_codename-home-git-$slug"
        gemini_vol="$proj_codename-home-gemini-$slug"
    else
        git_vol="$proj_codename-git-$slug"
        gemini_vol="$proj_codename-gemini-$slug"
        # On rebuild without composeFile, tear down any stale Compose sidecar stack left from a previous config.
        if [[ "$rebuild" == 1 && -z "$cont_compose_file" ]]; then
            local stale_sdir=""
            stale_sdir=$(serve_home 2>/dev/null) || stale_sdir=""
            if [[ -n "$stale_sdir" && -f "$stale_sdir/.compose-$name.yml" ]]; then
                teardown_compose "$name"
            fi
        fi
        apply_container_runtime "$name" "$slug" "$owner"
    fi
    ensure_cred_volume "$gh_vol" "$owner"
    ensure_cred_volume "$git_vol" "$owner"
    ensure_cred_volume "$gemini_vol" "$owner"
    cap_step_start "starting container..."
    local run_rc=0
    { docker run -d --init --name "$name" --hostname "$name" "--memory=$cont_memory" ${extra[@]+"${extra[@]}"} ${cont_extra[@]+"${cont_extra[@]}"} \
        --label "codeo.owner=$owner" --label "codeo.repo=$(repo_id)" --label "codeo.kind=$kind" \
        -v "$name:/workspaces" -v "$gh_vol:/home/dev/.config/gh" -v "$git_vol:/home/dev/.config/git" -v "$gemini_vol:/home/dev/.gemini" \
        -e GIT_CONFIG_GLOBAL=/home/dev/.config/git/config -e CLAUDE_CONFIG_DIR=/workspaces/.claude \
        -e CODEO_CMD_MODE=1 -e "CODEO_IMAGE_DOCKERFILE_SHA256=$image_sha" -e "CODEO_IMAGE_REF=$image_ref" "$proj_codename-dev:$name" sleep infinity 2>&1 1>&3 | cap_sink; } 3>&1 || run_rc=$?
    if [[ "$run_rc" -ne 0 ]]; then
        cap_step_settle fail
        cleanup_started_compose
        exit "$run_rc"
    fi
    cap_step_settle pass
    created_now=1
    created_cleanup_name=$name
    docker_step "could not give dev the ownership of /workspaces and /home/dev/.gemini in $name" \
        exec -u root "$name" chown dev:dev /workspaces /home/dev/.gemini
    if [[ -n "$cont_cache_targets" ]]; then
        # shellcheck disable=SC2086 # validated safe absolute paths without whitespace
        docker_step "could not give dev ownership of cache volumes in $name" \
            exec -u root "$name" chown dev:dev $cont_cache_targets
    fi
    created_cleanup_name=''
    if [[ "$tracked" == 1 ]]; then
        if [[ "$built" == 1 ]]; then track add "$n" image "$proj_codename-dev:$name"; fi
        track add "$n" container "$name"
        track add "$n" volume "$name"
    fi
}

# ensure_clone <name> <folder> <ref> <check_branch:0|1>: in container <name>, clone the repository at <ref> into
# /workspaces/<folder> unless it is there. Sets cloned_now=1 when a fresh clone was made. With check_branch (issue)
# a clone already there must be on <ref>.
cloned_now=0
ensure_clone() {
    local name=$1 folder=$2 ref=$3 check_branch=$4 current line
    cloned_now=0
    gh_token_load || true
    if ! docker exec "$name" test -d "/workspaces/$folder/.git"; then
        if ((cap_step_tot == 0)); then cap_step_tot=2; fi
        cap_step_start "cloning repository..."
        if [[ -z "$gh_tok" ]]; then
            { docker exec "$name" git clone --branch "$ref" "$repo_url" "/workspaces/$folder" 2>&1 1>&3 | cap_sink; } 3>&1 \
                || { cap_step_settle fail; cleanup_started_compose; die "could not clone branch $ref of $(redact_url "$repo_url") into $name"; }
        elif ! docker exec -e GIT_TERMINAL_PROMPT=0 "$name" git clone --branch "$ref" "$repo_url" "/workspaces/$folder" >/dev/null 2>&1 </dev/null; then
            # The container's own credentials could not read the repository: fall back to the host token for
            # this one exec by name (never an argv value), with system and global git config disabled and safe
            # -c overrides so container-controlled config (http.proxy, http.sslVerify, url.*.insteadOf) cannot
            # redirect it; nothing persists in the container.
            set -- -e GH_TOKEN -e GIT_CONFIG_NOSYSTEM=1 -e GIT_CONFIG_GLOBAL=/dev/null
            while IFS= read -r line; do set -- "$@" -e "$line"; done < <(gh_git_env gh 0)
            { GH_TOKEN="$gh_tok" docker exec "$@" "$name" git -c http.proxy= -c http.sslVerify=true -c core.hooksPath=/dev/null -c core.fsmonitor=false clone --branch "$ref" "$repo_url" "/workspaces/$folder" 2>&1 1>&3 | cap_sink; } 3>&1 \
                || { cap_step_settle fail; cleanup_started_compose; die "could not clone branch $ref of $(redact_url "$repo_url") into $name"; }
        fi
        cap_step_settle pass
        cloned_now=1
    elif [[ "$check_branch" == 1 ]]; then
        current=$(docker exec "$name" git -C "/workspaces/$folder" branch --show-current) || current=''
        [[ "$current" == "$ref" ]] && return 0
        if [[ -n "$current" ]]; then current="'$current'"; else current='(no branch)'; fi
        cleanup_started_compose
        die "the clone in $name is on $current, not '$ref': remove it (docker rm -f $name; docker volume rm $name, once git status in it shows nothing unpushed) or give the branch it is on"
    fi
}

# git_is_usable: succeed when git is on PATH and will not open an installer. On a Mac /usr/bin/git is a
# stub that opens the Command Line Tools install dialog, so there git counts only once xcode-select -p succeeds.
git_is_usable() {
    command -v git >/dev/null 2>&1 || return 1
    if [[ "$(uname -s 2>/dev/null || true)" == Darwin ]]; then
        xcode-select -p >/dev/null 2>&1 || return 1
    fi
    return 0
}

# stage_base_scripts <name> <folder>: stage committed origin/$base_ref .devcontainer/scripts/* into root-owned
# read-only /run/codeo-base-scripts inside <name> so untrusted branch edits to devcontainer-start.sh, plugins.sh,
# or gcp-guard.sh do not execute by default.
stage_base_scripts() {
    local name=$1 folder=$2 top=""
    # shellcheck disable=SC2016 # single-quoted command runs inside the container
    local unpack_cmd='rm -rf /run/codeo-base-scripts && mkdir -p /run/codeo-base-scripts && tar -xf - -C /run/codeo-base-scripts && test -f /run/codeo-base-scripts/.devcontainer/scripts/devcontainer-start.sh && chmod -R a+rX,go-w /run/codeo-base-scripts'
    if top=$(base_checkout_dir 2>/dev/null) && git -C "$top" cat-file -e "refs/remotes/origin/$base_ref:.devcontainer/scripts/devcontainer-start.sh" 2>/dev/null; then
        git -C "$top" archive --format=tar "refs/remotes/origin/$base_ref" .devcontainer/scripts 2>/dev/null |
            docker exec -u root -i "$name" bash -euo pipefail -c "$unpack_cmd" >/dev/null 2>&1
        return $?
    fi
    if [[ -d "$script_dir/.lookup.git" ]] && git_is_usable && git --git-dir="$script_dir/.lookup.git" cat-file -e "refs/remotes/origin/$base_ref:.devcontainer/scripts/devcontainer-start.sh" 2>/dev/null; then
        git --git-dir="$script_dir/.lookup.git" archive --format=tar "refs/remotes/origin/$base_ref" .devcontainer/scripts 2>/dev/null |
            docker exec -u root -i "$name" bash -euo pipefail -c "$unpack_cmd" >/dev/null 2>&1
        return $?
    fi
    if [[ -n "$staged_base_scripts_dir" && -f "$staged_base_scripts_dir/.devcontainer/scripts/devcontainer-start.sh" ]] && command -v tar >/dev/null 2>&1; then
        tar -C "$staged_base_scripts_dir" -cf - .devcontainer/scripts 2>/dev/null |
            docker exec -u root -i "$name" bash -euo pipefail -c "$unpack_cmd" >/dev/null 2>&1
        return $?
    fi
    # shellcheck disable=SC2016 # single-quoted command runs inside the container
    docker exec -u root "$name" bash -euo pipefail -c \
        'rm -rf /run/codeo-base-scripts && mkdir -p /run/codeo-base-scripts && git -C "$1" archive --format=tar "refs/remotes/origin/$2" .devcontainer/scripts | tar -xf - -C /run/codeo-base-scripts && test -f /run/codeo-base-scripts/.devcontainer/scripts/devcontainer-start.sh && chmod -R a+rX,go-w /run/codeo-base-scripts' \
        _ "/workspaces/$folder" "$base_ref" >/dev/null 2>&1
}

# run_start <name> <folder> [<kind>]: run the container's start script in its clone, carrying the host's git identity
# (git config --global user.name/user.email when git is usable, else GIT_AUTHOR_NAME/GIT_AUTHOR_EMAIL; each
# key on its own, and a missing value is left out). Only this exec gets it, never docker run.
# For issue containers without --allow-branch-container, stages and runs .devcontainer/scripts/* from committed origin/<base>.
run_start() {
    local name=$1 folder=$2 kind=${3:-home} git_name='' git_email='' start_script=.devcontainer/scripts/devcontainer-start.sh
    if git_is_usable; then
        git_name=$(git config --global user.name 2>/dev/null) || git_name=''
        git_email=$(git config --global user.email 2>/dev/null) || git_email=''
    fi
    : "${git_name:=${GIT_AUTHOR_NAME:-}}"
    : "${git_email:=${GIT_AUTHOR_EMAIL:-}}"
    set -- exec
    if [[ "$kind" == issue && "$allow_branch_container" == 0 ]]; then
        if ! stage_base_scripts "$name" "$folder"; then
            if [[ "$created_now" == 1 ]]; then
                docker rm -f "$name" >/dev/null 2>&1 || true
                created_now=0
                cleanup_started_compose
            else
                docker stop "$name" >/dev/null 2>&1 || true
            fi
            die "could not load .devcontainer/scripts from committed $base_ref; pass --allow-branch-container to run the branch's start scripts"
        fi
        set -- "$@" -e "CODEO_CLONE_DIR=/workspaces/$folder"
        start_script=/run/codeo-base-scripts/.devcontainer/scripts/devcontainer-start.sh
    fi
    if [[ -n "$git_name" ]]; then set -- "$@" -e "GIT_AUTHOR_NAME=$git_name"; fi
    if [[ -n "$git_email" ]]; then set -- "$@" -e "GIT_AUTHOR_EMAIL=$git_email"; fi
    sync_env_args
    set -- "$@" ${sync_env[@]+"${sync_env[@]}"} -w "/workspaces/$folder" "$name" bash "$start_script"
    cap_step_start "configuring container..."
    local start_rc=0
    { docker "$@" 2>&1 1>&3 | cap_sink; } 3>&1 || start_rc=$?
    if [[ "$start_rc" -ne 0 ]]; then
        cap_step_settle fail
        if [[ "$created_now" == 1 ]]; then
            # Fail closed: remove newly created container and tear down sidecars so `codeo shell` cannot bypass refusal.
            docker rm -f "$name" >/dev/null 2>&1 || true
            created_now=0
            cleanup_started_compose
        else
            docker stop "$name" >/dev/null 2>&1 || true
        fi
        exit "$start_rc"
    fi
    cap_step_settle pass
}

# sync_env_args: set the array sync_env to -e CODEO_HOME_SYNC=<v> and -e CODEO_HOME_SYNC_TIMEOUT=<v> for each of the two
# that is set in the host's environment (empty otherwise), for the docker execs that run the container's scripts.
# It adds -e CODEO_HOST_MODE=agy when CODEO_HOST_MODE is agy, or is unset or empty and the first readable saved
# engine file (in CODEO_SERVE_HOME, beside this script, CODEO_HOME or the default home, written by codeo engine) says
# agy; else the engine is claude. PATH is not looked at: a pool or service host runs this on a narrowed one, and
# codeo does its own detection and passes the result in CODEO_HOST_MODE.
# --shell leaves that one out: a claude started from the shell is not agy.
sync_env_args() {
    # Indexed assignments, not an array literal: the bash 3.2 check forbids it.
    local n=0
    unset sync_env
    if [[ -n "${CODEO_HOME_SYNC+x}" ]]; then
        sync_env[n++]=-e
        sync_env[n++]=CODEO_HOME_SYNC=$CODEO_HOME_SYNC
    fi
    if [[ -n "${CODEO_HOME_SYNC_TIMEOUT+x}" ]]; then
        sync_env[n++]=-e
        sync_env[n++]=CODEO_HOME_SYNC_TIMEOUT=$CODEO_HOME_SYNC_TIMEOUT
    fi
    [[ "${1:-}" != --shell ]] || return 0
    local mode=${CODEO_HOST_MODE:-} d
    if [[ -z "$mode" ]]; then
        for d in "${CODEO_SERVE_HOME:-}" "$script_dir" "${CODEO_HOME:-}" "$(default_home)"; do
            [[ -n "$d" && -r "$d/engine" ]] || continue
            IFS= read -r mode <"$d/engine" || true
            [[ -z "$mode" ]] || break
        done
    fi
    if [[ "$mode" == agy ]]; then
        sync_env[n++]=-e
        sync_env[n++]=CODEO_HOST_MODE=agy
    fi
}

# home_sync <name> <folder> [--no-plugins]: fast-forward the checkout in the container's clone by running its
# home-sync.sh, with both of its streams on stderr. A clone that does not hold the script gets one notice (none when
# CODEO_HOME_SYNC is off). It returns 0 whatever happens.
home_sync() {
    local name=$1 folder=$2 script=.devcontainer/scripts/home-sync.sh
    shift 2
    if ! docker exec "$name" test -f "/workspaces/$folder/$script" >/dev/null 2>&1; then
        if [[ "${CODEO_HOME_SYNC:-}" != off ]]; then
            echo "home: not synced: this clone has no $script; run git pull in it once" >&2
        fi
        return 0
    fi
    sync_env_args
    docker exec ${sync_env[@]+"${sync_env[@]}"} -w "/workspaces/$folder" "$name" bash "$script" "$@" >&2 2>&1 || true
    return 0
}

# ensure_record <name> <image> <created:0|1>: write the host record into the container's home unless it holds
# a real one (a VS Code placeholder, source=dev-container, is written over). The record travels on stdin. Any failure prints one note line and returns 0.
ensure_record() {
    local name=$1 image=$2 created=$3 record rec_late=''
    docker exec "$name" bash -c 'test -s "$HOME/.codeo-host" && ! grep -qx "source=dev-container" "$HOME/.codeo-host"' >/dev/null 2>&1 && return 0
    if [[ ! -f "$hoster" ]]; then
        echo 'codeo-container: note: codeo-host.sh is not beside this script, so no host record was written (codeo update fetches it)' >&2
        return 0
    fi
    if [[ "$created" != 1 ]]; then
        rec_late=--late
        # A late record reads the image from the container; it is never assumed.
        image=$(docker inspect --format '{{.Config.Image}}' "$name" 2>/dev/null) || image=''
        image=${image//[$'\r\n']/}
        if [[ -z "${image// /}" ]]; then image='unknown: the image was not read from the container'; fi
    fi
    if ! record=$("$BASH" "$hoster" capture --name "$name" --image "$image" --source host-command ${rec_late:+"$rec_late"} 2>/dev/null) || [[ -z "$record" ]]; then
        echo 'codeo-container: note: the host record could not be captured, so none was written' >&2
        return 0
    fi
    if ! docker exec -i "$name" bash -c 'umask 077; cat > "$HOME/.codeo-host"' >/dev/null 2>&1 <<<"$record"; then
        echo 'codeo-container: note: the host record could not be written into the container' >&2
    fi
    return 0
}

# bring_up <suffix> <ref> <rebuild:0|1> <fresh_only:0|1> [yes:0|1]: the whole route for the container of <suffix> (home or an
# issue number), shared by home and issue (fresh_only is 1 for issue: it refuses an existing container and a clone on another branch).
bring_up() {
    local folder=$proj_codename-$1
    resolve_name "$1"
    cap_run_t0=$SECONDS
    cap_step_cur=0
    cap_step_tot=0
    ensure_container "$resolved_name" "$1" "$2" "$3" "$4" "${5:-0}" "$resolved_state"
    ensure_record "$resolved_name" "$proj_codename-dev:$resolved_name" "$created_now"
    ensure_clone "$resolved_name" "$folder" "$2" "$4"
    local kind=home
    case "$1" in [0-9]*) kind=issue ;; esac
    if [[ "$1" == home && "$cloned_now" == 0 ]]; then home_sync "$resolved_name" "$folder" --no-plugins; fi
    run_start "$resolved_name" "$folder" "$kind"
    cont_compose_started=0
    cont_compose_name=""
    if [[ "$1" == home ]]; then
        cap_done_summary "codeo shell home"
    else
        cap_done_summary "codeo shell $1"
    fi
}

# require_docker: exit 1 with one line unless the Docker daemon answers; the line carries the first line of
# docker info's own stderr when there is one.
require_docker() {
    local err
    err=$(docker info 2>&1 >/dev/null) && return 0
    err=${err%%$'\n'*}
    if [[ -n "$err" ]]; then
        die "Docker is not available: $err"
    fi
    die 'Docker is not available: install it and start it, then run this again'
}

# cmd_home <args...>: home [--rebuild].
cmd_home() {
    local rebuild=0
    case $# in
        0) ;;
        1) [[ "$1" == --rebuild ]] || usage; rebuild=1 ;;
        *) usage ;;
    esac
    cap_init
    require_docker
    caller_login=$(owner_raw) || exit 1
    bring_up home "$base_ref" "$rebuild" 0
}

# take_override <words>: set override_words from the word after --override; usage unless it holds a character that is not
# white space and no control character.
take_override() {
    [[ -z "$override_words" ]] || usage
    [[ "$1" =~ [^[:space:]] && "$1" != *[[:cntrl:]]* ]] || usage
    override_words=$1
}

# cmd_issue <args...>: issue <N> <branch> [--rebuild] [--yes] [--override <words>], the flags in either order. N is a
# positive integer without a leading zero; the branch starts with a letter or digit and holds only letters, digits, . _ / -
# and no "..".
cmd_issue() {
    local rebuild=0 yes=0 num branch from_serve=0
    [[ $# -ge 2 ]] || usage
    num=$1 branch=$2
    shift 2
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --rebuild) rebuild=1 ;;
            --yes) yes=1 ;;
            --allow-privileged) allow_privileged=1 ;;
            --allow-branch-container) allow_branch_container=1 ;;
            --login-from-serve) from_serve=1 ;; # internal: codeo serve passes it, gh cannot answer under sshd
            --override)
                [[ $# -ge 2 ]] || usage
                take_override "$2"
                shift
                ;;
            *) usage ;;
        esac
        shift
    done
    case "$num" in '' | 0* | *[!0-9]*) usage ;; esac
    case "$branch" in '' | *..* | [!A-Za-z0-9]* | *[!A-Za-z0-9._/-]*) usage ;; esac
    # --login-from-serve carries no login: it only says to take the one `codeo serve install` recorded in serve.conf, and
    # refuses, before docker or git, when there is none.
    if ((from_serve)); then caller_login=$(request_login) || exit 1; fi
    cap_init
    require_docker
    if ((!from_serve)); then caller_login=$(owner_raw) || exit 1; fi
    bring_up "$num" "$branch" "$rebuild" 1 "$yes"
}

# ready_container <suffix> [--override <words>]: the front half of shell and open. It validates <suffix> (home or an issue
# number), needs Docker, finds the container, refuses a missing one with the command that creates it and an owner_gate
# refusal, records the override, starts a stopped container and ensures the host record. It sets ready_name, ready_folder
# (@CODENAME@-<suffix>) and ready_title (the terminal title of shell).
ready_container() {
    local suffix=${1:-} create
    [[ $# -ge 1 ]] || usage
    if [[ $# -gt 1 ]]; then
        [[ $# -eq 3 && "$2" == --override && "$1" != home ]] || usage
        take_override "$3"
    fi
    case "$1" in
        home)
            ready_title="$proj_codename [home]"
            create="bash codeo-container.sh home"
            ;;
        '' | 0* | *[!0-9]*) usage ;;
        *)
            ready_title="$proj_codename [#$1]"
            create="bash codeo-container.sh issue $1 <branch>"
            ;;
    esac
    require_docker
    caller_login=$(owner_raw) || exit 1
    resolve_name "$suffix"
    ready_name=$resolved_name
    ready_folder=$proj_codename-$suffix
    [[ "$resolved_state" != missing ]] || die "no container $ready_name: create it with '$create'"
    owner_gate "$ready_name"
    if [[ -n "$override_owner" ]]; then
        check_override_cred_mounts "$ready_name" "$suffix" "$caller_login"
    fi
    commit_override "$suffix"
    if [[ "$resolved_state" == stopped ]]; then docker start "$ready_name" >&2; fi
    ensure_record "$ready_name" "$proj_codename-dev:$ready_name" 0
}

# cmd_shell <args...>: shell home|<N>. Opens a login bash in the container's clone, starting the container
# first when it is stopped. N is as for issue. The container's shell status becomes the script's.
cmd_shell() {
    local flags=''
    ready_container "$@"
    if [[ "$1" == home ]]; then home_sync "$ready_name" "$ready_folder"; fi
    if [ -t 1 ]; then printf '\033]0;%s\007' "$ready_title"; fi
    flags=-i
    if [ -t 0 ] && [ -t 1 ]; then flags=-it; fi
    # shellcheck disable=SC2086
    sync_env_args --shell
    exec docker exec $flags ${sync_env[@]+"${sync_env[@]}"} -w "/workspaces/$ready_folder" "$ready_name" bash -l
}

# cmd_exec <args...>: exec home <command> [<arg>...]. Runs the command, without a terminal, in the clone of your home
# container, starting the container first when it is stopped, and exits with the command's status. Every word after
# home reaches the command as it is, one that begins with - included.
cmd_exec() {
    [[ $# -ge 2 && "$1" == home ]] || usage
    ready_container home
    shift
    sync_env_args
    exec docker exec -i ${sync_env[@]+"${sync_env[@]}"} -w "/workspaces/$ready_folder" "$ready_name" "$@"
}

# cmd_sync <args...>: sync home. Starts the home container when it is stopped and fast-forwards its checkout; exits 0
# whatever the sync did, once Docker has answered.
cmd_sync() {
    [[ $# -eq 1 && "$1" == home ]] || usage
    ready_container home
    home_sync "$ready_name" "$ready_folder"
}

# hex_of <string>: the lowercase hex of the string's bytes.
hex_of() { printf %s "$1" | od -An -v -tx1 | tr -d ' \n'; }

# check_ssh_host: in an SSH session (SSH_CONNECTION set) CODEO_SSH_HOST must name the host to VS Code, as a plain host name; die otherwise.
check_ssh_host() {
    [[ -n "${SSH_CONNECTION:-}" ]] || return 0
    [[ -n "${CODEO_SSH_HOST:-}" ]] || die "in an SSH session, set CODEO_SSH_HOST to the name your VS Code uses for this host"
    case "$CODEO_SSH_HOST" in
        *[!A-Za-z0-9._-]*) die "CODEO_SSH_HOST holds characters a host name does not: use letters, digits, . _ and - only (a host name from ~/.ssh/config, not user@host)" ;;
    esac
}

# attach_uri <name> <folder>: the folder URI that attaches VS Code to container <name> at /workspaces/<folder>. In an SSH
# session (SSH_CONNECTION set) the attach nests under Remote-SSH: the host is CODEO_SSH_HOST, a name VS Code knows.
attach_uri() {
    local host=''
    check_ssh_host
    if [[ -n "${SSH_CONNECTION:-}" ]]; then host=@ssh-remote+$CODEO_SSH_HOST; fi
    printf 'vscode-remote://attached-container+%s%s/workspaces/%s\n' "$(hex_of "{\"containerName\":\"/$1\"}")" "$host" "$2"
}

# find_code: print the VS Code CLI: CODEO_CODE, else code when it is on PATH; exit 1 when neither is a program that can run.
find_code() {
    if [[ -n "${CODEO_CODE:-}" ]]; then
        command -v "$CODEO_CODE" >/dev/null 2>&1 || return 1
        printf '%s\n' "$CODEO_CODE"
        return 0
    fi
    if command -v code >/dev/null 2>&1; then
        echo code
        return 0
    fi
    return 1
}

# cmd_open <args...>: open home|<N> [--override <words>]. Does what shell does up to the shell, writes the window title in
# the container and starts VS Code attached to the container at its clone folder.
cmd_open() {
    local code='' uri meta again="codeo issue ${1:-} --rebuild"
    [[ "${1:-}" != home ]] || again="codeo home --rebuild"
    # With a VS Code CLI in reach, a bad CODEO_SSH_HOST stops before an override is recorded or a container is started.
    if code=$(find_code); then check_ssh_host; else code=''; fi
    ready_container "$@"
    if [[ -n "$override_words" ]]; then again="$again --override \"$override_words\""; fi
    if [[ "$1" == home ]]; then home_sync "$ready_name" "$ready_folder"; fi
    if ! meta=$(container_label "$ready_name" devcontainer.metadata); then
        echo "codeo-container: could not read devcontainer.metadata from $ready_name (docker inspect failed)" >&2
    elif [[ -z "$meta" ]]; then
        echo "codeo-container: $ready_name has no devcontainer.metadata label, so VS Code installs no extensions in it; rebuild it with '$again' to add it" >&2
    fi
    if ! docker exec -w "/workspaces/$ready_folder" "$ready_name" bash .devcontainer/scripts/window-title.sh >/dev/null 2>&1; then
        echo "codeo-container: could not write the window title in $ready_name" >&2
    fi
    if [[ -z "$code" ]]; then
        if [[ -n "${CODEO_CODE:-}" ]]; then
            echo "codeo-container: CODEO_CODE ($CODEO_CODE) is not an executable program; attach VS Code to $ready_name and open /workspaces/$ready_folder" >&2
        else
            echo "codeo-container: no VS Code CLI (code) found; attach VS Code to $ready_name and open /workspaces/$ready_folder" >&2
        fi
        exit 1
    fi
    uri=$(attach_uri "$ready_name" "$ready_folder") || exit 1
    exec "$code" --folder-uri "$uri"
}

main() {
    [[ $# -ge 1 ]] || usage
    local cmd=$1
    shift
    case "$cmd" in
        -h | --help)
            [[ $# -eq 0 ]] || usage
            help_text
            return 0
            ;;
        exec) cmd_exec "$@" ;;
        home | issue | shell | open | sync) ;;
        *) usage ;;
    esac
    if wants_help "$@"; then
        help_text
        return 0
    fi
    # Drop the first --; an argument after it that begins with - is a usage error, since no positional of
    # this script begins with one. The kept arguments are rotated to the end of "$@".
    local n=$# seen="" a
    while [[ $n -gt 0 ]]; do
        a=$1
        shift
        n=$((n - 1))
        if [[ -z "$seen" && "$a" == -- ]]; then
            seen=1
            continue
        fi
        [[ -z "$seen" || "$a" != -* ]] || usage
        set -- "$@" "$a"
    done
    case "$cmd" in
        home) cmd_home "$@" ;;
        issue) cmd_issue "$@" ;;
        shell) cmd_shell "$@" ;;
        open) cmd_open "$@" ;;
        sync) cmd_sync "$@" ;;
    esac
}

main "$@"
