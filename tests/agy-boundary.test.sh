#!/usr/bin/env bash
# Exercises lib/agy-boundary.sh and scripts/agy-boundary.sh with fake commands (tests/fixtures/
# agy-boundary-shims.sh): the checks and their names, the fallback failures, the teardown order, stale
# runs after SIGKILL, the lock, hostile names and the CLI. No real user is created, no real sudo runs
# and HOME and XDG_STATE_HOME point into a scratch directory. The same lifecycle with a real
# throwaway user is tests/agy-boundary-real.test.sh.
#
#   agy-boundary.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
# The variables the library sets (boundary_*) are not visible to shellcheck here.
# shellcheck disable=SC2154
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"
# Mode assertions below (755 / 750) assume a 022 umask rather than a host's 002 umask.
umask 022

scratch=$(mktemp -d)
cleanup() {
    # a case left a sleeper behind: take it and its children with it
    jobs -p | xargs -r kill -KILL 2>/dev/null || true
    rm -rf "$scratch"
}
trap cleanup EXIT

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cli="$plugin_root/scripts/agy-boundary.sh"
# shellcheck source=../lib/agy-boundary.sh
source "$plugin_root/lib/agy-boundary.sh"
# shellcheck source=fixtures/agy-boundary-shims.sh
source "$plugin_root/tests/fixtures/agy-boundary-shims.sh"

base_path=$PATH
failures_file=$scratch/failures
: >"$failures_file"
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        echo x >>"$failures_file"
    fi
}
# assert_match <label> <regex> <got>
assert_match() {
    if [[ ! $3 =~ $2 ]]; then
        echo "FAIL: $case_desc — $1: [$3] does not match [$2]"
        echo x >>"$failures_file"
    fi
}

# new_case: a world for one case, in this (sub)shell: shims first on the PATH, a scratch HOME with a
# sign-in token, a state directory, a checkout, a scratch directory and a stub agy.
new_case() {
    cdir=$(mktemp -d -p "$scratch")
    shims_install "$cdir/shim"
    export HOME=$cdir/home XDG_STATE_HOME=$cdir/state
    mkdir -p "$HOME/.gemini/antigravity-cli"
    echo token >"$HOME/.gemini/antigravity-cli/antigravity-oauth-token"
    checkout=$cdir/checkout
    scr=$cdir/scr
    mkdir "$checkout" "$scr"
    echo content >"$checkout/file"
    printf '#!/bin/sh\necho agy\n' >"$cdir/agy"
    chmod +x "$cdir/agy"
    log=$cdir/shim/calls.log
    # the two seams: the mount table and /proc/sysvipc are fixtures, so no case walks the real machine
    printf '%s\n' 'overlay / overlay rw,relatime 0 0' 'tmpfs /dev/shm tmpfs rw,nosuid,nodev 0 0' >"$cdir/shim/mounts"
    mkdir "$cdir/shim/sysvipc"
    export _b_mounts_file=$cdir/shim/mounts _b_sysvipc_dir=$cdir/shim/sysvipc
    PATH=$cdir/shim/bin:$base_path
    export PATH
    state_dir=$(boundary_state_dir)
}

# wait_for <file>: up to ten seconds for a case's helper to say it is running.
wait_for() {
    local i
    for ((i = 0; i < 100; i++)); do
        [[ -e $1 ]] && return 0
        sleep 0.1
    done
    return 0
}

# line_of <pattern>: the number of the first calls.log line matching the extended regex, or 0.
line_of() {
    grep -nE -m1 -- "$1" "$log" | cut -d: -f1 || true
}

# assert_clean: no user, home, state file or fd-9 lock remains.
assert_clean() {
    assert_eq "no-user" "" "$(cat "$cdir/shim/passwd")"
    assert_eq "no-home" "" "$(find "$cdir/shim/home" -mindepth 1)"
    assert_eq "no-state" "" "$(find "$state_dir" -mindepth 1 2>/dev/null || true)"
    [[ ! -e /proc/self/fd/9 ]] || assert_eq "fd9-closed" closed open
}

case_token_unified_layout() {
    new_case
    local d=$HOME/.gemini/antigravity-cli rc=0 h
    rm "$d/antigravity-oauth-token"
    echo unified >"$d/antigravity-oauth-token-unified"
    : >"$d/antigravity-oauth-token-unified-session"
    echo other >"$d/settings.json"
    boundary_up a "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq rc 0 "$rc"
    h=$cdir/shim/home/$boundary_user/.gemini/antigravity-cli
    assert_eq unified unified "$(cat "$h/antigravity-oauth-token-unified")"
    [[ -e $h/antigravity-oauth-token-unified-session ]] || assert_eq session-copied yes no
    [[ ! -e $h/settings.json ]] || assert_eq only-tokens-copied yes no
    assert_eq modes 2 "$(grep -c "^install -o .* -m 0600 -- $d/antigravity-oauth-token-unified" "$log" || true)"
    boundary_down
    assert_clean
}

case_token_only_empty() {
    new_case
    local d=$HOME/.gemini/antigravity-cli rc=0
    rm "$d/antigravity-oauth-token"
    : >"$d/antigravity-oauth-token-unified"
    boundary_up a "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq rc 3 "$rc"
    assert_match failure '^sign-in token — ' "$boundary_failure"
    assert_clean
}

case_checks_order() {
    new_case
    local rc=0 u
    boundary_up a "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq rc 0 "$rc"
    assert_match user '^codeo-agy-[0-9a-f]{8}$' "$boundary_user"
    assert_eq agy-copy "$cdir/shim/home/$boundary_user/.bin/agy" "$boundary_agy"
    [[ -x $boundary_agy ]] || assert_eq agy-executable yes no
    [[ -f $cdir/shim/home/$boundary_user/.gemini/antigravity-cli/antigravity-oauth-token ]] || assert_eq token-copied yes no
    assert_eq prefix-head "sudo -n runuser -u $boundary_user" "${boundary_prefix[*]:0:5}"
    local -a order=(
        '^uname -s' '^sudo -n true' '^useradd '
        '^find .* -xdev -user [0-9]+ .* -print -quit$' "^runuser -u .* touch -- $checkout/" "^runuser -u .* touch -- $HOME/"
        "^find $checkout -xdev ! -type l" '^sudo-as-user ' "^runuser -u .* ls -- $checkout"
        "^runuser -u .* touch -- $scr/"
    )
    local prev=0 n p
    for p in "${order[@]}"; do
        n=$(line_of "$p")
        if [[ $n -le $prev ]]; then
            assert_eq "order of $p" "after line $prev" "line $n"
        fi
        prev=$n
    done
    u=$boundary_user
    boundary_down
    assert_match last-call '^userdel -r -f '"$u"'$' "$(tail -n1 "$log")"
    assert_clean
}

# make_stage: a stage directory with one file, in $stage.
make_stage() {
    stage=$cdir/stage
    mkdir "$stage"
    echo staged >"$stage/staged.txt"
    chmod 0600 "$stage/staged.txt"
    chmod 0700 "$stage"
}

# tree_snap <path>...: names, types, modes, owners, link targets and inodes of everything under them.
tree_snap() {
    find "$@" -printf '%p %y %m %u %l %i\n' | sort
}

