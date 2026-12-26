#!/usr/bin/env bash
# Guards .devcontainer/codeo, the host command, for the rm command: removing an issue's container, sandbox and tracker files.
# Split out of tests/codeo-command.test.sh (issue #409); the stubbed host, the helpers and the tool mirror live in
# tests/fixtures/codeo-command-lib.sh. Each case is a function named in the final cases=( ... ) array.
#
#   bash tests/codeo-command-rm.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

# shellcheck source=fixtures/codeo-command-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/fixtures/codeo-command-lib.sh"

t_rm_listing_down_nothing_found() {
    detect_down_setup "$current"
    cm_run rm 5
    expect_could_not_ask
    expect_no_script
    expect_nothing_removed
    cm_setup "$current-2"
    list_stubs
    sbx_down_stub
    printf 'codeo-4\n' >"$cm_dir/docker_out"
    cm_run open 5
    [[ "$cm_status" -eq 1 ]] || fail "open: exit $cm_status"
    grep -q 'could not ask docker or sbx' <<<"$cm_err" || fail "open: stderr: $cm_err"
    expect_no_script
}

t_rm_refusal_stops_started_container() {
    cm_setup "$current"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5
    expect_refused abc1234
    grep -q '^docker stop codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "no docker stop: $(tr '\n' '|' <"$cm_dir/calls")"
    cm_setup "$current-2"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/fetch_fail"
    cm_run rm 5
    grep -q '^docker stop codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "cannot-check: no docker stop"
    cm_setup "$current-3"
    rm_stubs
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5
    ! grep -q '^docker stop' "$cm_dir/calls" || fail "stopped a container that was running"
}

t_rm_container_not_found() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/gone" "$cm_dir/start_fail"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 1 && "$cm_err" == "codeo: no container codeo-alice-2bd806c9-5 found"* ]] || fail "$cm_status $cm_err"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "not one line: $cm_err"
    ! grep -q "^docker rm" "$cm_dir/calls" || fail "removed something"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/start_fail"
    echo exited >"$cm_dir/dstate"
    cm_run rm 5 --container
    grep -q "unsaved work" <<<"$cm_err" || fail "existing container that will not start: $cm_err"
}

t_rm_ignores_another_owners_legacy_named_container() {
    cm_setup "$current"
    rm_stubs
    printf 'codeo-12\n' >"$cm_dir/psnames"
    echo bob >"$cm_dir/owner"
    cm_run rm 12 --container
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    ! grep -q 'belongs to' <<<"$cm_err" || fail "refused on the legacy container's owner: $cm_err"
    grep -q 'no container codeo-alice-2bd806c9-12 found' <<<"$cm_err" || fail "stderr: $cm_err"
    ! grep -qE '^docker (rm|rmi) .*codeo-12( |$)' "$cm_dir/calls" || fail "removed codeo-12: $(tr '\n' '|' <"$cm_dir/calls")"
    ! grep -q '^docker start codeo-12\|^docker stop\|^docker exec' "$cm_dir/calls" || fail "touched codeo-12: $(tr '\n' '|' <"$cm_dir/calls")"
}

t_rm_unlisted_state_not_stopped_by_us() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/ps_fail" "$cm_dir/fetch_fail"
    cm_run rm 5 --container
    grep -q "^docker start codeo-alice-2bd806c9-5" "$cm_dir/calls" || fail "did not try to start"
    ! grep -q "^docker stop" "$cm_dir/calls" || fail "stopped a container that may have been running: $(tr '\n' '|' <"$cm_dir/calls")"
}

# t_rm_one_listing_fails_needs_a_kind: with one listing down the other cannot prove the number free, so rm asks for a kind.
t_rm_one_listing_fails_needs_a_kind() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/ps_fail"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "docker down: exit $cm_status, err: $cm_err"
    grep -qE -- '--container|--sandbox' <<<"$cm_err" || fail "docker down: no kind named: $cm_err"
    expect_no_script
    ! grep -q '^docker rm' "$cm_dir/calls" || fail "docker down: removed something"
    cm_setup "$current-2"
    rm_stubs
    sbx_down_stub
    cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "sbx down: exit $cm_status, err: $cm_err"
    grep -qE -- '--container|--sandbox' <<<"$cm_err" || fail "sbx down: no kind named: $cm_err"
    expect_no_script
    ! grep -q '^docker rm' "$cm_dir/calls" || fail "sbx down: removed something"
}

t_rm_sandbox() {
    cm_setup "$current"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh end 5 pwd=$cm_home"
    cm_setup "$current-2"
    echo 3 >"$cm_dir/status"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 3 ]] || fail "exit $cm_status, want 3"
    expect_call "codeo-sandbox.sh end 5 pwd=$cm_home"
    grep -qxF "codeo: codeo rm 5 --force removes it anyway; commits on its branches are kept in $cm_home/codeo-alice-2bd806c9-5; uncommitted work, stashes and commits only on a detached HEAD are not" <<<"$cm_err" || fail "no --force hint: $cm_err"
    ! grep -qF 'sbx rm --force' <<<"$cm_err" || fail "names sbx rm --force without --force: $cm_err"
    cm_setup "$current-3"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status"
    ! grep -q 'to remove it anyway' <<<"$cm_err" || fail "hint on success: $cm_err"
    ! grep -q 'removes it anyway' <<<"$cm_err" || fail "hint on success: $cm_err"
}

t_rm_sandbox_hints() {
    local last want n
    cm_setup "$current"
    echo 1 >"$cm_dir/status"
    printf 'NAME AGENT STATUS\ncodeo-alice-2bd806c9-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run rm 5 --sandbox --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    last=$(tail -n 1 "$cm_dir/err")
    want='codeo: to remove it anyway, discarding whatever it holds: sbx rm --force codeo-alice-2bd806c9-5'
    [[ "$last" == "$want" ]] || fail "last stderr line '$last', want '$want'"
    cm_setup "$current-2"
    echo 1 >"$cm_dir/status"
    printf 'could not read it\nto remove it anyway run: sbx rm --force codeo-alice-2bd806c9-5\n' >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    n=$(grep -c 'sbx rm --force codeo-alice-2bd806c9-5' "$cm_dir/err" || true)
    [[ "$n" -eq 1 ]] || fail "sbx rm --force line count $n, want 1: $cm_err"
    grep -qxF 'to remove it anyway run: sbx rm --force codeo-alice-2bd806c9-5' <<<"$cm_err" || fail "script's own line lost: $cm_err"
    grep -qxF 'could not read it' <<<"$cm_err" || fail "script's stderr not replayed: $cm_err"
    cm_setup "$current-4"
    echo 1 >"$cm_dir/status"
    printf 'NAME AGENT STATUS\ncodeo-alice-2bd806c9-1 claude running\n' >"$cm_dir/sbx_out"
    printf 'to remove it anyway run: sbx rm --force codeo-alice-2bd806c9-15\n' >"$cm_dir/stderr_text"
    cm_run rm 1 --sandbox --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    last=$(tail -n 1 "$cm_dir/err")
    want='codeo: to remove it anyway, discarding whatever it holds: sbx rm --force codeo-alice-2bd806c9-1'
    [[ "$last" == "$want" ]] || fail "codeo-15 in stderr suppressed the hint for 1: '$last'"
    [[ -z "$(ls -A "$cm_dir/h" "$cm_home" | grep '^\.rm-err' || true)" ]] || fail "temp file left behind"
    cm_setup "$current-3"
    echo 1 >"$cm_dir/status"
    printf 'could not read it\n' >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -qxF 'could not read it' <<<"$cm_err" || fail "script's stderr not replayed: $cm_err"
    grep -qxF "codeo: codeo rm 5 --force removes it anyway; commits on its branches are kept in $cm_home/codeo-alice-2bd806c9-5; uncommitted work, stashes and commits only on a detached HEAD are not" <<<"$cm_err" || fail "hint wrong: $cm_err"
    cm_setup "$current-5"
    echo 1 >"$cm_dir/status"
    printf 'codeo-sandbox: could not start it; nothing removed, with or without --force\nto remove it anyway run: sbx rm --force codeo-5\n' >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    ! grep -qF -- '--force removes it anyway' <<<"$cm_err" || fail "false codeo hint printed: $cm_err"
    n=$(grep -c 'sbx rm --force codeo-5' <<<"$cm_err" || true)
    [[ "$n" -eq 1 ]] || fail "sbx rm --force line count $n, want 1: $cm_err"
    grep -qxF 'to remove it anyway run: sbx rm --force codeo-5' <<<"$cm_err" || fail "script's own line lost: $cm_err"
}

