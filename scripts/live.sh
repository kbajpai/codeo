#!/usr/bin/env bash
# The live-session signal: a short-lived marker that this checkout is working on an issue right now,
# kept as a git ref — refs/codeo/live/<issue>/<login>/<machine> on origin — so every other clone can see
# who is live without a branch, a commit on any branch or a pull request. "Live" means the signal's
# `beat` is at most CODEO_LIVE_TTL_SECONDS old; whatever beats it keeps it fresh, and a signal
# nobody refreshes simply ages out of `list`.
#
#   live.sh beat [--force]
#       Publishes this checkout's signal: one parentless commit on the empty tree, force-pushed over
#       the previous one, so a signal never accumulates history. Does nothing without a
#       $CODEO_STATE_DIR/active lock or on the base branch, and — without --force — while the last
#       beat is younger than CODEO_LIVE_REFRESH_SECONDS. A refused or failed push is retried once
#       through `github.sh ref put`, except for a web session: it cannot write refs/codeo/live/*, so
#       it force-pushes refs/heads/codeo-live/<issue>/<login>/<machine> instead and has no fallback. Exits 0
#       whatever happens; a failure is one `live:` stderr line.
#   live.sh clear
#       Deletes this checkout's signal (`git push --delete`, else `github.sh ref delete`) and its
#       throttle stamp. A web session deletes nothing (it cannot): it removes the stamp and keeps its saved
#       machine label (codeo-live-machine), which names the checkout until the checkout goes, and its
#       branch ages out after the TTL. Exits 0 whatever happens.
#   live.sh sweep
#       Fetches (bounded) refs/heads/codeo-live/* into the refs/codeo/live-web/ namespace, then
#       deletes the caller's own refs/heads/codeo-live/<issue>/<login>/* branches on origin for the lock's issue
#       with one `git push --delete`: the web signals a web session cannot delete
#       itself. Does nothing without a lock or for a web host, and touches no other issue's branch and
#       nothing under refs/codeo/live/. Exits 0 whatever happens; a failure is one `live:` stderr line.
#   live.sh fetch
#       Brings origin's signals into refs/codeo/live/, and a web session's codeo-live branches into
#       refs/codeo/live-web/ (their own namespace, so equal labels never collide), pruning the ones
#       cleared there. Exit 0, or exit 1 with one `live:` stderr line.
#   live.sh list [--tsv]
#       Prints the signals last fetched (it never fetches) from refs/codeo/live/ and
#       refs/codeo/live-web/ that are within the TTL. --tsv:
#       issue<TAB>user<TAB>machine<TAB>host<TAB>age-in-seconds, oldest issue first. Otherwise one
#       `#<issue>  <user> on <machine> (<host>), <age> ago` line each. A signal missing a field, or
#       with a non-numeric beat, is skipped; a beat up to the TTL in the future counts as age 0, one
#       further ahead is skipped.
#
#   live.sh others
#       For the lock's issue, fetches and prints one `user<TAB>machine<TAB>host<TAB>age` row per live signal
#       that is not this login on this machine (the same login on another machine is listed). Exit 0, also
#       with no rows or no lock; exit 1 and one `live:` stderr line when the signals cannot be fetched.
#
# The signal's commit message:
#       codeo live signal   (a web host: `codeo live signal [skip ci]`, so push-triggered CI skips the beat; subject line only)
#
#       issue: <N>
#       user: <the GitHub login; never git user.name, an assignee or a placeholder>
#       machine: <label>
#       host: <container|web|local>   (always web when CLAUDE_CODE_REMOTE is true, whatever the lock's host says)
#       beat: <epoch seconds>
#   The machine is $CODEO_MACHINE, else the container's volume or sandbox, else for a web session the label
#   saved in <git dir>/codeo-live-machine by its first beat (kept while it is a clean label, and across `clear`;
#   it is never removed), else `web-<first 8 of the session>`, else `hostname`, cut to 64 characters of [A-Za-z0-9._-] and made a valid ref component. The
#   commit's identity is codeo-live <codeo-live@invalid>, passed per command; no git config is read
#   for it or written, and no email address goes in the message.
#
# Limits worth knowing:
#   - A signal is per login and machine: the same login on two hosts that share one volume name (and so one
#     machine label) still shares a ref; set CODEO_MACHINE on one of them. `clear` deletes only the caller's own ref,
#     never another login's nor a signal in the older refs/codeo/live/<issue>/<machine> layout (it ages out).
#   - The signal's user is a real login or nothing. It is looked up with `github.sh user login` once the
#     throttle lets a beat through, and kept in <git dir>/codeo-live-login: a failed lookup then
#     publishes under that cached login, and `clear` and `sweep` use the cache first and ask only when
#     there is none. With no login at all `beat` publishes nothing, `clear` and `sweep` do nothing and
#     `others` lists nothing, all silently and with exit 0.
#   - Without timeout or gtimeout (stock macOS) a push or fetch is unbounded.
#   - `beat` is fail-open by design: it is called as `beat "$@" || true`, which turns `set -e` off
#     inside it, so a failing step never stops the caller.
#   - The throttle stamp is written before the push, so a failed publish is not retried until the
#     refresh interval has passed (or a --force beat).
#   - Two beats started together from one checkout can both push the same ref, and one can
#     lose the origin's ref lock; the other has then just published, so the signal is fresh
#     either way.
#   - A web session cannot delete its signal branch: it expires from `list` after the TTL, and the
#     branch stays on origin until `sweep`, run from another session, removes it.
#   - A web checkout keeps its first label for the life of the checkout, `clear` included: a session id that changes between beats
#     does not publish a second signal, but a changed CODEO_MACHINE never rewrites the saved label.
#   - A detached `beat` can republish after `clear`; that signal simply expires after the TTL.
#   - `clear` can take two bounds (the push `--delete`, then the REST delete), so the `SessionEnd`
#     hook allows 20 seconds. That is two bounds at the default of 8; at 10 or more the hook can
#     end `clear` during the REST delete, and the signal then only ages out after the TTL.
#
# Environment:
#   CODEO_LIVE_REFRESH_SECONDS  minimum seconds between two unforced beats (default 300)
#   CODEO_LIVE_TTL_SECONDS      how old a beat may be and still be listed (default 900)
#   CODEO_MACHINE               the machine label, overriding the host's default
#   CODEO_GITHUB_LOGIN          read only by `github.sh user login`, and only in a web session, as the
#                               fallback when GET /user is refused; never read here
#   CLAUDE_CODE_REMOTE_SESSION_ID  a web session's id, which gives its machine label `web-<first 8>`
#                               when the lock holds none
#   CODEO_LIVE_PUSH_TIMEOUT     seconds each git push or fetch, the login lookup,
#                               and the REST fallback may take (default 8); the fallback is `github.sh ref put`
#                               for a `beat` and `github.sh ref delete` for a `clear`, all of its
#                               calls together
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/machine.sh"
[[ -z $CODEO_PROJECT_ROOT ]] || cd "$CODEO_PROJECT_ROOT"

