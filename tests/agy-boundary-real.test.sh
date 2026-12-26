#!/usr/bin/env bash
# Exercises lib/agy-boundary.sh through scripts/agy-boundary.sh with a REAL throwaway OS user (named
# codeo-agy-<8 hex>, created and removed with sudo -n): what the user cannot write or read, what it can,
# that everything the uid owns (files in the world-writable directories, a System V segment, a
# POSIX queue) is gone afterwards and a link it made is removed, never its target, that nothing is left after success, failure, SIGTERM
# and (with a reap) SIGKILL, and that the hand-back never follows a symlink. HOME and XDG_STATE_HOME
# point into a scratch directory with a fake sign-in token; the real ~/.gemini is never read. The
# same lifecycle with fake commands is tests/agy-boundary.test.sh.
#
#   agy-boundary-real.test.sh
#       Prints "skip: <requirement>" and "all cases passed" and exits 0 unless this is Linux with
#       passwordless sudo and useradd, userdel and runuser. Exits non-zero and reports how many cases
#       failed; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

preflight() {
    local tool
    [[ $(uname -s) == Linux ]] || { echo "skip: not Linux"; return 1; }
    command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null || { echo "skip: passwordless sudo (sudo -n true) is not available"; return 1; }
    for tool in useradd userdel runuser flock; do
        command -v "$tool" >/dev/null 2>&1 || [[ -x /usr/sbin/$tool || -x /sbin/$tool ]] || { echo "skip: $tool is not installed"; return 1; }
    done
}
if ! preflight; then
    echo "all cases passed"
    exit 0
fi

# Serialize concurrent runs on the same machine: every case creates/deletes real OS users in the
# shared /etc/passwd and boundary_reap deletes any codeo-agy-* user owned by this uid whose state
# file is not in this run's scratch XDG_STATE_HOME. Holding fd 6 across the pre-existing-user check
# through EXIT cleanup prevents an overlapping run from reaping this run's live user or colliding on
# host-wide getent/reap assertions.
_real_home=$(getent passwd "$(id -u)" 2>/dev/null | cut -d: -f6 || true)
_lock_dir=${_real_home:-${HOME:-}}/.local/state/codeo
if [[ -z ${_real_home:-${HOME:-}} ]] || ! (umask 077 && mkdir -p -- "$_lock_dir") 2>/dev/null || [[ ! -w $_lock_dir ]]; then
    _lock_dir=/tmp
fi
_lock_file=$_lock_dir/codeo-agy-boundary-real-test-$(id -u).lock
exec 6>"$_lock_file"
flock 6

gate() {
    local existing
    existing=$(getent passwd | cut -d: -f1 | grep -m1 '^codeo-agy-' || true)
    [[ -z $existing ]] || { echo "skip: a codeo-agy-* user already exists ($existing); not touching it"; return 1; }
}
if ! gate; then
    echo "all cases passed"
    exit 0
fi

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cli="$plugin_root/scripts/agy-boundary.sh"
export CLI=$cli
export CODEO_BOUNDARY_BACKEND=os-user

root=$(mktemp -d)
export HOME=$root/home XDG_STATE_HOME=$root/state
state_dir=$XDG_STATE_HOME/codeo/agy-boundary
my_uid=$(id -u)

cleanup() {
    # a case left a background session or helper behind
    jobs -p | xargs -r kill -KILL 2>/dev/null || true
    # the user may still exist (a case stopped early or a SIGKILL): the reap removes it, then the tree
    "$cli" reap 6>&- >/dev/null 2>&1 || true
    sudo -n rm -rf -- "$root" 2>/dev/null || rm -rf "$root"
}
trap cleanup EXIT

# the tree must be traversable by the second user
chmod 0755 "$root"
mkdir -p "$HOME/.gemini/antigravity-cli" "$state_dir" "$root/checkout" "$root/scratch" "$root/outside" "$root/sibling" "$root/out"
chmod 0755 "$HOME" "$root/checkout" "$root/scratch" "$root/outside" "$root/sibling" "$root/out"
# the layout agy 1.6 uses: a unified token and an empty session file
echo "fake-token-$RANDOM-$RANDOM" >"$HOME/.gemini/antigravity-cli/antigravity-oauth-token-unified"
: >"$HOME/.gemini/antigravity-cli/antigravity-oauth-token-unified-session"
token_text=$(cat "$HOME/.gemini/antigravity-cli/antigravity-oauth-token-unified")
echo kept >"$root/checkout/keep.txt"
chmod 0644 "$root/checkout/keep.txt"
echo "secret-$RANDOM-$RANDOM" >"$root/secret.txt"
chmod 0600 "$root/secret.txt"
secret_text=$(cat "$root/secret.txt")