# fail_case <check> <setup-function> [profile]: <setup> makes the check misbehave; boundary_up
# returns 3 naming exactly that check and leaves nothing behind.
fail_case() {
    local check=$1 setup=$2 profile=${3:-a} rc=0
    new_case
    make_stage
    chmod 0700 "$scr"
    "$setup"
    boundary_up "$profile" "$checkout" "$scr" "$cdir/agy" "$stage" || rc=$?
    assert_eq rc 3 "$rc"
    assert_eq check "$check — " "${boundary_failure:0:$((${#check} + 3))}"
    # a run that falls back to copy-only leaves the scratch directory as it was (empty, same mode) and
    # the stage untouched
    assert_eq "scratch after $check" "700 " "$(stat -c %a "$scr") $(ls -A "$scr")"
    assert_eq "stage after $check" "600 700" "$(stat -c %a "$stage/staged.txt") $(stat -c %a "$stage")"
    assert_clean
}

setup_sudo() { touch "$cdir/shim/flag.sudo"; }
setup_tools() {
    rm -f "$cdir/shim/bin/pkill"
    SHIMS_OMIT=pkill shims_install "$cdir/shim"
    mkdir "$cdir/realbin"
    local f
    for f in /usr/bin/*; do
        [[ ${f##*/} == pkill ]] || ln -s "$f" "$cdir/realbin/${f##*/}"
    done
    PATH=$cdir/shim/bin:$cdir/realbin
}
setup_tools_ps() {
    rm -f "$cdir/shim/bin/ps"
    SHIMS_OMIT="ps" shims_install "$cdir/shim"
    mkdir "$cdir/realbin"
    local f
    for f in /usr/bin/*; do
        [[ ${f##*/} == ps ]] || ln -s "$f" "$cdir/realbin/${f##*/}"
    done
    PATH=$cdir/shim/bin:$cdir/realbin
}
setup_token() { rm "$HOME/.gemini/antigravity-cli/antigravity-oauth-token"; }
setup_useradd() { touch "$cdir/shim/flag.useradd"; }
setup_checkout_write() { chmod 0777 "$checkout"; }
setup_home_write() { chmod 0777 "$HOME"; }
setup_world_writable() { echo x >"$checkout/stray"; chmod 0666 "$checkout/stray"; }
setup_sudo_as_user() { touch "$cdir/shim/flag.sudo-as-user"; }
setup_checkout_read() { chmod 0700 "$checkout"; }
setup_checkout_read_b() { touch "$cdir/shim/flag.ls-readable"; }
setup_scratch_denied() { echo "$scr" >"$cdir/shim/deny.paths"; }
setup_owned() { touch "$cdir/shim/flag.owned"; }
setup_timeout_setup() { touch "$cdir/shim/flag.timeout-setup"; }
setup_platform() { touch "$cdir/shim/flag.platform"; }

case_fail_sudo() { fail_case sudo setup_sudo; }
case_fail_tools() {
    fail_case tools setup_tools
    assert_match tools-detail 'missing: pkill' "$boundary_failure"
}
case_fail_tools_ps() {
    fail_case tools setup_tools_ps
    assert_match tools-detail 'missing: ps' "$boundary_failure"
}
case_fail_sign_in_token() { fail_case "sign-in token" setup_token; }
case_fail_user_created() { fail_case "user created" setup_useradd; }
case_fail_checkout_write_refused() { fail_case "checkout write refused" setup_checkout_write; }
case_fail_home_write_refused() { fail_case "home write refused" setup_home_write; }
case_fail_checkout_not_writable_by_others() { fail_case "checkout not writable by others" setup_world_writable; }
case_fail_sudo_as_the_second_user_refused() { fail_case "sudo as the second user refused" setup_sudo_as_user; }
case_fail_checkout_read() { fail_case "checkout read" setup_checkout_read; }
case_fail_checkout_read_profile_b() {
    fail_case "checkout read" setup_checkout_read_b b
    # the mode the run closed is back
    assert_eq mode-restored 755 "$(stat -c %a "$checkout")"
}
case_fail_scratch_writable() {
    fail_case "scratch writable" setup_scratch_denied
    assert_match names-path "$scr" "$boundary_failure"
}
case_fail_uid_owns_nothing() {
    fail_case "uid owns nothing" setup_owned
    assert_match names-path '^uid owns nothing — /srv/leftover is owned by uid [0-9]+, the second user.s$' "$boundary_failure"
    # nothing is ever deleted on a uid that owned something before the run (Review Focus 6)
    assert_eq no-delete "" "$(grep -E -- ' -delete|^ipcrm ' "$log" || true)"
    assert_match userdel '^userdel -r -f ' "$(grep '^userdel ' "$log")"
}
setup_walk127() { touch "$cdir/shim/flag.walk127"; }
setup_walk_rc2() { touch "$cdir/shim/flag.walk-rc2"; }
setup_walk_sudo_enoent() { touch "$cdir/shim/flag.walk-sudo-enoent"; }
setup_walk_eacces() { touch "$cdir/shim/flag.walk-eacces"; }
case_fail_uid_owns_nothing_walk_error() {
    fail_case "uid owns nothing" setup_walk127
    assert_match not-run '^uid owns nothing — the ownership walk could not run \(exit 127\)$' "$boundary_failure"
    assert_eq no-delete "" "$(grep -E -- ' -delete|^ipcrm ' "$log" || true)"
    fail_case "uid owns nothing" setup_walk_eacces
    assert_match unreadable "^uid owns nothing — the ownership walk could not read find: '/x': Permission denied, so it could not be proved\$" "$boundary_failure"
}
case_fail_uid_owns_nothing_walk_error_more() {
    fail_case "uid owns nothing" setup_walk_rc2
    assert_match rc2 '^uid owns nothing — the ownership walk could not run \(exit 2\)$' "$boundary_failure"
    fail_case "uid owns nothing" setup_walk_sudo_enoent
    assert_match anchored '^uid owns nothing — the ownership walk could not read sudo: x: No such file or directory, so ' "$boundary_failure"
}
case_walk_stderr_removed_on_signal() {
    new_case
    touch "$cdir/shim/flag.walk-block"
    set -m
    bash "$cli" session a --checkout "$checkout" --scratch "$scr" --agy "$cdir/agy" -- true >/dev/null 2>&1 &
    local pid=$! i
    for ((i = 0; i < 100; i++)); do
        grep -q -- ' -print -quit$' "$log" && break
        sleep 0.05
    done
    kill -TERM "$pid"
    wait "$pid" 2>/dev/null || true
    set +m
    assert_eq no-walk-file "" "$(find "$state_dir" -name '*.walk*')"
    assert_clean
}
case_uid_owns_nothing_tolerates_typographic_quotes() {
    new_case
    touch "$cdir/shim/flag.walk-enoent-typographic"
    local rc=0
    boundary_up a "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq rc 0 "$rc"
    assert_match proved '(^|'$'\n'')proved=1($|'$'\n'')' "$(cat "$boundary_state")"
    # the check's find runs in the C locale, inside sudo's env
    assert_eq c-locale 1 "$(grep -c '^sudo-env-locale LC_ALL=C$' "$log")"
    boundary_down
    assert_clean
}
case_uid_owns_nothing_tolerates_vanished_files() {
    new_case
    touch "$cdir/shim/flag.walk-enoent"
    local rc=0
    boundary_up a "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq rc 0 "$rc"
    assert_match proved '(^|'$'\n'')proved=1($|'$'\n'')' "$(cat "$boundary_state")"
    boundary_down
    assert_clean
}
case_reap_unproved_state_never_sweeps() {
    new_case
    (
        boundary_up a "$checkout" "$scr" "$cdir/agy"
        # the run died before (or without) the proof: drop the line
        grep -vx 'proved=1' "$boundary_state" >"$cdir/st" && cat "$cdir/st" >"$boundary_state"
        kill -KILL "$BASHPID"
    ) 2>/dev/null || true
    echo 2345 >"$cdir/shim/next.uid"
    : >"$log"
    boundary_reap >/dev/null 2>&1
    assert_eq no-sweep-no-ipcrm "" "$(grep -E -- ' -delete|^ipcrm ' "$log" || true)"
    assert_match userdel '^userdel -r -f ' "$(grep '^userdel ' "$log")"
    assert_clean
}
case_sweep_exit_one_is_quiet() {
    new_case
    boundary_up a "$checkout" "$scr" "$cdir/agy"
    touch "$cdir/shim/flag.sweepnoise"
    local err
    _b_read_state "$boundary_state"
    err=$(_b_teardown "$_b_user" "$_b_uid" "$_b_home" "$_b_checkout" "$_b_mode" "$_b_profile" "$_b_scratch" "$boundary_state" 2>&1 >/dev/null)
    assert_eq quiet "" "$err"
    boundary_down
    assert_clean
}
case_fail_uid_owns_nothing_timeout() {
    fail_case "uid owns nothing" setup_timeout_setup
    assert_match detail 'could not be proved within 300 s \(stopped after [0-9]+ s\)$' "$boundary_failure"
    assert_eq no-delete "" "$(grep -E -- ' -delete|^ipcrm ' "$log" || true)"
}
case_short_mode_round_trip() {
    new_case
    mkdir "$cdir/d"
    chmod 0700 "$cdir/d"
    _b_teardown codeo-agy-00000000 '' '' "$cdir/d" 70 b '' ''
    assert_eq short-mode 70 "$(stat -c %a "$cdir/d")"
    chmod 0700 "$cdir/d"
}
case_platform() { fail_case platform setup_platform; }

