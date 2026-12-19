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
        "^find $checkout -xdev -uid " "^runuser -u .* touch -- $checkout/" "^runuser -u .* touch -- $HOME/"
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

# fail_case <check> <setup-function> [profile]: <setup> makes the check misbehave; boundary_up
# returns 3 naming exactly that check and leaves nothing behind.
fail_case() {
    local check=$1 setup=$2 profile=${3:-a} rc=0
    new_case
    echo staged >"$scr/staged.txt"
    chmod 0600 "$scr/staged.txt"
    chmod 0700 "$scr"
    "$setup"
    boundary_up "$profile" "$checkout" "$scr" "$cdir/agy" || rc=$?
    assert_eq rc 3 "$rc"
    assert_eq check "$check — " "${boundary_failure:0:$((${#check} + 3))}"
    # a run that falls back to copy-only leaves the scratch directory exactly as it was
    assert_eq "scratch modes after $check" "700 600" "$(stat -c %a "$scr") $(stat -c %a "$scr/staged.txt")"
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
setup_uid_collision() { id -u >"$cdir/shim/next.uid"; }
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
case_fail_uid_collision() {
    fail_case "checkout write refused" setup_uid_collision
    assert_match names-path "$checkout" "$boundary_failure"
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

case_teardown_order() {
    new_case
    boundary_up a "$checkout" "$scr" "$cdir/agy"
    local uid
    uid=$(sed -n 's/^uid=//p' "$boundary_state")
    boundary_down
    local pk rk pg sweep hand ud
    pk=$(line_of '^pkill ')
    rk=$(line_of '^runuser -u codeo-agy-[0-9a-f]+ -- kill -KILL -1$')
    pg=$(line_of '^ps -u '"$uid"' -o stat=$')
    sweep=$(line_of '^find /tmp /var/tmp /dev/shm -xdev -user '"$uid"' -delete')
    hand=$(line_of "^find $scr -user $uid -execdir chown -h -- ")
    ud=$(line_of '^userdel -r -f ')
    [[ $rk -gt 0 && $pk -gt $rk && $pg -gt $pk && $hand -gt $pg && $sweep -gt $hand && $ud -gt $sweep ]] ||
        assert_eq "order" "kill-all < pkill < ps < hand-back < sweep < userdel" "$rk $pk $pg $hand $sweep $ud"
    assert_eq safe-path-for-root-find "2" "$(grep -c '^sudo-env PATH=/usr/sbin:/usr/bin:/sbin:/bin$' "$log")"
    assert_eq no-link-following "" "$(grep -E '^find .*( -L | -H )' "$log" || true)"
    assert_eq last-call-is-userdel "$ud" "$(wc -l <"$log" | tr -d ' ')"
    assert_clean
}

case_survivor_blocks_root_steps() {
    new_case
    boundary_up b "$checkout" "$scr" "$cdir/agy"
    assert_eq mode-while-up 750 "$(stat -c %a "$checkout")"
    touch "$cdir/shim/flag.survivor"
    local rc=0 err
    _b_read_state "$boundary_state"
    err=$(_b_teardown "$_b_user" "$_b_uid" "$_b_home" "$_b_checkout" "$_b_mode" "$_b_profile" "$_b_scratch" "$boundary_state" 2>&1 >/dev/null) || rc=$?
    assert_eq rc-nonzero 1 "$rc"
    assert_match stderr "codeo: agy boundary: processes of codeo-agy-[0-9a-f]+ survive the kill; the next run retries" "$err"
    assert_eq no-hand-back "" "$(grep -E '^find ' "$log" | grep -E ' -user ' || true)"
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
    assert_match sweep '^find /tmp /var/tmp /dev/shm ' "$(grep -E '^find /tmp ' "$log" || true)"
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

case_reap_removes_a_stale_tmp() {
    new_case
    mkdir -p "$state_dir"
    : >"$state_dir/codeo-agy-cccccccc.tmp"
    boundary_reap >/dev/null
    assert_eq tmp-gone "" "$(find "$state_dir" -mindepth 1)"
}

for c in fail_scratch_writable fail_uid_collision short_mode_round_trip token_unified_layout token_only_empty signal_during_boundary_up name_collision reap_removes_a_stale_tmp checks_order fail_sudo fail_tools fail_tools_ps fail_sign_in_token fail_user_created fail_checkout_write_refused \
    fail_home_write_refused fail_checkout_not_writable_by_others fail_sudo_as_the_second_user_refused \
    fail_checkout_read fail_checkout_read_profile_b platform world_writable_in_checkout profile_b_mode \
    teardown_order survivor_blocks_root_steps zombie_does_not_block_teardown handback_failure_is_reported down_idempotent_and_signals reap_stale hostile_names useradd_fails cli_session; do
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