# After a failed end --force, a sandbox that sbx ls no longer lists has nothing left to remove: no hint.
t_rm_sandbox_force_gone() {
    local text want
    want='codeo: to remove it anyway, discarding whatever it holds: sbx rm --force codeo-alice-2bd806c9-5'
    for text in \
        'codeo-sandbox: no sandbox codeo-alice-2bd806c9-5' \
        'codeo-sandbox: removed codeo-alice-2bd806c9-5, but could not set aside its refs under refs/sandboxes/codeo-alice-2bd806c9-5/ in ./codeo-alice-2bd806c9-5' \
        'codeo-sandbox: removed codeo-alice-2bd806c9-5, but could not delete its refs under refs/sandboxes/codeo-alice-2bd806c9-5/ in ./codeo-alice-2bd806c9-5'; do
        cm_setup "$current"
        echo 1 >"$cm_dir/status"
        printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
        printf '%s\n' "$text" >"$cm_dir/stderr_text"
        cm_run rm 5 --sandbox --force
        [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
        grep -qxF "$text" <<<"$cm_err" || fail "script's line lost: $cm_err"
        ! grep -q '^codeo: to remove it anyway' <<<"$cm_err" || fail "hint for a gone sandbox: $cm_err"
    done
    cm_setup "$current-2"
    echo 1 >"$cm_dir/status"
    printf 'NAME AGENT STATUS\nx codeo-alice-2bd806c9-5 running\n' >"$cm_dir/sbx_out"
    printf 'codeo-sandbox: no sandbox codeo-alice-2bd806c9-5\n' >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    ! grep -q '^codeo: to remove it anyway' <<<"$cm_err" || fail "second column counted: $cm_err"
    cm_setup "$current-3"
    echo 1 >"$cm_dir/status"
    printf 'NAME AGENT STATUS\ncodeo-alice-2bd806c9-5 claude running\n' >"$cm_dir/sbx_out"
    printf 'could not read it\n' >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox --force
    grep -qxF "$want" <<<"$cm_err" || fail "no hint for a listed sandbox: $cm_err"
    cm_setup "$current-4"
    echo 1 >"$cm_dir/status"
    printf 'could not read it\n' >"$cm_dir/stderr_text"
    sbx_down_stub
    cm_run rm 5 --sandbox --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -qxF "$want" <<<"$cm_err" || fail "no hint when sbx ls fails: $cm_err"
}

# A script refusal that wrote a codeo-sandbox: line is not a refusal over work: no codeo hint.
t_rm_sandbox_no_hint_on_die() {
    cm_setup "$current"
    echo 1 >"$cm_dir/status"
    printf 'codeo-sandbox: no clone codeo-5 here: nothing to check\n' >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    ! grep -q '^codeo: ' <<<"$cm_err" || fail "codeo hint after a die: $cm_err"
    grep -qxF 'codeo-sandbox: no clone codeo-5 here: nothing to check' <<<"$cm_err" || fail "script line lost: $cm_err"
}

# The script's no-branches refusal words its remedy as "end <N> --force", which a codeo user cannot type: codeo
# rewords that one line, only for the number it was run for.
t_rm_sandbox_no_branches_hint() {
    local want='codeo: codeo rm 5 --force removes it anyway' last
    local line5='codeo-sandbox: no branches of codeo-5 were found under refs/sandboxes/codeo-5/ after the fetch, so nothing can be proved and nothing is removed: end 5 --force removes it anyway'
    cm_setup "$current"
    echo 1 >"$cm_dir/status"
    printf '%s\n' "$line5" >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -qxF "$line5" <<<"$cm_err" || fail "script line lost: $cm_err"
    last=$(tail -n 1 <<<"$cm_err")
    [[ "$last" == "$want" ]] || fail "last stderr line '$last', want '$want'"

    cm_setup "$current-2"
    echo 1 >"$cm_dir/status"
    printf '%s\n' "$line5" >"$cm_dir/stderr_text"
    sbx_down_stub
    cm_run rm 5 --sandbox --force
    ! grep -qxF "$want" <<<"$cm_err" || fail "reworded line printed with --force: $cm_err"

    cm_setup "$current-3"
    echo 1 >"$cm_dir/status"
    printf '%s\n' "${line5//5/15}" >"$cm_dir/stderr_text"
    cm_run rm 1 --sandbox
    ! grep -qxF 'codeo: codeo rm 1 --force removes it anyway' <<<"$cm_err" || fail "codeo-15 line matched for 1: $cm_err"
}

# A work refusal prints on stdout; stderr may hold unprefixed git progress: the hint appears.
t_rm_sandbox_work_refusal_hint() {
    cm_setup "$current"
    echo 1 >"$cm_dir/status"
    printf 'codeo-5 has unpushed commits\n' >"$cm_dir/stdout_text"
    printf 'From origin\n * branch main -> FETCH_HEAD\n' >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -qxF "codeo: codeo rm 5 --force removes it anyway; commits on its branches are kept in $cm_home/codeo-alice-2bd806c9-5; uncommitted work, stashes and commits only on a detached HEAD are not" <<<"$cm_err" || fail "no hint: $cm_err"
    ! grep -qF "its unpushed commits are kept" <<<"$cm_err" || fail "stale overbroad hint: $cm_err"
}

# Ctrl-C while the script runs still shows what it wrote to stderr.
t_rm_sandbox_interrupt_replays_stderr() {
    cm_setup "$current"
    echo 1 >"$cm_dir/status"
    printf 'script said this\n' >"$cm_dir/stderr_text"
    touch "$cm_dir/sigint_parent"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 130 ]] || fail "exit $cm_status, want 130"
    grep -qxF 'script said this' <<<"$cm_err" || fail "stderr lost on interrupt: $cm_err"
    [[ -z "$(ls -A "$cm_home" | grep '^\.rm-err' || true)" ]] || fail "temp file left behind"
}

t_rm_sandbox_force() {
    cm_setup "$current"
    cm_run rm --force 5 --sandbox
    expect_call "codeo-sandbox.sh end 5 --force pwd=$cm_home"
}

t_rm_usage() {
    expect_usage rm 5 --container --sandbox
    expect_usage rm 5 --bogus
    expect_usage rm abc --force
    expect_usage rm 5 6
    expect_usage rm --force
}

t_rm_container_clean() {
    cm_setup "$current"
    rm_stubs
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local want
    want=$'docker ps -a --format {{.Names}}\nsbx ls\ndocker ps -a --format {{.Names}}\ndocker inspect --format {{index .Config.Labels "codeo.owner"}} codeo-alice-2bd806c9-5\ndocker inspect --format {{index .Config.Labels "codeo.repo"}} codeo-alice-2bd806c9-5\ndocker inspect -f {{range .Mounts}}{{if eq .Destination "/workspaces"}}{{.Type}} {{.Name}}{{end}}{{end}} codeo-alice-2bd806c9-5\ndocker volume inspect --format {{index .Labels "codeo.owner"}} codeo-alice-2bd806c9-5\ndocker volume inspect --format {{index .Labels "codeo.repo"}} codeo-alice-2bd806c9-5\ndocker ps -a --format {{.Names}} {{.State}}\ndocker exec codeo-alice-2bd806c9-5 git -C /workspaces/codeo-5 fetch --prune origin\ndocker exec codeo-alice-2bd806c9-5 git -C /workspaces/codeo-5 fetch origin +refs/pull/*/head:refs/remotes/origin/pr/*\ndocker exec codeo-alice-2bd806c9-5 git -C /workspaces/codeo-5 status --porcelain --untracked-files=normal\ndocker exec codeo-alice-2bd806c9-5 git -C /workspaces/codeo-5 stash list\ndocker exec codeo-alice-2bd806c9-5 git -C /workspaces/codeo-5 branch --show-current\ndocker exec codeo-alice-2bd806c9-5 git -C /workspaces/codeo-5 rev-list --branches --not --remotes=origin\ndocker restart codeo-alice-2bd806c9-5\ndocker exec codeo-alice-2bd806c9-5 git -C /workspaces/codeo-5 status --porcelain --untracked-files=normal\ndocker exec codeo-alice-2bd806c9-5 git -C /workspaces/codeo-5 stash list\ndocker exec codeo-alice-2bd806c9-5 git -C /workspaces/codeo-5 branch --show-current\ndocker exec codeo-alice-2bd806c9-5 git -C /workspaces/codeo-5 rev-list --branches --not --remotes=origin\ndocker rm -f codeo-alice-2bd806c9-5\ndocker volume rm codeo-alice-2bd806c9-5\ndocker rmi codeo-dev:codeo-alice-2bd806c9-5'
    [[ "$(cat "$cm_dir/calls")" == "$want" ]] || fail "calls: $(tr '\n' '|' <"$cm_dir/calls")"
    [[ "$cm_out" == "removed codeo-alice-2bd806c9-5"* ]] || fail "stdout: $cm_out"
    grep -qi 'login' <<<"$cm_out" || fail "no login note: $cm_out"
    expect_no_script
}