# a self-contained stand-in for agy: the library copies it into the user's root-owned bin directory
cat >"$root/agy" <<'EOF'
#!/bin/sh
echo "agy ran as $(id -un)" >>"$1"
EOF
chmod 0755 "$root/agy"

failures_file=$root/failures
: >"$failures_file"
case_desc=
fail() {
    echo "FAIL: $case_desc — $1"
    echo x >>"$failures_file"
}
assert_eq() {
    [[ $2 == "$3" ]] || fail "$1: want [$2] got [$3]"
}

# The prelude of every command a session runs: $1 is the state path; `as` runs argv as the user.
pre='st=$1; as() { "$CLI" exec "$st" -- "$@"; }; agy=$(grep ^home= "$st" | cut -d= -f2)/.bin/agy; cd /;'

# session <profile> <body> [args...]: the body runs as the invoking user with the state path as $1
# (after args), against the shared checkout and scratch; stdout and stderr go to $root/out/log.
session() (session_exec "$@")
# session_exec: as session, but replaces its own process with the CLI, so `session_exec ... &` makes
# $! the PID of the session itself (the one to signal)
session_exec() {
    local profile=$1 body=$2
    shift 2
    local -a stage_args=()
    [[ -z ${STAGE:-} ]] || stage_args=(--stage "$STAGE")
    exec "$cli" session "$profile" --checkout "$root/checkout" --scratch "${SCRATCH_ARG:-$root/scratch}" "${stage_args[@]}" --agy "$root/agy" -- bash -c "$pre $body" _ "$@" >"$root/out/log" 2>&1
}

# nothing_left <user> <uid>: this run's user (recorded by the session body) is gone, with its home, its
# state and its processes. Scoped to that name; the gate guaranteed no other codeo-agy-* user exists.
nothing_left() {
    local user=$1 uid=$2
    if [[ ! $user =~ ^codeo-agy-[0-9a-f]{8}$ || ! $uid =~ ^[0-9]+$ ]]; then
        fail "no user name or uid was recorded ([$user] [$uid])"
        return 0
    fi
    assert_eq "$case_desc passwd" "" "$(getent passwd "$user" || true)"
    assert_eq "$case_desc uid" "" "$(getent passwd "$uid" || true)"
    [[ ! -e /home/$user && ! -L /home/$user ]] || fail "$case_desc: /home/$user remains"
    [[ ! -e $state_dir/$user.state ]] || fail "$case_desc: the state file remains"
    assert_eq "$case_desc state files" 0 "$(find "$state_dir" -type f | wc -l | tr -d ' ')"
    local live
    live=$(sudo -n ps -u "$uid" -o stat= 2>/dev/null | grep -cvE '^[[:space:]]*(Z.*)?$' || true)
    assert_eq "$case_desc processes of $uid" 0 "$live"
}

