#!/usr/bin/env bash
# codeo-template: 5
# OS-neutral native git-worktree issue workspace runtime (macOS and Linux, bash 3.2 and BSD portable).
# Maintains one bare mirror per project under ${CODEO_WORKTREE_ROOT:-$(home_dir)/worktrees} and creates
# isolated per-issue worktrees at <root>/<codename>-<N> with out-of-tree 0600 metadata (.meta-<codename>-<N>)
# and a .codeo/active workflow lock compatible with role.sh (issue:<N>).
#
#   codeo-worktree.sh issue <N> <branch> [--yes] [--override <words>] [--login-from-serve]
#   codeo-worktree.sh shell <N> [--override <words>]
#   codeo-worktree.sh open <N> [--override <words>]
#   codeo-worktree.sh check <N>
#   codeo-worktree.sh rm <N> [--force] [--override <words>]
#   codeo-worktree.sh list [--verbose] [--pool-rows]
#   codeo-worktree.sh holds <N> [--login-from-serve]
#   codeo-worktree.sh status <N> [--login-from-serve]
#   codeo-worktree.sh path <N> [--login-from-serve]
set -euo pipefail
export LC_ALL=C

die() {
    echo "worktree: $1" >&2
    exit "${2:-1}"
}

usage() {
    {
        echo 'usage: codeo-worktree.sh issue <N> <branch> [--yes] [--override <words>] | shell <N> | open <N> | check <N> | rm <N> [--force] | list [--verbose] | holds <N> | status <N> | path <N>'
        echo "Try 'codeo-worktree.sh --help' for more information."
    } >&2
    exit 2
}

help_text() {
    cat <<'HELP'
NAME
  codeo-worktree.sh - native git-worktree issue workspaces (macOS and Linux)

SYNOPSIS
  codeo-worktree.sh issue <N> <branch> [--yes] [--override <words>] [--login-from-serve]
  codeo-worktree.sh shell <N> [--override <words>]
  codeo-worktree.sh open <N> [--override <words>]
  codeo-worktree.sh check <N>
  codeo-worktree.sh rm <N> [--force] [--override <words>]
  codeo-worktree.sh list [--verbose] [--pool-rows]
  codeo-worktree.sh holds <N> [--login-from-serve]
  codeo-worktree.sh status <N> [--login-from-serve]
  codeo-worktree.sh path <N> [--login-from-serve]

DESCRIPTION
  Creates and manages per-issue git worktrees backed by a single bare mirror per project
  under CODEO_WORKTREE_ROOT (default <home-dir>/worktrees). Each worktree sits at
  <root>/<codename>-<N>, holds .codeo/active (so role.sh reports issue:<N>), and stores
  out-of-tree ownership metadata in <root>/.meta-<codename>-<N> (mode 0600).

OPTIONS
  --yes               do not prompt when confirming duplicate workspaces
  --force             (rm) remove even when unsaved work exists or check fails (never bypasses ownership)
  --override <words>  take over another owner's worktree after recording the override on the issue
  --verbose           (list) include verbose columns
  --pool-rows         (list) emit raw tab-separated rows for codeo list / pool aggregation
  -h, --help          print this help and exit

ENVIRONMENT
  CODEO_WORKTREE_ROOT     host directory for bare mirrors and issue worktrees (absolute path)
  CODEO_HOME              codeo data directory (default ${XDG_DATA_HOME:-~/.local/share}/@CODENAME@)
  CODEO_SERVE_HOME        where serve.conf lives (default $CODEO_HOME)
  CODEO_REPO_URL          origin git URL (default https://github.com/@REPO_SLUG@.git)
  CODEO_PROJECT_CODENAME  project codename override (default @CODENAME@)
  CODEO_TRACK             path to codeo-track.sh (default beside this script)
  CODEO_WORKTREE_SHELL    shell program for `shell` (default $SHELL, else /bin/bash)
HELP
}

valid_number() {
    [[ "$1" =~ ^[1-9][0-9]*$ ]]
}

valid_branch() {
    [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ && "$1" != *..* ]]
}