t_rm_restarts_running_container_and_reads_again() {
    cm_setup "$current"
    rm_stubs
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local calls first_rev restart rmf k
    calls=$(tr '\n' '|' <"$cm_dir/calls")
    first_rev=$(grep -n ' rev-list ' "$cm_dir/calls" | head -1 | cut -d: -f1 || true)
    restart=$(grep -n '^docker restart codeo-alice-2bd806c9-5' "$cm_dir/calls" | head -1 | cut -d: -f1 || true)
    rmf=$(grep -n '^docker rm -f' "$cm_dir/calls" | head -1 | cut -d: -f1 || true)
    [[ -n "$first_rev" && -n "$restart" && -n "$rmf" && "$first_rev" -lt "$restart" && "$restart" -lt "$rmf" ]] ||
        fail "restart not between first rev-list and rm: $calls"
    for k in ' status ' ' stash list' ' branch --show-current' ' rev-list '; do
        [[ "$(grep -cF -- "$k" "$cm_dir/calls" || true)" -eq 2 ]] || fail "'$k' not read twice: $calls"
    done
    [[ "$(grep -c ' fetch ' "$cm_dir/calls" || true)" -eq 2 ]] || fail "fetch not exactly twice: $calls"
    [[ "$(grep -c -- '--prune' "$cm_dir/calls" || true)" -eq 1 ]] || fail "want one --prune: $calls"
    [[ "$(grep -c 'refs/pull/' "$cm_dir/calls" || true)" -eq 1 ]] || fail "want one pull-request fetch: $calls"
}

t_rm_write_after_check_refused() {
    cm_setup "$current"
    rm_stubs
    printf '?? new\n' >"$cm_dir/g2_status"
    cm_run rm 5
    expect_refused '?? new'
    grep -q '^docker restart codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "no restart: $(tr '\n' '|' <"$cm_dir/calls")"
    ! grep -q '^docker stop' "$cm_dir/calls" || fail "stopped a running container"
}

t_rm_restart_fails() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/restart_fail"
    cm_run rm 5
    expect_refused 'could not check'
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/restart_fail"
    cm_run rm 5 --force
    [[ "$cm_status" -eq 0 ]] || fail "--force: exit $cm_status, err: $cm_err"
    grep -q '^docker rm -f codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "--force: not removed"
}

t_rm_started_container_not_restarted() {
    cm_setup "$current"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -q '^docker restart' "$cm_dir/calls" || fail "restarted a container we started"
}

t_rm_check_prunes_and_sees_untracked() {
    cm_setup "$current"
    rm_stubs
    cm_run rm 5 --container
    local pr_line prune_line
    prune_line=$(grep -nF 'docker exec codeo-alice-2bd806c9-5 git -C /workspaces/codeo-5 fetch --prune origin' "$cm_dir/calls" | head -1 | cut -d: -f1 || true)
    [[ -n "$prune_line" ]] || fail "no fetch --prune"
    pr_line=$(grep -nF 'refs/pull/*/head' "$cm_dir/calls" | head -1 | cut -d: -f1 || true)
    [[ -n "$pr_line" && "$prune_line" -lt "$pr_line" ]] || fail "prune not before pull-request fetch"
    grep -qF 'status --porcelain --untracked-files=normal' "$cm_dir/calls" || fail "no untracked-files=normal"
}

t_rm_container_untracked() {
    cm_setup "$current"
    rm_stubs
    printf '?? f\n' >"$cm_dir/g_status"
    cm_run rm 5 --container
    expect_refused '?? f'
}

t_rm_container_unpushed() {
    cm_setup "$current"
    rm_stubs
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5 --container
    expect_refused abc1234
}

t_rm_container_stash() {
    cm_setup "$current"
    rm_stubs
    printf 'stash@{0}: WIP on x\n' >"$cm_dir/g_stash"
    cm_run rm 5 --container
    expect_refused 'stash@{0}'
}

t_rm_container_detached() {
    cm_setup "$current"
    rm_stubs
    : >"$cm_dir/g_branch"
    cm_run rm 5 --container
    expect_refused "detached HEAD"
    grep -qi 'detached' <<<"$cm_err" || fail "no detached heading: $cm_err"
}

t_rm_container_detached_pushed() {
    cm_setup "$current"
    rm_stubs
    : >"$cm_dir/g_branch"
    printf '  origin/main\n' >"$cm_dir/g_branch_r"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -qi 'detached' <<<"$cm_err$cm_out" || fail "reported a pushed detached HEAD: $cm_err"
    grep -q '^docker rm' "$cm_dir/calls" || fail "not removed"
}

t_rm_container_cuts_at_ten() {
    local k
    for k in status stash rev-list; do
        cm_setup "$current-$k"
        rm_stubs
        seq 1 25 | sed 's/^/line/' >"$cm_dir/g_$k"
        cm_run rm 5 --container
        [[ "$(grep -c '^  line' <<<"$cm_err")" -eq 10 ]] || fail "$k: not cut at 10: $cm_err"
        expect_nothing_removed
    done
}

t_rm_exec_failure_is_not_clean() {
    local k
    for k in status stash branch rev-list; do
        cm_setup "$current-$k"
        rm_stubs
        echo "$k" >"$cm_dir/exec_fail"
        cm_run rm 5 --container
        expect_refused 'docker rm -f codeo-alice-2bd806c9-5; docker volume rm codeo-alice-2bd806c9-5'
        cm_setup "$current-$k-force"
        rm_stubs
        echo "$k" >"$cm_dir/exec_fail"
        cm_run rm 5 --container --force
        [[ "$cm_status" -eq 0 ]] || fail "$k --force: exit $cm_status, err: $cm_err"
        grep -q '^docker rm -f codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "$k --force: not removed"
        grep -qi 'could not' <<<"$cm_out" || fail "$k --force: no could-not-check note: $cm_out"
    done
}

t_rm_container_force() {
    cm_setup "$current"
    rm_stubs
    printf '?? f\n' >"$cm_dir/g_status"
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^docker rm -f codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "not removed"
    grep -q '^docker volume rm codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "volume kept"
    grep -qF '?? f' <<<"$cm_out" || fail "does not say what was not kept: $cm_out"
    grep -qF abc1234 <<<"$cm_out" || fail "does not list unpushed: $cm_out"
    [[ "$cm_out" == *"removed codeo-alice-2bd806c9-5"* ]] || fail "no removed line: $cm_out"
}

t_rm_container_cannot_check() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/fetch_fail"
    cm_run rm 5 --container
    expect_refused 'docker rm -f codeo-alice-2bd806c9-5; docker volume rm codeo-alice-2bd806c9-5'
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "not one line: $cm_err"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/fetch_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "--force: exit $cm_status, err: $cm_err"
    grep -q '^docker rm -f codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "--force: not removed"
    grep -qi 'could not' <<<"$cm_out$cm_err" || fail "--force: no could-not-check note: $cm_out $cm_err"
}

t_rm_image_failure_warns() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/rmi_fail"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status"
    grep -qi 'warning' <<<"$cm_err" || fail "no warning: $cm_err"
    [[ "$cm_out" == "removed codeo-alice-2bd806c9-5"* ]] || fail "stdout: $cm_out"
}

t_rm_removal_failure_dies() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/rm_fail"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 1 && "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "rm -f: $cm_status $cm_err"
    ! grep -q removed <<<"$cm_out" || fail "rm -f: stdout says removed: $cm_out"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/vol_fail"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 1 && "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "volume rm: $cm_status $cm_err"
    ! grep -q removed <<<"$cm_out" || fail "volume rm: stdout says removed: $cm_out"
}

t_rm_force_container_gone() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/rm_fail" "$cm_dir/gone_after_rm"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^docker volume rm codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "volume kept: $(tr '\n' '|' <"$cm_dir/calls")"
    grep -q '^docker rmi codeo-dev:codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "image kept"
    [[ "$cm_out" == *"removed volume codeo-alice-2bd806c9-5"* ]] || fail "no removed line: $cm_out"
    ! grep -q 'removed container' <<<"$cm_out" || fail "says removed container: $cm_out"
}

# docker rm -f of a missing container exits 0: it is not reported as removed.
t_rm_force_missing_container_rm_succeeds() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/gone"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -qF 'removed volume codeo-alice-2bd806c9-5' <<<"$cm_out" || fail "no removed volume: $cm_out"
    ! grep -q 'removed container' <<<"$cm_out" || fail "says removed container: $cm_out"
    ! grep -qF 'removed codeo-alice-2bd806c9-5 (' <<<"$cm_out" || fail "says removed codeo-alice-2bd806c9-5: $cm_out"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/gone" "$cm_dir/vol_gone" "$cm_dir/rmi_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == "codeo: nothing named codeo-alice-2bd806c9-5 to remove" ]] || fail "stderr: $cm_err"
}

# When the check could not run, a container that was listed, or whose listing failed, counts as removed.
t_rm_force_unchecked_container_counts_as_removed() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/fetch_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == *"removed codeo-alice-2bd806c9-5 ("* ]] || fail "listed container not reported removed: $cm_out"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/ps_fail" "$cm_dir/start_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == *"removed codeo-alice-2bd806c9-5 ("* ]] || fail "unknown existence not treated as removed: $cm_out"
}

# The report joins its items with ", " and no trailing separator.
t_rm_report_joins_items() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/gone" "$cm_dir/rmi_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(tail -n 1 "$cm_dir/out")" == "removed volume codeo-alice-2bd806c9-5" ]] || fail "one item: $cm_out"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/vol_gone"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(tail -n 1 "$cm_dir/out")" == "removed container codeo-alice-2bd806c9-5, image codeo-dev:codeo-alice-2bd806c9-5" ]] || fail "two items: $cm_out"
}