case_world_writable_in_checkout() {
    new_case
    mkdir "$checkout/sub"
    echo x >"$checkout/sub/stray"
    chmod 0666 "$checkout/sub/stray"
    local rc=0
    boundary_up a "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq rc 3 "$rc"
    assert_match failure "^checkout not writable by others — $checkout/sub/stray" "$boundary_failure"
    assert_clean
}

case_profile_b_mode() {
    new_case
    local rc=0 rc2=0 out
    boundary_up b "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq rc 0 "$rc"
    assert_eq mode-while-up 750 "$(stat -c %a "$checkout")"
    assert_match state-mode '(^|'$'\n'')mode=755($|'$'\n'')' "$(cat "$boundary_state")"
    mkdir "$cdir/scr2"
    # a second run on the same checkout, in a subshell so the first run keeps fd 9
    out=$(
        boundary_up b "$checkout" "$cdir/scr2" "$cdir/agy" 2>/dev/null || rc2=$?
        echo "$rc2 $boundary_failure"
    )
    assert_match second-refused '^3 profile b already active — ' "$out"
    assert_eq mode-after-refusal 750 "$(stat -c %a "$checkout")"
    boundary_down
    assert_eq mode-restored 755 "$(stat -c %a "$checkout")"
    assert_clean
}

# write_ipc <uid>: a sysvipc fixture with three objects of each kind; the first two of each are the
# uid's (the second by creator only), the third is somebody else's whose gid happens to be the uid
write_ipc() {
    local u=$1 d=$cdir/shim/sysvipc
    {
        echo '       key      shmid perms                  size  cpid  lpid nattch   uid   gid  cuid  cgid      atime      dtime      ctime                   rss                  swap'
        echo "         0        101   666                  4096     1     1      0  $u  $u  $u  $u          0          0          0                     0                     0"
        echo "         0        102   666                  4096     1     1      0  1000  1000  $u  $u          0          0          0                     0                     0"
        echo "         0        103   666                  4096     1     1      0  1000  $u  1000  $u          0          0          0                     0                     0"
    } >"$d/shm"
    {
        echo '       key      semid perms      nsems   uid   gid  cuid  cgid      otime      ctime'
        echo "         0        201   666          1  $u  $u  $u  $u          0          0"
        echo "         0        202   666          1  1000  1000  $u  $u          0          0"
        echo "         0        203   666          1  1000  $u  1000  $u          0          0"
    } >"$d/sem"
    {
        echo '       key      msqid perms      cbytes       qnum lspid lrpid   uid   gid  cuid  cgid      stime      rtime      ctime'
        echo "         0        301   666           0          0     0     0  $u  $u  $u  $u          0          0          0"
        echo "         0        302   666           0          0     0     0  1000  1000  $u  $u          0          0          0"
        echo "         0        303   666           0          0     0     0  1000  $u  1000  $u          0          0          0"
    } >"$d/msg"
}

case_teardown_sweep_order() {
    new_case
    echo 2345 >"$cdir/shim/next.uid"
    write_ipc 2345
    boundary_up a "$checkout" "$scr" "$cdir/agy"
    local uid
    uid=$(sed -n 's/^uid=//p' "$boundary_state")
    boundary_down
    local pk rk pg sweep hand ipc ud sp
    pk=$(line_of '^pkill ')
    rk=$(line_of '^runuser -u codeo-agy-[0-9a-f]+ -- kill -KILL -1$')
    pg=$(line_of '^ps -u '"$uid"' -o stat=$')
    sweep=$(line_of ' -xdev -depth -user '"$uid"' .* -delete$')
    hand=$(line_of "^find $scr -user $uid -execdir chown -h -- ")
    ipc=$(line_of '^ipcrm ')
    ud=$(line_of '^userdel -r -f ')
    [[ $rk -gt 0 && $pk -gt $rk && $pg -gt $pk && $hand -gt $pg && $sweep -gt $hand && $ipc -gt $sweep && $ud -gt $ipc ]] ||
        assert_eq "order" "kill-all < pkill < ps < hand-back < sweep < ipcrm < userdel" "$rk $pk $pg $hand $sweep $ipc $ud"
    # the expected PATH line is built from a variable: no test file may spell a system directory in a PATH
    local -a dirs=(usr/sbin usr/bin sbin bin)
    sp=$(printf '/%s:' "${dirs[@]}")
    # the set-up scan, the hand-over of the copies, the hand-back and the sweep
    assert_eq safe-path-for-root-find "4" "$(grep -c "^sudo-env PATH=${sp%:}\$" "$log")"
    assert_eq no-link-following "" "$(grep -E '^find .*( -L | -H )' "$log" || true)"
    assert_eq last-call-is-userdel "$ud" "$(wc -l <"$log" | tr -d ' ')"
    assert_clean
}

