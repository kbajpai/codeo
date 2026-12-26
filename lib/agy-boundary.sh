#!/usr/bin/env bash
# A throwaway isolated execution boundary for one agy run. Source it; it defines functions only and
# does nothing at source time. Linux only.
#
# Two backends (selected via CODEO_BOUNDARY_BACKEND=auto|bwrap|os-user, default auto):
#   - bwrap (preferred in auto when unprivileged bwrap works): runs agy inside an unprivileged
#     Bubblewrap mount/PID/IPC/UTS namespace with zero sudo. Host $HOME, /run/user/<uid>/bus, host
#     /tmp, and (in profile b) the checkout do not exist in the namespace; agy is bind-mounted
#     read-only at /opt/codeo-agy/agy; an isolated throwaway home (/home/agy) holds only the copied
#     sign-in token; PR_SET_NO_NEW_PRIVS disables setuid sudo/su; --die-with-parent kills all
#     descendants on exit.
#   - os-user (fallback in auto when bwrap is unavailable, or explicit os-user): creates a throwaway
#     OS user (codeo-agy-<8 hex>, no sudoers entry) with passwordless `sudo -n`, copies the sign-in
#     token and agy binary into its home, proves isolation with probes, and (profile b) closes the
#     checkout's top directory to "other".
#
# State: one file per run in $(boundary_state_dir), user=, uid=, home=, checkout=, mode= (the checkout's
# original, octal), profile=, scratch=, one per line. It is read as data, line by line, never
# sourced. The process that ran boundary_up holds an flock on it on fd 9 (never a PID check: the kernel
# drops the lock on SIGKILL and a recycled PID cannot fool it). Start agy with `9>&-` so a surviving
# child does not keep the lock.
#
# Functions:
#   boundary_state_dir               print ${XDG_STATE_HOME:-$HOME/.local/state}/codeo/agy-boundary
#   boundary_up <a|b> <checkout> <scratch> <agy-command> [<stage>]
#                                    0: sets boundary_state, boundary_user, boundary_agy (the copied
#                                    binary) and boundary_prefix (the words that run a command as the
#                                    user); 3: sets boundary_failure="<check> — <detail>" and leaves
#                                    nothing behind; 2: a usage error, boundary_failure says which.
#                                    One boundary per process: fd 9 is the lock.
#   boundary_down                    idempotent; safe when nothing is up; never fails the caller
#   boundary_reap                    tears down every state whose lock is free and every passwd entry
#                                    with the comment `codeo-agy-boundary uid=<this uid>` and no state; prints
#                                    "reaped: <user>" for each; returns 0
#   boundary_prefix_for <user> <home>  sets boundary_prefix for a user from a state file
#
# Check names, in order: platform, sudo, tools, sign-in token, profile b already active (b only),
# user created, uid owns nothing, checkout write refused, home write refused, checkout not writable by
# others, sudo as the second user refused, checkout read, scratch writable.
#
# What the second user can write is whatever the system's modes allow, so no list of directories is
# complete. Teardown therefore deletes everything the throwaway uid owns, on every mounted filesystem
# but the pseudo ones, and removes its System V IPC objects. That is safe only because `uid owns
# nothing` proves, right after useradd, that the new uid owns nothing outside its own home; the state
# file then says `proved=1`, and a teardown without that line never deletes by uid. Limit: a file
# somebody else owns with a mode that lets "other" write can be changed by the second user, and a
# sweep by owner does not undo that.
#
# Teardown order: kill the user's processes (and stop there, keeping the user and the state, if any
# survive), hand back what the user owns in the scratch directory (before the sweep: scratch may live
# under /tmp), delete everything the uid owns (depth first, no symlink followed, the home left to
# userdel), remove its IPC objects, restore the checkout mode, userdel -r -f, remove the home, remove
# the state file last, so a crash in the middle leaves the state for the next reap. Concurrent runs on
# one checkout are not supported.
#
# Test seams, read from the environment: _b_mounts_file (default /proc/mounts) and _b_sysvipc_dir
# (default /proc/sysvipc).

# The boundary_* and _b_* variables are this library's outputs, read by its callers.
# shellcheck disable=SC2034

_b_comment=codeo-agy-boundary
_b_user_re='^codeo-agy-(bwrap-)?[0-9a-f]{8}$'
# the PATH root's find runs under: fixed, so find refuses nothing over an empty or relative entry
_b_root_path=/usr/sbin:/usr/bin:/sbin:/bin

# _b_resolve_link <path>: follow a symlink chain up to 40 hops without GNU-only readlink -f, and
# canonicalise the final target's parent directory via physical cd -P.
_b_resolve_link() {
    local p=$1 t d b n=0
    while [[ -L $p && $n -lt 40 ]]; do
        t=$(readlink "$p") || break
        case "$t" in
            /*) p=$t ;;
            *) p="$(dirname -- "$p")/$t" ;;
        esac
        n=$((n + 1))
    done
    d=$(dirname -- "$p")
    b=$(basename -- "$p")
    if d=$(cd -P -- "$d" 2>/dev/null && pwd -P); then
        if [[ $d == / ]]; then printf '/%s\n' "$b"; else printf '%s/%s\n' "$d" "$b"; fi
    else
        printf '%s\n' "$p"
    fi
}

# _b_norm_lexical <path>: collapse /./ and /foo/../ components in an absolute path without
# dereferencing symlinks (so /var/run/... stays /var/run/...).
_b_norm_lexical() {
    local IFS=/ part
    local -a parts=() out=()
    read -r -a parts <<<"$1"
    for part in "${parts[@]}"; do
        case "$part" in
            "" | .) continue ;;
            ..)
                if ((${#out[@]} > 0)); then
                    unset 'out[${#out[@]}-1]'
                fi
                ;;
            *) out+=("$part") ;;
        esac
    done
    local res=""
    for part in "${out[@]}"; do res="$res/$part"; done
    printf '%s\n' "${res:-/}"
}

# _b_resolv_conf_ext_hop: when /etc/resolv.conf is a symlink chain that leaves /etc and /usr, print
# the first lexical path outside /etc and /usr so bwrap can bind the final readable file there.
_b_resolv_conf_ext_hop() {
    local p=/etc/resolv.conf t n=0
    while [[ -L $p && $n -lt 40 ]]; do
        t=$(readlink "$p") || return 1
        case "$t" in
            /*) p=$(_b_norm_lexical "$t") ;;
            *) p=$(_b_norm_lexical "$(dirname -- "$p")/$t") ;;
        esac
        case "$p" in
            /etc | /etc/* | /usr | /usr/*) ;;
            *) printf '%s\n' "$p"; return 0 ;;
        esac
        n=$((n + 1))
    done
    return 1
}

# _b_check_agy_cmd <cmd>: resolve <cmd> on PATH, verify it exists and is executable, and refuse Snap
# wrappers (which symlink to /usr/bin/snap and cannot execute when copied or bind-mounted standalone).
# Sets _b_agy_path and _b_agy_real.
_b_agy_path= _b_agy_real=
_b_check_agy_cmd() {
    local cmd=$1
    _b_agy_path=$(command -v "$cmd" 2>/dev/null) || _b_agy_path=''
    [[ -n $_b_agy_path && -f $_b_agy_path && -x $_b_agy_path ]] || {
        _b_fail tools "the agy command '$cmd' was not found"
        return 3
    }
    _b_agy_real=$(_b_resolve_link "$_b_agy_path")
    case "$_b_agy_real" in
        /usr/bin/snap | */snap)
            _b_fail tools "snap-installed agy ($_b_agy_path -> $_b_agy_real) cannot run inside the boundary; install the standalone CLI (https://antigravity.google/cli/install.sh)"
            return 3
            ;;
    esac
    return 0
}

