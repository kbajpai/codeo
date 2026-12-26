#!/bin/sh
# The Mac side of `codeo gate`: runs on a Mac (or any machine ssh reaches), shipped there inside the tar stream
# gate.sh sends, together with repo.bundle (a complete git bundle of the trial merge, ref refs/codeo-gate/trial)
# and suites.tsv (unit-separator-delimited matched macos suites: name, build, test, cacheDirs).
# It holds no credential and keeps no git working-tree state: <dir> is a temporary directory the caller removes.
# Configured cacheDirs persist under ${XDG_CACHE_HOME:-$HOME/.cache}/codeo-gate/<repo-slug>/<suite>/ without
# leaking git working-tree state between PRs; each suite acquires an exclusive flock on
# <cache-base>/<suite>.lock before touching shared cacheDirs, and suite commands run under a strict env -i allowlist.
#
#   gate-mac.sh <dir> <sha> [<repo-slug>]
#
# Exit codes: 0 when all suites pass; 1 (or the failing suite's non-infra exit code) when a suite fails, with
# 3, 124, 137 and 255 (which the gatekeeper reads as "the machine cannot run it", "timed out", "timeout KILL"
# and "ssh failed") mapped to 1 so a PR's own script cannot spoof an infrastructure failure; 3 when the machine
# itself cannot run it (no bash 4.3+, no git, no flock, missing/invalid bundle or suites.tsv, or wrong commit).
# Plain POSIX sh: the remote login shell may be zsh and /bin/sh is bash 3.2 on macOS; suites run under bash 4.3+.
PATH=/opt/homebrew/bin:/usr/local/bin:$PATH
export PATH

if [ $# -lt 2 ] || [ $# -gt 3 ]; then
    echo "gate-mac: usage: gate-mac.sh <dir> <sha> [<repo-slug>]" >&2
    exit 3
fi
dir=$1
sha=$2
repo_slug=${3:-default}
case $sha in
    '' | *[!0-9a-f]*)
        echo "gate-mac: not a commit id: $sha" >&2
        exit 3
        ;;
esac
case $repo_slug in
    '' | . | .. | *[!A-Za-z0-9._-]*)
        echo "gate-mac: invalid repo slug: $repo_slug" >&2
        exit 3
        ;;
esac

if ! bash -c '[ "${BASH_VERSINFO[0]}" -gt 4 ] || { [ "${BASH_VERSINFO[0]}" -eq 4 ] && [ "${BASH_VERSINFO[1]}" -ge 3 ]; }' > /dev/null 2>&1; then
    echo "gate-mac: bash 4.3 or later not found (try: brew install bash)" >&2
    exit 3
fi
if ! command -v git > /dev/null 2>&1; then
    echo "gate-mac: git not found" >&2
    exit 3
fi
if ! command -v flock > /dev/null 2>&1; then
    echo "gate-mac: flock not found (try: brew install flock)" >&2
    exit 3
fi
if [ ! -f "$dir/suites.tsv" ]; then
    echo "gate-mac: suites.tsv missing from bundle" >&2
    exit 3
fi

gpid=
trap '[ -z "$gpid" ] || { kill -TERM "$gpid" 2> /dev/null; wait "$gpid" 2> /dev/null; }; exit 143' HUP INT TERM

git init -q "$dir/repo" &
gpid=$!
wait "$gpid" || exit 3
gpid=
git -C "$dir/repo" fetch -q "$dir/repo.bundle" refs/codeo-gate/trial &
gpid=$!
wait "$gpid" || {
    echo "gate-mac: cannot read the bundle" >&2
    exit 3
}
gpid=
git -C "$dir/repo" checkout -q --detach FETCH_HEAD &
gpid=$!
wait "$gpid" || exit 3
gpid=
got=$(git -C "$dir/repo" rev-parse HEAD) || exit 3
if [ "$got" != "$sha" ]; then
    echo "gate-mac: the bundle holds $got, not $sha" >&2
    exit 3
fi

cd "$dir/repo" || exit 3

# Run every suite in $dir/suites.tsv inside bash 4.3+ with job control (set -m), so TERM/HUP/INT terminates
# the active child's whole process group and escalates to KILL after a short grace period. Suites receive
# </dev/null and 3<&- so they never inherit the list descriptor or ssh stdin.
exec bash -c '
set -m
dir=$1
repo_slug=$2
grace=${CODEO_MAC_KILL_GRACE:-30}
case $grace in "" | *[!0-9]*) grace=30 ;; esac
pid=""
trap '\''if [[ -n "$pid" ]]; then
    kill -TERM -- "-$pid" 2> /dev/null
    i=0
    while [ "$i" -lt "$grace" ]; do
        kill -0 -- "-$pid" 2> /dev/null || break
        rr=0
        read -r -t 0.1 _ <> <(:) 2> /dev/null || rr=$?
        [ "$rr" -gt 128 ] || sleep 0.1 2> /dev/null || sleep 1
        i=$((i + 1))
    done
    kill -KILL -- "-$pid" 2> /dev/null
    wait "$pid" 2> /dev/null
fi
exec 8>&- 2> /dev/null || true
exit 143'\'' HUP INT TERM