case_sweep_starting_points() {
    new_case
    local uid home user n
    printf '%s\n' \
        'proc /proc proc rw,nosuid 0 0' \
        'sysfs /sys sysfs rw,nosuid 0 0' \
        'overlay / overlay rw,relatime 0 0' \
        'cgroup2 /sys/fs/cgroup cgroup2 rw 0 0' \
        'tmpfs /sys/fs/cgroup/odd tmpfs rw 0 0' \
        'devpts /dev/pts devpts rw 0 0' \
        'binfmt_misc /proc/sys/fs/binfmt_misc binfmt_misc rw 0 0' \
        'tmpfs /dev/shm tmpfs rw,nosuid,nodev 0 0' \
        'mqueue /dev/mqueue mqueue rw 0 0' \
        'securityfs /sys/kernel/security securityfs rw 0 0' \
        'portal /run/user/1000/doc fuse.portal rw 0 0' \
        'gvfsd-fuse /run/user/1000/gvfs fuse.gvfsd-fuse rw 0 0' \
        'gvfs /run/user/1000/old fuse.gvfs-fuse-daemon rw 0 0' \
        'sshfs /mnt/ssh fuse.sshfs rw 0 0' \
        '/dev/sda1 /mnt/a\040b ext4 rw 0 0' \
        'overlay / overlay rw,relatime 0 0' >"$cdir/shim/mounts"
    boundary_up a "$checkout" "$scr" "$cdir/agy"
    uid=$(sed -n 's/^uid=//p' "$boundary_state")
    user=$boundary_user
    home=$cdir/shim/home/$user
    boundary_down
    local excl="! -path $home ! -path $home/* ! -path /var/mail/$user ! -path /var/spool/mail/$user"
    assert_eq sweep "find / /dev/shm /dev/mqueue /mnt/ssh /mnt/a b -xdev -depth -user $uid $excl -delete" "$(grep -E ' -delete$' "$log" | tr -d '\r')"
    assert_eq setup-scan "find / /dev/shm /dev/mqueue /mnt/ssh /mnt/a b -xdev -user $uid $excl -print -quit" "$(grep -E ' -print -quit$' "$log" | grep -- ' -user ')"
    n=$(grep -cE ' -delete$' "$log")
    assert_eq one-sweep 1 "$n"
}

case_ipc_removed() {
    new_case
    echo 2345 >"$cdir/shim/next.uid"
    write_ipc 2345
    boundary_up a "$checkout" "$scr" "$cdir/agy"
    boundary_down
    assert_eq ipcrm "ipcrm -m 101
ipcrm -m 102
ipcrm -s 201
ipcrm -s 202
ipcrm -q 301
ipcrm -q 302" "$(grep '^ipcrm ' "$log")"
    assert_clean
}

case_sweep_failure_continues() {
    new_case
    boundary_up a "$checkout" "$scr" "$cdir/agy"
    local rc=0 err flag
    for flag in sweepfail timeout-sweep; do
        touch "$cdir/shim/flag.$flag"
        : >"$log"
        _b_read_state "$boundary_state"
        err=$(_b_teardown "$_b_user" "$_b_uid" "$_b_home" "$_b_checkout" "$_b_mode" "$_b_profile" "$_b_scratch" "$boundary_state" 2>&1 >/dev/null) || rc=$?
        assert_eq "$flag rc" 0 "$rc"
        assert_match "$flag message" "^codeo: agy boundary: the sweep of codeo-agy-[0-9a-f]{8}'s files did not finish; files may remain\$" "$err"
        assert_match "$flag userdel" '^userdel -r -f ' "$(tail -n1 "$log")"
        assert_eq "$flag state" "" "$(find "$state_dir" -mindepth 1)"
        assert_eq "$flag user" "" "$(cat "$cdir/shim/passwd")"
        # the same run again, for the other flag
        rm -f "$cdir/shim/flag.$flag"
        boundary_up a "$checkout" "$scr" "$cdir/agy"
    done
    boundary_down
    assert_clean
}

case_survivor_blocks_root_steps() {
    new_case
    boundary_up b "$checkout" "$scr" "$cdir/agy"
    assert_eq mode-while-up 750 "$(stat -c %a "$checkout")"
    touch "$cdir/shim/flag.survivor"
    local rc=0 err n0
    n0=$(wc -l <"$log")
    _b_read_state "$boundary_state"
    err=$(_b_teardown "$_b_user" "$_b_uid" "$_b_home" "$_b_checkout" "$_b_mode" "$_b_profile" "$_b_scratch" "$boundary_state" 2>&1 >/dev/null) || rc=$?
    assert_eq rc-nonzero 1 "$rc"
    assert_match stderr "codeo: agy boundary: processes of codeo-agy-[0-9a-f]+ survive the kill; the next run retries" "$err"
    assert_eq no-hand-back "" "$(tail -n +$((n0 + 1)) "$log" | grep -E '^find ' | grep -E ' -user ' || true)"
    assert_eq no-sweep-no-ipcrm "" "$(tail -n +$((n0 + 1)) "$log" | grep -E -- ' -delete|^ipcrm ' || true)"
    assert_eq no-userdel "" "$(grep -E '^userdel ' "$log" || true)"
    assert_eq no-rm "" "$(grep -E '^rm ' "$log" || true)"
    assert_eq state-kept 1 "$(find "$state_dir" -mindepth 1 | wc -l | tr -d ' ')"
    assert_eq user-kept 1 "$(wc -l <"$cdir/shim/passwd" | tr -d ' ')"
    assert_eq mode-restored 755 "$(stat -c %a "$checkout")"
    # the survivor goes away: the next teardown finishes the job
    rm "$cdir/shim/flag.survivor"
    boundary_down
    assert_match userdel-after '^userdel -r -f ' "$(tail -n1 "$log")"
    assert_clean
}

case_zombie_does_not_block_teardown() {
    new_case
    boundary_up b "$checkout" "$scr" "$cdir/agy"
    touch "$cdir/shim/flag.zombie"
    local rc=0 err
    _b_read_state "$boundary_state"
    err=$(_b_teardown "$_b_user" "$_b_uid" "$_b_home" "$_b_checkout" "$_b_mode" "$_b_profile" "$_b_scratch" "$boundary_state" 2>&1 >/dev/null) || rc=$?
    assert_eq rc 0 "$rc"
    assert_eq stderr "" "$err"
    assert_match hand-back '^find .* -user [0-9]+ -execdir chown' "$(grep -E '^find ' "$log" | grep -E ' -execdir ' || true)"
    assert_match sweep '^find / /dev/shm -xdev -depth -user [0-9]+ .* -delete$' "$(grep -E -- ' -delete$' "$log" || true)"
    assert_match userdel '^userdel -r -f ' "$(tail -n1 "$log")"
    assert_eq mode-restored 755 "$(stat -c %a "$checkout")"
    boundary_down
    assert_clean
}

case_handback_failure_is_reported() {
    new_case
    boundary_up a "$checkout" "$scr" "$cdir/agy"
    touch "$cdir/shim/flag.handback-fails"
    local rc=0 err
    _b_read_state "$boundary_state"
    err=$(_b_teardown "$_b_user" "$_b_uid" "$_b_home" "$_b_checkout" "$_b_mode" "$_b_profile" "$_b_scratch" "$boundary_state" 2>&1 >/dev/null) || rc=$?
    assert_eq rc 0 "$rc"
    assert_match message 'codeo: agy boundary: could not hand back the scratch directory' "$err"
    assert_match userdel-still-runs '^userdel -r -f ' "$(tail -n1 "$log")"
    boundary_down
    assert_clean
}

case_down_idempotent_and_signals() {
    new_case
    boundary_up a "$checkout" "$scr" "$cdir/agy"
    boundary_down >"$cdir/o1" 2>&1
    boundary_down >"$cdir/o2" 2>&1
    assert_eq first-silent "" "$(cat "$cdir/o1")"
    assert_eq second-silent "" "$(cat "$cdir/o2")"
    assert_clean
    # a signal ends a session through the same teardown
    local sig pid
    set -m
    for sig in TERM INT; do
        new_case
        bash "$cli" session a --checkout "$checkout" --scratch "$scr" --agy "$cdir/agy" -- \
            sh -c 'echo up >"$1"; exec sleep 30' _ "$cdir/up" >/dev/null 2>&1 &
        pid=$!
        wait_for "$cdir/up"
        [[ -e $cdir/up ]] || assert_eq "$sig-session-up" yes no
        kill "-$sig" "$pid"
        wait "$pid" 2>/dev/null || true
        assert_match "$sig-last-call" '^userdel -r -f ' "$(tail -n1 "$log")"
        assert_clean
    done
    set +m
}