# A bind-mount container with no volume of its name has nothing to report about a volume.
t_rm_bind_mount_without_volume_says_nothing() {
    cm_setup "$current"
    rm_stubs
    printf 'bind \n' >"$cm_dir/mounts"
    touch "$cm_dir/vol_gone"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -q 'volume' <<<"$cm_out" || fail "mentions a volume: $cm_out"
    grep -qF 'removed container codeo-alice-2bd806c9-5' <<<"$cm_out" || fail "container not removed: $cm_out"
}

t_rm_force_failing_rm_still_listed_dies() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/rm_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 && "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "$cm_status $cm_err"
    ! grep -q removed <<<"$cm_out" || fail "stdout says removed: $cm_out"
    ! grep -qE '^docker (volume rm|rmi)' "$cm_dir/calls" || fail "went on to remove: $(tr '\n' '|' <"$cm_dir/calls")"
}

t_rm_stopped_container_started_first() {
    cm_setup "$current"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local start fetch
    start=$(grep -n '^docker start codeo-alice-2bd806c9-5' "$cm_dir/calls" | head -1 | cut -d: -f1 || true)
    fetch=$(grep -n 'fetch .*origin' "$cm_dir/calls" | head -1 | cut -d: -f1 || true)
    [[ -n "$start" && -n "$fetch" && "$start" -lt "$fetch" ]] || fail "start not before fetch: $(tr '\n' '|' <"$cm_dir/calls")"
    cm_setup "$current-2"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/start_fail"
    cm_run rm 5
    expect_refused 'docker rm -f codeo-alice-2bd806c9-5; docker volume rm codeo-alice-2bd806c9-5'
}

t_rm_container_detected() {
    cm_setup "$current"
    rm_stubs
    cm_run rm 5
    grep -q '^docker rm -f codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "container not detected: $cm_err"
    cm_setup "$current-2"
    rm_stubs
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "both kinds: exit $cm_status, want 1"
    expect_nothing_removed
    expect_no_script
}

t_rm_pr_head_delivered() {
    cm_setup "$current"
    rm_stubs
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    touch "$cm_dir/rev_pr_covered"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^docker rm -f codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "not removed"
    grep -qF 'fetch origin +refs/pull/*/head:refs/remotes/origin/pr/*' "$cm_dir/calls" || fail "no pull-request head fetch"
}

t_rm_pr_head_detached_delivered() {
    cm_setup "$current"
    rm_stubs
    : >"$cm_dir/g_branch"
    printf '  origin/pr/7\n' >"$cm_dir/g_branch_r_pr"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^docker rm -f codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "not removed"
}

t_rm_pr_fetch_fails() {
    cm_setup "$current"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/prfetch_fail"
    cm_run rm 5 --container
    expect_refused 'could not check'
    grep -q '^docker stop codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "started container not stopped"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/prfetch_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "--force: exit $cm_status, err: $cm_err"
    grep -q '^docker rm -f codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "--force: not removed"
}

t_rm_commits_under_no_ref_refuse() {
    cm_setup "$current"
    rm_stubs
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5 --container
    expect_refused abc1234
    grep -qF 'refs/pull/' "$cm_dir/calls" || fail "pull-request head fetch not made"
}

t_rm_volume_failure_says_container_removed() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/vol_fail"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qF 'removed container codeo-alice-2bd806c9-5 but could not remove volume codeo-alice-2bd806c9-5' <<<"$cm_err" || fail "stderr: $cm_err"
}

t_rm_container_not_found_force() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/gone" "$cm_dir/start_fail" "$cm_dir/rm_fail" "$cm_dir/vol_gone" "$cm_dir/rmi_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$cm_err" == "codeo: nothing named codeo-alice-2bd806c9-5 to remove" ]] || fail "stderr: $cm_err"
    ! grep -q 'removed container' <<<"$cm_out$cm_err" || fail "says removed container: $cm_out $cm_err"
}

t_rm_force_listing_fails() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/ps_fail" "$cm_dir/start_fail" "$cm_dir/inspect_fail" "$cm_dir/rm_fail" "$cm_dir/vol_gone" "$cm_dir/rmi_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$cm_err" == "codeo: could not remove container codeo-alice-2bd806c9-5" ]] || fail "stderr: $cm_err"
    ! grep -q 'nothing named' <<<"$cm_out$cm_err" || fail "says nothing named: $cm_out $cm_err"
    ! grep -q 'removed container' <<<"$cm_out$cm_err" || fail "says removed container: $cm_out $cm_err"
}

t_rm_force_volume_only() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/gone" "$cm_dir/start_fail" "$cm_dir/rm_fail" "$cm_dir/rmi_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^docker volume rm codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "volume kept"
    grep -qF 'removed volume codeo-alice-2bd806c9-5' <<<"$cm_out" || fail "stdout: $cm_out"
    ! grep -q 'removed container' <<<"$cm_out" || fail "says removed container: $cm_out"
}

t_rm_bind_mount_keeps_volume() {
    cm_setup "$current"
    rm_stubs
    printf 'bind \n' >"$cm_dir/mounts"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^docker rm -f codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "container kept"
    grep -q '^docker rmi' "$cm_dir/calls" || fail "image kept"
    ! grep -q '^docker volume rm' "$cm_dir/calls" || fail "volume removed"
    grep -qF 'docker volume rm codeo-alice-2bd806c9-5' <<<"$cm_out" || fail "stdout: $cm_out"
}

t_rm_bind_mount_force() {
    cm_setup "$current"
    rm_stubs
    printf 'bind \n' >"$cm_dir/mounts"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^docker volume rm codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "volume kept"
    grep -qF 'not checked' <<<"$cm_out" || fail "no not-checked note: $cm_out"
}

t_rm_inspect_fails() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/inspect_fail"
    cm_run rm 5 --container
    expect_refused 'could not check'
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/inspect_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "--force: exit $cm_status, err: $cm_err"
    grep -q '^docker volume rm codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "--force: volume kept"
}

t_rm_inspect_fails_no_restart() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/inspect_fail"
    cm_run rm 5
    expect_refused 'could not check what /workspaces of codeo-alice-2bd806c9-5 mounts'
    ! grep -q '^docker restart' "$cm_dir/calls" || fail "restarted: $(tr '\n' '|' <"$cm_dir/calls")"
    ! grep -q '^docker stop' "$cm_dir/calls" || fail "stopped: $(tr '\n' '|' <"$cm_dir/calls")"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/inspect_fail"
    cm_run rm 5 --force
    [[ "$cm_status" -eq 0 ]] || fail "--force: exit $cm_status, err: $cm_err"
    grep -q '^docker restart codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "--force: no restart"
    grep -q '^docker rm -f codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "--force: not removed"
    grep -qF -- '--force: could not check what /workspaces of codeo-alice-2bd806c9-5 mounts; removing the volume anyway' <<<"$cm_out" || fail "--force: stdout: $cm_out"
}

t_rm_inspect_fails_stops_started_container() {
    cm_setup "$current"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/inspect_fail"
    cm_run rm 5
    expect_refused 'could not check what /workspaces of codeo-alice-2bd806c9-5 mounts'
    grep -q '^docker start codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "not started: $(tr '\n' '|' <"$cm_dir/calls")"
    grep -q '^docker stop codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "no docker stop: $(tr '\n' '|' <"$cm_dir/calls")"
    ! grep -q '^docker restart' "$cm_dir/calls" || fail "restarted: $(tr '\n' '|' <"$cm_dir/calls")"
    cm_setup "$current-2"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/inspect_fail"
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5
    expect_refused 'holds work that exists only there'
    grep -q '^docker stop codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "dirty: no docker stop: $(tr '\n' '|' <"$cm_dir/calls")"
    cm_setup "$current-4"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/inspect_fail"
    cm_run rm 5 --force
    [[ "$cm_status" -eq 0 ]] || fail "--force: exit $cm_status, err: $cm_err"
    ! grep -q '^docker stop' "$cm_dir/calls" || fail "--force: stopped: $(tr '\n' '|' <"$cm_dir/calls")"
}

t_rm_reports_a_failed_stop() {
    local line='codeo: could not stop codeo-alice-2bd806c9-5 again; it is left running'
    # the check cannot run, the stop fails
    cm_setup "$current"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/prfetch_fail" "$cm_dir/stop_fail"
    cm_run rm 5 --container
    expect_refused 'could not check'
    grep -q '^docker stop codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "cannot-check: no docker stop"
    [[ $(head -n 1 <<<"$cm_err") == "$line" ]] || fail "cannot-check: first stderr line: $cm_err"
    [[ -z "$cm_out" ]] || fail "cannot-check: stdout: $cm_out"
    # a dirty read, the stop fails
    cm_setup "$current-2"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/inspect_fail" "$cm_dir/stop_fail"
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5
    expect_refused 'holds work that exists only there'
    [[ $(head -n 1 <<<"$cm_err") == "$line" ]] || fail "dirty: first stderr line: $cm_err"
    # the stop succeeds: no line
    cm_setup "$current-3"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/prfetch_fail"
    cm_run rm 5 --container
    expect_refused 'could not check'
    ! grep -qF 'could not stop' <<<"$cm_err" || fail "stop ok: $cm_err"
    # a running container is never stopped, so nothing to report
    cm_setup "$current-4"
    rm_stubs
    touch "$cm_dir/prfetch_fail" "$cm_dir/stop_fail"
    cm_run rm 5 --container
    expect_refused 'could not check'
    ! grep -q '^docker stop' "$cm_dir/calls" || fail "running: stopped"
    ! grep -qF 'could not stop' <<<"$cm_err" || fail "running: $cm_err"
}