cache_base=${XDG_CACHE_HOME:-}
if [[ -z $cache_base || $cache_base != /* ]]; then
    cache_base="${HOME:-$dir}/.cache"
fi
cache_base="$cache_base/codeo-gate/$repo_slug"

valid_cache_rel() {
    local p=$1 seg low
    [[ -n $p && $p != /* && $p != */ && $p != *//* ]] || return 1
    [[ $p =~ ^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*$ ]] || return 1
    local IFS=/
    for seg in $p; do
        low=${seg,,}
        [[ $low != . && $low != .. && $low != .git && $low != .codeo ]] || return 1
    done
    return 0
}

# ancestors_safe <repo-dir> <rel-path>: verify no existing ancestor prefix of <rel-path> inside <repo-dir>
# is a symbolic link or non-directory, preventing a PR from redirecting cache symlinks outside the checkout.
ancestors_safe() {
    local root=$1 rel=$2 parent acc seg
    [[ $rel == */* ]] || return 0
    parent=${rel%/*}
    acc=$root
    local IFS=/
    for seg in $parent; do
        acc="$acc/$seg"
        if [[ -L $acc ]]; then
            return 1
        fi
        if [[ -e $acc && ! -d $acc ]]; then
            return 1
        fi
    done
    return 0
}

ran=0
while IFS=$'\''\x1f'\'' read -r -u 3 sname sbuild stest scaches || [[ -n ${sname:-} ]]; do
    [[ -n $sname ]] || continue
    case $sname in
        . | .. | *[!A-Za-z0-9._-]*) echo "gate-mac: invalid suite name: $sname" >&2; exit 3 ;;
    esac
    mkdir -p "$cache_base" 2> /dev/null || { echo "gate-mac: cannot create cache dir $cache_base" >&2; exit 3; }
    suite_lock="$cache_base/$sname.lock"
    exec 8>"$suite_lock" || { echo "gate-mac: cannot open lock file $suite_lock" >&2; exit 3; }
    flock 8 </dev/null 3<&- &
    pid=$!
    wait "$pid" || {
        echo "gate-mac: cannot lock $repo_slug/$sname" >&2
        pid=""
        exec 8>&- 2> /dev/null || true
        exit 3
    }
    pid=""
    suite_cache="$cache_base/$sname"
    if [[ -n $scaches ]]; then
        mkdir -p "$suite_cache" 2> /dev/null || { echo "gate-mac: cannot create cache dir $suite_cache" >&2; exec 8>&- 2> /dev/null || true; exit 3; }
        old_ifs=$IFS
        IFS=,
        for cdir in $scaches; do
            IFS=$old_ifs
            [[ -n $cdir ]] || continue
            valid_cache_rel "$cdir" || { echo "gate-mac: invalid cacheDir: $cdir" >&2; exec 8>&- 2> /dev/null || true; exit 3; }
            mkdir -p "$suite_cache/$cdir" 2> /dev/null || { echo "gate-mac: cannot create cache dir $suite_cache/$cdir" >&2; exec 8>&- 2> /dev/null || true; exit 3; }
            # Symlink persistent cache into the fresh checkout only when absent, untracked, and no ancestor is a symlink.
            if ancestors_safe "$dir/repo" "$cdir" \
                && [[ ! -e "$dir/repo/$cdir" && ! -L "$dir/repo/$cdir" ]] \
                && ! git -C "$dir/repo" ls-files --error-unmatch -- "$cdir" >/dev/null 2>&1; then
                mkdir -p "$(dirname "$dir/repo/$cdir")" 2> /dev/null || true
                ln -s "$suite_cache/$cdir" "$dir/repo/$cdir" 2> /dev/null || true
            fi
        done
        IFS=$old_ifs
    fi
    mac_env=(-i)
    while IFS= read -r _mvar; do
        case $_mvar in
            PATH | HOME | LANG | LC_* | TERM | TMPDIR | USER | LOGNAME | XDG_* | TZ | SHELL | NO_COLOR | CI | CODEO_TEST_JOBS | CODEO_TEST_TIMES)
                mac_env+=("$_mvar=${!_mvar}")
                ;;
        esac
    done < <(compgen -e)
    mac_env+=("CODEO_GATE_CACHE_DIR=$suite_cache")
    for cmd in "$sbuild" "$stest"; do
        [[ -n $cmd && $cmd != true ]] || continue
        env "${mac_env[@]}" bash -c "$cmd" </dev/null 3<&- 8>&- &
        pid=$!
        wait "$pid"
        rc=$?
        pid=""
        if [[ $rc -ne 0 ]]; then
            exec 8>&- 2> /dev/null || true
            echo "gate-mac: suite $sname FAIL (exit $rc)" >&2
            case $rc in 3 | 124 | 137 | 255) exit 1 ;; esac
            exit "$rc"
        fi
    done
    exec 8>&- 2> /dev/null || true
    ran=$((ran + 1))
done 3<"$dir/suites.tsv"

if [[ $ran -eq 0 ]]; then
    echo "gate-mac: no suites in suites.tsv" >&2
    exit 3
fi
echo "gate-mac: suites ok"
exit 0
' _ "$dir" "$repo_slug"
