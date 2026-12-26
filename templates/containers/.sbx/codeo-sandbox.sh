#!/usr/bin/env bash
# codeo-template: 14
# Starts, opens and ends one Docker Sandboxes (sbx) sandbox per GitHub issue. It runs on a Linux, macOS
# or WSL2 host under bash 4.3 or later, and drives sbx, or sbx.exe from WSL2.
#
#   codeo-sandbox.sh issue <N> <branch> [--yes] [--allow-branch-container]
#   codeo-sandbox.sh open <N>
#   codeo-sandbox.sh shell <N>
#   codeo-sandbox.sh end <N> [--force]
#
# CODEO_SBX  the sbx program to run, instead of sbx or sbx.exe found on PATH
# Who you are, for the duplicate-container check, is your GitHub login as gh api user answers it (CODEO_OWNER is not read)
# CODEO_REPO_URL  the repository issue clones (default https://github.com/@REPO_SLUG@.git)
# CODEO_TRACK  the tracker (default: codeo-track.sh beside this script); issue records the sandbox on the issue, end marks it removed
# CODEO_HOST  the host-record script (default: codeo-host.sh beside this script); the sandbox gets a record of the host in ~/.codeo-host
set -euo pipefail

sbx=''
windows=0
proj_codename=${CODEO_PROJECT_CODENAME:-@CODENAME@}
if [[ ! "$proj_codename" =~ ^[a-z][a-z0-9]*(-[a-z0-9]+)*$ || ${#proj_codename} -lt 2 || ${#proj_codename} -gt 30 ]]; then
    echo "codeo-sandbox: invalid CODEO_PROJECT_CODENAME '$proj_codename'" >&2
    exit 1
fi
base_ref=${CODEO_BASE_BRANCH:-@BASE_BRANCH@}
case "$base_ref" in
    '' | *..* | [!A-Za-z0-9]* | *[!A-Za-z0-9._/-]*)
        echo "codeo-sandbox: invalid CODEO_BASE_BRANCH '$base_ref'" >&2
        exit 1
        ;;
esac
allow_branch_container=0

# The tracker: CODEO_TRACK, else codeo-track.sh beside this script (a bare script name has no slash, so its
# directory is .).
script_dir=${BASH_SOURCE[0]%/*}
[[ "$script_dir" != "${BASH_SOURCE[0]}" ]] || script_dir=.
tracker=${CODEO_TRACK:-$script_dir/codeo-track.sh}
track_noted=0
hoster=${CODEO_HOST:-$script_dir/codeo-host.sh}
host_noted=0

# track_present: succeed when the tracker exists; otherwise say so once per run and fail.
track_present() {
    [[ -f "$tracker" ]] && return 0
    if [[ "$track_noted" == 0 ]]; then
        track_noted=1
        echo 'codeo-sandbox: note: codeo-track.sh is not beside this script, so nothing was recorded on the issue (codeo update fetches it)' >&2
    fi
    return 1
}

# track <args...>: run the tracker; a failed record never fails a creation or an end, but it is reported on stderr.
track() {
    track_present || return 0
    local rc=0
    CODEO_REPO_URL="${CODEO_REPO_URL:-https://github.com/@REPO_SLUG@.git}" "$BASH" "$tracker" "$@" || rc=$?
    [[ "$rc" -eq 0 ]] || echo "note: the tracking comment was not updated (track $1 exited $rc); see the track: line above" >&2
    return 0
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

# owner_slug <raw>: print the owner as a name part: lowercase, each run of anything but a-z and 0-9 one -, no leading
# or trailing -, at most 24 characters; die when nothing is left.
owner_slug() {
    local s
    s=$(printf '%s' "$1" | LC_ALL=C tr '[:upper:]' '[:lower:]' | LC_ALL=C tr -cs '[:lower:][:digit:]' '-') || s=''
    s=${s#-}
    s=${s%-}
    s=${s:0:24}
    s=${s%-}
    [[ -n "$s" ]] || die "the login '$1' has no letters or digits to name a container with"
    printf '%s\n' "$s"
}

# track_confirm <N> <yes:0|1>: ask the tracker whether to go on (naming a local container @CODENAME@-<owner>-N or the
# older @CODENAME@-N when docker lists one); exit 1 when it says stop.
track_confirm() {
    track_present || return 0
    local args=(confirm "$1") names raw slug found=()
    if [[ "$2" == 1 ]]; then args+=(--yes); fi
    if command -v docker >/dev/null 2>&1; then
        names=$(docker ps -a --format '{{.Names}}' 2>/dev/null) || names=''
        if raw=$(owner_raw 2>/dev/null) && slug=$(owner_slug "$raw" 2>/dev/null); then
            if grep -Fxq "@CODENAME@-$slug-$1" <<<"$names"; then found+=("@CODENAME@-$slug-$1"); fi
        fi
        if grep -Fxq "@CODENAME@-$1" <<<"$names"; then found+=("@CODENAME@-$1"); fi
        case ${#found[@]} in
            1) args+=(--local "a container ${found[0]} exists on this host") ;;
            2) args+=(--local "containers ${found[0]} and ${found[1]} exist on this host") ;;
        esac
    fi
    CODEO_REPO_URL="${CODEO_REPO_URL:-https://github.com/@REPO_SLUG@.git}" "$BASH" "$tracker" "${args[@]}" || exit 1
}

# die <message> [exit-code]: print the message as one line on stderr and exit (1 by default).
die() {
    echo "codeo-sandbox: $1" >&2
    exit "${2:-1}"
}

# usage: print the usage line, then the pointer to the help, on stderr and exit 2.
usage() {
    {
        echo 'usage: codeo-sandbox.sh issue <N> <branch> [--yes] [--allow-branch-container] | open <N> | shell <N> | end <N> [--force]'
        echo "Try 'codeo-sandbox.sh --help' for more information."
    } >&2
    exit 2
}

# help_text: print the help of the script on stdout.
help_text() {
    cat <<'HELP'
NAME
  codeo-sandbox.sh - start, open and end a Docker Sandboxes (sbx) sandbox for a GitHub issue

SYNOPSIS
  codeo-sandbox.sh issue <N> <branch> [--yes] [--allow-branch-container]
  codeo-sandbox.sh open <N>
  codeo-sandbox.sh shell <N>
  codeo-sandbox.sh end <N> [--force]

DESCRIPTION
  Run one sandbox, @CODENAME@-<N>, per GitHub issue on a Linux, macOS or WSL2 host, driving sbx (or
  sbx.exe from WSL2). It needs bash 4.3 or later and sbx.

  Commands:
    issue   clone the repository to ./@CODENAME@-<N> on <branch>, create the sandbox @CODENAME@-<N> from it, run
            the start script in it and keep it running detached; a sandbox that exists is reused
    open    open VS Code on the sandbox's folder over SSH, starting the sandbox when stopped
    shell   open a login shell in the sandbox, starting it when stopped
    end     remove the sandbox @CODENAME@-<N>; refuses while it holds commits on no origin branch or
            uncommitted work, and says so on stdout

  -h or --help among a command's arguments, before any --, prints this help; after a --, an
  argument that begins with - is a usage error. A bad or missing argument, or an unknown command,
  prints the usage on stderr, exits 2 and runs nothing.

OPTIONS
  --yes       (issue) answer yes to the question about a duplicate on another host
  --allow-branch-container
              (issue) allow reading .sbx/claude-image and .devcontainer/scripts/* from the unmerged
              issue branch instead of committed origin/<base> (or set CODEO_ALLOW_BRANCH_CONTAINER=1)
  --force     (end, second argument only) remove the sandbox even with unpushed or uncommitted work;
              its refs are kept under refs/sandboxes/ in ./@CODENAME@-<N>
  --          end of options; an argument after it that begins with - is a usage error
  -h, --help  print this help and exit

EXIT STATUS
  0  success
  1  a refusal (end with work to keep, printed on stdout), sbx unavailable or a failed step, with
     one codeo-sandbox: line on stderr
  2  usage error
  for shell, the status of the shell in the sandbox

ENVIRONMENT
  CODEO_SBX        the sbx program to run, instead of sbx or sbx.exe found on PATH
  The duplicate-container check names your containers by your GitHub login (gh api user); CODEO_OWNER is not read.
  CODEO_REPO_URL   the repository issue clones (default https://github.com/@REPO_SLUG@.git)
  CODEO_PROJECT_CODENAME
                   the project codename used to name sandboxes and workspaces (default @CODENAME@)
  CODEO_BASE_BRANCH
                   the base branch whose .sbx/claude-image pin is read by default (default @BASE_BRANCH@)
  CODEO_ALLOW_BRANCH_CONTAINER
                   set (not empty or 0) to allow reading .sbx/claude-image from the unmerged issue branch
  CODEO_TRACK      the tracker script (default: codeo-track.sh beside this script); issue records the
                   sandbox on the issue, end marks it removed
  CODEO_HOST       the host-record script (default: codeo-host.sh beside this script); the sandbox
                   gets a record of the host in ~/.codeo-host
  CODEO_SBX_IMAGE  a file holding the one-line image pin, instead of origin/<base>:.sbx/claude-image
  CODEO_CODE       the VS Code program open runs, instead of code

EXAMPLES
  codeo-sandbox.sh issue 42 feat/42-help --yes
  codeo-sandbox.sh open 42
  codeo-sandbox.sh end 42
HELP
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

# host_is_macos: succeed when uname -s prints Darwin; a missing or failing uname is not macOS.
host_is_macos() { [[ "$(uname -s 2>/dev/null || true)" == Darwin ]]; }

# pick_sbx: set sbx to the program to run (CODEO_SBX, else sbx, else sbx.exe) and windows to 1 when
# its name ends in .exe, else 0. With none of them, die naming where to get sbx: brew on macOS, else
# the WSL2 hint.
pick_sbx() {
    if [[ -n "${CODEO_SBX:-}" ]]; then
        sbx=$CODEO_SBX
    elif command -v sbx >/dev/null 2>&1; then
        sbx=sbx
    elif command -v sbx.exe >/dev/null 2>&1; then
        sbx=sbx.exe
    else
        if host_is_macos; then
            die "sbx is not installed: on macOS 14 or later with Apple silicon, run \"brew trust docker/tap\" and \"brew install docker/tap/sbx\", then \"sbx login\"; or work the issue in a dev container with \"codeo issue <N> --container\""
        fi
        die "sbx is not installed: install Docker Sandboxes (sbx), or from WSL2 make sbx.exe reachable on PATH"
    fi
    if [[ "${sbx##*/}" == *.exe ]]; then windows=1; else windows=0; fi
}

# valid_number <N>: a positive integer with no leading zero.
valid_number() {
    [[ "$1" =~ ^[1-9][0-9]*$ ]]
}

# valid_branch <branch>: starts with a letter or digit, holds only A-Za-z0-9._/- and has no "..".
valid_branch() {
    [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ && "$1" != *..* ]]
}