t_rm_force_does_not_report_a_failed_stop() {
    # the check cannot run, the stop fails, --force removes anyway
    cm_setup "$current"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/prfetch_fail" "$cm_dir/stop_fail"
    cm_run rm 5 --force --container
    [[ "$cm_status" -eq 0 ]] || fail "cannot-check: exit $cm_status, err: $cm_err"
    grep -q '^docker stop codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "cannot-check: stop no longer called"
    grep -q '^docker rm -f codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "cannot-check: not removed"
    ! grep -qF 'could not stop' <<<"$cm_err" || fail "cannot-check: $cm_err"
    grep -qF -- '--force: could not check codeo-alice-2bd806c9-5 for unsaved work; removing anyway' <<<"$cm_out" || fail "cannot-check: stdout: $cm_out"
    # a dirty read, the stop fails, --force removes anyway
    cm_setup "$current-2"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/stop_fail"
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5 --force
    [[ "$cm_status" -eq 0 ]] || fail "dirty: exit $cm_status, err: $cm_err"
    grep -q '^docker stop codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "dirty: stop no longer called"
    grep -q '^docker rm -f codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "dirty: not removed"
    ! grep -qF 'could not stop' <<<"$cm_err" || fail "dirty: $cm_err"
}

# rm_stubs_152: rm_stubs for issue 152 (the stub names codeo-alice-2bd806c9-5).
rm_stubs_152() {
    rm_stubs
    edit_in_place 's/codeo-alice-2bd806c9-5/codeo-alice-152/g' "$cm_dir/bin/docker"
    echo "volume codeo-alice-152" >"$cm_dir/mounts"
}

t_rm_container_marks() {
    cm_setup "$current"
    rm_stubs_152
    cm_run rm 152
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local want=$'mark 152 container codeo-alice-152 removed\nmark 152 volume codeo-alice-152 removed\nmark 152 image codeo-dev:codeo-alice-152 removed'
    [[ "$(cat "$cm_dir/track" 2>/dev/null)" == "$want" ]] || fail "track: $(tr '\n' '|' <"$cm_dir/track")"
    [[ "$cm_out" == "removed codeo-alice-152 "* ]] || fail "stdout: $cm_out"
}

t_rm_refused_marks_nothing() {
    cm_setup "$current"
    rm_stubs_152
    printf ' M f\n' >"$cm_dir/g_status"
    cm_run rm 152
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ ! -s "$cm_dir/track" ]] || fail "marked: $(cat "$cm_dir/track")"
}

t_rm_kept_volume_marks_container_and_image() {
    cm_setup "$current"
    rm_stubs_152
    printf 'bind \n' >"$cm_dir/mounts"
    cm_run rm 152 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local want=$'mark 152 container codeo-alice-152 removed\nmark 152 image codeo-dev:codeo-alice-152 removed'
    [[ "$(cat "$cm_dir/track" 2>/dev/null)" == "$want" ]] || fail "track: $(tr '\n' '|' <"$cm_dir/track")"
}

t_rm_sandbox_marks_nothing_in_codeo() {
    cm_setup "$current"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ ! -s "$cm_dir/track" ]] || fail "marked: $(cat "$cm_dir/track")"
}

t_rm_tracker_failure_is_ignored() {
    cm_setup "$current"
    rm_stubs
    echo 3 >"$cm_dir/track_status"
    cm_run rm 5
    [[ "$cm_status" -eq 0 && "$cm_out" == "removed codeo-alice-2bd806c9-5 "* ]] || fail "$cm_status out=$cm_out err=$cm_err"
    [[ "$cm_err" == *"note: the tracking comment was not updated (track mark exited 3); see the track: line above"* ]] || fail "no note: $cm_err"
    cm_setup "$current-2"
    rm_stubs
    rm -f "$cm_home/codeo-track.sh"
    touch "$cm_dir/curl_fail" # the missing tracker cannot be fetched either
    cm_run rm 5
    [[ "$cm_status" -eq 0 && "$cm_out" == "removed codeo-alice-2bd806c9-5 "* ]] || fail "absent: $cm_status out=$cm_out"
    [[ "$cm_err" == "codeo: note: codeo-track.sh is not in $cm_home, so the removal was not recorded on the issue (codeo update fetches it)" ]] || fail "note: $cm_err"
}

t_rm_refuses_another_owners_container() {
    cm_setup "$current"
    rm_stubs
    echo bob >"$cm_dir/owner"
    cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"codeo-alice-2bd806c9-5 belongs to bob; nothing was touched (pass --override \"<words>\" to act on it anyway)"* ]] || fail "stderr: $cm_err"
    expect_no_docker_change
}

t_rm_override_requires_words() {
    cm_setup "$current"
    rm_stubs
    echo bob >"$cm_dir/owner"
    cm_run rm 5 --override ""
    [[ "$cm_status" -eq 2 ]] || fail "empty words: exit $cm_status, want 2"
    cm_run rm 5 --override
    [[ "$cm_status" -eq 2 ]] || fail "no words: exit $cm_status, want 2"
    expect_no_docker_change
}

t_rm_override_records_then_removes() {
    cm_setup "$current"
    rm_stubs
    echo bob >"$cm_dir/owner"
    cm_run rm 5 --override "bob is out"
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(grep -c '^override ' "$cm_dir/track")" -eq 1 ]] || fail "not one record: $(cat "$cm_dir/track")"
    grep -qx 'override 5 bob bob is out' "$cm_dir/track" || fail "record: $(cat "$cm_dir/track")"
    grep -q 'api -X POST repos/kbajpai/codeo/issues/5/comments' "$cm_dir/gh_calls" || fail "no standalone audit comment POST: $(cat "$cm_dir/gh_calls")"
    expect_call "docker rm -f codeo-alice-2bd806c9-5"
    # a failed record touches nothing and exits 1, with or without --force
    local force
    for force in "" --force; do
        cm_setup "$current-failed$force"
        rm_stubs
        echo bob >"$cm_dir/owner"
        echo 3 >"$cm_dir/track_status"
        cm_run rm 5 ${force:+"$force"} --override "bob is out"
        [[ "$cm_status" -eq 1 ]] || fail "failed record $force: exit $cm_status, want 1"
        expect_no_docker_change
    done
}

t_rm_without_a_login_refuses() {
    cm_setup "$current"
    rm_stubs
    STUB_LOGIN= cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"cannot tell who you are: gh could not answer. Sign in with gh auth login; on a macOS host reached over ssh the token must not sit in the locked login keychain (gh auth login --insecure-storage)"* ]] || fail "stderr: $cm_err"
    expect_no_docker_change
}

t_rm_with_a_failing_gh_names_the_keychain_fix() {
    cm_setup "$current"
    rm_stubs
    STUB_LOGIN='' cm_run rm 7 --container
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"cannot tell who you are"* && "$cm_err" == *"--insecure-storage"* ]] || fail "stderr: $cm_err"
    expect_no_docker_change
}

t_rm_refuses_a_container_labelled_with_the_os_user() {
    local name
    # one named for the OS user is not found; a legacy-named one labelled with it is not the caller's
    for name in codeo-carol-5 codeo-5; do
        cm_setup "$current-$name"
        rm_stubs
        echo "$name" >"$cm_dir/psnames"
        echo "volume $name" >"$cm_dir/mounts"
        echo carol >"$cm_dir/owner"
        STUB_OSUSER=carol cm_run rm 5
        [[ "$cm_status" -eq 1 ]] || fail "$name: exit $cm_status, want 1"
        [[ "$cm_err" == *"no container codeo-alice-2bd806c9-5 or sandbox codeo-5 found"* ]] || fail "$name: stderr: $cm_err"
        expect_no_docker_change
    done
}

t_rm_refuses_even_with_force() {
    cm_setup "$current"
    rm_stubs
    echo bob >"$cm_dir/owner"
    cm_run rm 5 --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"belongs to bob"* && "$cm_err" == *"--override"* ]] || fail "stderr: $cm_err"
    expect_no_docker_change
    cm_setup "$current-repo"
    rm_stubs
    echo alice >"$cm_dir/owner"
    echo someone/else >"$cm_dir/repo_label"
    cm_run rm 5 --force
    [[ "$cm_status" -eq 1 ]] || fail "repo: exit $cm_status, want 1"
    [[ "$cm_err" == *"codeo-alice-2bd806c9-5 belongs to repo someone/else, not kbajpai/codeo; nothing was touched"* ]] || fail "repo stderr: $cm_err"
    expect_no_docker_change
}