# _b_find_tokens: populate _b_tokens with regular, non-symlink antigravity-oauth-token* files under
# ~/.gemini/antigravity-cli/ and verify at least one is non-empty.
_b_tokens=()
_b_find_tokens() {
    local token have_token=0
    _b_tokens=()
    for token in "$HOME/.gemini/antigravity-cli"/antigravity-oauth-token*; do
        [[ -f $token && ! -L $token && -r $token ]] || continue
        _b_tokens+=("$token")
        [[ -s $token ]] && have_token=1
    done
    if [[ $have_token -ne 1 ]]; then
        _b_fail "sign-in token" "no non-empty file matching antigravity-oauth-token* in ~/.gemini/antigravity-cli/ (if signed in via desktop keyring, run: DBUS_SESSION_BUS_ADDRESS=unix:path=/dev/null agy login)"
        return 3
    fi
    return 0
}

# _b_bwrap_base_args: populate _b_bwrap_base with the read-only system mounts and namespace isolation
# flags shared by the bwrap probe and runtime prefix.
_b_bwrap_base=()
_b_bwrap_base_args() {
    local p rc_real rc_hop
    _b_bwrap_base=(
        --unshare-pid --unshare-ipc --unshare-uts
        --die-with-parent --new-session
        --tmpfs / --dev /dev --proc /proc --tmpfs /tmp --tmpfs /run
        --ro-bind /usr /usr --ro-bind /etc /etc
    )
    for p in /bin /lib /lib64 /lib32 /sbin; do
        if [[ -L $p ]]; then
            _b_bwrap_base+=(--symlink "$(readlink "$p")" "$p")
        elif [[ -d $p ]]; then
            _b_bwrap_base+=(--ro-bind "$p" "$p")
        fi
    done
    if [[ -L /etc/resolv.conf && -r /etc/resolv.conf ]]; then
        rc_real=$(_b_resolve_link /etc/resolv.conf)
        if [[ -r $rc_real ]] && rc_hop=$(_b_resolv_conf_ext_hop); then
            _b_bwrap_base+=(--ro-bind "$rc_real" "$rc_hop")
        fi
    fi
}

# _b_bwrap_probe: succeed when bwrap is on PATH and unprivileged namespace creation works.
_b_bwrap_probe() {
    command -v bwrap >/dev/null 2>&1 || return 1
    _b_bwrap_base_args
    bwrap "${_b_bwrap_base[@]}" -- /bin/true >/dev/null 2>&1
}

# boundary_prefix_for_bwrap <bhome> <agy_real> <scratch> <profile> <checkout>
boundary_prefix_for_bwrap() {
    local bhome=$1 agy_real=$2 scratch=$3 profile=$4 checkout=$5
    _b_bwrap_base_args
    boundary_prefix=(
        bwrap "${_b_bwrap_base[@]}"
        --dir /opt/codeo-agy
        --ro-bind "$agy_real" /opt/codeo-agy/agy
        --chmod 0555 /opt/codeo-agy
        --dir /run/codeo-agy-home
        --bind "$bhome" /run/codeo-agy-home
        --bind "$scratch" "$scratch"
    )
    if [[ $profile == a && -n $checkout ]]; then
        boundary_prefix+=(--ro-bind "$checkout" "$checkout")
    fi
    boundary_prefix+=(
        --clearenv
        --setenv HOME /run/codeo-agy-home
        --setenv PATH /opt/codeo-agy:/usr/local/bin:/usr/bin:/bin
        --setenv LANG C.UTF-8
        --setenv TERM dumb
        --
    )
}

boundary_state_dir() {
    printf '%s\n' "${XDG_STATE_HOME:-$HOME/.local/state}/codeo/agy-boundary"
}

# _b_random_hex: eight hex digits (a function so a test can make the draw deterministic).
_b_random_hex() {
    od -An -N4 -tx1 /dev/urandom | tr -d ' \n'
}

# _b_have <command>: on the PATH, or (the three that live in sbin) in /usr/sbin or /sbin, where an
# unprivileged user's PATH often lacks them but sudo's does not.
_b_have() {
    command -v "$1" >/dev/null 2>&1 && return 0
    case "$1" in
        useradd | userdel | runuser) [[ -x /usr/sbin/$1 || -x /sbin/$1 ]] ;;
        *) return 1 ;;
    esac
}