refresh=${CODEO_LIVE_REFRESH_SECONDS:-300}
ttl=${CODEO_LIVE_TTL_SECONDS:-900}
push_timeout=${CODEO_LIVE_PUSH_TIMEOUT:-8}
export GIT_TERMINAL_PROMPT=0
github=$(dirname "${BASH_SOURCE[0]}")/github.sh

warn() { echo "live: $*" >&2; }
lc() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# One line, whatever the command said, for a warning.
last_line() { tr '\r\n' '\n\n' <<< "$1" | grep . | tail -n 1 || true; }

# Runs a command with the push timeout under timeout, or gtimeout when timeout is absent; unbounded with neither.
bounded() {
    local bin
    bin=$(codeo_timeout_bin)
    if [[ -n $bin ]]; then "$bin" "$push_timeout" "$@"; else "$@"; fi
}

# Printable single-line text of at most <n> characters, with no '@': nothing in a signal can look
# like an email address or carry a second field.
clean() { tr -c '[:print:]' ' ' <<< "$1" | tr -s ' ' | tr '@' '-' | cut -c "1-$2" | sed 's/^ //; s/ $//'; }

# The git-dir file that keeps the last login `github.sh user login` returned, so the identity is a
# real login looked up once and reused, never a network call per hook and never a different name.
login_file() { git rev-parse --git-path codeo-live-login; }

# The cached login, or nothing.
cached_login() {
    local name
    name=$(head -n 1 "$(login_file)" 2> /dev/null) || name=
    clean "$name" 64
}

# The login GitHub reports now, saved for later calls; nothing when it cannot be had.
lookup_login() {
    local name
    name=$(bounded bash "$github" user login 2> /dev/null) || name=
    name=$(clean "$name" 64)
    [[ -z $name ]] || printf '%s\n' "$name" > "$(login_file)" 2> /dev/null || true
    printf '%s' "$name"
}

# Sets user, signal_ref and push_ref from read_lock's issue, host and machine: `fresh` asks GitHub and
# falls back to the cached login; `cached` uses the cache and asks only when there is none. Non-zero,
# with nothing set, when no login resolves: the signal's identity is a real login or nothing.
resolve_user() {
    local name=
    if [[ ${1:-fresh} == cached ]]; then
        name=$(cached_login)
        [[ -n $name ]] || name=$(lookup_login)
    else
        name=$(lookup_login)
        [[ -n $name ]] || name=$(cached_login)
    fi
    [[ -n $name ]] || return 1
    user=$name
    signal_ref=refs/codeo/live/$issue/$(codeo_ref_label "$user")/$machine
    # A hosted web session cannot write refs/codeo/live/*, but it can force-push a branch.
    if [[ $host == web ]]; then push_ref=refs/heads/codeo-live/$issue/$(codeo_ref_label "$user")/$machine; else push_ref=$signal_ref; fi
}