t_rm_refuses_when_the_owner_cannot_be_read() {
    local force
    for force in "" --force; do
        cm_setup "$current$force"
        rm_stubs
        touch "$cm_dir/label_fail"
        cm_run rm 5 $force
        [[ "$cm_status" -eq 1 ]] || fail "$force: exit $cm_status, want 1"
        [[ "$cm_err" == *"could not read the owner of codeo-alice-2bd806c9-5; nothing was touched"* ]] || fail "$force: stderr: $cm_err"
        expect_no_docker_change
    done
    # the listing fails too: nothing proves the container is not there
    cm_setup "$current-nolist"
    rm_stubs
    touch "$cm_dir/label_fail" "$cm_dir/ps_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "no listing: exit $cm_status, want 1"
    [[ "$cm_err" == *"could not read the owner of codeo-alice-2bd806c9-5; nothing was touched"* ]] || fail "no listing: stderr: $cm_err"
    expect_no_docker_change
    # a legacy container whose owner cannot be read is not adopted
    cm_setup "$current-legacy"
    rm_stubs
    echo codeo-5 >"$cm_dir/psnames"
    touch "$cm_dir/label_fail"
    cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "legacy: exit $cm_status, want 1"
    [[ "$cm_err" == *"could not read the owner of codeo-5; nothing was touched"* ]] || fail "legacy: stderr: $cm_err"
    expect_no_docker_change
}

t_rm_finds_own_container() {
    cm_setup "$current"
    rm_stubs
    echo alice >"$cm_dir/owner"
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "docker rm -f codeo-alice-2bd806c9-5"
    expect_call "docker volume rm codeo-alice-2bd806c9-5"
    expect_call "docker rmi codeo-dev:codeo-alice-2bd806c9-5"
    [[ "$cm_out" == "removed codeo-alice-2bd806c9-5 "* ]] || fail "stdout: $cm_out"
}

# The repository a container must belong to follows CODEO_REPO_URL, as the launcher's does.
t_rm_repo_follows_codeo_repo_url() {
    cm_setup "$current"
    rm_stubs
    echo someone/fork >"$cm_dir/repo_label"
    CODEO_REPO_URL=https://github.com/Someone/Fork.git cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "fork: exit $cm_status, err: $cm_err"
    expect_call "docker rm -f codeo-alice-2bd806c9-5"
    # without it the container of a fork is another repository's
    cm_setup "$current"
    rm_stubs
    echo someone/fork >"$cm_dir/repo_label"
    cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "no url: exit $cm_status, want 1"
    expect_nothing_removed
    grep -qF 'belongs to repo someone/fork' <<<"$cm_err" || fail "stderr: $cm_err"
}

t_rm_finds_legacy_container() {
    cm_setup "$current"
    rm_stubs
    echo codeo-5 >"$cm_dir/psnames"
    echo "volume codeo-5" >"$cm_dir/mounts"
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "docker rm -f codeo-5"
    expect_call "docker volume rm codeo-5"
    expect_call "docker rmi codeo-dev:codeo-5"
    [[ "$cm_err" != *"note: using codeo-5"* ]] || fail "a note was printed: $cm_err"
    # a legacy container labelled for another owner is left alone
    cm_setup "$current-bob"
    rm_stubs
    echo codeo-5 >"$cm_dir/psnames"
    echo bob >"$cm_dir/owner"
    cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "bob's legacy: exit $cm_status, want 1"
    ! grep -qE '^docker (start|restart|stop|exec|rm|rmi|volume rm) .*codeo-5( |$)' "$cm_dir/calls" || fail "bob's legacy container was touched: $(tr '\n' "|" <"$cm_dir/calls")"
    # a legacy container with no label is refused, with or without --force or --override
    local extra
    for extra in "" "--force" '--override words'; do
        cm_setup "$current-unlabelled"
        rm_stubs
        echo codeo-5 >"$cm_dir/psnames"
        : >"$cm_dir/owner"
        # shellcheck disable=SC2086
        cm_run rm 5 $extra
        [[ "$cm_status" -eq 1 ]] || fail "unlabelled $extra: exit $cm_status, want 1"
        [[ "$cm_err" == *"codeo-5 has no owner label (made before containers had an owner, or opened by VS Code); nothing was touched. If it is yours, inspect it with docker inspect codeo-5 and remove it with docker rm codeo-5"* ]] || fail "unlabelled $extra: stderr: $cm_err"
        expect_no_docker_change
    done
}

# The clone folder is named for the issue (codeo-5), not for the container (codeo-alice-2bd806c9-5).
t_rm_reads_the_clone_folder_named_for_the_issue() {
    cm_setup "$current"
    rm_stubs
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "docker exec codeo-alice-2bd806c9-5 git -C /workspaces/codeo-5 fetch --prune origin"
    ! grep -q 'git -C /workspaces/codeo-alice-' "$cm_dir/calls" || fail "read the owner-named folder: $(tr '\n' '|' <"$cm_dir/calls")"
}

t_rm_home_container_reads_the_home_folder() {
    cm_setup "$current"
    rm_stubs
    echo codeo-alice-2bd806c9-home >"$cm_dir/psnames"
    local rc=0
    ( # shellcheck disable=SC1090
        cd "$cm_dir" && PATH="$cm_dir/bin:$PATH" bash -c '
            source <(sed -n "/^container_read()/,/^}/p" "$1" | sed "s|@CODENAME@|codeo|g")
            container_read codeo-alice-2bd806c9-home' _ "$script" >/dev/null 2>&1
    ) || rc=$?
    grep -qF 'git -C /workspaces/codeo-home status' "$cm_dir/calls" || fail "home folder not read: $(tr '\n' '|' <"$cm_dir/calls")"
}

# With no container listed, --force still reads the volume: another owner's or repository's is never removed.
t_rm_force_without_container_refuses_a_foreign_volume() {
    local what
    for what in owner repo; do
        cm_setup "$current"
        rm_stubs
        touch "$cm_dir/gone"
        if [[ "$what" == owner ]]; then echo bob >"$cm_dir/vol_owner"; else echo alice >"$cm_dir/vol_owner"; echo other/repo >"$cm_dir/vol_repo"; fi
        cm_run rm 5 --container --force
        [[ "$cm_status" -eq 1 ]] || fail "$what: exit $cm_status, want 1"
        ! grep -qE '^docker (rm|volume rm|rmi)' "$cm_dir/calls" || fail "removed something: $(tr '\n' '|' <"$cm_dir/calls")"
        if [[ "$what" == owner ]]; then
            grep -qF 'volume codeo-alice-2bd806c9-5 belongs to bob; nothing was touched' <<<"$cm_err" || fail "$what: stderr: $cm_err"
        else
            grep -qF 'volume codeo-alice-2bd806c9-5 belongs to repo other/repo' <<<"$cm_err" || fail "$what: stderr: $cm_err"
        fi
    done
}

t_rm_force_without_container_removes_an_own_or_unlabeled_volume() {
    local what
    for what in own unlabeled; do
        cm_setup "$current"
        rm_stubs
        touch "$cm_dir/gone"
        if [[ "$what" == own ]]; then echo alice >"$cm_dir/vol_owner"; echo kbajpai/codeo >"$cm_dir/vol_repo"; fi
        cm_run rm 5 --container --force
        [[ "$cm_status" -eq 0 ]] || fail "$what: exit $cm_status, err: $cm_err"
        expect_call "docker volume rm codeo-alice-2bd806c9-5"
    done
}

t_rm_force_without_container_refuses_an_unreadable_volume() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/gone" "$cm_dir/vol_label_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    ! grep -qE '^docker (rm|volume rm|rmi)' "$cm_dir/calls" || fail "removed something: $(tr '\n' '|' <"$cm_dir/calls")"
    grep -qF 'could not read the owner of volume codeo-alice-2bd806c9-5; nothing was touched' <<<"$cm_err" || fail "stderr: $cm_err"
}

# With a container listed, --force still reads the volume of the name before the container, the volume or the image
# of it goes, however /workspaces is mounted.
t_rm_force_gates_a_volume_the_container_does_not_mount() {
    cm_setup "$current"
    rm_stubs
    echo "volume some-other-volume" >"$cm_dir/mounts"
    echo bob >"$cm_dir/vol_owner"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    ! grep -qE '^docker (rm|volume rm|rmi)' "$cm_dir/calls" || fail "removed something: $(tr '\n' '|' <"$cm_dir/calls")"
    grep -qF 'volume codeo-alice-2bd806c9-5 belongs to bob; nothing was touched' <<<"$cm_err" || fail "stderr: $cm_err"
}

t_rm_force_gates_when_the_mount_cannot_be_read() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/inspect_fail"
    echo bob >"$cm_dir/vol_owner"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    ! grep -qE '^docker (rm|volume rm|rmi)' "$cm_dir/calls" || fail "removed something: $(tr '\n' '|' <"$cm_dir/calls")"
    grep -qF 'volume codeo-alice-2bd806c9-5 belongs to bob; nothing was touched' <<<"$cm_err" || fail "stderr: $cm_err"
}

t_rm_force_still_removes_its_own_volume_and_image() {
    cm_setup "$current"
    rm_stubs
    echo "volume some-other-volume" >"$cm_dir/mounts"
    echo alice >"$cm_dir/vol_owner"
    echo kbajpai/codeo >"$cm_dir/vol_repo"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "docker volume rm codeo-alice-2bd806c9-5"
    expect_call "docker rmi codeo-dev:codeo-alice-2bd806c9-5"
}