# _b_sweep_starts: sets _b_starts to the mount points to walk: those in $_b_mounts_file (octal escapes
# such as \040 decoded) except the pseudo filesystems and anything under /proc or /sys; /dev/shm and
# /dev/mqueue stay in. Returns 1 when the table is unreadable or leaves nothing.
_b_sweep_starts() {
    local dev mnt type rest seen
    _b_starts=()
    [[ -r ${_b_mounts_file:-/proc/mounts} ]] || return 1
    while read -r dev mnt type rest; do
        case "$type" in
            proc | sysfs | cgroup | cgroup2 | devpts | securityfs | debugfs | tracefs | pstore | bpf | configfs | fusectl | binfmt_misc) continue ;;
            # per-user FUSE mounts of a desktop session refuse even root (Permission denied)
            fuse.portal | fuse.gvfsd-fuse | fuse.gvfs-fuse-daemon) continue ;;
        esac
        printf -v mnt '%b' "${mnt//\\/\\0}"
        [[ $mnt == /* && $mnt != *$'\n'* ]] || continue
        case "$mnt" in
            /proc | /proc/* | /sys | /sys/*) continue ;;
        esac
        for seen in "${_b_starts[@]}"; do [[ $seen == "$mnt" ]] && continue 2; done
        _b_starts+=("$mnt")
    done <"${_b_mounts_file:-/proc/mounts}"
    ((${#_b_starts[@]} > 0))
}

# _b_owner_excl <user> <home>: sets _b_excl, the find tests that leave out the home (userdel -r and
# _b_home_ok handle it) and the mail spool useradd itself creates and userdel -r removes.
_b_owner_excl() {
    _b_excl=(! -path "$2" ! -path "$2/*" ! -path "/var/mail/$1" ! -path "/var/spool/mail/$1")
}

# _b_sweep <user> <uid> <home>: delete everything the uid owns, depth first, under timeout 300; a
# failure or a timeout prints a line and returns 1 (the caller goes on to userdel).
_b_sweep() {
    local rc=0
    if _b_sweep_starts && _b_owner_excl "$1" "$3"; then
        timeout -k 5 300 sudo -n env PATH=$_b_root_path find "${_b_starts[@]}" -xdev -depth -user "$2" "${_b_excl[@]}" -delete 2>/dev/null || rc=$?
    else
        rc=2
    fi
    # find's exit 1 (rmdir on a directory holding another owner's files, a bind mount walked twice) is
    # expected noise; a timeout, a failure to run or a pre-step failure is not
    [[ $rc -eq 0 || $rc -eq 1 ]] && return 0
    echo "codeo: agy boundary: the sweep of $1's files did not finish; files may remain" >&2
    return 1
}

# _b_ipc_remove <user> <uid>: remove the System V shared memory, semaphore and message queue objects
# whose owner or creator is the uid; the columns are read by their header names. Root removes them;
# where root lacks CAP_IPC_OWNER (a container) the user, still present, removes its own.
_b_ipc_remove() {
    local user=$1 uid=$2 dir=${_b_sysvipc_dir:-/proc/sysvipc} kind file flag fields i idc uc cc id first
    for kind in shm:-m sem:-s msg:-q; do
        file=$dir/${kind%%:*}
        flag=${kind#*:}
        [[ -r $file ]] || continue
        first=1 idc=-1 uc=-1 cc=-1
        while read -r -a fields; do
            if ((first)); then
                first=0
                for i in "${!fields[@]}"; do
                    case "${fields[i]}" in
                        shmid | semid | msqid) idc=$i ;;
                        uid) uc=$i ;;
                        cuid) cc=$i ;;
                    esac
                done
                ((idc >= 0)) || break
                continue
            fi
            id=${fields[idc]:-}
            [[ $id =~ ^[0-9]+$ ]] || continue
            if { ((uc >= 0)) && [[ ${fields[uc]:-} == "$uid" ]]; } || { ((cc >= 0)) && [[ ${fields[cc]:-} == "$uid" ]]; }; then
                sudo -n ipcrm "$flag" "$id" >/dev/null 2>&1 ||
                    sudo -n runuser -u "$user" -- ipcrm "$flag" "$id" >/dev/null 2>&1 || true
            fi
        done <"$file"
    done
}

# boundary_prefix_for <user> <home>
boundary_prefix_for() {
    boundary_prefix=(sudo -n runuser -u "$1" -- env -i "HOME=$2" "PATH=$2/.bin:/usr/local/bin:/usr/bin:/bin" LANG=C.UTF-8 TERM=dumb)
}

# _b_as_user <cmd> [args...]: run as the second user from /, so an unreachable cwd cannot fail a probe.
_b_as_user() {
    (cd / && "${boundary_prefix[@]}" "$@")
}

# What boundary_up holds for boundary_down, in this process only (set as the set-up goes).
_b_m_backend= _b_m_user= _b_m_uid= _b_m_home= _b_m_checkout= _b_m_mode= _b_m_profile= _b_m_scratch= _b_m_proved=0

# _b_read_state <file>: sets _b_backend _b_user _b_uid _b_home _b_agy _b_checkout _b_mode _b_profile
# _b_scratch. Pure data: a line is split at its first "=" and nothing is evaluated. Returns 1 unless
# user= is a throwaway name.
_b_read_state() {
    local line key val
    _b_backend='os-user' _b_user= _b_uid= _b_home= _b_agy= _b_checkout= _b_mode= _b_profile= _b_scratch=
    while IFS= read -r line || [[ -n $line ]]; do
        [[ $line == *=* ]] || continue
        key=${line%%=*}
        val=${line#*=}
        case "$key" in
            backend) _b_backend=$val ;;
            user) _b_user=$val ;;
            uid) _b_uid=$val ;;
            home) _b_home=$val ;;
            agy) _b_agy=$val ;;
            checkout) _b_checkout=$val ;;
            mode) _b_mode=$val ;;
            profile) _b_profile=$val ;;
            scratch) _b_scratch=$val ;;
        esac
    done <"$1"
    [[ $_b_user =~ $_b_user_re && ( $_b_backend == bwrap || $_b_backend == os-user ) ]]
}

# _b_home_ok <home> <user>: the shape of a home this library made, so a hostile state value can
# never make rm -rf aim elsewhere.
_b_home_ok() {
    [[ $1 == /*/"$2" && $1 != */../* && $1 != *$'\n'* ]]
}

# _b_bwrap_home_ok <home> <user>: the shape of a throwaway bwrap home this library made, constrained
# strictly to $(boundary_state_dir)/<user>.home so a tampered state file can never aim rm -rf elsewhere.
_b_bwrap_home_ok() {
    local dir
    dir=$(boundary_state_dir)
    [[ $1 == "$dir/$2.home" && $1 != */../* && $1 != *$'\n'* ]]
}

# _b_teardown_bwrap <user> <home> <statefile>: clean up a bwrap session's throwaway home and state.
_b_teardown_bwrap() {
    local user=$1 home=$2 file=$3
    if _b_bwrap_home_ok "$home" "$user" && [[ -e $home || -L $home ]]; then
        if [[ -d $home && ! -L $home ]]; then
            chmod u+rwx -- "$home" 2>/dev/null || true
            find "$home" ! -type l -exec chmod u+rwX {} \; 2>/dev/null || true
        fi
        rm -rf -- "$home" 2>/dev/null || true
        if [[ -e $home || -L $home ]]; then
            echo "codeo: agy boundary: could not remove $home; the next run retries" >&2
            return 1
        fi
    fi
    if [[ -n $file ]]; then
        rm -f -- "$file"
    fi
    return 0
}

# _b_teardown <user> <uid> <home> <checkout> <mode> <profile> <scratch> <statefile> [<proved 0|1>]
# Every argument but the user may be empty. A <proved> of 0 or 1 is used as given (boundary_down passes
# what boundary_up held in memory); without it the state file is read (a reap, in a later process).
# Returns 1, keeping the state file, when the user could not be removed (the next reap retries).
# Always called as `_b_teardown ... || true`, so no step stops the rest.
_b_teardown() {
    local user=$1 uid=$2 home=$3 checkout=$4 mode=$5 profile=$6 scratch=$7 file=$8
    local entry cur_uid cur_home n=0 rc alive=0 stats proved=0 skip=0
    # only a run whose set-up check proved that the uid owned nothing before the run is swept by uid
    if [[ ${9:-} == [01] ]]; then
        proved=$9
    elif [[ -n $file && -f $file ]] && grep -qx 'proved=1' -- "$file" 2>/dev/null; then
        proved=1
    fi
    entry=$(getent passwd "$user" 2>/dev/null) || entry=''
    if [[ -n $entry ]]; then
        cur_uid=$(cut -d: -f3 <<<"$entry")
        cur_home=$(cut -d: -f6 <<<"$entry")
        if [[ -n $uid && $uid != "$cur_uid" ]]; then
            echo "codeo: agy boundary: $user has uid $cur_uid, its state says $uid; leaving it alone" >&2
            skip=1
        else
            uid=$cur_uid
            home=$cur_home
            if [[ ! $uid =~ ^[0-9]+$ || $uid -lt 1 ]]; then
                echo "codeo: agy boundary: $user has an unusable uid; leaving it alone" >&2
                skip=1
            fi
        fi
    fi
    if [[ -n $entry && $skip -eq 0 ]]; then
        # 1. kill every process the user owns: one pass in the kernel (as the user, kill -1 signals every
        #    process it may), then pkill again while any match (it may fork while it dies), about 3 s at most
        sudo -n runuser -u "$user" -- kill -KILL -1 >/dev/null 2>&1 || true
        while sudo -n pkill -KILL -u "$uid" 2>/dev/null && ((n++ < 30)); do sleep 0.1; done
        # a live process is one whose state is not Z: a zombie runs nothing and holds no file (and PID 1
        # may never reap it), so it does not block the root steps. ps runs as root to see every process
        # of the user whatever /proc is mounted with.
        stats=$(sudo -n ps -u "$uid" -o stat= 2>/dev/null) || stats=''
        if grep -qvE '^[[:space:]]*(Z.*)?$' <<<"$stats"; then
            alive=1
        else
            # 2. hand back what the user owns in the scratch directory. -execdir runs chown in the
            #    directory that holds each file, on its bare name, so no path string is resolved
            #    through a component the user could swap for a link. This comes before the sweep: a
            #    scratch directory under /tmp (mktemp's default) would otherwise lose agy's output to it.
            #    A fixed PATH keeps find from refusing -execdir over an empty or relative PATH entry.
            if [[ $scratch == /* && -d $scratch && ! -L $scratch ]]; then
                sudo -n env PATH=$_b_root_path find "$scratch" -user "$uid" -execdir chown -h -- "$(id -u):$(id -g)" {} + 2>/dev/null ||
                    echo "codeo: agy boundary: could not hand back the scratch directory" >&2
            fi
            if [[ $proved -eq 1 ]]; then
                # 3. delete everything the uid owns on every real filesystem, then its IPC objects
                _b_sweep "$user" "$uid" "$home" || true
                _b_ipc_remove "$user" "$uid"
            fi
        fi
    fi
    # 4. restore the checkout's mode (profile b closed its top directory); the invoking user owns it.
    #    Every path reaches this, the early returns for a foreign or unusable uid included.
    if [[ $profile == b && $checkout == /* && -d $checkout && $mode =~ ^[0-7]{1,4}$ ]]; then
        chmod "$mode" -- "$checkout" 2>/dev/null || true
    fi
    [[ $skip -eq 0 ]] || return 1
    # a process of the user is still running: every remaining step would touch what it owns
    if [[ $alive -eq 1 ]]; then
        echo "codeo: agy boundary: processes of $user survive the kill; the next run retries" >&2
        return 1
    fi
    # 5. the user, then its home, then the state
    if [[ -n $entry ]]; then
        rc=0
        sudo -n userdel -r -f "$user" >/dev/null 2>&1 || rc=$?
        if [[ $rc -ne 0 ]] && getent passwd "$user" >/dev/null 2>&1; then
            echo "codeo: agy boundary: could not remove $user; the next run retries" >&2
            return 1
        fi
    fi
    if _b_home_ok "$home" "$user" && [[ -e $home || -L $home ]]; then
        sudo -n rm -rf -- "$home" 2>/dev/null || true
        if [[ -e $home || -L $home ]]; then
            echo "codeo: agy boundary: could not remove $home; the next run retries" >&2
            return 1
        fi
    fi
    if [[ -n $file ]]; then
        rm -f -- "$file" "$file.walk"
    fi
    return 0
}

# _b_reap_one <state>: with fd 8 open on it. A held lock means a live run: leave it alone.
_b_reap_one() {
    local state=$1
    flock -n 8 || return 0
    if _b_read_state "$state"; then
        if [[ $_b_backend == bwrap ]]; then
            if _b_teardown_bwrap "$_b_user" "$_b_home" "$state"; then
                echo "reaped: $_b_user"
            fi
        elif _b_teardown "$_b_user" "$_b_uid" "$_b_home" "$_b_checkout" "$_b_mode" "$_b_profile" "$_b_scratch" "$state"; then
            echo "reaped: $_b_user"
        fi
    else
        echo "codeo: agy boundary: ignoring the state file $state (no throwaway user in it)" >&2
    fi
    return 0
}

# _b_reap_tmp <tmp>: with fd 8 open on it; a state that never got its name and whose run is gone.
_b_reap_tmp() {
    flock -n 8 || return 0
    rm -f -- "$1"
}

boundary_reap() {
    local dir state name uid comment home me
    dir=$(boundary_state_dir)
    me=$(id -u)
    if [[ -d $dir ]]; then
        for state in "$dir"/*.tmp; do
            [[ -f $state ]] || continue
            # shellcheck disable=SC2094 # fd 8 only holds the lock
            _b_reap_tmp "$state" 8<"$state" || true
        done
        for state in "$dir"/*.state; do
            [[ -f $state ]] || continue
            # shellcheck disable=SC2094 # fd 8 only holds the lock; the function reads the file by name
            _b_reap_one "$state" 8<"$state" || true
        done
    fi
    # a passwd entry this invoking user created (its comment names the uid) that no state file names
    # (a crash before the state, or a lost state); another user's entries are theirs to reap
    while IFS=: read -r name _ uid _ comment home _; do
        [[ $comment == "$_b_comment uid=$me" && $name =~ $_b_user_re ]] || continue
        [[ -e $dir/$name.state || -e $dir/$name.tmp ]] && continue
        if _b_teardown "$name" "$uid" "$home" '' '' '' '' '' </dev/null; then
            echo "reaped: $name"
        fi
    done < <(getent passwd 2>/dev/null || true)
    return 0
}

boundary_down() {
    # the values boundary_up holds in this process, never the state file: the second user may own the
    # directory that holds it and could forge checkout= or mode=
    if [[ -n ${boundary_state:-} && -n $_b_m_user ]]; then
        if [[ $_b_m_backend == bwrap ]]; then
            _b_teardown_bwrap "$_b_m_user" "$_b_m_home" "$boundary_state" || true
        else
            _b_teardown "$_b_m_user" "$_b_m_uid" "$_b_m_home" "$_b_m_checkout" "$_b_m_mode" "$_b_m_profile" "$_b_m_scratch" "$boundary_state" "$_b_m_proved" || true
        fi
    fi
    _b_m_backend= _b_m_user= _b_m_uid= _b_m_home= _b_m_checkout= _b_m_mode= _b_m_profile= _b_m_scratch= _b_m_proved=0
    exec 9>&-
    boundary_state= boundary_user= boundary_agy=
    boundary_prefix=()
    return 0
}

# _b_fail <check> <detail>: set boundary_failure and return 3.
_b_fail() {
    boundary_failure="$1 — $2"
    return 3
}

# _b_probe_write <dir> <check> <what>: the boundary must refuse a write in <dir>.
_b_probe_write() {
    local probe=$1/.codeo-boundary-probe-$$-$RANDOM
    if _b_as_user touch -- "$probe" 2>/dev/null; then
        if [[ $_b_m_backend == bwrap ]]; then
            # Inside bwrap, when $checkout or $scratch lies under $HOME, bwrap creates $HOME as an
            # empty ephemeral tmpfs parent directory; a touch there never touches the host filesystem.
            # Fail only if the probe actually appeared on the host.
            if [[ -e $probe || -L $probe ]]; then
                rm -f -- "$probe" 2>/dev/null || true
                _b_fail "$2" "the second user can write into $3 ($1)"
                return 3
            fi
            return 0
        fi
        sudo -n rm -f -- "$probe" 2>/dev/null || true
        _b_fail "$2" "the second user can write into $3 ($1)"
        return 3
    fi
    return 0
}

# _b_up_bwrap <profile> <checkout> <scratch> <agy_cmd> [<stage>]: set up an unprivileged Bubblewrap
# boundary with zero sudo.
_b_up_bwrap() {
    local profile=$1 checkout=$2 scratch=$3 agy_cmd=$4 stage=${5:-}
    local missing='' tool token suffix user dir bhome state other

    for tool in bwrap flock find install timeout stat; do
        _b_have "$tool" || missing="$missing $tool"
    done
    [[ -z $missing ]] || { _b_fail tools "missing:$missing"; return 3; }
    _b_check_agy_cmd "$agy_cmd" || return 3

    boundary_reap >&2 || true

    _b_find_tokens || return 3

    dir=$(boundary_state_dir)
    if [[ $profile == b && -d $dir ]]; then
        for state in "$dir"/*.state; do
            [[ -f $state ]] || continue
            if ! flock -n 8 8<"$state" 2>/dev/null; then
                if _b_read_state "$state" && [[ $_b_checkout == "$checkout" ]]; then
                    _b_fail "profile b already active" "a live run holds $checkout"
                    return 3
                fi
            fi
        done
    fi

    (umask 077 && mkdir -p -- "$dir") || { _b_fail "user created" "cannot create the state directory $dir"; return 3; }
    while :; do
        suffix=$(_b_random_hex)
        user=codeo-agy-bwrap-$suffix
        if [[ ! -e $dir/$user.state && ! -e $dir/$user.tmp && ! -e $dir/$user.home ]]; then
            break
        fi
    done
    exec 9>"$dir/$user.tmp"
    flock -n 9 || { _b_fail "user created" "cannot lock the state file"; return 3; }
    bhome=$dir/$user.home
    if ! printf '%s\n' "backend=bwrap" "user=$user" "home=$bhome" "agy=$_b_agy_real" "checkout=$checkout" "profile=$profile" "scratch=$scratch" >&9 ||
        ! mv -- "$dir/$user.tmp" "$dir/$user.state"; then
        rm -f -- "$dir/$user.tmp"
        _b_fail "user created" "cannot write the state file in $dir"
        return 3
    fi
    boundary_state=$dir/$user.state
    boundary_user=$user
    _b_m_backend=bwrap _b_m_user=$user _b_m_home=$bhome _b_m_checkout=$checkout _b_m_profile=$profile _b_m_scratch=$scratch

    (umask 077 && mkdir -p -- "$bhome/.gemini/antigravity-cli" && chmod 0700 -- "$bhome" "$bhome/.gemini" "$bhome/.gemini/antigravity-cli") ||
        { _b_fail "sign-in token" "cannot create the token directory in $bhome"; return 3; }
    for token in "${_b_tokens[@]}"; do
        install -m 0600 -- "$token" "$bhome/.gemini/antigravity-cli/${token##*/}" ||
            { _b_fail "sign-in token" "cannot copy ${token##*/} into $bhome"; return 3; }
    done

    boundary_prefix_for_bwrap "$bhome" "$_b_agy_real" "$scratch" "$profile" "$checkout"
    boundary_agy=/opt/codeo-agy/agy

    _b_as_user true 2>/dev/null || { _b_fail "user created" "a command cannot run inside bwrap ($user)"; return 3; }

    _b_probe_write "$checkout" "checkout write refused" "the checkout" || return 3
    other=${HOME:-}
    [[ -d $other ]] || { _b_fail "home write refused" "the invoking user's home is not a directory"; return 3; }
    _b_probe_write "$other" "home write refused" "the invoking user's home" || return 3
    # Verify host $HOME contents are genuinely hidden inside the namespace (not just unwritable).
    if _b_as_user test -r -- "${_b_tokens[0]}" 2>/dev/null; then
        _b_fail "home write refused" "the boundary can read the invoking user's home (${_b_tokens[0]})"
        return 3
    fi

    if _b_as_user sudo -n true >/dev/null 2>&1; then
        _b_fail "sudo as the second user refused" "$user can run sudo"
        return 3
    fi

    if _b_as_user ls -- "$checkout" >/dev/null 2>&1; then
        [[ $profile == a ]] || { _b_fail "checkout read" "the boundary can still read $checkout"; return 3; }
    else
        [[ $profile == b ]] || { _b_fail "checkout read" "the boundary cannot read $checkout"; return 3; }
    fi

    _b_copied=$scratch
    if [[ -n $stage ]]; then
        cp -R -P -- "$stage"/. "$scratch"/ || { _b_fail "scratch writable" "cannot copy $stage into $scratch"; return 3; }
    fi
    chmod 0700 -- "$scratch" ||
        { _b_fail "scratch writable" "cannot restrict $scratch to owner-only permissions"; return 3; }
    other=$scratch/.codeo-boundary-probe-$$-$RANDOM
    if _b_as_user touch -- "$other" 2>/dev/null && _b_as_user ls -a -- "$scratch" 2>/dev/null | grep -qF -- "${other##*/}"; then
        _b_as_user rm -f -- "$other" 2>/dev/null || true
    else
        rm -f -- "$other" 2>/dev/null || true
        _b_fail "scratch writable" "the boundary cannot create and list a file in $scratch"
        return 3
    fi
    return 0
}