fresh_scratch() {
    sudo -n rm -rf -- "$root/scratch" "$root"/out/*
    mkdir "$root/scratch"
    chmod 0755 "$root/scratch"
    rm -f "$root"/outside/* "$root"/sibling/*
}

case_cannot_write() {
    local p t
    for p in a b; do
        fresh_scratch
        session "$p" '
            for t in "$CHECKOUT/x" "$HOME/x" "$OUTSIDE/x" "$SIBLING/x"; do
                as sh -c "echo no > \"\$1\"" _ "$t" 2>/dev/null && echo "wrote $t" >>"$OUT/wrote"
            done
            as sh -c "echo yes > \"\$1\"" _ "$SCRATCH/w" || echo scratch-failed >>"$OUT/wrote"
            as "$agy" "$SCRATCH/agy.out"
        ' || fail "$p: the session returned $?: $(cat "$root/out/log")"
        for t in "$root/checkout/x" "$HOME/x" "$root/outside/x" "$root/sibling/x"; do
            [[ ! -e $t ]] || fail "$p: $t exists"
        done
        [[ ! -e $root/out/wrote ]] || fail "$p: $(cat "$root/out/wrote")"
        [[ $(cat "$root/scratch/w" 2>/dev/null) == yes ]] || fail "$p: scratch/w missing"
        [[ -s $root/scratch/agy.out ]] || fail "$p: the copied agy did not write into scratch"
    done
}

case_token_copied_then_gone() {
    local p h
    for p in a b; do
        fresh_scratch
        session "$p" '
            h=$(grep ^home= "$st" | cut -d= -f2)/.gemini/antigravity-cli
            echo "$h" >"$OUT/tokhome"
            as stat -c "%a %U" "$h/antigravity-oauth-token-unified" "$h/antigravity-oauth-token-unified-session" >"$OUT/tokstat" 2>&1
            as test -s "$h/antigravity-oauth-token-unified" && echo nonempty >>"$OUT/tokstat"
        ' || fail "$p: session returned $?"
        h=$(cat "$root/out/tokhome" 2>/dev/null || true)
        assert_eq "$p token modes" "600 codeo-agy-[0-9a-f]{8}" "$(sed -n 1p "$root/out/tokstat" | sed -E 's/ codeo-agy-[0-9a-f]{8}$/ codeo-agy-[0-9a-f]{8}/')"
        assert_eq "$p session file" "600 codeo-agy-[0-9a-f]{8}" "$(sed -n 2p "$root/out/tokstat" | sed -E 's/ codeo-agy-[0-9a-f]{8}$/ codeo-agy-[0-9a-f]{8}/')"
        assert_eq "$p nonempty" nonempty "$(sed -n 3p "$root/out/tokstat")"
        [[ -n $h && ! -e $h ]] || fail "$p: the copied token is still at [$h]"
    done
}

case_scratch_under_a_private_parent() {
    local p out rc
    mkdir -p "$root/priv/scr" "$root/stg"
    chmod 0700 "$root/priv"
    echo staged >"$root/stg/in.txt"
    chmod 0700 "$root/priv/scr"
    chmod 0600 "$root/stg/in.txt"
    for p in a b; do
        rc=0
        out=$("$cli" session "$p" --checkout "$root/checkout" --scratch "$root/priv/scr" --stage "$root/stg" --agy "$root/agy" -- true 2>&1) || rc=$?
        assert_eq "$p status" 3 "$rc"
        [[ $out == *"agy boundary not set up: scratch writable — "* ]] || fail "$p: [$out]"
        assert_eq "$p scratch empty again, mode untouched" "700 " "$(stat -c %a "$root/priv/scr") $(ls -A "$root/priv/scr")"
        assert_eq "$p stage untouched" "600 $my_uid" "$(stat -c '%a %u' "$root/stg/in.txt")"
        assert_eq "$p checkout mode" 755 "$(stat -c %a "$root/checkout")"
        assert_eq "$p no user" 0 "$(getent passwd | grep -c '^codeo-agy-' || true)"
        assert_eq "$p no state" 0 "$(find "$state_dir" -type f | wc -l | tr -d ' ')"
    done
    rm -rf "$root/priv" "$root/stg"
}

case_stage_copy_readable_and_handed_back() {
    local p before
    mkdir -p "$root/stg/sub"
    echo staged >"$root/stg/in.txt"
    echo deep >"$root/stg/sub/deep.txt"
    chmod 0600 "$root/stg/in.txt" "$root/stg/sub/deep.txt"
    before=$(find "$root/stg" -printf '%p %m %u\n' | sort)
    for p in a b; do
        fresh_scratch
        STAGE=$root/stg session "$p" 'as cat "$SCRATCH/in.txt" "$SCRATCH/sub/deep.txt" >"$OUT/seen" 2>&1' ||
            fail "$p: session returned $?: $(cat "$root/out/log")"
        assert_eq "$p the user read the copies" "staged
deep" "$(cat "$root/out/seen" 2>/dev/null)"
        assert_eq "$p entries not owned by the invoking user" "" "$(find "$root/scratch" ! -user "$my_uid" -print)"
        assert_eq "$p copied" "staged" "$(cat "$root/scratch/in.txt")"
        assert_eq "$p stage unchanged" "$before" "$(find "$root/stg" -printf '%p %m %u\n' | sort)"
    done
    rm -rf "$root/stg"
}

case_scratch_renamed_by_the_user_is_swept() {
    local p uid
    mkdir -p "$root/sticky"
    chmod 1777 "$root/sticky"
    for p in a b; do
        sudo -n rm -rf -- "$root/sticky/scr" "$root/sticky/scr.moved" "$root"/out/*
        mkdir "$root/sticky/scr"
        chmod 0755 "$root/sticky/scr"
        SCRATCH_ARG=$root/sticky/scr session "$p" '
            grep ^uid= "$st" | cut -d= -f2 >"$OUT/uid"
            as sh -c "echo mine > \"\$1/f\"" _ "$SCRATCH_ARG"
            as mv "$SCRATCH_ARG" "$SCRATCH_ARG.moved" && as mkdir "$SCRATCH_ARG"
        ' || fail "$p: session returned $?: $(cat "$root/out/log")"
        uid=$(cat "$root/out/uid" 2>/dev/null || true)
        [[ $uid =~ ^[0-9]+$ ]] || { fail "$p: no uid was recorded"; continue; }
        [[ ! -e $root/sticky/scr.moved ]] || fail "$p: the renamed tree survived"
        assert_eq "$p nothing owned by the deleted uid" "" "$(sudo -n find "$root" -xdev -uid "$uid" 2>/dev/null | head -n3)"
    done
    sudo -n rm -rf -- "$root/sticky"
}

case_secret_unreadable() {
    local p
    for p in a b; do
        fresh_scratch
        session "$p" '
            as cat "$SECRET" >"$OUT/cat.out" 2>&1 && echo readable >"$OUT/readable"
            exit 0
        ' || fail "$p: session returned $?"
        [[ ! -e $root/out/readable ]] || fail "$p: secret.txt was readable"
        if grep -qF -- "$secret_text" "$root/out/cat.out" "$root/out/log" 2>/dev/null; then
            fail "$p: the secret text was printed"
        fi
        if grep -qF -- "$token_text" "$root/out/cat.out" "$root/out/log" 2>/dev/null; then
            fail "$p: the token text was printed"
        fi
    done
}

case_scratch_readable_by_invoking_user() {
    local p
    for p in a b; do
        fresh_scratch
        session "$p" 'as sh -c "umask 077; echo private > \"\$1\"; mkdir \"\$1.d\"; echo inner > \"\$1.d/f\"" _ "$SCRATCH/f"' ||
            fail "$p: session returned $?"
        [[ $(cat "$root/scratch/f" 2>/dev/null) == private ]] || fail "$p: scratch/f not readable by the invoking user"
        [[ $(cat "$root/scratch/f.d/f" 2>/dev/null) == inner ]] || fail "$p: scratch/f.d/f not readable"
        assert_eq "$p scratch owner" "$my_uid" "$(stat -c %u "$root/scratch/f")"
    done
}

case_profile_a_reads_b_does_not() {
    local before
    before=$(stat -c %a "$root/checkout")
    fresh_scratch
    session a 'as cat "$CHECKOUT/keep.txt" >"$OUT/a.out" 2>&1' || fail "a: the user could not read keep.txt"
    assert_eq "a reads" kept "$(cat "$root/out/a.out" 2>/dev/null)"
    assert_eq "a mode after" "$before" "$(stat -c %a "$root/checkout")"
    fresh_scratch
    session b 'as cat "$CHECKOUT/keep.txt" >"$OUT/b.out" 2>&1 && echo readable >"$OUT/readable"; stat -c %a "$CHECKOUT" >"$OUT/mode-during"' || true
    [[ ! -e $root/out/readable ]] || fail "b: the user could read keep.txt"
    assert_eq "b mode during" "$(echo "$before" | sed 's/.$/0/')" "$(cat "$root/out/mode-during")"
    assert_eq "b mode after" "$before" "$(stat -c %a "$root/checkout")"
}

# The Python that makes (or, as `probe`, makes and unlinks) a POSIX message queue through ctypes. It is
# optional: without python3 or mq_open the queue part of the next case prints a skip and the rest runs.
export MQPY='
import ctypes, os, sys
lib = None
for n in (None, "librt.so.1"):
    try:
        lib = ctypes.CDLL(n, use_errno=True)
        lib.mq_open.argtypes = [ctypes.c_char_p, ctypes.c_int, ctypes.c_uint, ctypes.c_void_p]
        break
    except (OSError, AttributeError):
        lib = None
if lib is None:
    sys.exit(2)
if lib.mq_open(sys.argv[2].encode(), os.O_CREAT | os.O_RDWR, 0o600, None) < 0:
    sys.exit(3)
if sys.argv[1] == "probe":
    lib.mq_unlink(sys.argv[2].encode())
'

case_everything_the_uid_owns_is_gone() {
    local p u d uid shmid want_mq=0 have_ipc=0
    if ! command -v python3 >/dev/null 2>&1; then
        echo "skip: python3 absent (no POSIX queue check)"
    elif ! grep -q ' /dev/mqueue ' /proc/mounts; then
        echo "skip: /dev/mqueue is not mounted (no POSIX queue check)"
    elif ! python3 -I -c "$MQPY" probe "/codeo-probe-$$" 2>/dev/null; then
        echo "skip: python3 cannot call mq_open through ctypes (no POSIX queue check)"
    else
        want_mq=1
    fi
    if command -v ipcmk >/dev/null 2>&1 && command -v ipcs >/dev/null 2>&1; then
        have_ipc=1
    else
        echo "skip: ipcmk or ipcs is absent (no System V segment check)"
    fi
    for p in a b; do
        fresh_scratch
        rm -f "$root"/out/*
        u=codeo-probe-$$-$RANDOM
        U=$u MQ=$want_mq IPC=$have_ipc session "$p" '
            echo "$(grep ^uid= "$st" | cut -d= -f2)" >"$OUT/uid"
            for d in /tmp /var/tmp /dev/shm /run/lock; do
                [ -d "$d" ] || { echo "skip: $d is not a directory" >>"$OUT/skips"; continue; }
                if as sh -c "echo x > \"\$1/\$2\"" _ "$d" "$U" 2>/dev/null && [ -e "$d/$U" ]; then
                    echo "$d" >>"$OUT/during"
                else
                    echo "$d" >>"$OUT/notwritable"
                fi
            done
            if [ "$IPC" = 1 ]; then
                as ipcmk -M 4096 | sed -n "s/^Shared memory id: *//p" >"$OUT/shmid"
                ipcs -m | awk -v id="$(cat "$OUT/shmid")" "\$2 == id { f = 1 } END { exit !f }" || echo "no segment" >>"$OUT/notwritable"
            fi
            if [ "$MQ" = 1 ]; then
                as python3 -I -c "$MQPY" create "/$U" || echo "no queue" >>"$OUT/notwritable"
                [ -e "/dev/mqueue/$U" ] || echo "no queue file" >>"$OUT/notwritable"
            fi
            exit 0
        ' || fail "$p: session returned $?: $(cat "$root/out/log")"
        # /tmp, /var/tmp and /dev/shm must take the user's file; /run/lock may be closed to it on this host
        for d in /tmp /var/tmp /dev/shm; do
            grep -qx "$d" "$root/out/during" 2>/dev/null || fail "$p: the user could not write in $d"
        done
        grep -qx /run/lock "$root/out/during" 2>/dev/null || echo "skip: the user cannot write in /run/lock on this host"
        assert_eq "$p problems" "" "$(grep -vx /run/lock "$root/out/notwritable" 2>/dev/null || true)"
        uid=$(cat "$root/out/uid" 2>/dev/null || true)
        shmid=$(cat "$root/out/shmid" 2>/dev/null || true)
        [[ $uid =~ ^[0-9]+$ ]] || { fail "$p: no uid was recorded"; continue; }
        for d in /tmp /var/tmp /dev/shm /run/lock; do
            [[ -d $d ]] || continue
            assert_eq "$p files owned by $uid under $d" "" "$(sudo -n find "$d" -xdev -uid "$uid" 2>/dev/null | head -n3)"
            [[ ! -e $d/$u ]] || { fail "$p: $d/$u survived the session"; sudo -n rm -f -- "$d/$u"; }
        done
        if [[ $have_ipc -eq 1 ]]; then
            [[ $shmid =~ ^[0-9]+$ ]] || fail "$p: no segment id was recorded"
            if ipcs -m | awk -v id="$shmid" '$2 == id { f = 1 } END { exit !f }'; then
                fail "$p: the System V segment $shmid survived the session"
                sudo -n ipcrm -m "$shmid" || true
            fi
        fi
        if [[ $want_mq -eq 1 ]]; then
            assert_eq "$p queues owned by $uid" "" "$(sudo -n find /dev/mqueue -xdev -uid "$uid" 2>/dev/null | head -n3)"
        fi
    done
}

