#!/usr/bin/env bash
# Exercises home-sync.sh against real scratch git repos: "origin" is a scratch repo reached by a local path, the
# clone is a folder named codeo-home, HOME is a scratch directory, and nothing touches the network or real git config.
#
#   home-sync.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

# The developer's own engine selection (the suite may run inside agy) must not reach any case; a case that wants one sets it.
unset CODEO_HOST_MODE CODEO_AGY_PLUGINS_DIR ANTIGRAVITY_AGENT ANTIGRAVITY_CONVERSATION_ID

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=tests/fixtures/path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"

export GIT_AUTHOR_NAME="Sync Test" GIT_AUTHOR_EMAIL="sync-test@example.com"
export GIT_COMMITTER_NAME="Sync Test" GIT_COMMITTER_EMAIL="sync-test@example.com"

scratch_root=$(mktemp -d)
cleanup() { rm -rf "$scratch_root"; }
trap cleanup EXIT
export HOME="$scratch_root/home"
mkdir -p "$HOME"
: >"$scratch_root/gitconfig-global"
mkdir -p "$scratch_root/xdg"
export GIT_CONFIG_GLOBAL="$scratch_root/gitconfig-global" GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch_root/xdg"
# Not in a container unless a case says so.
export CODEO_DOCKERENV="$scratch_root/no-dockerenv" CODEO_CONTAINERENV="$scratch_root/no-containerenv"
unset CODEO_HOME_SYNC CODEO_HOME_SYNC_TIMEOUT CLAUDE_CODE_REMOTE

script_src="$plugin_root/.devcontainer/scripts"

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}

# A template origin, built once: main holds a.txt and .codeo/config.json (tracked, so a pin change can arrive).
template="$scratch_root/template.git"
seed="$scratch_root/seed"
git -c init.defaultBranch=main init -q --bare "$template"
git clone -q "$template" "$seed" 2>/dev/null
git -C "$seed" checkout -q -b main
mkdir -p "$seed/.codeo"
printf 'one\n' >"$seed/a.txt"
printf '{"codename":"codeo","baseBranch":"main","plugin":{"ref":"v1","sha":"aaa"}}\n' >"$seed/.codeo/config.json"
git -C "$seed" add .
git -C "$seed" commit -q -m init
git -C "$seed" push -q origin main

# new_case <name>: a fresh origin, a clone in <case>/codeo-home with the scripts copied in, and a pusher clone.
new_case() {
    case_desc=$1
    cdir="$scratch_root/case-$1"
    mkdir -p "$cdir"
    origin="$cdir/origin.git"
    cp -a "$template" "$origin"
    clone="$cdir/codeo-home"
    git clone -q "$origin" "$clone" 2>/dev/null
    mkdir -p "$clone/.devcontainer/scripts"
    local f
    for f in role container-name home-sync; do cp "$script_src/$f.sh" "$clone/.devcontainer/scripts/$f.sh"; done
    pusher="$cdir/pusher"
    git clone -q "$origin" "$pusher" 2>/dev/null
    ledger="$cdir/ledger"
    : >"$ledger"
    stubs="$cdir/stubs"
    mkdir -p "$stubs"
    tlog="$cdir/timeout.log"
    : >"$tlog"
}
# push_commits <n>: n new commits on origin's main (through the pusher clone).
push_commits() {
    local i
    for ((i = 1; i <= $1; i++)); do
        printf 'x%s\n' "$i" >>"$pusher/a.txt"
        git -C "$pusher" commit -q -am "origin $i"
    done
    git -C "$pusher" push -q origin main
}
# push_pin <ref> <sha>: one origin commit that changes the plugin pin.
push_pin() {
    printf '{"codename":"codeo","baseBranch":"main","plugin":{"ref":"%s","sha":"%s"}}\n' "$1" "$2" >"$pusher/.codeo/config.json"
    git -C "$pusher" commit -q -am "pin $1"
    git -C "$pusher" push -q origin main
}
# plugins_stub [exit]: .devcontainer/scripts/plugins.sh in the clone appends a line to the ledger.
plugins_stub() {
    printf '#!/usr/bin/env bash\necho ran >> "%s"\nexit %s\n' "$ledger" "${1:-0}" >"$clone/.devcontainer/scripts/plugins.sh"
}
link_timeout() { ln -sf "$plugin_root/tests/fixtures/stub-timeout.sh" "$stubs/$1"; }
run_sync() {
    status=0
    out=$(cd "$clone" && bash .devcontainer/scripts/home-sync.sh "$@" 2>"$scratch_root/stderr") || status=$?
}
head_of() { git -C "$clone" rev-parse HEAD; }
snapshot() { printf '%s|%s|%s|%s\n' "$(head_of)" "$(git -C "$clone" rev-parse refs/heads/main)" "$(git -C "$clone" status --porcelain)" "$(git -C "$clone" diff HEAD | cksum)"; }
remote_ref() { git -C "$clone" rev-parse refs/remotes/origin/main; }
ledger_count() { wc -l <"$ledger" | tr -d ' '; }