# Sets issue, host and machine from the lock; non-zero when there is none to speak for.
read_lock() {
    [[ -f $CODEO_STATE_DIR/active ]] || return 1
    issue=$(codeo_lock_field issue)
    host=$(codeo_lock_field host)
    [[ $issue =~ ^[1-9][0-9]{0,8}$ ]] || return 1
    case $host in container | web | local) ;; *) return 1 ;; esac
    # A hosted web session is web whatever its lock says (init may have written local): the label,
    # the route and the REST-fallback guard all follow. The lock file is left as it is.
    host=$(codeo_effective_host)
    machine=$(codeo_machine_label "$host")
}

stamp() { git rev-parse --git-path codeo-live-beat; }

beat() {
    local force= subject now last base current tree sha message_file reason
    [[ ${1:-} != --force ]] || force=1
    read_lock || return 0
    base=$(codeo_base_branch 2> /dev/null) || base=
    current=$(git branch --show-current 2> /dev/null) || current=
    [[ -z $base || $current != "$base" ]] || return 0

    now=$(date +%s)
    if [[ -z $force && -f $(stamp) ]]; then
        last=$(cat "$(stamp)" 2> /dev/null) || last=
        [[ $last =~ ^[0-9]+$ ]] && ((now - last < refresh)) && return 0
    fi
    echo "$now" > "$(stamp)"
    # Stamped before the lookup, so a login that cannot be had is not asked for again on every hook.
    resolve_user fresh || return 0
    # A web checkout keeps the first label it publishes under; CODEO_MACHINE is never saved.
    if [[ $host == web && -z ${CODEO_MACHINE:-} ]]; then
        printf '%s\n' "$machine" > "$(codeo_label_file)" 2> /dev/null || true
    fi

    message_file=$(mktemp "$(git rev-parse --git-path codeo-live-message).XXXXXX")
    subject='codeo live signal'
    [[ $host == web ]] && subject='codeo live signal [skip ci]'
    printf '%s\n\nissue: %s\nuser: %s\nmachine: %s\nhost: %s\nbeat: %s\n' \
        "$subject" "$issue" "$user" "$machine" "$host" "$now" > "$message_file"
    tree=$(git hash-object -t tree -w /dev/null)
    sha=$(GIT_AUTHOR_NAME=codeo-live GIT_AUTHOR_EMAIL=codeo-live@invalid \
        GIT_COMMITTER_NAME=codeo-live GIT_COMMITTER_EMAIL=codeo-live@invalid \
        git commit-tree "$tree" -F "$message_file") || { rm -f "$message_file"; warn "could not publish — commit-tree failed"; return 0; }

    if reason=$(bounded git push -q --no-verify --force origin "$sha:$push_ref" 2>&1); then
        rm -f "$message_file"
        return 0
    fi
    if [[ $host != web ]] && reason=$(bounded bash "$github" ref put "$signal_ref" "$message_file" 2>&1 > /dev/null); then
        rm -f "$message_file"
        return 0
    fi
    rm -f "$message_file"
    warn "could not publish — $(last_line "$reason")"
}

clear() {
    local reason
    read_lock || return 0
    rm -f "$(stamp)"
    [[ $host != web ]] || return 0
    # The cached login first: a clear makes at most the two delete calls. No login, nothing to delete.
    resolve_user cached || return 0
    bounded git push -q --no-verify origin --delete "$signal_ref" > /dev/null 2>&1 && return 0
    if reason=$(bounded bash "$github" ref delete "$signal_ref" 2>&1 > /dev/null); then return 0; fi
    warn "could not clear — $(last_line "$reason")"
}