valid_codename() {
    [[ "$1" =~ ^[a-z][a-z0-9]*(-[a-z0-9]+)*$ && ${#1} -ge 2 && ${#1} -le 30 ]]
}

proj_codename=${CODEO_PROJECT_CODENAME:-@CODENAME@}
valid_codename "$proj_codename" || die "invalid project codename '$proj_codename'"

repo_url=${CODEO_REPO_URL:-https://github.com/@REPO_SLUG@.git}
self_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

default_home() {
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

home_dir() {
    if [[ -n "${CODEO_HOME:-}" ]]; then
        printf '%s\n' "$CODEO_HOME"
    else
        default_home "$proj_codename"
    fi
}

serve_home() {
    if [[ -n "${CODEO_SERVE_HOME:-}" ]]; then
        printf '%s\n' "$CODEO_SERVE_HOME"
    elif [[ -n "${CODEO_HOME:-}" ]]; then
        printf '%s\n' "$CODEO_HOME"
    else
        default_home "@CODENAME@"
    fi
}

worktree_root() {
    local r=${CODEO_WORKTREE_ROOT:-}
    if [[ -z "$r" ]]; then
        r="$(home_dir)/worktrees"
    fi
    while [[ "$r" == ?*/ ]]; do r=${r%/}; done
    [[ "$r" == /* ]] || die "CODEO_WORKTREE_ROOT must be an absolute path"
    [[ "$r" != *[[:cntrl:]]* ]] || die "CODEO_WORKTREE_ROOT contains a control character"
    case "/$r/" in
        */../*) die "CODEO_WORKTREE_ROOT must not contain '..'" ;;
    esac
    printf '%s\n' "$r"
}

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

caller_login=''
owner_raw() {
    local o=$caller_login
    if [[ -z "$o" ]]; then
        o=$(gh api user -q .login 2>/dev/null </dev/null) || o=''
    fi
    o=${o//$'\r'/}
    [[ -n "$o" && "$o" != *[[:space:]]* && "$o" != *[[:cntrl:]]* ]] ||
        die 'cannot tell who you are: gh could not answer. Sign in with gh auth login; on a macOS host reached over ssh the token must not sit in the locked login keychain (gh auth login --insecure-storage)'
    printf '%s\n' "$o"
}

request_login() {
    local o
    o=$(conf_value owner)
    o=${o//$'\r'/}
    [[ -n "$o" ]] || die 'no login recorded: run codeo serve install'
    [[ "$o" != *[[:space:]]* && "$o" != *[[:cntrl:]]* ]] || die 'the login recorded in serve.conf is not usable: run codeo serve install'
    printf '%s\n' "$o"
}

lower_str() {
    printf '%s' "$1" | tr '[:upper:]' '[:lower:]'
}

owner_matches() {
    local a b
    [[ -n "$1" && -n "$2" ]] || return 1
    a=$(lower_str "$1")
    b=$(lower_str "$2")
    [[ "$a" == "$b" ]]
}

# repo_norm <url-or-path>: normalize a git repository URL or path for cross-repo ownership checks.
repo_norm() {
    local r=$1
    r=${r%/}
    r=${r%.git}
    case "$r" in
        https://*|http://*|ssh://*|git@*) lower_str "$r" ;;
        *) printf '%s\n' "$r" ;;
    esac
}

repo_matches() {
    local a b
    [[ -n "$1" && -n "$2" ]] || return 1
    a=$(repo_norm "$1")
    b=$(repo_norm "$2")
    [[ "$a" == "$b" ]]
}

valid_wt_dir() {
    [[ ! -L "$1" && -d "$1" && -e "$1/.git" ]]
}

# Tracker helpers (bash 3.2 safe; best-effort on add/mark, fail-closed on override).
tracker_path() {
    local t=${CODEO_TRACK:-}
    if [[ -n "$t" ]]; then
        printf '%s\n' "$t"
        return 0
    fi
    if [[ -f "$self_dir/codeo-track.sh" ]]; then
        printf '%s\n' "$self_dir/codeo-track.sh"
        return 0
    fi
    local h
    h=$(home_dir)
    if [[ -f "$h/codeo-track.sh" ]]; then
        printf '%s\n' "$h/codeo-track.sh"
        return 0
    fi
    return 1
}

track_call() {
    local trk rc=0
    trk=$(tracker_path) || return 0
    [[ -f "$trk" ]] || return 0
    CODEO_REPO_URL="$repo_url" bash "$trk" "$@" </dev/null || rc=$?
    [[ "$rc" -eq 0 ]] || echo "worktree: note: tracking comment was not updated (track $1 exited $rc)" >&2
    return 0
}

track_confirm() {
    local n=$1 yes=$2 trk
    trk=$(tracker_path) || return 0
    [[ -f "$trk" ]] || return 0
    if [[ "$yes" == 1 ]]; then
        CODEO_REPO_URL="$repo_url" bash "$trk" confirm "$n" --yes || exit 1
    else
        CODEO_REPO_URL="$repo_url" bash "$trk" confirm "$n" || exit 1
    fi
}

# Metadata helpers (out-of-tree 0600 key=value file, never sourced).
meta_path() {
    printf '%s/.meta-%s-%s\n' "$1" "$proj_codename" "$2"
}

meta_get() {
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

meta_write() {
    local root=$1 n=$2 owner=$3 branch=$4 created=$5 file tmp
    file=$(meta_path "$root" "$n")
    [[ ! -L "$file" ]] || die "metadata path $file is a symbolic link; refusing to write"
    (
        umask 077
        tmp=$(mktemp "$root/.meta.XXXXXX") || exit 1
        {
            printf 'owner=%s\n' "$owner"
            printf 'repo=%s\n' "$repo_url"
            printf 'issue=%s\n' "$n"
            printf 'branch=%s\n' "$branch"
            printf 'created=%s\n' "$created"
        } >"$tmp"
        chmod 600 "$tmp" 2>/dev/null || true
        mv -f "$tmp" "$file"
    ) || die "could not write metadata file $file"
}

# Lock file inside worktree for role.sh compatibility (role.sh reports issue:<N>). Refuses symlinks and writes atomically.
write_active_lock() {
    local wt_dir=$1 n=$2 branch=$3 owner=$4 started=$5 tmp
    [[ ! -L "$wt_dir" ]] || die "worktree path $wt_dir is a symbolic link; refusing to write lock"
    [[ ! -L "$wt_dir/.codeo" ]] || die "$wt_dir/.codeo is a symbolic link; refusing to write lock"
    mkdir -p "$wt_dir/.codeo" || die "could not create $wt_dir/.codeo"
    [[ ! -L "$wt_dir/.codeo/active" ]] || die "$wt_dir/.codeo/active is a symbolic link; refusing to write lock"
    tmp=$(mktemp "$wt_dir/.codeo/.active.XXXXXX") || die "could not create temporary lock file in $wt_dir/.codeo"
    {
        printf 'issue: %s\n' "$n"
        printf 'branch: %s\n' "$branch"
        printf 'user: %s\n' "$owner"
        printf 'host: worktree\n'
        printf 'started: %s\n' "$started"
    } >"$tmp"
    mv -f "$tmp" "$wt_dir/.codeo/active" || { rm -f "$tmp"; die "could not write $wt_dir/.codeo/active"; }
}

ensure_mirror_exclude() {
    local mirror=$1 ex
    ex="$mirror/info/exclude"
    mkdir -p "$mirror/info" 2>/dev/null || true
    if [[ ! -f "$ex" ]] || ! grep -qxF '.codeo/active' "$ex" 2>/dev/null; then
        printf '.codeo/active\n' >>"$ex" 2>/dev/null || true
    fi
}

# GitHub auth for HTTPS fetches (bash 3.2 safe; never alters local file:// or path URLs).
git_run_auth() {
    local tok="" name v
    case "$repo_url" in
        https://github.com/*)
            case "${CODEO_NO_GH_AUTH:-0}" in
                0)
                    for name in GH_TOKEN GITHUB_TOKEN; do
                        v=${!name:-}
                        if [[ -n "$v" && "$v" =~ ^[A-Za-z0-9_.~+/=-]+$ ]]; then
                            tok=$v
                            break
                        fi
                    done
                    if [[ -z "$tok" ]] && command -v gh >/dev/null 2>&1; then
                        v=$(gh auth token --hostname github.com 2>/dev/null </dev/null || true)
                        v=${v//$'\r'/}
                        v=${v//$'\n'/}
                        if [[ -n "$v" && "$v" =~ ^[A-Za-z0-9_.~+/=-]+$ ]]; then
                            tok=$v
                        fi
                    fi
                    ;;
            esac
            ;;
    esac
    if [[ -z "$tok" ]]; then
        GIT_TERMINAL_PROMPT=0 git "$@"
        return $?
    fi
    (
        export GH_TOKEN=$tok
        export GIT_TERMINAL_PROMPT=0
        export GIT_CONFIG_COUNT=2
        export GIT_CONFIG_KEY_0=credential.https://github.com.helper
        export GIT_CONFIG_VALUE_0=
        export GIT_CONFIG_KEY_1=credential.https://github.com.helper
        if command -v gh >/dev/null 2>&1; then
            export GIT_CONFIG_VALUE_1='!gh auth git-credential'
        else
            export GIT_CONFIG_VALUE_1='!f() { echo username=x-access-token; echo "password=$GH_TOKEN"; }; f'
        fi
        git "$@"
    )
}

# Mirror lock (mkdir with stale-pid recovery; portable across Linux and macOS).
mirror_lock=""
release_mirror_lock() {
    [[ -z "$mirror_lock" ]] || rm -rf "$mirror_lock"
    mirror_lock=""
}
trap release_mirror_lock EXIT

take_mirror_lock() {
    local root=$1 lock moved holder="" again="" i
    lock="$root/.mirror-$proj_codename.lock"
    moved="$root/.mirror-$proj_codename.lock.stale.$$"
    mkdir -p "$root" || die "could not create worktree root $root"
    for ((i = 0; i < 30; i++)); do
        if mkdir "$lock" 2>/dev/null; then
            echo "$$" >"$lock/pid" || { rm -rf "$lock"; die "could not record mirror lock"; }
            mirror_lock=$lock
            return 0
        fi
        holder=""
        [[ ! -r "$lock/pid" ]] || read -r holder <"$lock/pid" || true
        if [[ -n "$holder" && "$holder" =~ ^[0-9]+$ ]] && ! kill -0 "$holder" 2>/dev/null; then
            if mv "$lock" "$moved" 2>/dev/null; then
                again=""
                [[ ! -r "$moved/pid" ]] || read -r again <"$moved/pid" || true
                if [[ "$again" == "$holder" ]]; then
                    rm -rf "$moved"
                    continue
                fi
                mv "$moved" "$lock" 2>/dev/null || rm -rf "$moved"
            fi
        fi
        sleep 1
    done
    die "mirror lock $lock is held by another process"
}

ensure_mirror() {
    local root=$1 mirror="$1/.mirror-$proj_codename.git" tmp
    [[ ! -L "$mirror" ]] || die "mirror path $mirror is a symbolic link; refusing to use"
    if [[ ! -d "$mirror" ]]; then
        tmp=$(mktemp -d "$root/.mirror-init.XXXXXX") || die "could not create temp directory in $root"
        if ! git_run_auth clone --bare -q "$repo_url" "$tmp" >/dev/null 2>&1; then
            rm -rf "$tmp"
            die "could not clone bare mirror from $repo_url"
        fi
        git -C "$tmp" config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*' || true
        mv "$tmp" "$mirror" || { rm -rf "$tmp"; die "could not move bare mirror into place"; }
    else
        git -C "$mirror" remote set-url origin "$repo_url" >/dev/null 2>&1 || die "could not set origin URL on $mirror"
        git -C "$mirror" config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*' || true
    fi
    git_run_auth -C "$mirror" fetch -q --prune origin '+refs/heads/*:refs/remotes/origin/*' 2>/dev/null ||
        die "could not fetch origin into mirror $mirror"
    ensure_mirror_exclude "$mirror"
}

override_words=""
take_override() {
    [[ -z "$override_words" ]] || usage
    [[ "$1" =~ [^[:space:]] && "$1" != *[[:cntrl:]]* ]] || usage
    override_words=$1
}

# owner_gate <root> <N> <caller>: verify repository and ownership of an existing worktree; cross-repo is always
# refused (never bypassable by --override or --force); cross-owner requires --override (fail-closed).
need_override_commit=0
override_target_owner=""
owner_gate() {
    local root=$1 n=$2 me=$3 mfile recorded recorded_repo
    need_override_commit=0
    override_target_owner=""
    mfile=$(meta_path "$root" "$n")
    [[ ! -L "$mfile" ]] || die "metadata file $mfile is a symbolic link; refusing"
    recorded_repo=$(meta_get "$mfile" repo)
    if [[ -n "$recorded_repo" ]] && ! repo_matches "$recorded_repo" "$repo_url"; then
        die "worktree $proj_codename-$n belongs to repository $recorded_repo, not $repo_url; refusing"
    fi
    recorded=$(meta_get "$mfile" owner)
    if [[ -z "$recorded" ]]; then
        if [[ -z "$override_words" ]]; then
            die "worktree $proj_codename-$n has no recorded owner; pass --override <words> to take over"
        fi
        need_override_commit=1
        override_target_owner=unowned
        return 0
    fi
    if owner_matches "$recorded" "$me"; then
        return 0
    fi
    if [[ -z "$override_words" ]]; then
        die "worktree $proj_codename-$n belongs to $recorded, not $me; pass --override <words> to take over"
    fi
    need_override_commit=1
    override_target_owner=$recorded
    return 0
}

commit_override() {
    local n=$1 trk rc=0
    [[ "$need_override_commit" == 1 ]] || return 0
    trk=$(tracker_path) || die "cannot record --override on #$n: codeo-track.sh not found; nothing touched"
    [[ -f "$trk" ]] || die "cannot record --override on #$n: codeo-track.sh not found; nothing touched"
    CODEO_REPO_URL="$repo_url" bash "$trk" override "$n" "$override_target_owner" "$override_words" </dev/null || rc=$?
    [[ "$rc" -eq 0 ]] || die "could not record --override on #$n (track override exited $rc); nothing touched"
    need_override_commit=0
    return 0
}

# branch_checked_out_elsewhere <mirror> <branch> <wt_dir>: return 0 if <branch> is checked out in a different worktree.
branch_checked_out_elsewhere() {
    local mirror=$1 branch=$2 self_wt=$3 line cur_wt="" cur_br=""
    while IFS= read -r line || [[ -n "$line" ]]; do
        case "$line" in
            'worktree '*) cur_wt=${line#worktree } ;;
            'branch '*)
                cur_br=${line#branch }
                if [[ "$cur_br" == "refs/heads/$branch" && "$cur_wt" != "$self_wt" ]]; then
                    printf '%s\n' "$cur_wt"
                    return 0
                fi
                ;;
            '') cur_wt="" cur_br="" ;;
        esac
    done < <(git -C "$mirror" worktree list --porcelain 2>/dev/null || true)
    return 1
}

cmd_issue() {
    [[ $# -ge 2 ]] || usage
    local n=$1 branch=$2 yes=0 from_serve=0 root mirror wt_dir now_ts other_wt
    shift 2
    valid_number "$n" || usage
    valid_branch "$branch" || usage
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --yes) yes=1 ;;
            --login-from-serve) from_serve=1; yes=1 ;;
            --override)
                [[ $# -ge 2 ]] || usage
                take_override "$2"
                shift
                ;;
            *) usage ;;
        esac
        shift
    done
    command -v git >/dev/null 2>&1 || die "git is not installed"
    if ((from_serve)); then
        caller_login=$(request_login) || exit 1
    else
        caller_login=$(owner_raw) || exit 1
    fi
    root=$(worktree_root) || exit 1
    mirror="$root/.mirror-$proj_codename.git"
    wt_dir="$root/$proj_codename-$n"
    now_ts=$(date -u +%Y-%m-%dT%H:%M:%SZ)

    if [[ -e "$wt_dir" || -L "$wt_dir" ]]; then
        valid_wt_dir "$wt_dir" || die "$wt_dir exists but is not a regular git worktree"
        owner_gate "$root" "$n" "$caller_login"
        commit_override "$n"
        if [[ ! -f "$wt_dir/.codeo/active" || -L "$wt_dir/.codeo/active" ]]; then
            write_active_lock "$wt_dir" "$n" "$branch" "$caller_login" "$now_ts"
        fi
        if [[ "$override_target_owner" != "" ]]; then
            meta_write "$root" "$n" "$caller_login" "$branch" "$now_ts"
        fi
        echo "worktree: ready $wt_dir"
        return 0
    fi

    if ((!from_serve)); then
        track_confirm "$n" "$yes"
    fi

    take_mirror_lock "$root"
    ensure_mirror "$root"
    git -C "$mirror" rev-parse -q --verify "refs/remotes/origin/$branch" >/dev/null 2>&1 ||
        die "branch $branch is not on origin ($repo_url)"
    git -C "$mirror" worktree prune >/dev/null 2>&1 || true
    if other_wt=$(branch_checked_out_elsewhere "$mirror" "$branch" "$wt_dir"); then
        die "branch $branch is already checked out in worktree $other_wt"
    fi
    git -C "$mirror" worktree add -q -B "$branch" "$wt_dir" "refs/remotes/origin/$branch" ||
        die "could not create worktree $wt_dir for branch $branch"
    git -C "$wt_dir" branch --set-upstream-to="origin/$branch" "$branch" >/dev/null 2>&1 || true
    write_active_lock "$wt_dir" "$n" "$branch" "$caller_login" "$now_ts"
    meta_write "$root" "$n" "$caller_login" "$branch" "$now_ts"
    release_mirror_lock
    track_call add "$n" worktree "$proj_codename-$n"
    echo "worktree: ready $wt_dir"
}

cmd_shell() {
    [[ $# -ge 1 ]] || usage
    local n=$1 root wt_dir sh_bin
    shift
    valid_number "$n" || usage
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --override)
                [[ $# -ge 2 ]] || usage
                take_override "$2"
                shift
                ;;
            *) usage ;;
        esac
        shift
    done
    caller_login=$(owner_raw) || exit 1
    root=$(worktree_root) || exit 1
    wt_dir="$root/$proj_codename-$n"
    valid_wt_dir "$wt_dir" || die "no worktree $proj_codename-$n found"
    owner_gate "$root" "$n" "$caller_login"
    commit_override "$n"
    sh_bin=${CODEO_WORKTREE_SHELL:-${SHELL:-/bin/bash}}
    cd "$wt_dir" || die "cannot enter $wt_dir"
    exec "$sh_bin" -l
}

cmd_open() {
    [[ $# -ge 1 ]] || usage
    local n=$1 root wt_dir
    shift
    valid_number "$n" || usage
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --override)
                [[ $# -ge 2 ]] || usage
                take_override "$2"
                shift
                ;;
            *) usage ;;
        esac
        shift
    done
    caller_login=$(owner_raw) || exit 1
    root=$(worktree_root) || exit 1
    wt_dir="$root/$proj_codename-$n"
    valid_wt_dir "$wt_dir" || die "no worktree $proj_codename-$n found"
    owner_gate "$root" "$n" "$caller_login"
    commit_override "$n"
    command -v code >/dev/null 2>&1 || die "VS Code CLI 'code' is not on PATH; open $wt_dir directly"
    code "$wt_dir"
}

# check_worktree <wt_dir>: print unsaved work headings; 0 clean, 1 dirty/unpushed/detached, 2 cannot check.
check_worktree() {
    local wt_dir=$1 dirty=0 st="" br="" out="" revs=""
    valid_wt_dir "$wt_dir" || return 2
    git_run_auth -C "$wt_dir" fetch -q --prune origin >/dev/null 2>&1 || return 2
    # Pull-request heads hold squash-merged commits after origin branch deletion; best-effort when origin has PR refs.
    git_run_auth -C "$wt_dir" fetch -q origin '+refs/pull/*/head:refs/remotes/origin/pr/*' >/dev/null 2>&1 || true
    st=$(git -C "$wt_dir" --no-optional-locks status --porcelain --untracked-files=normal 2>/dev/null) || return 2
    br=$(git -C "$wt_dir" branch --show-current 2>/dev/null) || return 2
    if [[ -n "$st" ]]; then
        dirty=1
        echo "uncommitted or untracked files:"
        printf '%s\n' "$st" | awk 'NR <= 10 { print "  " $0 }'
    fi
    if [[ -z "$br" ]]; then
        out=$(git -C "$wt_dir" branch -r --contains HEAD 2>/dev/null) || return 2
        if [[ -z "$out" ]]; then
            dirty=1
            echo "detached HEAD:"
            echo "  HEAD is detached"
        fi
    fi
    revs=$(git -C "$wt_dir" rev-list HEAD --not --remotes=origin 2>/dev/null) || return 2
    if [[ -n "$revs" ]]; then
        dirty=1
        echo "commits not pushed to origin:"
        printf '%s\n' "$revs" | awk 'NR <= 10 { print "  " $0 }'
    fi
    return "$dirty"
}

cmd_check() {
    [[ $# -eq 1 ]] || usage
    local n=$1 root wt_dir rc=0
    valid_number "$n" || usage
    root=$(worktree_root) || exit 1
    wt_dir="$root/$proj_codename-$n"
    valid_wt_dir "$wt_dir" || die "no worktree $proj_codename-$n found" 3
    take_mirror_lock "$root"
    check_worktree "$wt_dir" || rc=$?
    release_mirror_lock
    return "$rc"
}

cmd_rm() {
    local n="" force=0 root mirror wt_dir mfile br="" rc=0 report=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --force) force=1 ;;
            --override)
                [[ $# -ge 2 ]] || usage
                take_override "$2"
                shift
                ;;
            -*) usage ;;
            *)
                [[ -z "$n" ]] || usage
                n=$1
                ;;
        esac
        shift
    done
    [[ -n "$n" ]] && valid_number "$n" || usage
    caller_login=$(owner_raw) || exit 1
    root=$(worktree_root) || exit 1
    mirror="$root/.mirror-$proj_codename.git"
    wt_dir="$root/$proj_codename-$n"
    mfile=$(meta_path "$root" "$n")
    [[ ! -L "$wt_dir" && -d "$wt_dir" ]] || die "no worktree $proj_codename-$n found; nothing removed"
    # Ownership and repository gate ALWAYS runs; --force never bypasses it.
    owner_gate "$root" "$n" "$caller_login"
    commit_override "$n"
    br=$(meta_get "$mfile" branch)
    if [[ -z "$br" && -e "$wt_dir/.git" ]]; then
        br=$(git -C "$wt_dir" branch --show-current 2>/dev/null || true)
    fi
    take_mirror_lock "$root"
    if ((force == 0)); then
        report=$(check_worktree "$wt_dir") || rc=$?
        case "$rc" in
            0) ;;
            1)
                release_mirror_lock
                printf '%s\n' "$report" >&2
                die "worktree $proj_codename-$n holds work that exists only there; nothing removed (codeo rm $n --force removes it anyway)"
                ;;
            *)
                release_mirror_lock
                die "could not check worktree $proj_codename-$n for unsaved work; nothing removed (codeo rm $n --force removes it anyway)"
                ;;
        esac
    else
        report=$(check_worktree "$wt_dir" 2>/dev/null) || rc=$?
        if [[ "$rc" -eq 1 && -n "$report" ]]; then
            echo "--force: not kept from worktree $proj_codename-$n:"
            printf '%s\n' "$report"
        fi
    fi
    if [[ ! -L "$mirror" && -d "$mirror" ]]; then
        if ! git -C "$mirror" worktree remove --force "$wt_dir" >/dev/null 2>&1; then
            rm -rf "$wt_dir"
        fi
        git -C "$mirror" worktree prune >/dev/null 2>&1 || true
        if [[ -n "$br" ]] && ! branch_checked_out_elsewhere "$mirror" "$br" "$wt_dir" >/dev/null; then
            git -C "$mirror" branch -D "$br" >/dev/null 2>&1 || true
        fi
    else
        rm -rf "$wt_dir"
    fi
    release_mirror_lock
    rm -f "$mfile"
    track_call mark "$n" worktree "$proj_codename-$n" removed
    echo "removed worktree $proj_codename-$n"
}

cmd_holds() {
    [[ $# -eq 1 || $# -eq 2 ]] || usage
    local n=$1 from_serve=0 root wt_dir mfile recorded recorded_repo
    valid_number "$n" || usage
    if [[ $# -eq 2 ]]; then
        [[ "$2" == --login-from-serve ]] || usage
        from_serve=1
    fi
    root=$(worktree_root) || exit 1
    wt_dir="$root/$proj_codename-$n"
    valid_wt_dir "$wt_dir" || return 1
    if ((from_serve)); then
        caller_login=$(request_login) || return 1
    else
        caller_login=$(owner_raw) || return 1
    fi
    mfile=$(meta_path "$root" "$n")
    recorded=$(meta_get "$mfile" owner)
    recorded_repo=$(meta_get "$mfile" repo)
    [[ -n "$recorded" ]] && owner_matches "$recorded" "$caller_login" || return 1
    [[ -z "$recorded_repo" ]] || repo_matches "$recorded_repo" "$repo_url" || return 1
    printf '%s\n' "$proj_codename-$n"
    return 0
}

cmd_status() {
    [[ $# -eq 1 || $# -eq 2 ]] || usage
    local n=$1 from_serve=0 root wt_dir mfile recorded recorded_repo
    valid_number "$n" || usage
    if [[ $# -eq 2 ]]; then
        [[ "$2" == --login-from-serve ]] || usage
        from_serve=1
    fi
    root=$(worktree_root) || exit 1
    wt_dir="$root/$proj_codename-$n"
    if ! valid_wt_dir "$wt_dir"; then
        echo "serve: $proj_codename-$n missing"
        return 0
    fi
    if ((from_serve)); then
        caller_login=$(request_login) || exit 1
    else
        caller_login=$(owner_raw) || exit 1
    fi
    mfile=$(meta_path "$root" "$n")
    recorded=$(meta_get "$mfile" owner)
    recorded_repo=$(meta_get "$mfile" repo)
    if [[ -z "$recorded" ]] || ! owner_matches "$recorded" "$caller_login" || { [[ -n "$recorded_repo" ]] && ! repo_matches "$recorded_repo" "$repo_url"; }; then
        echo "serve: $proj_codename-$n missing"
        return 0
    fi
    if [[ ! -L "$wt_dir/.codeo/active" && -f "$wt_dir/.codeo/active" ]] && grep -Eq "^issue:[[:space:]]*#?${n}[[:space:]]*$" "$wt_dir/.codeo/active" 2>/dev/null; then
        echo "serve: $proj_codename-$n running lock taken"
    else
        echo "serve: $proj_codename-$n running lock not taken"
    fi
}

cmd_path() {
    [[ $# -eq 1 || $# -eq 2 ]] || usage
    local n=$1 from_serve=0 root wt_dir mfile recorded recorded_repo
    valid_number "$n" || usage
    if [[ $# -eq 2 ]]; then
        [[ "$2" == --login-from-serve ]] || usage
        from_serve=1
    fi
    root=$(worktree_root) || exit 1
    wt_dir="$root/$proj_codename-$n"
    valid_wt_dir "$wt_dir" || die "no worktree $proj_codename-$n found"
    if ((from_serve)); then
        caller_login=$(request_login) || exit 1
    else
        caller_login=$(owner_raw) || exit 1
    fi
    mfile=$(meta_path "$root" "$n")
    recorded=$(meta_get "$mfile" owner)
    recorded_repo=$(meta_get "$mfile" repo)
    if [[ -n "$recorded_repo" ]] && ! repo_matches "$recorded_repo" "$repo_url"; then
        die "worktree $proj_codename-$n belongs to repository $recorded_repo, not $repo_url; refusing"
    fi
    [[ -n "$recorded" ]] && owner_matches "$recorded" "$caller_login" ||
        die "worktree $proj_codename-$n belongs to ${recorded:-unowned}, not $caller_login"
    printf '%s\n' "$wt_dir"
}

clean_cell() {
    printf '%s' "$1" | tr -d '\000-\037\177'
}

read_lock_summary() {
    local f=$1 line k v u="" h="" st=""
    [[ -r "$f" ]] || { echo '-'; return 0; }
    while IFS= read -r line || [[ -n "$line" ]]; do
        k=${line%%:*}
        v=${line#*:}
        v=${v# }
        case "$k" in
            user) u=$(clean_cell "$v") ;;
            host) h=$(clean_cell "$v") ;;
            started) st=$(clean_cell "$v") ;;
        esac
    done <"$f"
    if [[ -n "$u" && -n "$h" && -n "$st" ]]; then
        printf '%s@%s since %s\n' "$u" "$h" "$st"
    else
        echo '-'
    fi
}

cmd_list() {
    local verbose=0 root d base n mfile recorded br tree cnt st created lock
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --verbose) verbose=1 ;;
            --pool-rows) ;;
            *) usage ;;
        esac
        shift
    done
    root=$(worktree_root) || exit 1
    [[ -d "$root" ]] || return 0
    local found_any=0
    for d in "$root/$proj_codename-"*; do
        valid_wt_dir "$d" || continue
        base=${d##*/}
        n=${base#"$proj_codename-"}
        valid_number "$n" || continue
        found_any=1
        break
    done
    ((found_any == 1)) || return 0
    caller_login=$(owner_raw) || exit 1
    for d in "$root/$proj_codename-"*; do
        valid_wt_dir "$d" || continue
        base=${d##*/}
        n=${base#"$proj_codename-"}
        valid_number "$n" || continue
        mfile=$(meta_path "$root" "$n")
        recorded=$(meta_get "$mfile" owner)
        local recorded_repo
        recorded_repo=$(meta_get "$mfile" repo)
        [[ -n "$recorded" ]] && owner_matches "$recorded" "$caller_login" || continue
        [[ -z "$recorded_repo" ]] || repo_matches "$recorded_repo" "$repo_url" || continue
        br=$(git -C "$d" branch --show-current 2>/dev/null || true)
        br=$(clean_cell "$br")
        [[ -n "$br" ]] || br='-'
        st=$(git -C "$d" --no-optional-locks status --porcelain 2>/dev/null || true)
        if [[ -n "$st" ]]; then tree=dirty; else tree=clean; fi
        cnt=$(git -C "$d" rev-list HEAD --not --remotes=origin 2>/dev/null | wc -l | tr -d '[:space:]' || echo 0)
        [[ "$cnt" =~ ^[0-9]+$ ]] || cnt=0
        if ((cnt > 0)); then tree="$tree +$cnt"; fi
        created=$(meta_get "$mfile" created)
        created=$(clean_cell "$created")
        [[ -n "$created" ]] || created='-'
        if ((verbose)); then
            lock=$(read_lock_summary "$d/.codeo/active")
            printf '1\t%s\t#%s\tworktree\t%s\t%s\tready\t%s\t%s\t-\t-\t-\t%s\t%s\n' \
                "$n" "$n" "$base" "$d" "$created" "$tree" "$lock" "$br"
        else
            printf '1\t%s\t#%s\tworktree\t%s\t%s\tready\t%s\t%s\t%s\n' \
                "$n" "$n" "$base" "$d" "$created" "$tree" "$br"
        fi
    done
}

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
    local verb=$1
    shift
    case "$verb" in
        issue) cmd_issue "$@" ;;
        shell) cmd_shell "$@" ;;
        open) cmd_open "$@" ;;
        check) cmd_check "$@" ;;
        rm) cmd_rm "$@" ;;
        list) cmd_list "$@" ;;
        holds) cmd_holds "$@" ;;
        status) cmd_status "$@" ;;
        path) cmd_path "$@" ;;
        *) usage ;;
    esac
}

main "$@"