case_ff_clean_behind() {
    new_case ff_clean_behind
    local old new
    old=$(head_of)
    push_commits 2
    run_sync
    new=$(git -C "$origin" rev-parse main)
    assert_eq stdout "home: fast-forwarded main (${old:0:7} → ${new:0:7})" "$out"
    assert_eq head "$new" "$(head_of)"
    assert_eq status 0 "$status"
}
case_already_current_is_silent() {
    new_case already_current_is_silent
    run_sync
    assert_eq stdout "" "$out"
    assert_eq status 0 "$status"
}
case_dirty_tracked_is_skipped() {
    new_case dirty_tracked_is_skipped
    push_commits 1
    printf 'edited\n' >>"$clone/a.txt"
    local before ref
    before=$(snapshot)
    ref=$(remote_ref)
    run_sync
    assert_eq stdout "home: not synced: uncommitted changes to tracked files" "$out"
    assert_eq snapshot "$before" "$(snapshot)"
    assert_eq "no fetch ran" "$ref" "$(remote_ref)"
    assert_eq status 0 "$status"
}
case_untracked_file_is_not_dirty() {
    new_case untracked_file_is_not_dirty
    printf 'new\n' >"$clone/untracked.txt"
    push_commits 1
    run_sync
    assert_eq head "$(git -C "$origin" rev-parse main)" "$(head_of)"
}
case_ahead_is_skipped() {
    new_case ahead_is_skipped
    git -C "$clone" commit -q --allow-empty -m local
    local before
    before=$(snapshot)
    run_sync
    assert_eq stdout "home: not synced: ahead of origin/main by 1 commit(s)" "$out"
    assert_eq snapshot "$before" "$(snapshot)"
}
case_diverged_is_skipped() {
    new_case diverged_is_skipped
    git -C "$clone" commit -q --allow-empty -m local
    push_commits 1
    local before
    before=$(snapshot)
    run_sync
    assert_eq stdout "home: not synced: diverged from origin/main" "$out"
    assert_eq snapshot "$before" "$(snapshot)"
    assert_eq status 0 "$status"
}
case_offline_unreachable_origin() {
    new_case offline_unreachable_origin
    git -C "$clone" remote set-url origin "$cdir/missing.git"
    run_sync
    assert_eq stdout "home: not synced: could not fetch origin/main" "$out"
    assert_eq status 0 "$status"
}
case_fetch_timeout() {
    new_case fetch_timeout
    link_timeout timeout
    push_commits 1
    local before
    before=$(snapshot)
    PATH="$stubs:$PATH" TIMEOUT_STUB_LOG="$tlog" TIMEOUT_STUB_EXIT=124 CODEO_HOME_SYNC_TIMEOUT=3 run_sync
    assert_eq stdout "home: not synced: origin did not answer within 3s" "$out"
    assert_eq "stub saw 3" "timeout 3 git -C $clone fetch -q origin main" "$(cat "$tlog")"
    assert_eq snapshot "$before" "$(snapshot)"
    assert_eq status 0 "$status"
}
case_default_and_invalid_bound() {
    new_case default_and_invalid_bound
    link_timeout timeout
    local v
    for v in unset abc 0; do
        : >"$tlog"
        if [[ $v == unset ]]; then
            PATH="$stubs:$PATH" TIMEOUT_STUB_LOG="$tlog" run_sync
        else
            PATH="$stubs:$PATH" TIMEOUT_STUB_LOG="$tlog" CODEO_HOME_SYNC_TIMEOUT=$v run_sync
        fi
        assert_eq "bound for $v" "timeout 10 git -C $clone fetch -q origin main" "$(cat "$tlog")"
    done
}
case_bound_leading_zero_falls_back() {
    new_case bound_leading_zero_falls_back
    link_timeout timeout
    local v want
    for v in 08 010 0 5; do
        want=10
        [[ $v != 5 ]] || want=5
        : >"$tlog"
        PATH="$stubs:$PATH" TIMEOUT_STUB_LOG="$tlog" CODEO_HOME_SYNC_TIMEOUT=$v run_sync
        assert_eq "bound for $v" "timeout $want git -C $clone fetch -q origin main" "$(cat "$tlog")"
        assert_eq "status for $v" 0 "$status"
    done
}
case_ff_merge_failure_is_one_notice() {
    new_case ff_merge_failure_is_one_notice
    # origin adds a file the clone already holds untracked: the fast-forward would overwrite it, so git refuses.
    printf 'theirs\n' >"$pusher/new.txt"
    git -C "$pusher" add new.txt
    git -C "$pusher" commit -q -m "add new.txt"
    git -C "$pusher" push -q origin main
    printf 'mine\n' >"$clone/new.txt"
    local before lines
    before=$(head_of)
    run_sync
    lines=$(printf '%s\n' "$out" | wc -l | tr -d ' ')
    assert_eq "one line" 1 "$lines"
    assert_eq "notice text" "home: not synced: local files would be overwritten by origin/main" "$out"
    assert_eq status 0 "$status"
    assert_eq head "$before" "$(head_of)"
    assert_eq "untracked file untouched" "mine" "$(cat "$clone/new.txt")"
}
case_no_timeout_binary() {
    new_case no_timeout_binary
    push_commits 1
    local ref bare
    ref=$(remote_ref)
    bare=$(path_without "$cdir/bare" timeout gtimeout)
    PATH="$bare" run_sync
    assert_eq stdout "home: not synced: neither timeout nor gtimeout is installed (brew install coreutils)" "$out"
    assert_eq "no fetch ran" "$ref" "$(remote_ref)"
    assert_eq status 0 "$status"
}
case_gtimeout_fallback() {
    new_case gtimeout_fallback
    link_timeout gtimeout
    local bare
    bare=$(path_without "$cdir/bare" timeout gtimeout)
    PATH="$stubs:$bare" TIMEOUT_STUB_LOG="$tlog" run_sync
    assert_eq "gtimeout used" "gtimeout 10 git -C $clone fetch -q origin main" "$(cat "$tlog")"
}
case_off_switch() {
    new_case off_switch
    push_commits 1
    local before ref
    before=$(snapshot)
    ref=$(remote_ref)
    CODEO_HOME_SYNC=off run_sync
    assert_eq stdout "" "$out"
    assert_eq snapshot "$before" "$(snapshot)"
    assert_eq "no fetch ran" "$ref" "$(remote_ref)"
    assert_eq status 0 "$status"
}
case_off_base_branch() {
    new_case off_base_branch
    git -C "$clone" checkout -q -b feat/x
    run_sync
    assert_eq stdout "home: not synced: not on main" "$out"
    assert_eq status 0 "$status"
}
case_not_home_is_silent() {
    new_case not_home_is_silent
    push_commits 1
    local dest before
    dest="$cdir/codeo-12"
    cp -a "$clone" "$dest"
    printf 'issue: 12\n' >"$dest/.codeo/active"
    clone=$dest
    before=$(snapshot)
    run_sync
    assert_eq "issue stdout" "" "$out"
    assert_eq "issue unchanged" "$before" "$(snapshot)"
    dest="$cdir/scratch"
    cp -a "$cdir/codeo-home" "$dest"
    clone=$dest
    before=$(snapshot)
    run_sync
    assert_eq "stray stdout" "" "$out"
    assert_eq "stray unchanged" "$before" "$(snapshot)"
    assert_eq status 0 "$status"
}
case_pin_moved_runs_plugins_in_container() {
    new_case pin_moved_runs_plugins_in_container
    : >"$cdir/dockerenv"
    plugins_stub
    push_pin v2 aaa
    CODEO_DOCKERENV="$cdir/dockerenv" run_sync
    assert_eq stdout "home: fast-forwarded main ($(git -C "$clone" rev-parse --short=7 HEAD~1) → $(git -C "$clone" rev-parse --short=7 HEAD))
home: plugin pin moved to v2; plugins.sh ran, restart any open session" "$out"
    assert_eq ledger 1 "$(ledger_count)"
    # A plugin.sha change alone does the same.
    : >"$ledger"
    push_pin v2 bbb
    CODEO_DOCKERENV="$cdir/dockerenv" run_sync
    assert_eq "sha-only ledger" 1 "$(ledger_count)"
    assert_eq "sha-only line" "home: plugin pin moved to v2; plugins.sh ran, restart any open session" "$(tail -n 1 <<<"$out")"
}
case_pin_unchanged_or_no_plugins_flag_or_host() {
    new_case pin_unchanged_or_no_plugins_flag_or_host
    : >"$cdir/dockerenv"
    plugins_stub
    push_commits 1
    CODEO_DOCKERENV="$cdir/dockerenv" run_sync
    assert_eq "unchanged pin" 0 "$(ledger_count)"
    push_pin v2 aaa
    CODEO_DOCKERENV="$cdir/dockerenv" run_sync --no-plugins
    assert_eq "--no-plugins" 0 "$(ledger_count)"
    assert_eq "--no-plugins stdout lines" 1 "$(wc -l <<<"$out" | tr -d ' ')"
    push_pin v3 aaa
    run_sync
    assert_eq "host" 0 "$(ledger_count)"
    assert_eq "host stdout lines" 1 "$(wc -l <<<"$out" | tr -d ' ')"
}
case_plugins_failure_is_one_notice() {
    new_case plugins_failure_is_one_notice
    : >"$cdir/dockerenv"
    plugins_stub 1
    push_pin v2 aaa
    CODEO_DOCKERENV="$cdir/dockerenv" run_sync
    assert_eq last_line "home: plugins.sh did not finish: run bash .devcontainer/scripts/plugins.sh" "$(tail -n 1 <<<"$out")"
    assert_eq status 0 "$status"
}
case_plugins_failure_under_agy_names_the_engine() {
    new_case plugins_failure_agy
    : >"$cdir/dockerenv"
    cp "$script_src/host-mode.sh" "$clone/.devcontainer/scripts/host-mode.sh"
    plugins_stub 1
    push_pin v2 aaa
    CODEO_HOST_MODE=agy CODEO_DOCKERENV="$cdir/dockerenv" run_sync
    assert_eq last_line "home: plugins.sh did not finish: run CODEO_HOST_MODE=agy bash .devcontainer/scripts/plugins.sh" "$(tail -n 1 <<<"$out")"
}
case_usage_error() {
    new_case usage_error
    run_sync --bogus
    assert_eq status 2 "$status"
    assert_eq stdout "" "$out"
}
case_bounded_under_load() {
    new_case bounded_under_load
    link_timeout timeout
    local t0 t1
    t0=$(date +%s)
    PATH="$stubs:$PATH" TIMEOUT_STUB_EXIT=124 CODEO_HOME_SYNC_TIMEOUT=3 run_sync
    t1=$(date +%s)
    assert_eq stdout "home: not synced: origin did not answer within 3s" "$out"
    if ((t1 - t0 >= 20)); then
        echo "FAIL: $case_desc — took $((t1 - t0))s"
        failures=$((failures + 1))
    fi
}

cases=(
    ff_clean_behind already_current_is_silent dirty_tracked_is_skipped untracked_file_is_not_dirty
    ahead_is_skipped diverged_is_skipped offline_unreachable_origin fetch_timeout default_and_invalid_bound bound_leading_zero_falls_back ff_merge_failure_is_one_notice
    no_timeout_binary gtimeout_fallback off_switch off_base_branch not_home_is_silent
    pin_moved_runs_plugins_in_container pin_unchanged_or_no_plugins_flag_or_host
    plugins_failure_is_one_notice plugins_failure_under_agy_names_the_engine usage_error bounded_under_load
)
for c in "${cases[@]}"; do "case_$c"; done

if ((failures > 0)); then
    echo "$failures assertion(s) failed"
    exit 1
fi
echo "all cases passed"