# sandbox_state <name>: print missing, stopped, running or detached from the rows of "$sbx" ls (name in
# column 1, a header row skipped; a leading marker word is dropped by position, so no locale matters).
# A failed ls is a die, so callers assign the output to a variable before testing it.
sandbox_state() {
    local name=$1 row_name agent status listing
    listing=$("$sbx" ls) || die "could not list sandboxes with $sbx"
    while read -r row_name agent status; do
        [[ "$row_name" == "$name" && "$agent" != AGENT ]] || continue
        [[ "$status" == [a-z]* ]] || status=${status#* }
        case "$status" in
            "running (detached)"*) echo detached ;;
            running*) echo running ;;
            *) echo stopped ;;
        esac
        return 0
    done <<<"$listing"
    echo missing
}

# The pinned Claude image reference, passed to "sbx create" as its kit reference in place of the agent name.
create_agent=''
# The state require_sandbox read for the sandbox, passed on to ensure_detached.
required_state=''

# read_pin <N>: read the one-line pin into create_agent. Precedence:
#   1. CODEO_SBX_IMAGE (explicit host file override)
#   2. Unless --allow-branch-container / CODEO_ALLOW_BRANCH_CONTAINER=1 is set, committed base branch
#      (refs/remotes/origin/$base_ref:.sbx/claude-image, else origin/HEAD:.sbx/claude-image); never an unmerged
#      branch's .sbx/claude-image without explicit opt-in.
#   3. With --allow-branch-container / CODEO_ALLOW_BRANCH_CONTAINER=1: @CODENAME@-N/.sbx/claude-image, else base branch.
# Refuse missing pins or any line that is not docker.io/sbx/claude@sha256:<64 hex>.
read_pin() {
    local dir=$proj_codename-$1 source="" line='' branch_line='' allow=$allow_branch_container
    if [[ "$allow" == 0 ]]; then
        case "${CODEO_ALLOW_BRANCH_CONTAINER:-0}" in
            "" | 0) ;;
            *) allow=1 ;;
        esac
    fi
    if [[ -n "${CODEO_SBX_IMAGE:-}" ]]; then
        source=$CODEO_SBX_IMAGE
        [[ -f "$source" ]] || die "the image pin $source is missing: it holds one line, docker.io/sbx/claude@sha256:<64 hex digits>"
        read -r line <"$source" || [[ -n "$line" ]] || true
    elif [[ "$allow" == 1 && -f "$dir/.sbx/claude-image" ]]; then
        source=$dir/.sbx/claude-image
        read -r line <"$source" || [[ -n "$line" ]] || true
    else
        source="origin/$base_ref:.sbx/claude-image"
        line=$(git -C "$dir" show "refs/remotes/origin/$base_ref:.sbx/claude-image" 2>/dev/null | head -n 1) || line=''
        if [[ -z "$line" ]]; then
            source=origin/HEAD:.sbx/claude-image
            line=$(git -C "$dir" show "$source" 2>/dev/null | head -n 1) || line=''
        fi
        [[ -n "$line" ]] ||
            die "no image pin on committed base branch: set CODEO_SBX_IMAGE to a file, commit .sbx/claude-image on origin/$base_ref (origin/HEAD:.sbx/claude-image), or pass --allow-branch-container to use $dir/.sbx/claude-image"
        if [[ "$allow" == 0 && -f "$dir/.sbx/claude-image" ]]; then
            read -r branch_line <"$dir/.sbx/claude-image" || [[ -n "$branch_line" ]] || true
            branch_line=${branch_line//$'\r'/}
            if [[ -n "$branch_line" && "$branch_line" != "${line//$'\r'/}" ]]; then
                echo "codeo-sandbox: note: using image pin from $source (ignoring modified $dir/.sbx/claude-image; pass --allow-branch-container to use the branch's pin)" >&2
            fi
        fi
    fi
    line=${line//$'\r'/}
    [[ "$line" =~ ^docker\.io/sbx/claude@sha256:[0-9a-f]{64}$ ]] ||
        die "the image pin $source is not a digest: it must be one line, docker.io/sbx/claude@sha256:<64 hex digits>"
    create_agent=$line
}

# sandbox_path <name>: print the working folder inside the sandbox (sbx exec runs there, and starts a
# stopped sandbox on its own).
sandbox_path() {
    "$sbx" exec "$1" pwd
}

# redact_stream: copy stdin to stdout without the user[:password]@ of any scheme:// url in it.
redact_stream() {
    sed 's#://[^/[:space:]]*@#://#g'
}

# ensure_host_clone <N> <branch>: make ./@CODENAME@-N a clone on <branch>, or refuse one that is not; an existing
# clone whose sandbox is missing is fast-forwarded to origin/<branch> (refused when it cannot be).
ensure_host_clone() {
    local dir=$proj_codename-$1 branch=$2 current state want url got
    if [[ ! -e "$dir" ]]; then
        { git clone --branch "$branch" "${CODEO_REPO_URL:-https://github.com/@REPO_SLUG@.git}" "$dir" 2>&1 1>&3 | redact_stream >&2; } 3>&1 ||
            die "git clone of $branch into $dir failed"
        return 0
    fi
    [[ -e "$dir/.git" ]] || die "$dir exists here but is not a git clone: move it away, then run this again"
    # A clone of another repository is refused before anything is created from it; an origin that cannot be read is too.
    want=$(repo_wanted)
    url=$(git -C "$dir" config --get remote.origin.url 2>/dev/null) || url=''
    got=''
    if [[ -n "$url" ]]; then got=$(repo_norm "$url"); fi
    [[ "$got" == "$want" ]] ||
        die "$dir does not hold ${want} (its origin is ${got:-unreadable}): move it away, then run this again"
    current=$(git -C "$dir" branch --show-current) || die "could not read the branch of $dir"
    [[ "$current" == "$branch" ]] ||
        die "$dir is on '$current', not $branch: check out $branch there, or remove $dir, then run this again"
    # A sandbox already made from the clone owns it now: leave it be. Otherwise bring it up to origin.
    state=$(sandbox_state "$dir")
    [[ "$state" == missing ]] || return 0
    { git -C "$dir" fetch -q origin 2>&1 1>&3 | redact_stream >&2; } 3>&1 || die "git fetch origin in $dir failed: nothing was created"
    git -C "$dir" ls-remote --exit-code --heads origin "$branch" >/dev/null 2>&1 ||
        die "origin has no branch origin/$branch: push it, then run this again"
    git -C "$dir" merge --ff-only "origin/$branch" >/dev/null 2>&1 ||
        die "$dir cannot be brought up to origin/$branch: settle it there, or remove $dir, then run this again"
}

# ensure_windows_trust <N>: with sbx.exe, make Windows git trust the clone through its \\wsl.localhost
# path, adding the line once; without git.exe, print the command as one todo line.
ensure_windows_trust() {
    ((windows == 1)) || return 0
    local path
    if [[ -z ${WSL_DISTRO_NAME:-} ]]; then
        echo "todo: WSL_DISTRO_NAME is not set, so the clone's Windows path is not known: run git.exe config --global --add safe.directory %(prefix)///wsl.localhost/<distro>$(cd "$proj_codename-$1" && pwd -P)"
        return 0
    fi
    path="%(prefix)///wsl.localhost/${WSL_DISTRO_NAME:-}$(cd "$proj_codename-$1" && pwd -P)"
    if ! command -v git.exe >/dev/null 2>&1; then
        echo "todo: git on Windows does not trust the clone yet: run git.exe config --global --add safe.directory $path"
        return 0
    fi
    if git.exe config --global --get-all safe.directory | tr -d '\r' | grep -Fxq -- "$path"; then
        return 0
    fi
    git.exe config --global --add safe.directory "$path" || die "git.exe could not add $path to safe.directory"
}

# ensure_record <name> <created:0|1>: write the host record into the sandbox's home unless it holds a real one (a
# VS Code placeholder, source=dev-container, is written over). The record travels on stdin. Any failure prints one note line and returns 0.
ensure_record() {
    local name=$1 created=$2 record rec_late='' rec_image rec_engine rec_line rec_noglob
    "$sbx" exec "$name" bash -c 'test -s "$HOME/.codeo-host" && ! grep -qx "source=dev-container" "$HOME/.codeo-host"' >/dev/null 2>&1 && return 0
    if [[ ! -f "$hoster" ]]; then
        if [[ "$host_noted" == 0 ]]; then
            host_noted=1
            echo 'codeo-sandbox: note: codeo-host.sh is not beside this script, so no host record was written (codeo update fetches it)' >&2
        fi
        return 0
    fi
    if [[ "$created" != 1 ]]; then rec_late=--late; fi
    if [[ "$created" == 1 ]]; then rec_image=${create_agent:-sbx claude image}; else rec_image='unknown: the image pin is not read for an existing sandbox'; fi
    rec_engine=$("$sbx" version 2>/dev/null) || rec_engine=''
    rec_engine=${rec_engine//$'\r'/}
    rec_line=''
    while IFS= read -r rec_line; do
        [[ "$rec_line" == *[![:space:]]* ]] && break
        rec_line=''
    done <<<"$rec_engine"
    rec_engine=$rec_line
    # `sbx version` prints "sbx version <v> <commit>": keep the first word left after a leading "sbx" and "version".
    case $- in *f*) rec_noglob=1 ;; *) rec_noglob=0; set -f ;; esac
    set -- $rec_engine
    if [[ "$rec_noglob" == 0 ]]; then set +f; fi
    if [[ "${1:-}" == sbx ]]; then shift; fi
    if [[ "${1:-}" == version ]]; then shift; fi
    if [[ -n "${1:-}" ]]; then rec_engine="sbx $1"; else rec_engine=sbx; fi
    if ! record=$("$BASH" "$hoster" capture --name "$name" --image "$rec_image" --source sandbox --engine "$rec_engine" ${rec_late:+"$rec_late"} 2>/dev/null) || [[ -z "$record" ]]; then
        echo 'codeo-sandbox: note: the host record could not be captured, so none was written' >&2
        return 0
    fi
    # shellcheck disable=SC2016
    if ! printf '%s\n' "$record" | "$sbx" exec -i "$name" bash -c 'umask 077; cat > "$HOME/.codeo-host"' >/dev/null 2>&1; then
        echo 'codeo-sandbox: note: the host record could not be written into the sandbox' >&2
    fi
    return 0
}