# A volume of another owner is refused before the container goes, with or without --force, and whatever /workspaces mounts.
t_rm_refuses_a_foreign_volume_before_removing_the_container() {
    local mount
    for mount in "volume codeo-alice-2bd806c9-5"; do
        cm_setup "$current"
        rm_stubs
        echo "$mount" >"$cm_dir/mounts"
        echo bob >"$cm_dir/vol_owner"
        cm_run rm 5 --container
        [[ "$cm_status" -eq 1 ]] || fail "$mount: exit $cm_status, want 1: $cm_err"
        ! grep -qE '^docker (rm|volume rm|rmi)' "$cm_dir/calls" || fail "$mount: removed something: $(tr '\n' '|' <"$cm_dir/calls")"
        grep -qF 'volume codeo-alice-2bd806c9-5 belongs to bob; nothing was touched' <<<"$cm_err" || fail "$mount: stderr: $cm_err"
    done
    cm_setup "$current"
    rm_stubs
    echo bob >"$cm_dir/vol_owner"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "force: exit $cm_status, want 1: $cm_err"
    ! grep -qE '^docker (rm|volume rm|rmi)' "$cm_dir/calls" || fail "force: removed something: $(tr '\n' '|' <"$cm_dir/calls")"
}

# A container whose /workspaces is not mounted from the volume of its name keeps that volume, so a volume of that name
# with no label does not stop the removal of the container.
t_rm_of_a_bind_mounted_container_ignores_an_unlabelled_volume_of_its_name() {
    cm_setup "$current"
    rm_stubs
    printf 'bind \n' >"$cm_dir/mounts"
    : >"$cm_dir/vol_owner"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "docker rm -f codeo-alice-2bd806c9-5"
    ! grep -qx 'docker volume rm codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "removed the volume: $(tr '\n' '|' <"$cm_dir/calls")"
    grep -qF 'kept volume codeo-alice-2bd806c9-5' <<<"$cm_out" || fail "stdout: $cm_out"
    # another owner's volume of that name is kept the same way
    cm_setup "$current-foreign"
    rm_stubs
    printf 'volume some-other-volume\n' >"$cm_dir/mounts"
    echo bob >"$cm_dir/vol_owner"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "foreign: exit $cm_status, err: $cm_err"
    expect_call "docker rm -f codeo-alice-2bd806c9-5"
}

t_rm_records_a_second_override_owner_found_at_the_volume() {
    cm_setup "$current"
    rm_stubs
    echo bob >"$cm_dir/owner"
    echo carol >"$cm_dir/vol_owner"
    cm_run rm 5 --override "both are out"
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -qx 'override 5 bob both are out' "$cm_dir/track" || fail "no record for bob: $(cat "$cm_dir/track")"
    grep -qx 'override 5 carol both are out' "$cm_dir/track" || fail "no record for carol: $(cat "$cm_dir/track")"
    [[ "$(grep -c '^override ' "$cm_dir/track")" -eq 2 ]] || fail "records: $(cat "$cm_dir/track")"
}