case_reap_stale() {
    new_case
    local old out rc=0
    # a run killed with SIGKILL leaves its user, home, state and (profile b) a closed checkout
    (
        boundary_up b "$checkout" "$scr" "$cdir/agy"
        kill -KILL "$BASHPID"
    ) 2>/dev/null || true
    old=$(cut -d: -f1 "$cdir/shim/passwd")
    assert_match left-user '^codeo-agy-[0-9a-f]{8}$' "$old"
    assert_eq left-mode 750 "$(stat -c %a "$checkout")"
    boundary_up a "$checkout" "$scr" "$cdir/agy" 2>"$cdir/err" || rc=$?
    assert_eq next-up 0 "$rc"
    assert_match reaped "reaped: $old" "$(cat "$cdir/err")"
    assert_eq old-user-gone 0 "$(grep -c "^$old:" "$cdir/shim/passwd" || true)"
    assert_eq only-new-user "$boundary_user" "$(cut -d: -f1 "$cdir/shim/passwd")"
    assert_eq mode-restored 755 "$(stat -c %a "$checkout")"
    boundary_down
    assert_clean

    # a live run is never reaped; once it is killed, it is
    local c2=$cdir/checkout2 s2=$cdir/scr2
    mkdir "$c2" "$s2"
    (
        boundary_up a "$c2" "$s2" "$cdir/agy"
        echo up >"$cdir/live"
        exec sleep 30
    ) >/dev/null 2>&1 &
    local pid=$!
    wait_for "$cdir/live"
    out=$(boundary_reap)
    assert_eq live-untouched "" "$out"
    assert_eq live-user-stays 1 "$(wc -l <"$cdir/shim/passwd" | tr -d ' ')"
    kill -KILL "$pid"
    wait "$pid" 2>/dev/null || true
    out=$(boundary_reap)
    assert_match killed-reaped '^reaped: codeo-agy-[0-9a-f]{8}$' "$out"
    assert_clean

    # a passwd entry of ours with no state is removed; another comment is not
    local orphan=codeo-agy-deadbeef
    mkdir "$cdir/shim/home/$orphan"
    echo "$orphan:x:2500:2500:codeo-agy-boundary uid=$(id -u):$cdir/shim/home/$orphan:/bin/bash" >>"$cdir/shim/passwd"
    local other=codeo-agy-feedface
    mkdir "$cdir/shim/home/$other"
    echo "$other:x:2502:2502:codeo-agy-boundary uid=$(( $(id -u) + 1 )):$cdir/shim/home/$other:/bin/bash" >>"$cdir/shim/passwd"
    echo "bob:x:2501:2501:someone:$cdir/shim/home/bob:/bin/bash" >>"$cdir/shim/passwd"
    out=$(boundary_reap)
    assert_eq orphan-reaped "reaped: $orphan" "$out"
    assert_eq others-stay "bob codeo-agy-feedface" "$(cut -d: -f1 "$cdir/shim/passwd" | sort | tr '\n' ' ' | sed 's/ $//')"
    assert_eq no-calls-for-the-other-invoker "" "$(grep -E "^(pkill|userdel) .*$other" "$log" || true)"
    assert_eq orphan-home-gone "$other" "$(find "$cdir/shim/home" -mindepth 1 -maxdepth 1 -printf '%f\n' | sort)"
}

case_hostile_names() {
    new_case
    local weird="$cdir/we ird'dir=x" rc=0
    checkout="$weird/check out"
    scr="$weird/scr atch=1"
    mkdir -p "$checkout" "$scr"
    echo x >"$checkout/f"
    boundary_up b "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq weird-rc 0 "$rc"
    assert_eq weird-mode 750 "$(stat -c %a "$checkout")"
    boundary_down
    assert_eq weird-restored 755 "$(stat -c %a "$checkout")"
    assert_clean

    # a state line is data: nothing in it runs
    mkdir -p "$state_dir" "$cdir/work"
    # shellcheck disable=SC2016 # the dollar signs are the point: they must stay text
    {
        echo 'user=codeo-agy-0badc0de'
        echo 'uid=$(touch pwned)'
        echo 'home=$(touch pwned)'
        echo 'checkout=$(touch pwned)'
        echo 'mode=$(touch pwned)'
        echo 'profile=b'
        echo 'scratch=$(touch pwned)'
    } >"$state_dir/codeo-agy-0badc0de.state"
    (cd "$cdir/work" && boundary_reap) >/dev/null 2>&1
    assert_eq no-pwned "" "$(find "$cdir" -name 'pwned*')"
    assert_eq hostile-state-removed "" "$(find "$state_dir" -mindepth 1)"
}

case_useradd_fails() {
    new_case
    local rc=0
    mkdir "$cdir/shim/home/stray-dir-not-ours"
    touch "$cdir/shim/flag.useradd"
    boundary_up a "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq rc 3 "$rc"
    assert_match failure '^user created — useradd failed' "$boundary_failure"
    assert_eq no-user "" "$(cat "$cdir/shim/passwd")"
    assert_eq no-state "" "$(find "$state_dir" -mindepth 1)"
    [[ ! -e /proc/self/fd/9 ]] || assert_eq fd9-closed closed open
}

case_cli_session() {
    new_case
    local out rc=0 state
    out=$(bash "$cli" session a --checkout "$checkout" --scratch "$scr" --agy "$cdir/agy" -- \
        sh -c 'echo "$1"; exit 7' _) || rc=$?
    assert_eq status 7 "$rc"
    assert_match state-path "^$state_dir/codeo-agy-[0-9a-f]{8}\.state\$" "$out"
    assert_eq state-removed "" "$(find "$state_dir" -mindepth 1)"
    assert_eq user-removed "" "$(cat "$cdir/shim/passwd")"

    out=$(bash "$cli" session b --checkout "$checkout" --scratch "$scr" --agy "$cdir/agy" -- \
        sh -c 'bash "$1" exec "$2" -- id -un' _ "$cli") || true
    assert_match exec-user '^codeo-agy-[0-9a-f]{8}$' "$out"
    assert_match exec-through-prefix '^runuser -u codeo-agy-[0-9a-f]{8} -- env -i HOME=.* id -un$' "$(grep '^runuser .* env -i ' "$log" | tail -n1)"
    assert_eq mode-restored 755 "$(stat -c %a "$checkout")"

    out=$(bash "$cli" -h)
    assert_match help-session 'session' "$out"
    assert_match help-exec 'exec' "$out"
    assert_match help-reap 'reap' "$out"

    touch "$cdir/shim/flag.sudo"
    rc=0
    out=$(bash "$cli" session a --checkout "$checkout" --scratch "$scr" --agy "$cdir/agy" -- true 2>&1) || rc=$?
    assert_eq failed-check-status 3 "$rc"
    assert_match failed-check-line '^codeo: agy boundary not set up: sudo — ' "$out"
    rm "$cdir/shim/flag.sudo"
    state=$(bash "$cli" reap)
    assert_eq reap-nothing "" "$state"
}

case_signal_during_boundary_up() {
    new_case
    touch "$cdir/shim/flag.useradd-slow"
    set -m
    bash "$cli" session a --checkout "$checkout" --scratch "$scr" --agy "$cdir/agy" -- true >/dev/null 2>&1 &
    local pid=$! i
    for ((i = 0; i < 100; i++)); do
        grep -q '^useradd ' "$log" && break
        sleep 0.05
    done
    kill -TERM "$pid"
    wait "$pid" 2>/dev/null || true
    set +m
    assert_match last-call '^userdel -r -f ' "$(tail -n1 "$log")"
    assert_clean
}