# ensure_sandbox <N>: read the image pin and create the sandbox from inside the clone unless one by that name exists (a stopped
# one is left alone: sbx exec starts it), then write the marker session-title.sh looks for, holding the sandbox name. The marker is
# written on every run, so a rerun repairs a missing one. It then writes the host record (ensure_record) unless the sandbox has one.
ensure_sandbox() {
    local name=$proj_codename-$1 state created=0
    state=$(sandbox_state "$name")
    if [[ "$state" == missing ]]; then
        read_pin "$1"
        { (cd "$name" && "$sbx" create --clone --name "$name" --cpus 2 --memory 4g "$create_agent" .) 2>&1 1>&3 | redact_stream >&2; } 3>&1 ||
            die "could not create the sandbox $name"
        track add "$1" sandbox "$name"
        created=1
    fi
    # shellcheck disable=SC2016
    "$sbx" exec "$name" bash -c 'printf "%s\n" "$1" > "$HOME/.codeo-sandbox"' _ "$name" || die "could not mark the sandbox $name"
    ensure_record "$name" "$created"
}

# git_is_usable: git is on PATH and will not open an installer (a Mac stub).
git_is_usable() {
    command -v git >/dev/null 2>&1 || return 1
    if host_is_macos; then
        xcode-select -p >/dev/null 2>&1 || return 1
    fi
    return 0
}