# rm_tracker_body: the curl stub serves a tracker that logs like the stub tracker.
rm_tracker_body() {
    cat >"$cm_dir/curl_body" <<'STUB'
#!/bin/bash
d=${0%/home/*}
echo "$*" >>"$d/track"
exit 0
STUB
}

# rm_repo_tracker: a tracker in the home directory that logs the CODEO_REPO_URL it runs with to $cm_dir/repo.
rm_repo_tracker() {
    printf '%s\n' '#!/bin/bash' 'd=${0%/home/*}' 'echo "${CODEO_REPO_URL-unset}" >>"$d/repo"' 'exit 0' >"$cm_home/codeo-track.sh"
    chmod +x "$cm_home/codeo-track.sh"
}

# rm_in_fork_checkout: run `codeo rm 152` from a git checkout whose origin is a fork.
rm_in_fork_checkout() {
    mkdir -p "$cm_dir/fork"
    git init -q "$cm_dir/fork" && git -C "$cm_dir/fork" remote add origin https://example.com/fork.git
    pushd "$cm_dir/fork" >/dev/null || fail "no fork dir"
    cm_run rm 152
    popd >/dev/null || true
}

t_rm_marks_against_the_default_repository_from_a_fork_checkout() {
    cm_setup "$current"
    rm_stubs_152
    rm_repo_tracker
    local saved=${CODEO_REPO_URL-}
    unset CODEO_REPO_URL
    rm_in_fork_checkout
    [[ -z "$saved" ]] || CODEO_REPO_URL=$saved
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(grep -c . "$cm_dir/repo")" -eq 3 ]] || fail "calls: $(cat "$cm_dir/repo")"
    [[ "$(sort -u "$cm_dir/repo")" == 'https://github.com/kbajpai/codeo.git' ]] || fail "repo: $(tr '\n' '|' <"$cm_dir/repo")"
}

t_rm_passes_a_set_repository_to_the_tracker_unchanged() {
    cm_setup "$current"
    rm_stubs_152
    rm_repo_tracker
    echo example.com/other >"$cm_dir/repo_label" # what the launcher labels a container made against that URL
    local saved=${CODEO_REPO_URL-} was_set=${CODEO_REPO_URL+1}
    CODEO_REPO_URL=https://example.com/other.git
    rm_in_fork_checkout
    if [[ -n "$was_set" ]]; then CODEO_REPO_URL=$saved; else unset CODEO_REPO_URL; fi
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(sort -u "$cm_dir/repo")" == 'https://example.com/other.git' ]] || fail "repo: $(tr '\n' '|' <"$cm_dir/repo")"
}

t_rm_container_fetches_missing_tracker() {
    cm_setup "$current"
    rm_stubs_152
    rm -f "$cm_home/codeo-track.sh"
    rm_tracker_body
    cm_run rm 152
    [[ "$cm_status" -eq 0 && -z "$cm_err" ]] || fail "exit $cm_status, err: $cm_err"
    [[ -x "$cm_home/codeo-track.sh" ]] || fail "tracker not installed"
    [[ "$(grep -c '^curl ' "$cm_dir/calls")" -eq 1 ]] || fail "want one curl: $(cat "$cm_dir/calls")"
    grep -q 'codeo-track.sh$' <(grep '^curl ' "$cm_dir/calls") || fail "wrong file fetched"
    local want=$'mark 152 container codeo-alice-152 removed\nmark 152 volume codeo-alice-152 removed\nmark 152 image codeo-dev:codeo-alice-152 removed'
    [[ "$(cat "$cm_dir/track" 2>/dev/null)" == "$want" ]] || fail "track: $(tr '\n' '|' <"$cm_dir/track")"
}

t_rm_container_tracker_download_fails_but_removes() {
    cm_setup "$current"
    rm_stubs_152
    rm -f "$cm_home/codeo-track.sh"
    touch "$cm_dir/curl_fail"
    cm_run rm 152
    [[ "$cm_status" -eq 0 && "$cm_out" == "removed codeo-alice-152 "* ]] || fail "exit $cm_status out=$cm_out err=$cm_err"
    [[ "$cm_err" == "codeo: note: codeo-track.sh is not in $cm_home, so the removal was not recorded on the issue (codeo update fetches it)" ]] || fail "note: $cm_err"
    [[ ! -e "$cm_home/codeo-track.sh" ]] || fail "tracker appeared"
}

t_rm_container_with_git_checkout_home_goes_ahead() {
    cm_setup "$current"
    rm_stubs_152
    mkdir -p "$cm_dir/h/codeo/.git"
    cm_nohome=1
    cm_run rm 152
    cm_nohome=""
    [[ "$cm_status" -eq 0 && "$cm_out" == "removed codeo-alice-152 "* ]] || fail "exit $cm_status out=$cm_out err=$cm_err"
    [[ -x "$cm_dir/h/.local/share/codeo/codeo-track.sh" ]] || fail "did not install tracker into ~/.local/share/codeo"
    [[ "$(ls -A "$cm_dir/h/codeo")" == ".git" ]] || fail "wrote into ~/codeo: $(ls -A "$cm_dir/h/codeo")"
}

t_rm_passes_force_and_runs_on_the_holder() {
    cm_setup "$current"
    pool_stub
    echo b >"$cm_dir/holder_out"
    cm_run rm 5 --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-pool.sh run b rm 5 --force pwd=$cm_home"
    expect_no_script_but_pool
    cm_setup "$current-2"
    pool_stub
    echo b >"$cm_dir/holder_out"
    echo 3 >"$cm_dir/run_rc"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 3 ]] || fail "remote status not returned: $cm_status"
    expect_call "codeo-pool.sh run b rm 5 pwd=$cm_home"
}

t_rm_stops_when_no_host_holds_it() {
    cm_setup "$current"
    rm_stubs
    pool_stub
    echo 'pool: no pool host holds #5' >"$cm_dir/holder_err"
    echo 3 >"$cm_dir/holder_rc"
    : >"$cm_dir/holder_out"
    cm_run rm 5
    [[ "$cm_status" -eq 1 && "$cm_err" == *'no pool host holds #5'* ]] || fail "exit $cm_status err=$cm_err"
    ! grep -q '^docker rm' "$cm_dir/calls" || fail "removed something"
}

# A host that did not answer may hold it: the lookup exits 5 and nothing is removed here, whatever the flags.
t_rm_stops_when_a_host_did_not_answer_even_with_force() {
    local flags
    for flags in "--force" "--container --force"; do
        cm_setup "$current"
        rm_stubs
        pool_stub
        touch "$cm_dir/gone"
        echo alice >"$cm_dir/vol_owner"
        printf 'codeo: skipped c: did not answer\npool: no pool host holds #5 (it may be on a host that did not answer: c)\n' >"$cm_dir/holder_err"
        echo 5 >"$cm_dir/holder_rc"
        : >"$cm_dir/holder_out"
        # shellcheck disable=SC2086
        cm_run rm 5 $flags
        [[ "$cm_status" -eq 1 && "$cm_err" == *'skipped c: did not answer'* && "$cm_err" == *'did not answer: c)'* ]] || fail "$flags: exit $cm_status err=$cm_err"
        ! grep -qE '^docker (rm|volume rm|rmi)' "$cm_dir/calls" || fail "$flags: removed something: $(cat "$cm_dir/calls")"
    done
}

t_rm_stops_when_two_hosts_hold_it_even_with_force() {
    cm_setup "$current"
    rm_stubs
    pool_stub
    echo 'pool: more than one pool host holds #5: b c; remove it from all but one' >"$cm_dir/holder_err"
    echo 1 >"$cm_dir/holder_rc"
    : >"$cm_dir/holder_out"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 && "$cm_err" == *'more than one pool host holds #5'* ]] || fail "exit $cm_status err=$cm_err"
    ! grep -q '^docker ' "$cm_dir/calls" || fail "went local: $(cat "$cm_dir/calls")"
}

# No host holds it and the container is gone: --force removes the leftover volume here, as without a pool.
t_rm_force_cleans_a_leftover_when_no_host_holds_it() {
    local flags
    # Without a kind flag the local path needs a container or sandbox to name the kind, as without a pool.
    cm_setup "$current-plain"
    rm_stubs
    pool_stub
    touch "$cm_dir/gone"
    echo 'pool: no pool host holds #5' >"$cm_dir/holder_err"
    echo 3 >"$cm_dir/holder_rc"
    : >"$cm_dir/holder_out"
    cm_run rm 5 --force
    [[ "$cm_err" == *"codeo: no container codeo-alice-2bd806c9-5 or sandbox codeo-5 found"* ]] || fail "plain --force: not the local message: $cm_err"
    for flags in "--container --force"; do
        cm_setup "$current"
        rm_stubs
        pool_stub
        touch "$cm_dir/gone"
        echo alice >"$cm_dir/vol_owner"
        echo 'pool: no pool host holds #5' >"$cm_dir/holder_err"
        echo 3 >"$cm_dir/holder_rc"
        : >"$cm_dir/holder_out"
        # shellcheck disable=SC2086
        cm_run rm 5 $flags
        [[ "$cm_status" -eq 0 ]] || fail "$flags: exit $cm_status, err: $cm_err"
        [[ "$cm_out" == *'--force: no container codeo-alice-2bd806c9-5 found; removing its volume and image anyway'* ]] || fail "$flags: out: $cm_out"
        expect_call "docker volume rm codeo-alice-2bd806c9-5"
        [[ "$cm_err" == *'no pool host holds #5'* ]] || fail "$flags: lookup message not shown: $cm_err"
    done
}

# --container without --force: the local path says its own message.
t_rm_container_without_a_holder_reports_the_local_message() {
    cm_setup "$current"
    rm_stubs
    pool_stub
    touch "$cm_dir/gone"
    echo 'pool: no pool host holds #5' >"$cm_dir/holder_err"
    echo 3 >"$cm_dir/holder_rc"
    : >"$cm_dir/holder_out"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 1 && "$cm_err" == *"codeo: no container codeo-alice-2bd806c9-5 found; nothing removed" ]] || fail "exit $cm_status err=$cm_err"
}

t_rm_refused_volume_gate_never_starts_stopped_container() {
    cm_setup "$current"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    echo bob >"$cm_dir/vol_owner"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    [[ "$cm_err" == *"volume codeo-alice-2bd806c9-5 belongs to bob"* ]] || fail "stderr: $cm_err"
    ! grep -q '^docker start ' "$cm_dir/calls" || fail "started stopped container before volume gate: $(tr '\n' '|' <"$cm_dir/calls")"
    ! grep -q '^docker restart ' "$cm_dir/calls" || fail "restarted container before volume gate: $(tr '\n' '|' <"$cm_dir/calls")"
    expect_nothing_removed
}

cases=(
    t_rm_refused_volume_gate_never_starts_stopped_container
    t_rm_ignores_another_owners_legacy_named_container
    t_rm_listing_down_nothing_found
    t_rm_refusal_stops_started_container
    t_rm_container_not_found
    t_rm_unlisted_state_not_stopped_by_us
    t_rm_one_listing_fails_needs_a_kind
    t_rm_sandbox
    t_rm_sandbox_hints
    t_rm_sandbox_force_gone
    t_rm_sandbox_no_hint_on_die
    t_rm_sandbox_no_branches_hint
    t_rm_sandbox_work_refusal_hint
    t_rm_sandbox_interrupt_replays_stderr
    t_rm_sandbox_force
    t_rm_usage
    t_rm_container_clean
    t_rm_restarts_running_container_and_reads_again
    t_rm_write_after_check_refused
    t_rm_restart_fails
    t_rm_started_container_not_restarted
    t_rm_container_untracked
    t_rm_check_prunes_and_sees_untracked
    t_rm_container_unpushed
    t_rm_container_stash
    t_rm_container_detached
    t_rm_container_detached_pushed
    t_rm_container_cuts_at_ten
    t_rm_exec_failure_is_not_clean
    t_rm_container_force
    t_rm_container_cannot_check
    t_rm_image_failure_warns
    t_rm_removal_failure_dies
    t_rm_stopped_container_started_first
    t_rm_container_detected
    t_rm_force_container_gone
    t_rm_force_missing_container_rm_succeeds
    t_rm_force_unchecked_container_counts_as_removed
    t_rm_report_joins_items
    t_rm_bind_mount_without_volume_says_nothing
    t_rm_force_failing_rm_still_listed_dies
    t_rm_pr_head_delivered
    t_rm_pr_head_detached_delivered
    t_rm_pr_fetch_fails
    t_rm_commits_under_no_ref_refuse
    t_rm_volume_failure_says_container_removed
    t_rm_container_not_found_force
    t_rm_force_volume_only
    t_rm_force_listing_fails
    t_rm_bind_mount_keeps_volume
    t_rm_bind_mount_force
    t_rm_inspect_fails
    t_rm_inspect_fails_no_restart
    t_rm_inspect_fails_stops_started_container
    t_rm_reports_a_failed_stop
    t_rm_force_does_not_report_a_failed_stop
    t_rm_container_marks
    t_rm_refused_marks_nothing
    t_rm_kept_volume_marks_container_and_image
    t_rm_sandbox_marks_nothing_in_codeo
    t_rm_tracker_failure_is_ignored
    t_rm_refuses_another_owners_container
    t_rm_refuses_even_with_force
    t_rm_override_requires_words
    t_rm_override_records_then_removes
    t_rm_without_a_login_refuses
    t_rm_with_a_failing_gh_names_the_keychain_fix
    t_rm_refuses_a_container_labelled_with_the_os_user
    t_rm_refuses_when_the_owner_cannot_be_read
    t_rm_finds_own_container
    t_rm_finds_legacy_container
    t_rm_reads_the_clone_folder_named_for_the_issue
    t_rm_repo_follows_codeo_repo_url
    t_rm_home_container_reads_the_home_folder
    t_rm_force_without_container_refuses_a_foreign_volume
    t_rm_force_without_container_removes_an_own_or_unlabeled_volume
    t_rm_force_without_container_refuses_an_unreadable_volume
    t_rm_force_gates_a_volume_the_container_does_not_mount
    t_rm_force_gates_when_the_mount_cannot_be_read
    t_rm_force_still_removes_its_own_volume_and_image
    t_rm_refuses_a_foreign_volume_before_removing_the_container
    t_rm_of_a_bind_mounted_container_ignores_an_unlabelled_volume_of_its_name
    t_rm_records_a_second_override_owner_found_at_the_volume
    t_rm_marks_against_the_default_repository_from_a_fork_checkout
    t_rm_passes_a_set_repository_to_the_tracker_unchanged
    t_rm_container_fetches_missing_tracker
    t_rm_container_tracker_download_fails_but_removes
    t_rm_container_with_git_checkout_home_goes_ahead
    t_rm_passes_force_and_runs_on_the_holder
    t_rm_stops_when_no_host_holds_it
    t_rm_stops_when_two_hosts_hold_it_even_with_force
    t_rm_stops_when_a_host_did_not_answer_even_with_force
    t_rm_force_cleans_a_leftover_when_no_host_holds_it
    t_rm_container_without_a_holder_reports_the_local_message
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