case_name_collision() {
    new_case
    mkdir -p "$state_dir"
    echo "user=codeo-agy-aaaaaaaa" >"$state_dir/codeo-agy-aaaaaaaa.state"
    # a live run holds its lock; without it the state would be reaped as stale
    exec 7<"$state_dir/codeo-agy-aaaaaaaa.state"
    flock -n 7
    echo 0 >"$cdir/draws"
    _b_random_hex() {
        local n
        n=$(<"$cdir/draws")
        echo $((n + 1)) >"$cdir/draws"
        if [[ $n -eq 0 ]]; then echo aaaaaaaa; else echo bbbbbbbb; fi
    }
    boundary_up a "$checkout" "$scr" "$cdir/agy"
    assert_eq other-name codeo-agy-bbbbbbbb "$boundary_user"
    assert_eq existing-state-untouched "user=codeo-agy-aaaaaaaa" "$(cat "$state_dir/codeo-agy-aaaaaaaa.state")"
    # a user of that name with no state collides too
    boundary_down
    exec 7<&-
    echo 0 >"$cdir/draws"
    echo "codeo-agy-aaaaaaaa:x:2400:2400:x:$cdir/shim/home/x:/bin/bash" >>"$cdir/shim/passwd"
    rm "$state_dir/codeo-agy-aaaaaaaa.state"
    boundary_up a "$checkout" "$scr" "$cdir/agy"
    assert_eq other-name-2 codeo-agy-bbbbbbbb "$boundary_user"
    boundary_down
}

# refuse_case <name> <reason-regex> <scratch>: boundary_up refuses the scratch directory as a usage
# error (2) before it changes anything: no useradd or sudo call, and the directory's mode and owner stay.
refuse_case() {
    local name=$1 frag=$2 target=$3 stg=${4:-} rc=0 before after
    before=$(stat -c '%a %u' -- "$target")
    boundary_up a "$checkout" "$target" "$cdir/agy" $stg || rc=$?
    assert_eq "$name rc" 2 "$rc"
    assert_eq "$name usage" "usage — " "${boundary_failure:0:8}"
    assert_match "$name reason" "$frag" "$boundary_failure"
    after=$(stat -c '%a %u' -- "$target")
    assert_eq "$name directory unchanged" "$before" "$after"
    assert_eq "$name no useradd or sudo" "" "$(grep -E '^(useradd|sudo)' "$log" 2>/dev/null || true)"
    assert_eq "$name no call at all" "" "$(cat "$log")"
    assert_eq "$name no user" "" "$(cat "$cdir/shim/passwd" 2>/dev/null || true)"
}

case_scratch_is_home() {
    new_case
    refuse_case home 'is the home or an ancestor of it' "$HOME"
}

case_scratch_is_ancestor_of_checkout() {
    new_case
    mkdir -p "$cdir/proj/sub"
    checkout=$cdir/proj/sub
    refuse_case ancestor 'is the checkout or an ancestor of it' "$cdir/proj"
}

case_scratch_is_checkout() {
    new_case
    refuse_case checkout 'is the checkout or an ancestor of it' "$checkout"
}

case_scratch_inside_checkout() {
    new_case
    mkdir "$checkout/tmp"
    refuse_case inside 'is inside the checkout' "$checkout/tmp"
}

case_scratch_is_root() {
    new_case
    # an unprivileged invoking user does not own /, so the ownership rule may answer first
    refuse_case root 'owned by the invoking user|must not be /' /
}

case_scratch_not_owned() {
    new_case
    if [[ $(id -u) -eq 0 ]]; then
        echo "skip: scratch_not_owned (running as root)"
        return 0
    fi
    refuse_case not-owned 'must be owned by the invoking user' /usr
}

case_scratch_must_be_empty() {
    new_case
    echo x >"$scr/file"
    refuse_case file 'the scratch directory must be empty' "$scr"
    rm "$scr/file"
    echo x >"$scr/.dot"
    refuse_case dotfile 'the scratch directory must be empty' "$scr"
    assert_eq kept ".dot" "$(ls -A "$scr")"
    rm "$scr/.dot"
    mkdir "$scr/sub"
    refuse_case subdirectory 'the scratch directory must be empty' "$scr"
}

case_scratch_symlink_refused() {
    new_case
    ln -s "$scr" "$cdir/link"
    refuse_case symlink 'a real directory, not a symlink' "$cdir/link"
    refuse_case symlink-slash 'a real directory, not a symlink' "$cdir/link/"
    assert_eq empty "" "$(ls -A "$scr")"
}

case_scratch_holding_the_state_dir_refused() {
    new_case
    mkdir -p "$state_dir"
    echo "user=codeo-agy-aaaaaaaa" >"$state_dir/codeo-agy-aaaaaaaa.state"
    local before
    before=$(tree_snap "$cdir/state")
    : >"$log"
    refuse_case state-parent 'the scratch directory must be empty' "$(dirname "$state_dir")"
    assert_eq state-untouched "$before" "$(tree_snap "$cdir/state")"
}

case_stage_refused() {
    new_case
    local frag='the stage directory must be a real directory'
    refuse_case missing "$frag" "$scr" "$cdir/nope"
    echo x >"$cdir/afile"
    refuse_case file "$frag" "$scr" "$cdir/afile"
    mkdir "$cdir/real"
    ln -s "$cdir/real" "$cdir/slink"
    refuse_case symlink "$frag" "$scr" "$cdir/slink"
    frag='the stage and scratch directories must not contain each other'
    refuse_case equal "$frag" "$scr" "$scr"
    mkdir "$scr/sub"
    refuse_case inside "$frag" "$scr" "$scr/sub"
    rmdir "$scr/sub"
    refuse_case containing "$frag" "$scr" "$cdir"
}

case_stage_copied_without_following_links() {
    new_case
    local rc=0 outside=$cdir/outside
    mkdir -p "$outside/dir" "$cdir/stage/input"
    stage=$cdir/stage
    echo secret >"$outside/secret"
    chmod 0600 "$outside/secret"
    echo inner >"$outside/dir/inner"
    echo a >"$stage/input/a.txt"
    chmod 0600 "$stage/input/a.txt"
    echo h >"$stage/.hidden"
    ln -s "$outside/secret" "$stage/link-file"
    ln -s "$outside/dir" "$stage/link-dir"
    ln "$stage/input/a.txt" "$stage/hard.txt"
    local snap_out snap_stage
    snap_out=$(tree_snap "$outside")
    snap_stage=$(tree_snap "$stage")
    boundary_up a "$checkout" "$scr" "$cdir/agy" "$stage" || rc=$?
    assert_eq rc 0 "$rc"
    assert_eq names ".hidden
hard.txt
input
link-dir
link-file" "$(LC_ALL=C ls -A "$scr")"
    [[ -L $scr/link-file && -L $scr/link-dir ]] || assert_eq links-stay-links yes no
    assert_eq link-target "$outside/secret" "$(readlink "$scr/link-file")"
    assert_eq link-dir-target "$outside/dir" "$(readlink "$scr/link-dir")"
    [[ -f $scr/hard.txt && ! -L $scr/hard.txt ]] || assert_eq hard-link-is-a-file yes no
    assert_eq copied-content a "$(cat "$scr/input/a.txt")"
    assert_eq hidden h "$(cat "$scr/.hidden")"
    assert_eq copy-owner-only 600 "$(stat -c %a "$scr/input/a.txt")"
    assert_eq copy-dir-owner-only 700 "$(stat -c %a "$scr/input")"
    assert_eq scratch-owner-only 700 "$(stat -c %a "$scr")"
    assert_eq outside-untouched "$snap_out" "$(tree_snap "$outside")"
    assert_eq stage-untouched "$snap_stage" "$(tree_snap "$stage")"
    assert_eq secret-mode 600 "$(stat -c %a "$outside/secret")"
    # the hand-over names the scratch directory and what is in it, nothing else
    assert_eq handover-outside "" "$(grep '^chown ' "$log" | tr ' ' '\n' | grep '^/' | grep -v "^$scr" || true)"
    assert_match handover-top "(^|"$'\n'")$scr($|"$'\n'")" "$(cat "$cdir/shim/owned.list")"
    assert_eq no-chown-on-stage "" "$(grep -F -- "$stage" "$log" | grep -E '^(chown|chmod)' || true)"
    assert_eq no-chmod-r "" "$(grep -E '^find .*(-L|-H) ' "$log" || true)"
    boundary_down
    assert_clean
}

