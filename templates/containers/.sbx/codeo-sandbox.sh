#!/usr/bin/env bash
# codeo-template: 18
# Starts, opens and ends one Docker Sandboxes (sbx) sandbox per GitHub issue. It runs on a Linux, macOS
# or WSL2 host under bash 4.3 or later, and drives sbx, or sbx.exe from WSL2.
#
#   codeo-sandbox.sh issue <N> <branch> [--yes] [--allow-branch-container] [--override <words>]
#   codeo-sandbox.sh open <N> [--override <words>]
#   codeo-sandbox.sh shell <N> [--override <words>]
#   codeo-sandbox.sh end <N> [--force] [--override <words>]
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

owner_matches() {
    local a b
    [[ -n "$1" && -n "$2" ]] || return 1
    a=$(printf '%s' "$1" | LC_ALL=C tr '[:upper:]' '[:lower:]')
    b=$(printf '%s' "$2" | LC_ALL=C tr '[:upper:]' '[:lower:]')
    [[ "$a" == "$b" ]]
}

# Metadata helpers (out-of-tree mode 0600 key=value file, never sourced, refusing symlinks).
sbx_meta_path() { printf '.meta-%s\n' "$1"; }

sbx_meta_get() {
    local file=$1 want=$2 k v
    [[ ! -L "$file" && -r "$file" && -f "$file" ]] || return 0
    while IFS='=' read -r k v || [[ -n "$k" ]]; do
        k=${k//$'\r'/}
        v=${v//$'\r'/}
        if [[ "$k" == "$want" ]]; then
            printf '%s\n' "$v"
            return 0
        fi
    done <"$file"
}

sbx_meta_write() {
    local name=$1 n=$2 owner=$3 branch=$4 file tmp
    file=$(sbx_meta_path "$name")
    [[ ! -L "$file" ]] || die "metadata path $file is a symbolic link; refusing to write"
    (
        umask 077
        tmp=$(mktemp ".meta.XXXXXX") || exit 1
        {
            printf 'owner=%s\n' "$owner"
            printf 'repo=%s\n' "$(repo_wanted)"
            printf 'issue=%s\n' "$n"
            printf 'branch=%s\n' "$branch"
        } >"$tmp"
        chmod 600 "$tmp" 2>/dev/null || true
        mv -f "$tmp" "$file"
    ) || die "could not write metadata file $file"
}

override_words=''
take_override() {
    [[ -z "$override_words" ]] || usage
    [[ "$1" =~ [^[:space:]] && "$1" != *[[:cntrl:]]* ]] || usage
    override_words=$1
}

need_override_commit=0
override_target_owner=''

# owner_gate <name> <N> <caller>: verify repository and ownership of an existing sandbox; cross-repo is always refused,
# cross-owner or unowned requires --override <words> (recorded fail-closed before mutating anything).
owner_gate() {
    local name=$1 n=$2 me=$3 mfile recorded recorded_repo want
    need_override_commit=0
    override_target_owner=''
    mfile=$(sbx_meta_path "$name")
    [[ ! -L "$mfile" ]] || die "metadata file $mfile is a symbolic link; refusing"
    recorded_repo=$(sbx_meta_get "$mfile" repo)
    want=$(repo_wanted)
    if [[ -n "$recorded_repo" ]] && [[ "$(repo_norm "$recorded_repo")" != "$want" ]]; then
        die "sandbox $name belongs to repository $recorded_repo, not $want; refusing"
    fi
    recorded=$(sbx_meta_get "$mfile" owner)
    if [[ -z "$recorded" ]]; then
        if [[ -z "$override_words" ]]; then
            die "sandbox $name has no recorded owner; pass --override <words> to take over"
        fi
        need_override_commit=1
        override_target_owner=unowned
        return 0
    fi
    if owner_matches "$recorded" "$me"; then
        return 0
    fi
    if [[ -z "$override_words" ]]; then
        die "sandbox $name belongs to $recorded, not $me; pass --override <words> to take over"
    fi
    need_override_commit=1
    override_target_owner=$recorded
    return 0
}

commit_override() {
    local n=$1 rc=0
    [[ "$need_override_commit" == 1 ]] || return 0
    [[ -f "$tracker" ]] || die "cannot record --override on #$n: codeo-track.sh not found; nothing touched"
    CODEO_REPO_URL="${CODEO_REPO_URL:-https://github.com/@REPO_SLUG@.git}" "$BASH" "$tracker" override "$n" "$override_target_owner" "$override_words" </dev/null || rc=$?
    [[ "$rc" -eq 0 ]] || die "could not record --override on #$n (track override exited $rc); nothing touched"
    need_override_commit=0
    return 0
}

# resolve_sandbox <N> [<mode:create|access>]: set sbx_name and sbx_state for issue N using owner-scoped
# <codename>-<owner-slug>-<N>, with owner-verified fallback to legacy-slug or bare <codename>-<N>.
sbx_name=''
sbx_state=''
resolve_sandbox() {
    local n=$1 mode=${2:-access} slug lslug="" cand st crec
    caller_login=$(owner_raw) || exit 1
    slug=$(owner_slug "$caller_login") || exit 1
    sbx_name="$proj_codename-$slug-$n"
    sbx_state=$(sandbox_state "$sbx_name") || exit 1
    if [[ "$sbx_state" != missing || -e "$sbx_name" || -L "$sbx_name" ]]; then
        return 0
    fi
    lslug=$(legacy_owner_slug "$caller_login" 2>/dev/null) || lslug=''
    for cand in ${lslug:+"$proj_codename-$lslug-$n"} "$proj_codename-$n"; do
        [[ -n "$cand" && "$cand" != "$sbx_name" ]] || continue
        st=$(sandbox_state "$cand") || exit 1
        if [[ "$st" != missing || -e "$cand" || -L "$cand" ]]; then
            crec=$(sbx_meta_get "$(sbx_meta_path "$cand")" owner)
            if [[ -n "$crec" ]] && owner_matches "$crec" "$caller_login"; then
                sbx_name=$cand
                sbx_state=$st
                return 0
            fi
            if [[ "$mode" == access || -n "$override_words" ]]; then
                sbx_name=$cand
                sbx_state=$st
                return 0
            fi
        fi
    done
    return 0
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
        echo 'usage: codeo-sandbox.sh issue <N> <branch> [--yes] [--allow-branch-container] [--override <words>] | open <N> [--override <words>] | shell <N> [--override <words>] | end <N> [--force] [--override <words>]'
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
  codeo-sandbox.sh issue <N> <branch> [--yes] [--allow-branch-container] [--override <words>]
  codeo-sandbox.sh open <N> [--override <words>]
  codeo-sandbox.sh shell <N> [--override <words>]
  codeo-sandbox.sh end <N> [--force] [--override <words>]

DESCRIPTION
  Run one owner-scoped sandbox, @CODENAME@-<owner-slug>-<N>, per GitHub issue on a Linux, macOS or
  WSL2 host, driving sbx (or sbx.exe from WSL2). It needs bash 4.3 or later and sbx.

  Commands:
    issue   clone the repository to ./@CODENAME@-<owner-slug>-<N> (mode 0700) on <branch>, create the sandbox
            from it, run the start script in it and keep it running detached; a sandbox that exists is reused
    open    open VS Code on the sandbox's folder over SSH, starting the sandbox when stopped
    shell   open a login shell in the sandbox, starting it when stopped
    end     remove the sandbox; refuses while it holds commits on no origin branch or uncommitted work,
            and says so on stdout

  -h or --help among a command's arguments, before any --, prints this help; after a --, an
  argument that begins with - is a usage error. A bad or missing argument, or an unknown command,
  prints the usage on stderr, exits 2 and runs nothing.

OPTIONS
  --yes       (issue) answer yes to the question about a duplicate on another host
  --allow-branch-container
              (issue) allow reading .sbx/claude-image and .devcontainer/scripts/* from the unmerged
              issue branch instead of committed origin/<base> (or set CODEO_ALLOW_BRANCH_CONTAINER=1)
  --override <words>
              act on another owner's or unowned sandbox after recording the override on the issue
  --force     (end) remove the sandbox even with unpushed or uncommitted work;
              its refs are kept under refs/sandboxes/ in the clone directory (never bypasses ownership)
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

# read_pin <dir>: read the one-line pin into create_agent. Precedence:
#   1. CODEO_SBX_IMAGE (explicit host file override)
#   2. Unless --allow-branch-container / CODEO_ALLOW_BRANCH_CONTAINER=1 is set, committed base branch
#      (refs/remotes/origin/$base_ref:.sbx/claude-image, else origin/HEAD:.sbx/claude-image); never an unmerged
#      branch's .sbx/claude-image without explicit opt-in.
#   3. With --allow-branch-container / CODEO_ALLOW_BRANCH_CONTAINER=1: <dir>/.sbx/claude-image, else base branch.
# Refuse missing pins or any line that is not docker.io/sbx/claude@sha256:<64 hex>.
read_pin() {
    local dir=$1 source="" line='' branch_line='' allow=$allow_branch_container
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

# ensure_host_clone <dir> <branch>: make ./<dir> a mode-0700 clone on <branch>, or refuse one that is not; an existing
# clone whose sandbox is missing is fast-forwarded to origin/<branch> (refused when it cannot be).
ensure_host_clone() {
    local dir=$1 branch=$2 current state want url got
    if [[ ! -e "$dir" ]]; then
        { (umask 077 && git clone --branch "$branch" "${CODEO_REPO_URL:-https://github.com/@REPO_SLUG@.git}" "$dir") 2>&1 1>&3 | redact_stream >&2; } 3>&1 ||
            die "git clone of $branch into $dir failed"
        chmod 700 "$dir" 2>/dev/null || true
        return 0
    fi
    [[ ! -L "$dir" && -e "$dir/.git" ]] || die "$dir exists here but is not a git clone: move it away, then run this again"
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

# ensure_windows_trust <dir>: with sbx.exe, make Windows git trust the clone through its \\wsl.localhost
# path, adding the line once; without git.exe, print the command as one todo line.
ensure_windows_trust() {
    ((windows == 1)) || return 0
    local dir=$1 path
    if [[ -z ${WSL_DISTRO_NAME:-} ]]; then
        echo "todo: WSL_DISTRO_NAME is not set, so the clone's Windows path is not known: run git.exe config --global --add safe.directory %(prefix)///wsl.localhost/<distro>$(cd "$dir" && pwd -P)"
        return 0
    fi
    path="%(prefix)///wsl.localhost/${WSL_DISTRO_NAME:-}$(cd "$dir" && pwd -P)"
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

# ensure_sandbox <name> <N>: read the image pin and create the sandbox from inside the clone unless one by that name exists (a stopped
# one is left alone: sbx exec starts it), then write the marker session-title.sh looks for, holding the sandbox name. The marker is
# written on every run, so a rerun repairs a missing one. It then writes the host record (ensure_record) unless the sandbox has one.
ensure_sandbox() {
    local name=$1 n=$2 state created=0
    state=$(sandbox_state "$name")
    if [[ "$state" == missing ]]; then
        read_pin "$name"
        { (cd "$name" && "$sbx" create --clone --name "$name" --cpus 2 --memory 4g "$create_agent" .) 2>&1 1>&3 | redact_stream >&2; } 3>&1 ||
            die "could not create the sandbox $name"
        track add "$n" sandbox "$name"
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

# check_name <name> <N>: refuse (exit 1) unless the clone's lock names issue <N> and its origin is this
# project's repository.
check_name() {
    local name=$1 n=$2 expected lock
    expected="$proj_codename-$n"
    lock=$("$sbx" exec "$name" bash .devcontainer/scripts/container-name.sh --docker 2>/dev/null) ||
        die "could not read the sandbox's lock in $name: run $sbx exec $name bash .devcontainer/scripts/container-name.sh --docker to see why, then run issue $n <branch> again"
    lock=${lock//$'\r'/}
    if [[ "$lock" != "$expected" ]]; then
        if [[ "$lock" != "$proj_codename"-[1-9]* ]]; then
            die "the sandbox is $name but its clone holds no workflow lock: run /codeo:init #$n on its branch, then issue $n <branch> again"
        fi
        die "the sandbox is $name but its lock is for $lock: end it and run issue ${lock#"$proj_codename"-} <branch>"
    fi
    repo_matches "$name" ||
        die "the sandbox $name does not hold ${repo_want} (its origin is ${repo_origin:-unreadable}): end it with codeo-sandbox.sh end $n, then run issue $n <branch> again"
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
    local yes=0 num branch name state existed=0
    (($# >= 2)) || usage
    num=$1 branch=$2
    shift 2
    while (($# > 0)); do
        case "$1" in
            --yes) [[ "$yes" == 0 ]] || usage; yes=1 ;;
            --allow-branch-container) [[ "$allow_branch_container" == 0 ]] || usage; allow_branch_container=1 ;;
            --override)
                (($# >= 2)) || usage
                take_override "$2"
                shift
                ;;
            *) usage ;;
        esac
        shift
    done
    valid_number "$num" || usage
    valid_branch "$branch" || usage
    pick_sbx
    resolve_sandbox "$num" create
    name=$sbx_name
    state=$sbx_state
    if [[ "$state" != missing || -e "$name" || -L "$name" ]]; then
        existed=1
        owner_gate "$name" "$num" "$caller_login"
        commit_override "$num"
    fi
    # A missing clone is made with git: on a Mac without the Command Line Tools that opens an installer or
    # fails, so say so before it starts (an absent git counts as not usable).
    if [[ ! -e "$name" ]] && host_is_macos; then
        git_is_usable || die "git is not usable: run xcode-select --install (macOS Command Line Tools), then run this again"
    fi
    # The confirmation needs only <N>: ask before the clone, so a refusal leaves nothing behind. It applies
    # when the sandbox is to be created, as ensure_sandbox does.
    if [[ "$state" == missing ]]; then track_confirm "$num" "$yes"; fi
    ensure_host_clone "$name" "$branch"
    if [[ "$existed" == 0 || -n "$override_target_owner" ]]; then
        sbx_meta_write "$name" "$num" "$caller_login" "$branch"
    fi
    ensure_windows_trust "$name"
    ensure_sandbox "$name" "$num"
    run_start "$name" ||
        die "the start script failed in $name: fix what it printed above, then run codeo-sandbox.sh issue $num $branch again, or codeo-sandbox.sh shell $num to look inside"
    check_name "$name" "$num"
    ensure_detached "$name"
}

# require_sandbox <N>: resolve sbx_name and required_state, enforce owner_gate and commit_override; exit 1 naming the
# creating command unless the sandbox exists (a stopped one is fine: sbx exec starts it).
require_sandbox() {
    local n=$1
    resolve_sandbox "$n" access
    required_state=$sbx_state
    [[ "$required_state" != missing ]] ||
        die "$sbx_name does not exist: create it with codeo-sandbox.sh issue $n <branch>"
    owner_gate "$sbx_name" "$n" "$caller_login"
    commit_override "$n"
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
    local num=''
    while (($# > 0)); do
        case "$1" in
            --override)
                (($# >= 2)) || usage
                take_override "$2"
                shift
                ;;
            -*) usage ;;
            *)
                [[ -z "$num" ]] || usage
                num=$1
                ;;
        esac
        shift
    done
    [[ -n "$num" ]] && valid_number "$num" || usage
    pick_sbx
    require_sandbox "$num"
    local name=$sbx_name path ssh=ssh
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
    local num=''
    while (($# > 0)); do
        case "$1" in
            --override)
                (($# >= 2)) || usage
                take_override "$2"
                shift
                ;;
            -*) usage ;;
            *)
                [[ -z "$num" ]] || usage
                num=$1
                ;;
        esac
        shift
    done
    [[ -n "$num" ]] && valid_number "$num" || usage
    pick_sbx
    require_sandbox "$num"
    if [[ -t 0 ]]; then
        exec "$sbx" exec -it "$sbx_name" bash -l
    fi
    exec "$sbx" exec -i "$sbx_name" bash -l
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
    local num='' force=0
    while (($# > 0)); do
        case "$1" in
            --force) [[ "$force" == 0 ]] || usage; force=1 ;;
            --override)
                (($# >= 2)) || usage
                take_override "$2"
                shift
                ;;
            -*) usage ;;
            *)
                [[ -z "$num" ]] || usage
                num=$1
                ;;
        esac
        shift
    done
    [[ -n "$num" ]] && valid_number "$num" || usage
    pick_sbx
    resolve_sandbox "$num" access
    local name=$sbx_name dir=$sbx_name state=$sbx_state commits count refs prefix report
    [[ "$state" != missing ]] || die "no sandbox $name"
    # Ownership and repository gate ALWAYS runs; --force never bypasses it.
    owner_gate "$name" "$num" "$caller_login"
    commit_override "$num"
    [[ -d "$dir" ]] || die "no clone $dir here: cannot check $name for unpushed commits, nothing removed"
    if [[ "$state" == stopped ]]; then
        "$sbx" exec "$name" true || die_unreadable "$name" "$force" "could not start $name"
    fi
    fetch_sandbox "$dir" "$name" || die_unreadable "$name" "$force" "could not fetch sandbox-$name into $dir"
    { git -C "$dir" fetch origin 2>&1 1>&3 | redact_stream >&2; } 3>&1 || die "could not fetch origin: cannot prove anything is pushed, nothing removed"
    { git -C "$dir" fetch origin '+refs/pull/*/head:refs/remotes/origin/pr/*' 2>&1 1>&3 | redact_stream >&2; } 3>&1 || die "could not fetch the pull-request heads of origin: cannot prove anything is delivered, nothing removed"
    refs=$(git -C "$dir" for-each-ref --count=1 --format=x "refs/sandboxes/$name/") || die "could not read the refs of $dir, nothing removed"
    if [[ -z "$refs" ]] && ((force == 0)); then
        die "no branches of $name were found under refs/sandboxes/$name/ after the fetch, so nothing can be proved and nothing is removed: end $num --force removes it anyway"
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
            echo "nothing removed: commit and push it from the sandbox, or run: codeo-sandbox.sh end $num --force"
        else
            echo "nothing removed: push them from the sandbox, or run: codeo-sandbox.sh end $num --force"
        fi
        return 1
    fi
    "$sbx" rm --force "$name" || die "could not remove $name"
    rm -f "$(sbx_meta_path "$name")"
    track mark "$num" sandbox "$name" removed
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