# run_start <name>: run the start script in the sandbox, carrying the host's git identity (read as in
# codeo-container.sh: git config --global, else GIT_AUTHOR_NAME/GIT_AUTHOR_EMAIL; each key on its own, a
# missing value left out).
run_start() {
    local name=$1 git_name='' git_email=''
    if git_is_usable; then
        git_name=$(git config --global user.name 2>/dev/null) || git_name=''
        git_email=$(git config --global user.email 2>/dev/null) || git_email=''
    fi
    : "${git_name:=${GIT_AUTHOR_NAME:-}}"
    : "${git_email:=${GIT_AUTHOR_EMAIL:-}}"
    set -- env CODEO_CMD_MODE=1
    if [[ -n "$git_name" ]]; then set -- "$@" "GIT_AUTHOR_NAME=$git_name"; fi
    if [[ -n "$git_email" ]]; then set -- "$@" "GIT_AUTHOR_EMAIL=$git_email"; fi
    "$sbx" exec "$name" "$@" bash .devcontainer/scripts/devcontainer-start.sh
}

# repo_norm <url>: print the url as host/path: lowercased, without the scheme, user[:password]@, a leading www.,
# a trailing / or .git, and with an scp-style host:path colon read as a slash.
repo_norm() {
    local url auth
    url=$(printf '%s' "$1" | LC_ALL=C tr -d '\r' | LC_ALL=C tr '[:upper:]' '[:lower:]')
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

# repo_wanted: print the repository a clone is made from, normalised by repo_norm: CODEO_REPO_URL when it is
# set, else @REPO_SLUG@ on github.com.
repo_wanted() {
    repo_norm "${CODEO_REPO_URL:-https://github.com/@REPO_SLUG@.git}"
}

# repo_matches <name>: succeed when the clone's origin in the sandbox is the repository the clone was made from:
# CODEO_REPO_URL when it is set, else @REPO_SLUG@ on github.com. Both are normalised by repo_norm. An origin that
# cannot be read does not match. The normalised origin (never the user info) is left in repo_origin, and the
# normalised repository in repo_want, for the refusal to name.
repo_matches() {
    local url want
    repo_origin=''
    want=$(repo_wanted)
    repo_want=$want
    url=$("$sbx" exec "$1" git config --get remote.origin.url 2>/dev/null) || return 1
    repo_origin=$(repo_norm "$url")
    [[ "$repo_origin" == "$want" ]]
}

# check_name <name>: refuse (exit 1) unless the clone's lock names this sandbox and its origin is this
# project's repository.
check_name() {
    local name=$1 lock
    lock=$("$sbx" exec "$name" bash .devcontainer/scripts/container-name.sh --docker 2>/dev/null) ||
        die "could not read the sandbox's lock in $name: run $sbx exec $name bash .devcontainer/scripts/container-name.sh --docker to see why, then run issue ${name#"$proj_codename"-} <branch> again"
    lock=${lock//$'\r'/}
    if [[ "$lock" != "$name" ]]; then
        if [[ "$lock" != "$proj_codename"-[1-9]* ]]; then
            die "the sandbox is $name but its clone holds no workflow lock: run /codeo:init #${name#"$proj_codename"-} on its branch, then issue ${name#"$proj_codename"-} <branch> again"
        fi
        die "the sandbox is $name but its lock is for $lock: end it and run issue ${lock#"$proj_codename"-} <branch>"
    fi
    repo_matches "$name" ||
        die "the sandbox $name does not hold ${repo_want} (its origin is ${repo_origin:-unreadable}): end it with codeo-sandbox.sh end ${name#"$proj_codename"-}, then run issue ${name#"$proj_codename"-} <branch> again"
}

# ensure_detached <name> [state]: unless the state (read with sandbox_state when not given) is detached,
# start the sandbox with sbx run -d (a stopped
# or attached one is started or re-run detached) so it does not stop when idle.
ensure_detached() {
    local name=$1 state=${2:-}
    [[ -n "$state" ]] || state=$(sandbox_state "$name")
    [[ "$state" == detached ]] && return 0
    "$sbx" run -d --name "$name" >/dev/null || die "could not start $name detached: run $sbx run -d --name $name"
}

cmd_issue() {
    local yes=0 num branch state
    (($# >= 2)) || usage
    num=$1 branch=$2
    shift 2
    while (($# > 0)); do
        case "$1" in
            --yes) [[ "$yes" == 0 ]] || usage; yes=1 ;;
            --allow-branch-container) [[ "$allow_branch_container" == 0 ]] || usage; allow_branch_container=1 ;;
            *) usage ;;
        esac
        shift
    done
    set -- "$num" "$branch"
    valid_number "$1" || usage
    valid_branch "$2" || usage
    pick_sbx
    state=$(sandbox_state "$proj_codename-$1") || exit 1
    # A missing clone is made with git: on a Mac without the Command Line Tools that opens an installer or
    # fails, so say so before it starts (an absent git counts as not usable).
    if [[ ! -e "$proj_codename-$1" ]] && host_is_macos; then
        git_is_usable || die "git is not usable: run xcode-select --install (macOS Command Line Tools), then run this again"
    fi
    # The confirmation needs only <N>: ask before the clone, so a refusal leaves nothing behind. It applies
    # when the sandbox is to be created, as ensure_sandbox does.
    if [[ "$state" == missing ]]; then track_confirm "$1" "$yes"; fi
    ensure_host_clone "$1" "$2"
    ensure_windows_trust "$1"
    ensure_sandbox "$1"
    run_start "$proj_codename-$1" ||
        die "the start script failed in $proj_codename-$1: fix what it printed above, then run codeo-sandbox.sh issue $1 $2 again, or codeo-sandbox.sh shell $1 to look inside"
    check_name "$proj_codename-$1"
    ensure_detached "$proj_codename-$1"
}

# require_sandbox <N>: leave the state in required_state; exit 1 naming the creating command unless the sandbox <codename>-N exists (a stopped one
# is fine: sbx exec starts it).
require_sandbox() {
    local state
    state=$(sandbox_state "$proj_codename-$1")
    required_state=$state
    [[ "$state" != missing ]] ||
        die "$proj_codename-$1 does not exist: create it with codeo-sandbox.sh issue $1 <branch>"
}

# launch_code <uri>: open VS Code on the folder URI: CODEO_CODE when set; else with sbx.exe cmd.exe /c code
# run from /mnt/c (a UNC working folder makes cmd.exe warn); else code.
launch_code() {
    if [[ -n "${CODEO_CODE:-}" ]]; then
        "$CODEO_CODE" --folder-uri "$1"
    elif ((windows == 1)); then
        (
            if [[ -d /mnt/c ]]; then cd /mnt/c; fi
            cmd.exe /c code --folder-uri "$1"
        )
    else
        if host_is_macos && ! command -v code >/dev/null 2>&1; then
            die "code is not on PATH: in VS Code run \"Shell Command: Install 'code' command in PATH\", or set CODEO_CODE to the VS Code program"
        fi
        code --folder-uri "$1"
    fi
}

# uri_path <path>: print the path with every byte outside A-Za-z0-9/._~- written %XX in upper-case hex
# (byte-wise, so a multi-byte character becomes one %XX per byte).
uri_path() {
    local LC_ALL=C s=$1 out='' c i
    for ((i = 0; i < ${#s}; i++)); do
        c=${s:i:1}
        case $c in
            [A-Za-z0-9/._~-]) out+=$c ;;
            *) out+=$(printf '%%%02X' "'$c") ;;
        esac
    done
    printf '%s' "$out"
}

cmd_open() {
    (($# == 1)) || usage
    valid_number "$1" || usage
    pick_sbx
    require_sandbox "$1"
    local name=$proj_codename-$1 path ssh=ssh
    ensure_detached "$name" "$required_state"
    "$sbx" exec "$name" bash .devcontainer/scripts/window-title.sh || die "could not write the window title in $name"
    path=$(sandbox_path "$name") || die "could not read the folder of $name"
    path=${path//$'\r'/}
    [[ -n "$path" ]] || die "could not read the folder of $name"
    if ((windows == 1)); then ssh=ssh.exe; fi
    "$ssh" -o BatchMode=yes -o ConnectTimeout=10 "$name.sbx" -- true >/dev/null 2>&1 ||
        die "$name.sbx does not resolve over SSH: run $sbx setup ssh, then open again"
    launch_code "vscode-remote://ssh-remote+$name.sbx$(uri_path "$path")" || die "could not start VS Code"
}

cmd_shell() {
    (($# == 1)) || usage
    valid_number "$1" || usage
    pick_sbx
    require_sandbox "$1"
    if [[ -t 0 ]]; then
        exec "$sbx" exec -it "$proj_codename-$1" bash -l
    fi
    exec "$sbx" exec -i "$proj_codename-$1" bash -l
}

# unpushed_commits <clone> <name>: print (one line each) the commits under refs/sandboxes/<name>/ that
# are on no origin branch and under no pull-request head (--remotes=origin covers refs/remotes/origin/pr/*,
# which cmd_end fetches: a squash merge leaves the commits only there); return 0 with no output when none.
unpushed_commits() {
    git -C "$1" rev-list --oneline --glob="refs/sandboxes/$2/*" --not --remotes=origin
}

# fetch_sandbox <dir> <name>: mirror the sandbox's branches into refs/sandboxes/<name>/. From WSL the
# sandbox's git daemon answers only Windows git, so git.exe runs from inside the clone.
fetch_sandbox() {
    if ((windows == 1)); then
        { (cd "$1" && git.exe fetch "sandbox-$2") 2>&1 1>&3 | redact_stream >&2; } 3>&1
    else
        { git -C "$1" fetch "sandbox-$2" 2>&1 1>&3 | redact_stream >&2; } 3>&1
    fi
}

# clear_sandbox_refs <clone> <name>: delete every ref under refs/sandboxes/<name>/ in one transaction.
clear_sandbox_refs() {
    local lines
    lines=$(git -C "$1" for-each-ref --format='delete %(refname) %(objectname)' "refs/sandboxes/$2/") || return 1
    [[ -z "$lines" ]] && return 0
    git -C "$1" update-ref --stdin <<<"$lines"
}

# set_aside_sandbox_refs <clone> <name>: move every ref under refs/sandboxes/<name>/ to
# refs/codeo/ended/<name>/<UTC>/ in one transaction and print that prefix (nothing when there are no refs).
# `create` refuses an existing ref, so a clash within one second fails the whole transaction and moves nothing.
set_aside_sandbox_refs() {
    local prefix lines ref sha rest
    lines=$(git -C "$1" for-each-ref --format='%(objectname) %(refname)' "refs/sandboxes/$2/") || return 1
    [[ -z "$lines" ]] && return 0
    prefix=refs/codeo/ended/$2/$(date -u +%Y%m%dT%H%M%SZ)/ || return 1
    local tx=
    while read -r sha ref; do
        rest=${ref#"refs/sandboxes/$2/"}
        tx+="create $prefix$rest $sha"$'\n'"delete $ref $sha"$'\n'
    done <<<"$lines"
    printf '%s' "$tx" | git -C "$1" update-ref --stdin || return 1
    echo "$prefix"
}

# uncommitted_work <name>: print what the sandbox's repository holds that no commit does: changes to files,
# stashes, a detached HEAD (each list cut at 10 lines). Return 0 with no output when it is clean, 1 when an
# exec fails. sbx exec from WSL can answer with CRLF, so \r is removed.
uncommitted_work() {
    local status stashes changes head n
    status=$("$sbx" exec "$1" git status --porcelain --branch) || return 1
    stashes=$("$sbx" exec "$1" git stash list) || return 1
    status=${status//$'\r'/}
    stashes=${stashes//$'\r'/}
    head=$(head -n 1 <<<"$status")
    changes=$(tail -n +2 <<<"$status")
    if [[ -n "$changes" ]]; then
        echo "$1 has uncommitted changes:"
        head -n 10 <<<"$changes"
        n=$(grep -c '' <<<"$changes")
        if ((n > 10)); then echo "and $((n - 10)) more"; fi
    fi
    if [[ -n "$stashes" ]]; then
        n=$(grep -c '' <<<"$stashes")
        echo "$1 has $n stash(es):"
        head -n 10 <<<"$stashes"
        if ((n > 10)); then echo "and $((n - 10)) more"; fi
    fi
    if [[ "$head" == "## HEAD (no branch)" ]]; then echo "$1 is on a detached HEAD"; fi
    return 0
}

# die_unreadable <name> <force> <what>: end could not start or fetch from the sandbox, so nothing in it was read; it
# removes nothing, with or without --force, and names sbx rm --force as the way to remove it anyway.
die_unreadable() {
    local note=""
    [[ "$2" == 0 ]] || note=" (--force cannot keep commits it could not fetch)"
    die "$3$note, nothing removed: nothing in it could be read, so nothing can be proved or kept; to remove it anyway run: $sbx rm --force $1"
}

cmd_end() {
    (($# == 1 || $# == 2)) || usage
    valid_number "$1" || usage
    local force=0
    if (($# == 2)); then
        [[ "$2" == --force ]] || usage
        force=1
    fi
    pick_sbx
    local name=$proj_codename-$1 dir=$proj_codename-$1 state commits count refs prefix report
    state=$(sandbox_state "$name")
    [[ "$state" != missing ]] || die "no sandbox $name"
    [[ -d "$dir" ]] || die "no clone $dir here: cannot check $name for unpushed commits, nothing removed"
    if [[ "$state" == stopped ]]; then
        "$sbx" exec "$name" true || die_unreadable "$name" "$force" "could not start $name"
    fi
    fetch_sandbox "$dir" "$name" || die_unreadable "$name" "$force" "could not fetch sandbox-$name into $dir"
    { git -C "$dir" fetch origin 2>&1 1>&3 | redact_stream >&2; } 3>&1 || die "could not fetch origin: cannot prove anything is pushed, nothing removed"
    { git -C "$dir" fetch origin '+refs/pull/*/head:refs/remotes/origin/pr/*' 2>&1 1>&3 | redact_stream >&2; } 3>&1 || die "could not fetch the pull-request heads of origin: cannot prove anything is delivered, nothing removed"
    refs=$(git -C "$dir" for-each-ref --count=1 --format=x "refs/sandboxes/$name/") || die "could not read the refs of $dir, nothing removed"
    if [[ -z "$refs" ]] && ((force == 0)); then
        die "no branches of $name were found under refs/sandboxes/$name/ after the fetch, so nothing can be proved and nothing is removed: end $1 --force removes it anyway"
    fi
    commits=$(unpushed_commits "$dir" "$name") || die "could not list the commits of $name, nothing removed"
    count=0
    [[ -z "$commits" ]] || count=$(grep -c '' <<<"$commits")
    report=$(uncommitted_work "$name") || die "could not check $name for uncommitted work, nothing removed"
    if ((force == 0)) && [[ -n "$commits" || -n "$report" ]]; then
        if [[ -n "$commits" ]]; then
            echo "$name has $count commit(s) on no origin branch:"
            head -n 10 <<<"$commits"
            if ((count > 10)); then echo "and $((count - 10)) more"; fi
        fi
        if [[ -n "$report" ]]; then
            echo "$report"
            echo "nothing removed: commit and push it from the sandbox, or run: codeo-sandbox.sh end $1 --force"
        else
            echo "nothing removed: push them from the sandbox, or run: codeo-sandbox.sh end $1 --force"
        fi
        return 1
    fi
    "$sbx" rm --force "$name" || die "could not remove $name"
    track mark "$1" sandbox "$name" removed
    if ((force == 0)); then
        clear_sandbox_refs "$dir" "$name" || die "removed $name, but could not delete its refs under refs/sandboxes/$name/ in ./$dir"
        echo "removed $name"
        return 0
    fi
    prefix=$(set_aside_sandbox_refs "$dir" "$name") || die "removed $name, but could not set aside its refs under refs/sandboxes/$name/ in ./$dir"
    if [[ -z "$prefix" ]]; then
        echo "removed $name"
    elif ((count == 0)); then
        echo "removed $name; its refs are kept in $prefix in ./$dir"
    else
        echo "removed $name; its $count unpushed commit(s) are kept in $prefix in ./$dir"
    fi
    if [[ -n "$report" ]]; then echo "its uncommitted work was not kept"; fi
}

main() {
    (($# >= 1)) || usage
    local cmd=$1
    shift
    case "$cmd" in
        -h | --help)
            (($# == 0)) || usage
            help_text
            return 0
            ;;
        issue | open | shell | end) ;;
        *) usage ;;
    esac
    if wants_help "$@"; then
        help_text
        return 0
    fi
    # Drop the first --; an argument after it that begins with - is a usage error, since no positional of
    # this script begins with one (--yes and --force are accepted only before any --). The kept arguments
    # are rotated to the end of "$@".
    local n=$# seen='' a
    while ((n > 0)); do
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
        issue) cmd_issue "$@" ;;
        open) cmd_open "$@" ;;
        shell) cmd_shell "$@" ;;
        end) cmd_end "$@" ;;
    esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi
