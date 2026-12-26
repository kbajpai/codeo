#!/usr/bin/env bash
# Exercises scripts/review.sh run|manifest --boundary a|b with the boundary library's fake commands
# (tests/fixtures/agy-boundary-shims.sh) and the stub agy: the option's errors, the manifest line, the
# run as the throwaway user, the fallback that names the failed check, the teardown on every ending and
# the brain directories a boundary run leaves alone. No real user is created and no real sudo runs.
#
#   review-boundary.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

scratch=$(mktemp -d)
cleanup() {
    jobs -p | xargs -r kill -KILL 2> /dev/null || true
    rm -rf "$scratch"
}
trap cleanup EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch/xdg"
export HOME="$scratch/home"
export XDG_STATE_HOME="$scratch/state"
export TMPDIR="$scratch/tmp"
mkdir -p "$HOME/.gemini/antigravity-cli" "$TMPDIR"
export CODEO_CROSS_ENGINE=1
echo token > "$HOME/.gemini/antigravity-cli/antigravity-oauth-token"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$plugin_root/scripts/review.sh"
stub_real="$plugin_root/tests/fixtures/agy/stub-agy.sh"
mkdir -p "$scratch/stubbin"
printf '#!/usr/bin/env bash\nexec "%s" "$@"\n' "$stub_real" > "$scratch/stubbin/stub-agy"
chmod +x "$scratch/stubbin/stub-agy"
stub="stub-agy"
# shellcheck source=fixtures/path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"
# shellcheck source=fixtures/agy-boundary-shims.sh
source "$plugin_root/tests/fixtures/agy-boundary-shims.sh"

# A real agy may sit on this machine's PATH; no case may reach it.
mkdir -p "$scratch/stubbin"
PATH="$(path_without "$scratch/realpath" agy)"
export PATH
shims=$scratch/shim
shims_install "$shims"
calls=$shims/calls.log
PATH=$scratch/stubbin:$shims/bin:$PATH
export PATH

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}
# assert_has <label> <needle> <haystack>
assert_has() {
    if [[ $3 != *"$2"* ]]; then
        echo "FAIL: $case_desc — $1: [$3] lacks [$2]"
        failures=$((failures + 1))
    fi
}
# count <pattern> <file>: the number of lines matching, 0 when none.
count() {
    grep -c -- "$1" "$2" || true
}

# new_repo <agy-command>: a scratch repo (readable by others, as a real checkout is) with a config
# naming the command, and one committed file.
new_repo() {
    local dir
    dir=$(mktemp -d -p "$scratch")
    chmod 755 "$dir"
    git -C "$dir" -c init.defaultBranch=main init -q
    mkdir "$dir/.codeo"
    jq -n --arg c "$1" '{schema: 1, repo: {owner: "o", name: "n"}, baseBranch: "main", review: {agy: {command: $c}}}' > "$dir/.codeo/config.json"
    echo "hello" > "$dir/file.txt"
    echo "$dir"
}

# new_agy <mode> [<extra shell line>]: a wrapper that logs how it was started ($agy_log) and runs the
# stub in <mode>. The boundary copies the command into the user's home and starts it under `env -i`,
# so the mode and the stub's own place are written into the wrapper, not inherited.
agy_log=$scratch/agy.log
new_agy() {
    local f
    f=$(mktemp -p "$scratch/stubbin" agy.XXXXXX)
    {
        printf '#!/bin/sh\n{\n    pwd -P\n'
        # shellcheck disable=SC2016 # the wrapper expands these, not this test
        printf '    if [ -e /proc/$$/fd/9 ]; then echo fd9=open; else echo fd9=closed; fi\n'
        # shellcheck disable=SC2016
        printf '    echo "as=${SHIM_AS_USER:-none}"\n    printf '"'"'arg=%%s\\n'"'"' "$@"\n} >> %q\n' "$agy_log"
        printf '%s\n' "${2:-:}"
        # shellcheck disable=SC2016
        printf 'AGY_STUB_MODE=%s exec %q "$@"\n' "$1" "$stub_real"
    } > "$f"
    chmod 755 "$f"
    echo "${f##*/}"
}

# last_call: the last logged call that is not a find: review.sh's own cleanup runs find (remove_tree) after
# boundary_down has removed the user.
last_call() {
    grep -v '^find ' "$calls" | tail -1
}

reset_world() {
    : > "$calls"
    : > "$agy_log"
    rm -f "$shims"/flag.*
    rm -rf "$XDG_STATE_HOME"
    find "$TMPDIR" -mindepth 1 -delete
}