case_failed_setup_empties_the_scratch_directory() {
    new_case
    make_stage
    mkdir "$stage/d"
    echo y >"$stage/d/y"
    echo "$scr" >"$cdir/shim/deny.paths"
    local rc=0 snap
    snap=$(tree_snap "$stage")
    boundary_up a "$checkout" "$scr" "$cdir/agy" "$stage" || rc=$?
    assert_eq rc 3 "$rc"
    assert_match check '^scratch writable — ' "$boundary_failure"
    assert_eq emptied "" "$(ls -A "$scr")"
    assert_eq stage-unchanged "$snap" "$(tree_snap "$stage")"
    assert_match emptied-by-find "^find $scr -mindepth 1 -delete\$" "$(grep -F -- "find $scr -mindepth 1 -delete" "$log")"
    assert_clean
}

case_failed_setup_empties_a_stage_with_a_readonly_directory() {
    new_case
    make_stage
    local outside=$cdir/outside-ro rc=0 snap snap_out
    mkdir "$stage/ro" "$outside"
    echo inner >"$stage/ro/inner.txt"
    echo keep >"$outside/keep.txt"
    chmod 0400 "$outside/keep.txt"
    ln -s "$outside" "$stage/link-out"
    chmod 0555 "$stage/ro"
    echo "$scr" >"$cdir/shim/deny.paths"
    snap=$(tree_snap "$stage")
    snap_out=$(tree_snap "$outside")
    boundary_up a "$checkout" "$scr" "$cdir/agy" "$stage" || rc=$?
    assert_eq rc 3 "$rc"
    assert_match check '^scratch writable — ' "$boundary_failure"
    assert_match check-names-the-probe 'cannot create and list a file' "$boundary_failure"
    assert_eq emptied "" "$(ls -A "$scr")"
    assert_eq not-emptied-note "" "$(grep -F 'was not emptied' <<<"$boundary_failure" || true)"
    assert_eq stage-unchanged "$snap" "$(tree_snap "$stage")"
    assert_eq ro-mode 555 "$(stat -c %a "$stage/ro")"
    assert_eq outside-unchanged "$snap_out" "$(tree_snap "$outside")"
    assert_eq outside-mode 400 "$(stat -c %a "$outside/keep.txt")"
    assert_eq outside-content keep "$(cat "$outside/keep.txt")"
    chmod 0755 "$stage/ro"
    assert_clean
}

case_scratch_name_prefix_is_not_ancestor() {
    # a sibling whose name is a prefix of the checkout's name is not an ancestor of it
    new_case
    local rc=0
    mkdir "$cdir/checkoutx" "$cdir/check"
    boundary_up a "$cdir/checkoutx" "$cdir/check" "$cdir/agy" || rc=$?
    assert_eq prefix-rc 0 "$rc"
    boundary_down
    assert_clean
}

case_scratch_under_home_is_accepted() {
    new_case
    local rc=0
    mkdir -p "$HOME/tmp/x"
    boundary_up a "$checkout" "$HOME/tmp/x" "$cdir/agy" || rc=$?
    # the new rules pass; a later check may still fail, but never as a usage error
    assert_eq "under-home not usage" 1 "$([[ $rc -ne 2 ]] && echo 1 || echo 0)"
    if [[ $rc -eq 0 ]]; then boundary_down; fi
}

case_reap_removes_a_stale_tmp() {
    new_case
    mkdir -p "$state_dir"
    : >"$state_dir/codeo-agy-cccccccc.tmp"
    boundary_reap >/dev/null
    assert_eq tmp-gone "" "$(find "$state_dir" -mindepth 1)"
}

case_teardown_ignores_a_rewritten_state_file() {
    new_case
    local other=$cdir/other
    mkdir "$other"
    chmod 0755 "$other"
    boundary_up b "$checkout" "$scr" "$cdir/agy"
    # the second user owns the state directory in the worst case: it rewrites the file
    printf '%s\n' "user=$boundary_user" "profile=b" "checkout=$other" "mode=777" >"$boundary_state"
    boundary_down
    assert_eq other-untouched 755 "$(stat -c %a "$other")"
    assert_eq checkout-restored 755 "$(stat -c %a "$checkout")"
    assert_match userdel '^userdel -r -f ' "$(grep '^userdel ' "$log")"
    assert_clean
}

case_teardown_without_a_state_file() {
    new_case
    echo 2345 >"$cdir/shim/next.uid"
    boundary_up a "$checkout" "$scr" "$cdir/agy"
    rm -f -- "$boundary_state"
    boundary_down
    assert_match killed '^pkill ' "$(grep '^pkill ' "$log" | head -1)"
    assert_match swept ' -xdev -depth -user 2345 .* -delete$' "$(grep -E -- ' -delete$' "$log" | tail -1)"
    assert_match userdel '^userdel -r -f ' "$(grep '^userdel ' "$log")"
    assert_clean
}