# Deletes on origin this lock's issue's web signal branches that are the caller's: every
# refs/heads/codeo-live/<issue>/<caller's login label>/*. Another login's branch, a branch with no
# login segment, and anything of another issue, is left.
sweep() {
    local reason line ref rest label own_label refs=()
    read_lock || return 0
    [[ $host != web ]] || return 0
    resolve_user cached || return 0
    if ! reason=$(bounded git fetch -q --prune origin '+refs/heads/codeo-live/*:refs/codeo/live-web/*' 2>&1); then
        warn "could not sweep — $(last_line "$reason")"
        return 0
    fi
    own_label=$(codeo_ref_label "$user")
    while IFS= read -r line; do
        [[ -n $line ]] || continue
        ref=${line#refs/codeo/live-web/}
        [[ $ref =~ ^$issue/[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]] || continue
        rest=${ref#"$issue"/}
        label=${rest%%/*}
        [[ $label == "$own_label" ]] || continue
        refs+=("refs/heads/codeo-live/$ref")
    done < <(git for-each-ref --format='%(refname)' "refs/codeo/live-web/$issue/")
    ((${#refs[@]})) || return 0
    if ! reason=$(bounded git push -q --no-verify origin --delete "${refs[@]}" 2>&1); then
        warn "could not sweep — $(last_line "$reason")"
    fi
    return 0
}

fetch() {
    local reason
    if reason=$(bounded git fetch -q --prune origin '+refs/codeo/live/*:refs/codeo/live/*' '+refs/heads/codeo-live/*:refs/codeo/live-web/*' 2>&1); then return 0; fi
    warn "could not fetch — $(last_line "$reason")"
    return 1
}

list() {
    local tsv= ref rel ref_issue ref_user ref_machine msg issue user machine host beat now age max_future
    [[ ${1:-} != --tsv ]] || tsv=1
    now=$(date +%s)
    max_future=$((ttl < 60 ? ttl : 60))
    while IFS= read -r ref; do
        case $ref in
            refs/codeo/live/*) rel=${ref#refs/codeo/live/} ;;
            refs/codeo/live-web/*) rel=${ref#refs/codeo/live-web/} ;;
            *) continue ;;
        esac
        [[ $rel =~ ^([^/]+)/([^/]+)/([^/]+)$ ]] || continue
        ref_issue=${BASH_REMATCH[1]}
        ref_user=${BASH_REMATCH[2]}
        ref_machine=${BASH_REMATCH[3]}
        msg=$(git log -1 --format=%B "$ref" 2> /dev/null) || continue
        issue=$(sed -n 's/^issue: //p' <<< "$msg" | head -n 1)
        user=$(sed -n 's/^user: //p' <<< "$msg" | head -n 1)
        machine=$(sed -n 's/^machine: //p' <<< "$msg" | head -n 1)
        host=$(sed -n 's/^host: //p' <<< "$msg" | head -n 1)
        beat=$(sed -n 's/^beat: //p' <<< "$msg" | head -n 1)
        [[ -n $issue && -n $user && -n $machine && -n $host ]] || continue
        # Anyone with push access can plant a ref here, so every field is checked on the way out
        # and bound to its ref path <issue>/<login>/<machine>.
        case $host in container | web | local) ;; *) continue ;; esac
        [[ $issue =~ ^[1-9][0-9]{0,8}$ && $beat =~ ^[1-9][0-9]{0,11}$ ]] || continue
        user=$(clean "$user" 64)
        machine=$(clean "$machine" 64)
        [[ -n $user && -n $machine ]] || continue
        [[ $issue == "$ref_issue" ]] || continue
        [[ $(lc "$(codeo_ref_label "$user")") == "$(lc "$ref_user")" ]] || continue
        [[ $(codeo_ref_label "$machine") == "$ref_machine" ]] || continue
        ((beat - now <= max_future)) || continue
        age=$((now - beat))
        ((age >= 0)) || age=0
        ((age <= ttl)) || continue
        printf '%s\t%s\t%s\t%s\t%s\n' "$issue" "$user" "$machine" "$host" "$age"
    done < <(git for-each-ref --format='%(refname)' refs/codeo/live/ refs/codeo/live-web/) | sort -t $'\t' -k1,1n -s |
        if [[ -n $tsv ]]; then
            cat
        else
            while IFS=$'\t' read -r issue user machine host age; do
                if ((age < 60)); then age="${age}s"; else age="$((age / 60))m"; fi
                printf '#%s  %s on %s (%s), %s ago\n' "$issue" "$user" "$machine" "$host" "$age"
            done
        fi
}

# The live signals of the lock's issue that are not this login on this machine, as
# user<TAB>machine<TAB>host<TAB>age rows; nothing without a lock; fails when the signals cannot be fetched.
others() {
    local i u m h a
    read_lock || return 0
    # Without a login this checkout cannot tell which signal is its own: it lists nothing.
    resolve_user fresh || return 0
    fetch || return 1
    while IFS=$'\t' read -r i u m h a; do
        [[ $i == "$issue" ]] || continue
        [[ $u != "$user" || $m != "$machine" ]] || continue
        printf '%s\t%s\t%s\t%s\n' "$u" "$m" "$h" "$a"
    done < <(list --tsv)
}

case ${1:-} in
    beat) shift; beat "$@" || true; exit 0 ;;
    clear) clear || true; exit 0 ;;
    sweep) sweep || true; exit 0 ;;
    fetch) fetch ;;
    list) shift; list "$@" ;;
    others) others ;;
    *) echo "usage: live.sh beat [--force] | clear | sweep | fetch | list [--tsv] | others" >&2; exit 1 ;;
esac