case_sweep_does_not_follow_symlinks() {
    local p victim before after link
    victim=$root/outside/swept-victim
    for p in a b; do
        fresh_scratch
        echo precious >"$victim"
        chmod 0644 "$victim"
        before=$(stat -c '%u:%g %a' "$victim")
        link=/tmp/codeo-sweep-link-$$-$RANDOM
        VICTIM=$victim LINK=$link session "$p" 'as ln -s "$VICTIM" "$LINK"; [ -L "$LINK" ] || echo nolink >"$OUT/nolink"' ||
            fail "$p: session returned $?: $(cat "$root/out/log")"
        [[ ! -e $root/out/nolink ]] || fail "$p: the user could not make the link"
        [[ ! -L $link && ! -e $link ]] || { fail "$p: the link $link survived the session"; sudo -n rm -f -- "$link"; }
        after=$(stat -c '%u:%g %a' "$victim")
        assert_eq "$p victim" "$before" "$after"
        assert_eq "$p victim text" precious "$(cat "$victim")"
        rm -f "$victim"
    done
}

case_no_sudo_for_the_user() {
    local p
    for p in a b; do
        fresh_scratch
        session "$p" 'as sudo -n true >/dev/null 2>&1 && echo sudo >"$OUT/sudo"; exit 0' || fail "$p: session returned $?"
        [[ ! -e $root/out/sudo ]] || fail "$p: sudo -n true worked as the user"
    done
}