_b_up_run() {
    local profile=$1 checkout=$2 scratch=$3 agy_cmd=$4 stage=${5:-}
    local os backend selected missing='' tool agy_path token suffix user entry uid home ww rc dir other state errf walk_start bad badline line mode

    backend=${CODEO_BOUNDARY_BACKEND:-auto}
    case "$backend" in
        auto | bwrap | os-user) ;;
        *)
            boundary_failure="usage — CODEO_BOUNDARY_BACKEND must be auto, bwrap, or os-user (got '$backend')"
            return 2
            ;;
    esac
    if [[ $profile != a && $profile != b ]]; then
        boundary_failure="usage — the profile is a or b, not '$profile'"
        return 2
    fi
    if [[ ! -d $checkout || ! -d $scratch ]]; then
        boundary_failure="usage — the checkout and the scratch directory must exist"
        return 2
    fi
    # a symlink is judged on the path as given, before it is canonicalised (trailing slashes would hide it)
    local scratch_given=$scratch
    while [[ ${#scratch_given} -gt 1 && $scratch_given == */ ]]; do scratch_given=${scratch_given%/}; done
    if [[ -L $scratch_given ]]; then
        boundary_failure="usage — the scratch directory must be a real directory, not a symlink"
        return 2
    fi
    checkout=$(cd -- "$checkout" 2>/dev/null && pwd -P) || {
        boundary_failure="usage — cannot resolve the checkout directory"
        return 2
    }
    scratch=$(cd -- "$scratch" 2>/dev/null && pwd -P) || {
        boundary_failure="usage — cannot resolve the scratch directory"
        return 2
    }
    if [[ $checkout == *$'\n'* || $scratch == *$'\n'* ]]; then
        boundary_failure="usage — a path with a newline cannot be recorded"
        return 2
    fi
    # The scratch directory is opened for reading and handed to the second user, so it must be one the
    # invoking user owns and one that holds neither the home nor the checkout nor any part of them.
    local home_real
    home_real=$(cd -- "$HOME" 2>/dev/null && pwd -P) || home_real=$HOME
    if [[ $(stat -c %u -- "$scratch") != "$(id -u)" ]]; then
        boundary_failure="usage — the scratch directory must be owned by the invoking user"
        return 2
    fi
    if [[ $scratch == / ]]; then
        boundary_failure="usage — the scratch directory must not be /"
        return 2
    fi
    if [[ $home_real == "$scratch" || $home_real == "${scratch%/}"/* ]]; then
        boundary_failure="usage — the scratch directory is the home or an ancestor of it"
        return 2
    fi
    if [[ $checkout == "$scratch" || $checkout == "${scratch%/}"/* ]]; then
        boundary_failure="usage — the scratch directory is the checkout or an ancestor of it"
        return 2
    fi
    if [[ $scratch == "${checkout%/}"/* ]]; then
        boundary_failure="usage — the scratch directory is inside the checkout"
        return 2
    fi
    # the optional stage directory: the caller's own inputs, copied into the scratch directory below
    if [[ -n $stage ]]; then
        local stage_given=$stage
        while [[ ${#stage_given} -gt 1 && $stage_given == */ ]]; do stage_given=${stage_given%/}; done
        if [[ -L $stage_given || ! -d $stage ]]; then
            boundary_failure="usage — the stage directory must be a real directory"
            return 2
        fi
        stage=$(cd -- "$stage" 2>/dev/null && pwd -P) || {
            boundary_failure="usage — cannot resolve the stage directory"
            return 2
        }
        if [[ $stage == "$scratch" || $stage == "${scratch%/}"/* || $scratch == "${stage%/}"/* || $stage == / ]]; then
            boundary_failure="usage — the stage and scratch directories must not contain each other"
            return 2
        fi
    fi
    # the set-up fills the scratch directory, so it starts empty (dotfiles included)
    if (shopt -s dotglob nullglob && set -- "$scratch"/* && [[ $# -gt 0 ]]); then
        boundary_failure="usage — the scratch directory must be empty"
        return 2
    fi

    # platform
    os=$(uname -s)
    [[ $os == Linux ]] || { _b_fail platform "$os is not supported; the boundary is Linux only"; return 3; }

    # backend selection: prefer unprivileged bwrap when available (zero sudo, stronger namespace isolation)
    selected='os-user'
    if [[ $backend == bwrap ]]; then
        _b_bwrap_probe || { _b_fail bwrap "unprivileged bwrap is not available"; return 3; }
        selected=bwrap
    elif [[ $backend == auto ]]; then
        if _b_bwrap_probe; then
            selected=bwrap
        fi
    fi
    if [[ $selected == bwrap ]]; then
        _b_up_bwrap "$profile" "$checkout" "$scratch" "$agy_cmd" "$stage"
        return $?
    fi

    # os-user backend: sudo
    sudo -n true 2>/dev/null || { _b_fail sudo "passwordless sudo is not available"; return 3; }
    # tools
    for tool in useradd userdel runuser pkill ps flock find getent install timeout stat ipcrm; do
        _b_have "$tool" || missing="$missing $tool"
    done
    [[ -z $missing ]] || { _b_fail tools "missing:$missing"; return 3; }
    _b_check_agy_cmd "$agy_cmd" || return 3
    agy_path=$_b_agy_real

    # what an earlier run that nobody could clean up left behind goes first
    boundary_reap >&2 || true

    # sign-in token
    _b_find_tokens || return 3

    # profile b already active
    dir=$(boundary_state_dir)
    if [[ $profile == b && -d $dir ]]; then
        for state in "$dir"/*.state; do
            [[ -f $state ]] || continue
            if ! flock -n 8 8<"$state" 2>/dev/null; then
                if _b_read_state "$state" && [[ $_b_checkout == "$checkout" ]]; then
                    _b_fail "profile b already active" "a live run holds $checkout"
                    return 3
                fi
            fi
        done
    fi

    # user created: the state first (locked, then renamed into place so a reaper never sees it
    # unlocked), then the user
    (umask 077 && mkdir -p -- "$dir") || { _b_fail "user created" "cannot create the state directory $dir"; return 3; }
    while :; do
        suffix=$(_b_random_hex)
        user=codeo-agy-$suffix
        # a fresh name: no state of that name and no such user
        if [[ ! -e $dir/$user.state && ! -e $dir/$user.tmp ]] && ! getent passwd "$user" >/dev/null 2>&1; then
            break
        fi
    done
    exec 9>"$dir/$user.tmp"
    flock -n 9 || { _b_fail "user created" "cannot lock the state file"; return 3; }
    mode=$(stat -c %a -- "$checkout")
    if ! printf '%s\n' "backend=os-user" "user=$user" "profile=$profile" "checkout=$checkout" "mode=$mode" "scratch=$scratch" >&9 ||
        ! mv -- "$dir/$user.tmp" "$dir/$user.state"; then
        rm -f -- "$dir/$user.tmp"
        _b_fail "user created" "cannot write the state file in $dir"
        return 3
    fi
    boundary_state=$dir/$user.state
    boundary_user=$user
    _b_m_backend='os-user' _b_m_user=$user _b_m_profile=$profile _b_m_checkout=$checkout _b_m_mode=$mode _b_m_scratch=$scratch

    rc=0
    entry=$(sudo -n useradd --create-home --user-group --shell /bin/bash --comment "$_b_comment uid=$(id -u)" "$user" 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || { _b_fail "user created" "useradd failed: ${entry:-no message}"; return 3; }
    entry=$(getent passwd "$user" 2>/dev/null) || entry=''
    uid=$(cut -d: -f3 <<<"$entry")
    home=$(cut -d: -f6 <<<"$entry")
    if [[ ! $uid =~ ^[0-9]+$ ]] || ! _b_home_ok "$home" "$user"; then
        _b_fail "user created" "the passwd entry for $user is unusable"
        return 3
    fi
    printf '%s\n' "uid=$uid" "home=$home" >>"$boundary_state"
    _b_m_uid=$uid _b_m_home=$home

    sudo -n chmod 0700 -- "$home" || { _b_fail "user created" "cannot close the home directory"; return 3; }
    sudo -n install -d -o "$user" -m 0700 -- "$home/.gemini" "$home/.gemini/antigravity-cli" ||
        { _b_fail "sign-in token" "cannot create the token directory in $home"; return 3; }
    for token in "${_b_tokens[@]}"; do
        sudo -n install -o "$user" -m 0600 -- "$token" "$home/.gemini/antigravity-cli/${token##*/}" ||
            { _b_fail "sign-in token" "cannot copy ${token##*/} into $home"; return 3; }
    done
    if ! sudo -n install -d -o root -m 0755 -- "$home/.bin" ||
        ! sudo -n install -o root -m 0755 -- "$agy_path" "$home/.bin/agy"; then
        _b_fail tools "cannot copy agy into $home/.bin"
        return 3
    fi
    boundary_prefix_for "$user" "$home"
    boundary_agy=$home/.bin/agy
    # a control: a probe that "fails" because the user cannot run anything proves nothing
    _b_as_user true 2>/dev/null || { _b_fail "user created" "a command cannot run as $user"; return 3; }

    # uid owns nothing: this uid may already own files somewhere (a deleted user's leftovers, a shared
    # mount), and teardown deletes by uid. Prove it owns nothing outside its own home, on every real
    # filesystem; with that proved, whatever it owns at teardown was made by this run.
    rc=0
    if ! _b_sweep_starts; then
        _b_fail "uid owns nothing" "the mount table ${_b_mounts_file:-/proc/mounts} could not be read, so it could not be proved"
        return 3
    fi
    _b_owner_excl "$user" "$home"
    # find's stderr: a fixed sibling of the state file, so teardown (every handled ending, a reap
    # included) removes it with the state
    errf=$boundary_state.walk
    (umask 077 && : >"$errf") || { _b_fail "uid owns nothing" "cannot make $errf"; return 3; }
    walk_start=$SECONDS
    ww=$(timeout -k 5 300 sudo -n env PATH=$_b_root_path LC_ALL=C find "${_b_starts[@]}" -xdev -user "$uid" "${_b_excl[@]}" -print -quit 2>"$errf") || rc=$?
    # fail closed: only rc 0, or rc 1 whose every stderr line is a vanished file, counts as a walk
    # that finished
    bad=0 badline=
    if [[ $rc -eq 1 ]]; then
        while IFS= read -r line || [[ -n $line ]]; do
            # find quotes with ' (C locale) or with typographic quotes (a UTF-8 locale)
            [[ -z $line || $line =~ ^find:\ (\'|‘).+(\'|’):\ No\ such\ file\ or\ directory$ ]] && continue
            bad=1 badline=$line
            break
        done <"$errf"
    fi
    rm -f -- "$errf"
    if [[ $rc -eq 124 || $rc -eq 137 ]]; then
        _b_fail "uid owns nothing" "that uid $uid owns nothing outside its home could not be proved within 300 s (stopped after $((SECONDS - walk_start)) s)"
        return 3
    fi
    if [[ -n $ww ]]; then
        _b_fail "uid owns nothing" "$ww is owned by uid $uid, the second user's"
        return 3
    fi
    if [[ $rc -ne 0 && $rc -ne 1 ]]; then
        _b_fail "uid owns nothing" "the ownership walk could not run (exit $rc)"
        return 3
    fi
    if [[ $rc -eq 1 && $bad -eq 1 ]]; then
        _b_fail "uid owns nothing" "the ownership walk could not read $badline, so it could not be proved"
        return 3
    fi
    printf '%s\n' "proved=1" >>"$boundary_state"
    _b_m_proved=1
    _b_probe_write "$checkout" "checkout write refused" "the checkout" || return 3
    other=${HOME:-}
    [[ -d $other ]] || { _b_fail "home write refused" "the invoking user's home is not a directory"; return 3; }
    _b_probe_write "$other" "home write refused" "the invoking user's home" || return 3
    # Verify host $HOME contents are genuinely hidden inside the namespace (not just unwritable).
    if _b_as_user test -r -- "${_b_tokens[0]}" 2>/dev/null; then
        _b_fail "home write refused" "the boundary can read the invoking user's home (${_b_tokens[0]})"
        return 3
    fi

    ww=
    rc=0
    ww=$(timeout 20 find "$checkout" -xdev ! -type l -perm -0002 -print -quit 2>/dev/null) || rc=$?
    if [[ $rc -eq 124 || $rc -eq 137 ]]; then
        _b_fail "checkout not writable by others" "the scan of $checkout timed out"
        return 3
    fi
    if [[ -n $ww ]]; then
        _b_fail "checkout not writable by others" "$ww is writable by everyone"
        return 3
    fi
    if [[ $rc -ne 0 ]]; then
        _b_fail "checkout not writable by others" "the scan of $checkout could not finish (exit $rc)"
        return 3
    fi

    if _b_as_user sudo -n true >/dev/null 2>&1; then
        _b_fail "sudo as the second user refused" "$user can run sudo"
        return 3
    fi

    if [[ $profile == b ]]; then
        chmod o-rwx -- "$checkout" || { _b_fail "checkout read" "cannot close $checkout to others"; return 3; }
    fi
    if _b_as_user ls -- "$checkout" >/dev/null 2>&1; then
        [[ $profile == a ]] || { _b_fail "checkout read" "the second user can still read $checkout"; return 3; }
    else
        [[ $profile == b ]] || { _b_fail "checkout read" "the second user cannot read $checkout"; return 3; }
    fi

    # The stage is copied into the (empty) scratch directory last, after every check that can fail for
    # the checkout, as the invoking user and without following a link; only the copies are given
    # owner-only read permissions (never world-readable on shared hosts) and handed to the second user.
    # Nothing that existed before is opened or given away.
    _b_copied=$scratch
    if [[ -n $stage ]]; then
        cp -R -P -- "$stage"/. "$scratch"/ || { _b_fail "scratch writable" "cannot copy $stage into $scratch"; return 3; }
    fi
    chmod 0700 -- "$scratch" ||
        { _b_fail "scratch writable" "cannot restrict $scratch to owner-only permissions"; return 3; }
    find "$scratch" -mindepth 1 ! -type l -exec chmod u+rX,go-rwx -- {} + ||
        { _b_fail "scratch writable" "cannot set owner-only read permissions on the copies in $scratch"; return 3; }
    sudo -n env PATH=$_b_root_path find "$scratch" -xdev -exec chown -h -- "$user" {} + ||
        { _b_fail "scratch writable" "cannot hand $scratch to $user"; return 3; }
    other=$scratch/.codeo-boundary-probe-$$-$RANDOM
    if _b_as_user touch -- "$other" 2>/dev/null && _b_as_user ls -a -- "$scratch" 2>/dev/null | grep -qF -- "${other##*/}"; then
        _b_as_user rm -f -- "$other" 2>/dev/null || true
    else
        sudo -n rm -f -- "$other" 2>/dev/null || true
        _b_fail "scratch writable" "the second user cannot create and list a file in $scratch (every parent directory of it must be searchable by that user)"
        return 3
    fi
    return 0
}

boundary_up() {
    local rc=0
    _b_copied=
    _b_m_backend= _b_m_user= _b_m_uid= _b_m_home= _b_m_checkout= _b_m_mode= _b_m_profile= _b_m_scratch= _b_m_proved=0
    boundary_failure= boundary_state= boundary_user= boundary_agy=
    boundary_prefix=()
    _b_up_run "${1:-}" "${2:-}" "${3:-}" "${4:-agy}" "${5:-}" || rc=$?
    if [[ $rc -ne 0 ]]; then
        boundary_down
        # a failure after the copy: the copies were handed back above; empty the directory again
        if [[ -n $_b_copied && -d $_b_copied && ! -L $_b_copied ]]; then
            # a copy of a read-only directory cannot be emptied until it is writable; chmod never follows a link
            find "$_b_copied" -mindepth 1 ! -type l -exec chmod u+rwX {} \; 2>/dev/null || true
            find "$_b_copied" -mindepth 1 -delete 2>/dev/null || true
            if [[ -n $(find "$_b_copied" -mindepth 1 -print -quit 2>/dev/null) ]]; then
                boundary_failure+="; the scratch directory was not emptied"
            fi
        fi
    fi
    _b_copied=
    return "$rc"
}