case_profile_b_mode_restored_on_early_return() {
    new_case
    local bad
    # 4242 with the state's uid kept: the mismatch branch; 0 and x with the uid line stripped from the
    # state (so nothing disagrees and the uid itself is judged): the unusable-uid branch
    for bad in 4242 0 x; do
        (
            boundary_up b "$checkout" "$scr" "$cdir/agy"
            kill -KILL "$BASHPID"
        ) 2>/dev/null || true
        assert_eq closed 750 "$(stat -c %a "$checkout")"
        # the passwd entry's uid is no longer the one the state names, then an unusable one
        sed -i -E "s/^([^:]+:[^:]*:)[0-9]+:/\1$bad:/" "$cdir/shim/passwd"
        if [[ $bad != 4242 ]]; then
            sed -i '/^uid=/d' "$state_dir"/*.state
            assert_eq "state-has-no-uid-$bad" 0 "$(grep -c '^uid=' "$state_dir"/*.state || true)"
        fi
        : >"$log"
        boundary_reap >/dev/null 2>&1
        assert_eq "mode-restored-$bad" 755 "$(stat -c %a "$checkout")"
        assert_eq "user-left-alone-$bad" 0 "$(grep -c '^userdel ' "$log" || true)"
        assert_eq "no-kill-$bad" 0 "$(grep -c '^pkill ' "$log" || true)"
        : >"$cdir/shim/passwd"
        rm -f "$state_dir"/*
    done
}

case_teardown_skips_symlink_at_scratch_path() {
    new_case
    local victim="$cdir/victim" rc=0
    mkdir "$victim"
    boundary_up a "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq up-rc 0 "$rc"
    rmdir "$scr"
    ln -s "$victim" "$scr"
    : >"$log"
    boundary_down
    assert_eq no-handback-on-symlink 0 "$(grep -c -- "-execdir chown" "$log" || true)"
}

case_fail_checkout_world_writable_find_error() {
    new_case
    local rc=0 wwbin="$cdir/wwbin" real_find
    mkdir -p "$wwbin"
    real_find=$(command -v find)
    cat >"$wwbin/find" <<EOF
#!/usr/bin/env bash
if [[ "\$*" == *"-perm -0002"* ]]; then exit 1; fi
exec "$real_find" "\$@"
EOF
    chmod +x "$wwbin/find"
    PATH="$wwbin:$PATH" boundary_up a "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq rc 3 "$rc"
    assert_match failure '^checkout not writable by others — the scan of .* could not finish \(exit 1\)$' "$boundary_failure"
    assert_clean
}

case_snap_agy_refused() {
    new_case
    local rc=0
    mkdir -p "$cdir/fake-usr-bin" "$cdir/fake-snap-bin"
    printf '#!/bin/sh\nexit 0\n' >"$cdir/fake-usr-bin/snap"
    chmod +x "$cdir/fake-usr-bin/snap"
    ln -s "$cdir/fake-usr-bin/snap" "$cdir/fake-snap-bin/antigravity-cli"
    ln -s antigravity-cli "$cdir/fake-snap-bin/agy"
    boundary_up a "$checkout" "$scr" "$cdir/fake-snap-bin/agy" || rc=$?
    assert_eq rc 3 "$rc"
    assert_match failure '^tools — snap-installed agy .*install the standalone CLI' "$boundary_failure"
    assert_clean
}

case_token_keyring_hint() {
    new_case
    local rc=0
    rm -f "$HOME/.gemini/antigravity-cli/antigravity-oauth-token"
    boundary_up a "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq rc 3 "$rc"
    assert_match failure '^sign-in token — .*DBUS_SESSION_BUS_ADDRESS=unix:path=/dev/null agy login' "$boundary_failure"
    assert_clean
}

case_backend_invalid_value() {
    new_case
    local rc=0
    CODEO_BOUNDARY_BACKEND=bogus boundary_up a "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq rc 2 "$rc"
    assert_match failure '^usage — CODEO_BOUNDARY_BACKEND must be auto, bwrap, or os-user' "$boundary_failure"
}

case_backend_bwrap_unavailable() {
    new_case
    local rc=0
    CODEO_BOUNDARY_BACKEND=bwrap boundary_up b "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq rc 3 "$rc"
    assert_match failure '^bwrap — unprivileged bwrap is not available' "$boundary_failure"
}

case_backend_bwrap_shimmed_a_and_b() {
    new_case
    touch "$cdir/shim/flag.bwrap" "$cdir/shim/flag.sudo"
    make_stage
    local rc=0
    boundary_up a "$checkout" "$scr" "$cdir/agy" "$stage" || rc=$?
    assert_eq a-rc 0 "$rc"
    assert_match a-user '^codeo-agy-bwrap-[0-9a-f]{8}$' "$boundary_user"
    assert_eq a-agy "/opt/codeo-agy/agy" "$boundary_agy"
    assert_eq a-no-sudo 0 "$(grep -c '^sudo ' "$log" || true)"
    assert_eq a-stage-copied staged "$(cat "$scr/staged.txt")"
    local bhome="$state_dir/$boundary_user.home"
    [[ -f "$bhome/.gemini/antigravity-cli/antigravity-oauth-token" ]] || assert_eq a-token yes no
    boundary_down
    [[ ! -e "$bhome" && ! -e "$state_dir/$boundary_user.state" ]] || assert_eq a-cleaned yes no

    # Profile b with zero sudo and reap of a stale bwrap state + home.
    rm -rf "$scr" && mkdir "$scr"
    : >"$log"
    rc=0
    boundary_up b "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq b-rc 0 "$rc"
    assert_match b-user '^codeo-agy-bwrap-[0-9a-f]{8}$' "$boundary_user"
    assert_eq b-no-sudo 0 "$(grep -c '^sudo ' "$log" || true)"
    # Simulate SIGKILL: drop the fd 9 lock without calling boundary_down, then reap.
    local stale_user=$boundary_user stale_home="$state_dir/$boundary_user.home"
    exec 9>&-
    local reaped
    reaped=$(boundary_reap)
    assert_eq reaped "reaped: $stale_user" "$reaped"
    [[ ! -e "$stale_home" && ! -e "$state_dir/$stale_user.state" ]] || assert_eq b-reaped yes no
    # Verify CODEO_BOUNDARY_BACKEND=os-user forces os-user even when bwrap is available.
    rm -rf "$scr" && mkdir "$scr"
    : >"$log"
    rm -f "$cdir/shim/flag.sudo"
    rc=0
    CODEO_BOUNDARY_BACKEND=os-user boundary_up a "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq osuser-rc 0 "$rc"
    assert_match osuser-name '^codeo-agy-[0-9a-f]{8}$' "$boundary_user"
    assert_eq osuser-used-sudo 1 "$(grep -c '^sudo -n true$' "$log" || true)"
    boundary_down
}

for c in snap_agy_refused token_keyring_hint backend_invalid_value backend_bwrap_unavailable backend_bwrap_shimmed_a_and_b teardown_skips_symlink_at_scratch_path fail_checkout_world_writable_find_error teardown_ignores_a_rewritten_state_file teardown_without_a_state_file profile_b_mode_restored_on_early_return scratch_must_be_empty scratch_symlink_refused scratch_holding_the_state_dir_refused stage_refused stage_copied_without_following_links failed_setup_empties_the_scratch_directory failed_setup_empties_a_stage_with_a_readonly_directory scratch_is_home scratch_is_ancestor_of_checkout scratch_is_checkout scratch_inside_checkout scratch_is_root scratch_not_owned scratch_name_prefix_is_not_ancestor scratch_under_home_is_accepted fail_scratch_writable fail_uid_owns_nothing fail_uid_owns_nothing_timeout fail_uid_owns_nothing_walk_error fail_uid_owns_nothing_walk_error_more walk_stderr_removed_on_signal uid_owns_nothing_tolerates_vanished_files uid_owns_nothing_tolerates_typographic_quotes reap_unproved_state_never_sweeps sweep_exit_one_is_quiet sweep_starting_points ipc_removed sweep_failure_continues short_mode_round_trip token_unified_layout token_only_empty signal_during_boundary_up name_collision reap_removes_a_stale_tmp checks_order fail_sudo fail_tools fail_tools_ps fail_sign_in_token fail_user_created fail_checkout_write_refused \
    fail_home_write_refused fail_checkout_not_writable_by_others fail_sudo_as_the_second_user_refused \
    fail_checkout_read fail_checkout_read_profile_b platform world_writable_in_checkout profile_b_mode \
    teardown_sweep_order survivor_blocks_root_steps zombie_does_not_block_teardown handback_failure_is_reported down_idempotent_and_signals reap_stale hostile_names useradd_fails cli_session; do
    case_desc=$c
    (set -euo pipefail; "case_$c") || {
        echo "FAIL: $c — the case itself stopped with status $?"
        echo x >>"$failures_file"
    }
done

failures=$(wc -l <"$failures_file" | tr -d ' ')
if [[ $failures -gt 0 ]]; then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
