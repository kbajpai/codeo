#!/usr/bin/env bash
# codeo-template: 4
# Fast-forwards the home checkout's base branch to origin/<base> when that is safe, and tells the
# engineer in one line when it is not. Run by the launcher before it enters the home checkout and
# by the home skills' overlays; it acts only in the home role (role.sh answers "home"), so issue
# checkouts, strays and hosted sessions are never touched. It never stashes, resets, rebases,
# merges a non-fast-forward, checks out or deletes anything: the only writes are `git fetch`
# (which moves refs/remotes/origin/<base>) and, on a clean checkout strictly behind,
# `git merge --ff-only`. Untracked files do not count as changes.
#
#   home-sync.sh [--no-plugins] [dir]
#       dir is anywhere inside the clone (default: the current directory).
#       --no-plugins  do not run plugins.sh after a fast-forward that moved the plugin pin
#                     (codeo home, which starts the container's own plugin setup).
#   CODEO_HOME_SYNC=off          (exactly "off") do nothing, silently.
#   CODEO_HOME_SYNC_TIMEOUT=<n>  seconds the fetch may take: a positive integer, else 10.
#   CODEO_DOCKERENV, CODEO_CONTAINERENV  the container marker files role.sh reads.
#
# Prints nothing when the checkout is current, or is not the home checkout. Otherwise one line on stdout:
#   home: fast-forwarded <base> (<old7> → <new7>)
#   home: not synced: <reason>   (uncommitted changes to tracked files; ahead of origin/<base> by <n>
#       commit(s); diverged from origin/<base>; local files would be overwritten by origin/<base>;
#       not on <base>; origin did not answer within <n>s; could not fetch origin/<base>;
#       neither timeout nor gtimeout is installed (brew install coreutils))
# After a fast-forward inside a container that changed the plugin pin (plugin.ref or plugin.sha in
# .codeo/config.json), plugins.sh runs once, then one more line:
#   home: plugin pin moved to <ref>; plugins.sh ran, restart any open session
#   home: plugins.sh did not finish: run bash .devcontainer/scripts/plugins.sh
#       (under agy, as host-mode.sh says, the command starts with CODEO_HOST_MODE=agy)
# Exits 0 whatever happened, 2 with one "home-sync: usage: ..." line on stderr for an unknown argument.
#
# The whole body is main(), called last: a fast-forward that rewrites this very file is harmless.

pin_of() {
    jq -r '(.plugin.ref // "") + " " + (.plugin.sha // "")' "$1/.codeo/config.json" 2>/dev/null || true
}

main() {
    local no_plugins=0 dir= arg
    for arg in "$@"; do
        case $arg in
            --no-plugins) no_plugins=1 ;;
            -*) echo "home-sync: usage: home-sync.sh [--no-plugins] [dir]" >&2; exit 2 ;;
            *)
                if [[ -n $dir ]]; then
                    echo "home-sync: usage: home-sync.sh [--no-plugins] [dir]" >&2
                    exit 2
                fi
                dir=$arg
                ;;
        esac
    done
    [[ -n $dir ]] || dir=.

    [[ ${CODEO_HOME_SYNC:-} != off ]] || exit 0
    local root
    root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || exit 0

    local base role
    base=$(jq -r '.baseBranch // empty' "$root/.codeo/config.json" 2>/dev/null || true)
    [[ -n $base ]] || base=main
    role=$(bash "$root/.devcontainer/scripts/role.sh" "$root" 2>/dev/null) || exit 0
    case $role in
        home) ;;
        'stale:?') echo "home: not synced: not on $base"; exit 0 ;;
        *) exit 0 ;;
    esac

    if [[ -n $(git -C "$root" status --porcelain --untracked-files=no 2>/dev/null) ]]; then
        echo "home: not synced: uncommitted changes to tracked files"
        exit 0
    fi

    local tmo
    tmo=$(command -v timeout 2>/dev/null || command -v gtimeout 2>/dev/null || true)
    if [[ -z $tmo ]]; then
        echo "home: not synced: neither timeout nor gtimeout is installed (brew install coreutils)"
        exit 0
    fi
    local secs=${CODEO_HOME_SYNC_TIMEOUT:-10}
    # A plain positive integer without a leading zero (so 08 is not read as octal); anything else is 10.
    [[ $secs =~ ^[1-9][0-9]{0,5}$ ]] || secs=10

    local rc=0
    GIT_TERMINAL_PROMPT=0 "$tmo" "$secs" git -C "$root" fetch -q origin "$base" </dev/null >/dev/null 2>&1 || rc=$?
    if ((rc == 124)); then
        echo "home: not synced: origin did not answer within ${secs}s"
        exit 0
    elif ((rc != 0)); then
        echo "home: not synced: could not fetch origin/$base"
        exit 0
    fi

    local counts ahead behind
    counts=$(git -C "$root" rev-list --left-right --count "HEAD...origin/$base" 2>/dev/null) || {
        echo "home: not synced: could not fetch origin/$base"
        exit 0
    }
    ahead=${counts%%[[:space:]]*}
    behind=${counts##*[[:space:]]}
    if ((ahead > 0 && behind > 0)); then
        echo "home: not synced: diverged from origin/$base"
        exit 0
    elif ((ahead > 0)); then
        echo "home: not synced: ahead of origin/$base by $ahead commit(s)"
        exit 0
    elif ((behind == 0)); then
        exit 0
    fi

    local old new pin_before pin_after
    pin_before=$(pin_of "$root")
    old=$(git -C "$root" rev-parse --short=7 HEAD)
    # The history is already known to be a strict fast-forward here, so a failure is not a divergence: the
    # realistic cause is an untracked/local file that incoming commits would overwrite, which git refuses to clobber.
    if ! git -C "$root" merge -q --ff-only "origin/$base" >/dev/null 2>&1; then
        echo "home: not synced: local files would be overwritten by origin/$base"
        exit 0
    fi
    new=$(git -C "$root" rev-parse --short=7 HEAD)
    echo "home: fast-forwarded $base ($old → $new)"

    pin_after=$(pin_of "$root")
    if ((! no_plugins)) && [[ $pin_before != "$pin_after" ]] \
        && [[ -e ${CODEO_DOCKERENV:-/.dockerenv} || -e ${CODEO_CONTAINERENV:-/run/.containerenv} ]]; then
        local ref=${pin_after%% *}
        [[ -n $ref ]] || ref=${pin_after##* }
        if (cd "$root" && bash .devcontainer/scripts/plugins.sh >/dev/null 2>&1); then
            echo "home: plugin pin moved to $ref; plugins.sh ran, restart any open session"
        else
            local as_mode=
            [[ $(bash "$root/.devcontainer/scripts/host-mode.sh" 2>/dev/null) != agy ]] || as_mode='CODEO_HOST_MODE=agy '
            echo "home: plugins.sh did not finish: run ${as_mode}bash .devcontainer/scripts/plugins.sh"
        fi
    fi
    exit 0
}

main "$@"