# run_review <repo> <args...>: sets rc, out (stdout) and err (stderr).
run_review() {
    local repo=$1
    shift
    rc=0
    out=$(cd "$repo" && bash "$script" "$@" 2> "$scratch/err") || rc=$?
    err=$(cat "$scratch/err")
}

case_usage() {
    local repo
    reset_world
    repo=$(new_repo "$stub")
    run_review "$repo" run --boundary c qc file.txt
    assert_eq c-exit 2 "$rc"
    assert_eq c-message "codeo: --boundary needs a or b" "$err"
    run_review "$repo" run --boundary
    assert_eq alone-exit 2 "$rc"
    assert_eq alone-message "codeo: --boundary needs a or b" "$err"
    run_review "$repo" manifest --boundary a --boundary b qc file.txt
    assert_eq twice-exit 2 "$rc"
    assert_eq twice-message "codeo: --boundary needs a or b" "$err"
    run_review "$repo" run --boundary "" qc file.txt
    assert_eq empty-exit 2 "$rc"
    run_review "$repo" run qc --boundary a file.txt
    [[ $rc -ne 0 ]] || assert_eq after-point-fails yes no
    [[ $err != *"needs a or b"* ]] || assert_eq after-point-not-parsed yes no
    assert_eq no-user-made 0 "$(count '^useradd' "$calls")"
}

case_manifest_line_and_no_user() {
    local repo plain
    reset_world
    repo=$(new_repo "$stub")
    run_review "$repo" manifest qc file.txt
    plain=$out
    run_review "$repo" manifest --boundary a qc file.txt
    assert_eq exit 0 "$rc"
    assert_eq lines "$plain"$'\n'"review:   agy boundary: profile a (set up at run; copy-only when a check fails)" "$out"
    run_review "$repo" manifest --boundary b qc file.txt
    assert_has profile-b "review:   agy boundary: profile b (set up at run; copy-only when a check fails)" "$out"
    assert_eq no-user 0 "$(count '^useradd' "$calls")"
    assert_eq no-sudo 0 "$(count '^sudo' "$calls")"
}