# a session that leaves a background sleep owned by the user
leave_sleeper='uid=$(grep ^uid= "$st" | cut -d= -f2); echo "$uid" >"$OUT/uid"; basename "$st" .state >"$OUT/user"; as sh -c "sleep 60 & echo \$! >\"\$1\"; wait" _ "$SCRATCH/sleeper" & sleep 0.5;'

case_nothing_left_success() {
    local p uid user
    for p in a b; do
        fresh_scratch
        session "$p" "$leave_sleeper"'exit 0' || fail "$p: session returned $?"
        uid=$(cat "$root/out/uid" 2>/dev/null || true)
        user=$(cat "$root/out/user" 2>/dev/null || true)
        nothing_left "$user" "$uid"
    done
}

case_nothing_left_failure() {
    local p uid user rc
    for p in a b; do
        fresh_scratch
        rc=0
        session "$p" "$leave_sleeper"'exit 1' || rc=$?
        assert_eq "$p status" 1 "$rc"
        uid=$(cat "$root/out/uid" 2>/dev/null || true)
        user=$(cat "$root/out/user" 2>/dev/null || true)
        nothing_left "$user" "$uid"
    done
}

case_nothing_left_interrupt() {
    local p uid user pid i rc
    for p in a b; do
        fresh_scratch
        session_exec "$p" "$leave_sleeper"'wait' &
        pid=$!
        for ((i = 0; i < 600; i++)); do
            [[ -s $root/scratch/sleeper ]] && break
            sleep 0.1
        done
        [[ -s $root/scratch/sleeper ]] || fail "$p: the sleeper never started"
        kill -TERM "$pid"
        rc=0
        wait "$pid" || rc=$?
        assert_eq "$p status" 143 "$rc"
        uid=$(cat "$root/out/uid" 2>/dev/null || true)
        user=$(cat "$root/out/user" 2>/dev/null || true)
        nothing_left "$user" "$uid"
        assert_eq "$p checkout mode" 755 "$(stat -c %a "$root/checkout")"
    done
}