case_run_as_user() {
    local repo agy plain user
    reset_world
    agy=$(new_agy ok)
    repo=$(new_repo "$agy")
    run_review "$repo" run qc file.txt
    assert_eq plain-exit 0 "$rc"
    plain=$out
    : > "$calls"
    : > "$agy_log"
    run_review "$repo" run --boundary a qc file.txt
    assert_eq exit 0 "$rc"
    assert_eq stdout "$plain" "$out"
    assert_has stderr "review: agy boundary: profile a, as codeo-agy-" "$err"
    user=$(grep -o 'as codeo-agy-[0-9a-f]*' <<< "$err" | head -1)
    user=${user#as }
    assert_has runuser-line "runuser -u $user -- env -i" "$(grep '^runuser .* env -i ' "$calls" | tail -1)"
    assert_has copied-agy "/home/$user/.bin/agy" "$(grep '^runuser .* env -i ' "$calls" | tail -1)"
    assert_has as-user "as=$user" "$(cat "$agy_log")"
    assert_has fd9-closed "fd9=closed" "$(cat "$agy_log")"
    [[ $(cat "$agy_log") != *fd9=open* ]] || assert_eq fd9 closed open
    assert_has argv "arg=--mode" "$(cat "$agy_log")"
    # the user's shell starts in the run's scratch directory, which is under TMPDIR
    assert_has cwd "$(cd "$TMPDIR" && pwd -P)/" "$(head -1 "$agy_log")"
    assert_eq one-user 1 "$(count '^useradd' "$calls")"
    assert_has down "userdel" "$(last_call)"
}

case_profile_b() {
    local repo agy
    reset_world
    agy=$(new_agy ok)
    repo=$(new_repo "$agy")
    run_review "$repo" run --boundary b qc file.txt
    assert_eq exit 0 "$rc"
    assert_has stderr "review: agy boundary: profile b, as codeo-agy-" "$err"
    assert_eq mode-restored 755 "$(stat -c %a "$repo")"
}

case_fallback_names_the_check() {
    local repo agy plain
    reset_world
    agy=$(new_agy ok)
    repo=$(new_repo "$agy")
    run_review "$repo" run qc file.txt
    plain=$out
    : > "$agy_log"
    touch "$shims/flag.sudo"
    run_review "$repo" run --boundary b qc file.txt
    assert_eq exit 0 "$rc"
    assert_eq stdout "$plain" "$out"
    assert_has line "codeo: agy boundary not set up: sudo — passwordless sudo is not available; running copy-only" "$err"
    assert_has ran-as-invoker "as=none" "$(cat "$agy_log")"
    [[ $err != *"review: agy boundary: profile"* ]] || assert_eq no-success-line yes no
    assert_eq no-user 0 "$(count '^useradd' "$calls")"
}

case_fallback_when_the_user_cannot_be_made() {
    local repo agy
    reset_world
    agy=$(new_agy ok)
    repo=$(new_repo "$agy")
    touch "$shims/flag.useradd"
    run_review "$repo" run --boundary a qc file.txt
    assert_eq exit 0 "$rc"
    assert_has line "codeo: agy boundary not set up: user created — " "$err"
    assert_has copy-only "running copy-only" "$err"
    assert_has as-invoker "as=none" "$(cat "$agy_log")"
}

case_cleanup_every_ending() {
    local repo agy mode want pid i
    for mode in ok:0 error:13 timeout:12; do
        reset_world
        agy=$(new_agy "${mode%%:*}")
        want=${mode##*:}
        repo=$(new_repo "$agy")
        run_review "$repo" run --boundary a qc file.txt
        assert_eq "$mode exit" "$want" "$rc"
        assert_eq "$mode userdel-count" 1 "$(count '^userdel' "$calls")"
        assert_has "$mode last-call" "userdel" "$(last_call)"
        assert_eq "$mode scratch-gone" "" "$(find "$TMPDIR" -mindepth 1)"
        assert_eq "$mode no-passwd" "" "$(cat "$shims/passwd")"
    done
    # a SIGTERM to review.sh mid-run
    reset_world
    agy=$(new_agy sleep)
    repo=$(new_repo "$agy")
    (cd "$repo" && exec bash "$script" run --boundary a qc file.txt > /dev/null 2> "$scratch/err") &
    pid=$!
    for ((i = 0; i < 100; i++)); do
        [[ -s $agy_log ]] && break
        sleep 0.1
    done
    kill -TERM "$pid"
    rc=0
    wait "$pid" || rc=$?
    assert_eq term-exit 143 "$rc"
    assert_eq term-userdel-count 1 "$(count '^userdel' "$calls")"
    assert_has term-last-call "userdel" "$(last_call)"
    assert_eq term-scratch-gone "" "$(find "$TMPDIR" -mindepth 1)"
    assert_eq term-no-passwd "" "$(cat "$shims/passwd")"
}

case_no_brain_cleanup() {
    local repo agy brain=$HOME/.gemini/antigravity-cli/brain
    local old=11111111-1111-1111-1111-111111111111 new=22222222-2222-2222-2222-222222222222
    reset_world
    mkdir -p "$brain/$old"
    # a brain directory the run makes in the invoking user's home (a stand-in: a boundary run's agy has its own home)
    agy=$(new_agy ok "mkdir -p '$brain/$new'")
    repo=$(new_repo "$agy")
    run_review "$repo" run qc file.txt
    assert_eq control-removes-new-one "" "$([[ -d $brain/$new ]] && echo present)"
    assert_eq control-keeps-old yes "$([[ -d $brain/$old ]] && echo yes)"
    run_review "$repo" run --boundary a qc file.txt
    assert_eq exit 0 "$rc"
    assert_eq boundary-leaves-new yes "$([[ -d $brain/$new ]] && echo yes)"
    assert_eq boundary-keeps-old yes "$([[ -d $brain/$old ]] && echo yes)"
}

# new_listing_agy <mode>: new_agy plus a record of what agy sees: the number of directories under TMPDIR
# and the files in its working directory.
new_listing_agy() {
    new_agy "$1" "{ echo \"dirs=\$(find '$TMPDIR' -mindepth 1 -maxdepth 1 -type d | wc -l)\"; find . -mindepth 1 -maxdepth 2 | sort | sed 's/^/saw=/'; } >> '$agy_log'"
}

case_boundary_runs_in_a_second_directory() {
    local repo agy log last
    reset_world
    agy=$(new_listing_agy ok)
    repo=$(new_repo "$agy")
    # repoContext adds repo/ and the listing repo-files.txt to the input
    jq '.review.agy.repoContext = true' "$repo/.codeo/config.json" > "$scratch/cfg" && mv "$scratch/cfg" "$repo/.codeo/config.json"
    git -C "$repo" add -A && git -C "$repo" commit -q -m init
    run_review "$repo" run --boundary a qc file.txt
    assert_eq exit 0 "$rc"
    log=$(cat "$agy_log")
    last=$(last_call)
    assert_has as-user "as=codeo-agy-" "$log"
    assert_has two-directories "dirs=2" "$log"
    assert_has copy-of-input "saw=./input/file.txt" "$log"
    assert_has copy-of-listing "saw=./repo-files.txt" "$log"
    assert_has copy-of-repo "saw=./repo/file.txt" "$log"
    assert_has down "userdel" "$last"
    assert_eq both-gone "" "$(find "$TMPDIR" -mindepth 1)"
}

case_fallback_runs_in_the_staging_directory() {
    local repo agy log
    reset_world
    agy=$(new_listing_agy ok)
    repo=$(new_repo "$agy")
    touch "$shims/flag.useradd"
    run_review "$repo" run --boundary b qc file.txt
    assert_eq exit 0 "$rc"
    log=$(cat "$agy_log")
    assert_has as-invoker "as=none" "$log"
    assert_has one-directory "dirs=1" "$log"
    assert_has input-in-staging "saw=./input/file.txt" "$log"
    assert_has names-the-check "codeo: agy boundary not set up: user created — " "$err"
    assert_eq both-gone "" "$(find "$TMPDIR" -mindepth 1)"
    assert_eq mode-untouched 755 "$(stat -c %a "$repo")"
}

# The second directory would lie inside the checkout: a fake mktemp makes the second `mktemp -d` there.
case_tmpdir_inside_the_checkout_falls_back() {
    local repo agy log fake real
    reset_world
    agy=$(new_listing_agy ok)
    repo=$(new_repo "$agy")
    real=$(command -v mktemp)
    fake=$scratch/fakebin
    mkdir -p "$fake"
    printf '%s\n' '#!/bin/bash' \
        'if [[ "$*" == "-d" ]]; then' \
        "    n=\$(cat '$scratch/mktemp.n' 2> /dev/null || echo 0)" \
        "    echo \$((n + 1)) > '$scratch/mktemp.n'" \
        "    [[ \$n -ne 1 ]] || exec '$real' -d -p '$repo'" \
        'fi' \
        "exec '$real' \"\$@\"" > "$fake/mktemp"
    chmod 755 "$fake/mktemp"
    rm -f "$scratch/mktemp.n"
    rc=0
    out=$(cd "$repo" && PATH=$fake:$PATH bash "$script" run --boundary a qc file.txt 2> "$scratch/err") || rc=$?
    err=$(cat "$scratch/err")
    rm -rf "$fake" "$scratch/mktemp.n"
    assert_eq exit 0 "$rc"
    log=$(cat "$agy_log")
    assert_has usage "codeo: agy boundary not set up: usage — " "$err"
    assert_has copy-only "running copy-only" "$err"
    assert_has as-invoker "as=none" "$log"
    assert_eq no-user 0 "$(count '^useradd' "$calls")"
    assert_eq nothing-left-in-the-checkout "" "$(find "$repo" -mindepth 1 -maxdepth 1 -name 'tmp.*')"
    assert_eq tmp-empty "" "$(find "$TMPDIR" -mindepth 1)"
}

# new_victim: a directory the second user could point a link at: a 0400 file and a 0555 subdirectory.
# Sets victim; victim_sum is its modes and names.
new_victim() {
    victim=$(mktemp -d -p "$scratch" victim.XXXXXX)
    echo secret > "$victim/keep"
    chmod 400 "$victim/keep"
    mkdir "$victim/sub"
    chmod 555 "$victim/sub"
    victim_sum=$(cd "$victim" && find . -printf '%p %m\n' | sort)
}

# replace_line <victim>: the extra agy line that renames its working directory away and leaves a symlink
# to the victim at the old path, as the second user can in the sticky temporary directory.
replace_line() {
    printf 'd=$(pwd -P); mv "$d" "%s/moved.$$" && ln -s %q "$d"' "$scratch" "$1"
}

case_cleanup_does_not_follow_a_replaced_directory() {
    local repo agy
    reset_world
    new_victim
    agy=$(new_agy ok "$(replace_line "$victim")")
    repo=$(new_repo "$agy")
    run_review "$repo" run --boundary a qc file.txt
    assert_eq victim-unchanged "$victim_sum" "$(cd "$victim" && find . -printf '%p %m\n' | sort)"
    assert_eq tmp-empty "" "$(find "$TMPDIR" -mindepth 1)"
    assert_eq replaced yes "$(compgen -G "$scratch/moved.*" > /dev/null && echo yes)"
    chmod -R u+rwX "$scratch"/moved.* 2> /dev/null || true
    rm -rf "$scratch"/moved.* "$victim"
}

case_fallback_cleanup_does_not_follow_a_replaced_directory() {
    local repo agy
    reset_world
    new_victim
    agy=$(new_agy ok "$(replace_line "$victim")")
    repo=$(new_repo "$agy")
    touch "$shims/flag.useradd"
    run_review "$repo" run --boundary b qc file.txt
    assert_has fell-back "running copy-only" "$err"
    assert_eq victim-unchanged "$victim_sum" "$(cd "$victim" && find . -printf '%p %m\n' | sort)"
    assert_eq tmp-empty "" "$(find "$TMPDIR" -mindepth 1)"
    assert_eq replaced yes "$(compgen -G "$scratch/moved.*" > /dev/null && echo yes)"
    chmod -R u+rwX "$scratch"/moved.* 2> /dev/null || true
    rm -rf "$scratch"/moved.* "$victim"
}

case_group_is_ended_before_boundary_down() {
    local repo agy pid i first_pkill term_line
    reset_world
    agy=$(mktemp -p "$scratch/stubbin" agy.XXXXXX)
    {
        printf '#!/bin/sh\necho started >> %q\n' "$agy_log"
        printf "trap 'echo agy-terminated >> %q; exit 0' TERM\n" "$calls"
        printf 'while :; do sleep 0.1; done\n'
    } > "$agy"
    chmod 755 "$agy"
    repo=$(new_repo "${agy##*/}")
    (cd "$repo" && exec bash "$script" run --boundary a qc file.txt > /dev/null 2> "$scratch/err") &
    pid=$!
    for ((i = 0; i < 100; i++)); do
        [[ -s $agy_log ]] && break
        sleep 0.1
    done
    kill -TERM "$pid"
    rc=0
    wait "$pid" || rc=$?
    term_line=$(grep -n '^agy-terminated' "$calls" | head -1 | cut -d: -f1)
    first_pkill=$(grep -n '^pkill' "$calls" | head -1 | cut -d: -f1)
    assert_eq agy-terminated-logged yes "$([[ -n $term_line ]] && echo yes)"
    assert_eq terminated-before-pkill yes "$([[ -n $term_line && -n $first_pkill && $term_line -lt $first_pkill ]] && echo yes)"
    assert_has userdel-last "userdel" "$(last_call)"
}

case_require_boundary_usage_and_fail_closed() {
    local repo agy
    reset_world
    agy=$(new_agy ok)
    repo=$(new_repo "$agy")

    # --require-boundary without --boundary exits 2
    run_review "$repo" run --require-boundary qc file.txt
    assert_eq no-profile-exit 2 "$rc"
    assert_has no-profile-msg "--require-boundary requires --boundary" "$err"

    # --require-boundary given twice exits 2
    run_review "$repo" run --boundary b --require-boundary --require-boundary qc file.txt
    assert_eq twice-exit 2 "$rc"

    # manifest names required fail-closed boundary
    run_review "$repo" manifest --boundary b --require-boundary qc file.txt
    assert_eq manifest-exit 0 "$rc"
    assert_has manifest-line "review:   agy boundary: profile b (required; fails closed when a check fails)" "$out"

    # when boundary setup fails, --require-boundary fails closed (exit 13) and never runs agy
    : > "$agy_log"
    touch "$shims/flag.sudo"
    run_review "$repo" run --boundary b --require-boundary qc file.txt
    assert_eq fail-closed-exit 13 "$rc"
    assert_has fail-closed-msg "codeo: agy not run: boundary required — sudo — " "$err"
    assert_eq agy-never-ran "" "$(cat "$agy_log")"
    assert_eq tmp-empty "" "$(find "$TMPDIR" -mindepth 1)"

    # when boundary setup succeeds, --require-boundary runs as the throwaway user
    rm -f "$shims/flag.sudo"
    run_review "$repo" run --boundary b --require-boundary qc file.txt
    assert_eq ok-exit 0 "$rc"
    assert_has ok-boundary "review: agy boundary: profile b, as codeo-agy-" "$err"
    assert_has ok-as-user "as=codeo-agy-" "$(cat "$agy_log")"
}

for c in case_usage case_manifest_line_and_no_user case_run_as_user case_profile_b case_fallback_names_the_check case_fallback_when_the_user_cannot_be_made case_cleanup_every_ending case_no_brain_cleanup case_boundary_runs_in_a_second_directory case_fallback_runs_in_the_staging_directory case_tmpdir_inside_the_checkout_falls_back case_cleanup_does_not_follow_a_replaced_directory case_fallback_cleanup_does_not_follow_a_replaced_directory case_group_is_ended_before_boundary_down case_require_boundary_usage_and_fail_closed; do
    case_desc=$c
    "$c"
done

if [[ $failures -gt 0 ]]; then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