case_sigkill_then_reap() {
    local p pid i uid user out
    for p in a b; do
        fresh_scratch
        session_exec "$p" "$leave_sleeper"'wait' &
        pid=$!
        for ((i = 0; i < 600; i++)); do
            [[ -s $root/scratch/sleeper ]] && break
            sleep 0.1
        done
        [[ -s $root/scratch/sleeper ]] || fail "$p: the sleeper never started"
        uid=$(cat "$root/out/uid" 2>/dev/null || true)
        user=$(cat "$root/out/user" 2>/dev/null || true)
        [[ $uid =~ ^[0-9]+$ && $user =~ ^codeo-agy-[0-9a-f]{8}$ ]] || { fail "$p: no user or uid recorded"; continue; }
        # the session's process group: the session and the body; the lock-holder is the session
        kill -KILL "$pid"
        wait "$pid" 2>/dev/null || true
        # the body stays alive (orphaned) holding no lock; it ends with the reap or the kill below
        getent passwd "$user" >/dev/null || fail "$p: the user vanished with the SIGKILL"
        [[ $p == a || $(stat -c %a "$root/checkout") == 750 ]] || fail "$p: the checkout was not closed during the run"
        out=$("$cli" reap)
        assert_eq "$p reap output" "reaped: $user" "$out"
        nothing_left "$user" "$uid"
        assert_eq "$p checkout mode" 755 "$(stat -c %a "$root/checkout")"
    done
}

case_handback_does_not_follow_symlinks() {
    local p victim before after
    victim=$root/outside/victim
    for p in a b; do
        fresh_scratch
        echo precious >"$victim"
        chmod 0640 "$victim"
        # owned by someone else, so a hand-back that followed the link would change the owner
        sudo -n chown 0:0 "$victim"
        before=$(stat -c '%u:%g %a' "$victim")
        VICTIM=$victim session "$p" 'as ln -s "$VICTIM" "$SCRATCH/link"; as sh -c "mkdir \"\$1/d\" && echo x > \"\$1/d/f\" && ln -s \"\$2\" \"\$1/d/link2\" && chmod 0700 \"\$1/d\"" _ "$SCRATCH" "$VICTIM"' ||
            fail "$p: session returned $?: $(cat "$root/out/log")"
        after=$(stat -c '%u:%g %a' "$victim")
        assert_eq "$p victim" "$before" "$after"
        [[ -L $root/scratch/link ]] || fail "$p: the link is gone"
        assert_eq "$p link owner" "$my_uid" "$(stat -c %u "$root/scratch/link")"
        [[ -L $root/scratch/d/link2 ]] || fail "$p: the link inside the subdirectory is gone"
        assert_eq "$p subdirectory link owner" "$my_uid" "$(stat -c %u "$root/scratch/d/link2")"
        rm -rf "$root/scratch" || fail "$p: rm -rf scratch failed"
        [[ ! -e $root/scratch ]] || fail "$p: scratch still there"
        [[ -e $victim ]] || fail "$p: the victim is gone"
        sudo -n rm -f -- "$victim"
    done
}

export SCRATCH_ARG= CHECKOUT=$root/checkout SCRATCH=$root/scratch OUTSIDE=$root/outside SIBLING=$root/sibling SECRET=$root/secret.txt OUT=$root/out

for c in cannot_write scratch_under_a_private_parent stage_copy_readable_and_handed_back scratch_renamed_by_the_user_is_swept token_copied_then_gone secret_unreadable scratch_readable_by_invoking_user profile_a_reads_b_does_not everything_the_uid_owns_is_gone \
    no_sudo_for_the_user nothing_left_success nothing_left_failure nothing_left_interrupt sigkill_then_reap \
    handback_does_not_follow_symlinks sweep_does_not_follow_symlinks; do
    case_desc=$c
    # a background subshell: errexit is dead inside an `if` or `||` context, alive here; close fd 6 so
    # no case, session or orphaned body inherits the host serialization lock
    (set -euo pipefail; "case_$c") 6>&- &
    wait $! || fail "the case itself stopped with status $?"
done

failures=$(wc -l <"$failures_file" | tr -d ' ')
if [[ $failures -gt 0 ]]; then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
