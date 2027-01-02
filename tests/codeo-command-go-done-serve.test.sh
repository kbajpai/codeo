#!/usr/bin/env bash
# Guards .devcontainer/codeo, the host command, for the go, done and serve commands.
# Split out of tests/codeo-command.test.sh (issue #409); the stubbed host, the helpers and the tool mirror live in
# tests/fixtures/codeo-command-lib.sh. Each case is a function named in the final cases=( ... ) array.
#
#   bash tests/codeo-command-go-done-serve.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

# shellcheck source=fixtures/codeo-command-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/fixtures/codeo-command-lib.sh"
# shellcheck source=portable-helpers.sh
source "$(dirname "${BASH_SOURCE[0]}")/portable-helpers.sh"

# $scratch/waitfor <file> <ERE>: block until a line of <file>, split also at \r (spinner frames), matches. The ceiling
# (CM_WAIT_MAX seconds, default 120) only bounds a hang; a wait that reaches it records itself in $scratch/wait-timeouts.
# The default is written into the script because stubs and drivers run under env -i.
cat >"$scratch/waitfor" <<WAITFOR
#!$bash_abs
end=\$((SECONDS + \${CM_WAIT_MAX:-${CM_WAIT_MAX:-120}}))
until grep -qE -- "\$2" <(tr '\r' '\n' 2>/dev/null <"\$1"); do
    if ((SECONDS >= end)); then
        echo "waitfor: never saw /\$2/ in \$1" >>"$scratch/wait-timeouts"
        exit 1
    fi
    sleep 0.1
done
WAITFOR
chmod +x "$scratch/waitfor"

# expect_no_wait_timeout: a timeout inside a stub or driver has no one reading its status, so fail the case here.
expect_no_wait_timeout() {
    [[ -s "$scratch/wait-timeouts" ]] || return 0
    fail "$(cat "$scratch/wait-timeouts")"
    : >"$scratch/wait-timeouts"
}

t_serve_runs_script() {
    local sub
    for sub in install uninstall check; do
        cm_setup "$current-$sub"
        cd "$cm_dir/h"
        cm_run serve "$sub"
        cd "$repo"
        [[ "$cm_status" -eq 0 ]] || fail "$sub: exit $cm_status"
        expect_call "codeo-serve.sh $sub pwd=$cm_home"
    done
}

# cm_pool_stub: a logging codeo-pool.sh in the home directory, like the other script stubs.
cm_pool_stub() {
    cp "$cm_home/codeo-serve.sh" "$cm_home/codeo-pool.sh"
}

t_serve_pool_verbs_run_scripts() {
    local line which
    for line in "pool:add a me@h:2222" "pool:add a me@h" "pool:remove a" "pool:hosts" "pool:hosts --plain" \
        "serve:authorize ssh-ed25519 AAAAC3Nz+/= a" "serve:authorize ssh-ed25519 AAAAC3Nz+/= a alice" "serve:deauthorize ssh-ed25519 AAAAC3Nz+/=" "serve:holds 5"; do
        which=${line%%:*}
        cm_setup "$current-${line//[^a-z0-9]/_}"
        cm_pool_stub
        cd "$cm_dir/h"
        # shellcheck disable=SC2086
        cm_run serve ${line#*:}
        cd "$repo"
        [[ "$cm_status" -eq 0 ]] || fail "$line: exit $cm_status, err: $cm_err"
        expect_call "codeo-$which.sh ${line#*:} pwd=$cm_home"
    done
}

t_serve_pool_bad_arguments_are_usage_errors() {
    local a
    for a in "add" "add a" "add a me@h x" "add A me@h" "add a me" "add a @h" "add a me@" "add a me@h:0" "add a me@h:123456" "add a me@-h" "add a -u@h" \
        "add 1a me@h" "add aaaaaaaaaaaaaaaaaaaaaaaaa me@h" "remove" "remove a b" "remove A" "hosts x" "hosts --plain extra" \
        "authorize" "authorize ssh-ed25519 AAAA" "authorize ssh-ed25519 AA!A a" "authorize ssh-ed25519 AAAA A" "authorize ssh-ed25519 AAAA a b c" "authorize ssh-ed25519 AAAA a -b" "authorize ssh-ed25519 AAAA a a;b" \
        "deauthorize ssh-ed25519" "deauthorize ssh-ed25519 AA!A" "holds" "holds 0" "holds 05" "holds x" "holds 5 6" "holds 5 a b" "sync extra" "register" "register BAD acme/app main" "register ok bad main" "holder 5" "run a shell 5"; do
        cm_setup "$current"
        # shellcheck disable=SC2086
        cm_run serve $a
        [[ "$cm_status" -eq 2 ]] || fail "serve $a: exit $cm_status, want 2"
        [[ "$cm_err" == "usage: "* ]] || fail "serve $a: stderr: $cm_err"
        expect_no_script
    done
}

t_serve_downloads_missing_pool_script() {
    cm_setup "$current"
    rm -f "$cm_home/codeo-pool.sh"
    cm_run serve hosts
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q "^curl --connect-timeout 10 --max-time 60 -fsSL -o $cm_home/.* https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-pool.sh\$" "$cm_dir/calls" || fail "no download"
    [[ -x "$cm_home/codeo-pool.sh" ]] || fail "not installed executable"
}

t_serve_bad_arguments_are_usage_errors() {
    local a
    for a in "" "install extra" "start 5 x" "request" "check --bogus" "Install"; do
        cm_setup "$current"
        # shellcheck disable=SC2086
        cm_run serve $a
        [[ "$cm_status" -eq 2 ]] || fail "serve $a: exit $cm_status, want 2"
        [[ "$cm_err" == "usage: "* ]] || fail "serve $a: stderr: $cm_err"
        expect_no_script
    done
}

t_serve_downloads_missing_script() {
    cm_setup "$current"
    rm -f "$cm_home/codeo-serve.sh"
    cm_run serve check
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q "^curl --connect-timeout 10 --max-time 60 -fsSL -o $cm_home/.* https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-serve.sh\$" "$cm_dir/calls" || fail "no download"
    [[ -x "$cm_home/codeo-serve.sh" ]] || fail "not installed executable"
}

t_serve_pool_verbs_fetch_only_the_pool_script() {
    cm_setup "$current"
    rm -f "$cm_home/codeo-serve.sh" "$cm_home/codeo-pool.sh"
    printf 'codeo-serve.sh\n' >"$cm_dir/missing"
    cm_run serve hosts
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ -x "$cm_home/codeo-pool.sh" ]] || fail "pool script not fetched"
}

t_serve_home_beats_codeo_home_for_the_role() {
    cm_setup "$current"
    mkdir -p "$cm_dir/sh"
    printf 'name=w1\n' >"$cm_dir/sh/serve.conf"
    CODEO_SERVE_HOME="$cm_dir/sh" cm_run home
    [[ $cm_status -eq 1 ]] || fail "status $cm_status"
    [[ "$cm_err" == "codeo: home: this host is a worker (w1); run codeo home on the controller" ]] || fail "stderr: $cm_err"
    expect_no_script
}

t_go_help_lists_seven_steps_and_the_keychain_rule() {
    cm_setup "$current"
    cm_run go --help
    [[ "$cm_status" -eq 0 ]] || fail "go --help exit $cm_status"
    [[ "$cm_out" == *"home, branch, board, leases, init, verify, container"* ]] || fail "go help lacks the seven steps"
    [[ "$cm_out" != *"keychain, home"* ]] || fail "go help still lists keychain as a step"
    local rest="${cm_out#*login keychain}"
    [[ "$rest" != "$cm_out" && "$rest" != *"login keychain"* ]] || fail "go help must hold 'login keychain' exactly once"
    cm_run done --help
    [[ "$cm_status" -eq 0 ]] || fail "done --help exit $cm_status"
    [[ "$cm_out" == *"needs no keychain"* ]] || fail "done help lacks 'needs no keychain'"
}

t_go_prints_the_resolved_name() {
    go_setup "$current"
    cm_keychain
    STUB_OSUSER=nobody STUB_LOGIN=Carol.Smith done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'container: codeo-carol-smith-8a881d04-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "stdout: $cm_out"
}

t_go_refuses_an_unowned_container() {
    go_setup "$current"
    cm_keychain
    echo 3 >"$cm_dir/hl_rc"
    echo codeo-carol-smith-8a881d04-5 >"$cm_dir/psnames"
    : >"$cm_dir/owner"
    STUB_LOGIN=Carol.Smith done_run go 5
    [[ "$cm_status" -ne 0 ]] || fail "go succeeded: $cm_out"
    [[ "$cm_err" == *"codeo-carol-smith-8a881d04-5 has no owner label"* ]] || fail "stderr: $cm_err"
    [[ "$cm_out" != *"container: "* ]] || fail "stdout: $cm_out"
}

t_done_removes_when_every_proof_passes() {
    done_setup "$current"
    done_run done 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "docker rm -f codeo-alice-2bd806c9-5"
    expect_call "docker volume rm codeo-alice-2bd806c9-5"
    [[ "$cm_out" == "removed codeo-alice-2bd806c9-5"* ]] || fail "stdout: $cm_out"
    expect_call "cleanup.sh prove 5 pwd=$cm_dir/clone"
    expect_call "git -C $cm_dir/clone fetch -q origin"
    local got
    got=$(grep -E '^(cleanup|intake)\.sh (record|commit)' "$cm_dir/calls")
    [[ "$got" == "cleanup.sh record 5 pwd=$cm_dir/clone"$'\n'"intake.sh commit cleanup docs(codeo): cleanup removal recorded for #5 pwd=$cm_dir/clone" ]] || fail "record calls: $got"
    ! grep -qE '^(claude|gh) ' "$cm_dir/calls" || fail "claude or gh called"
}

t_done_names_the_failed_proof_and_removes_nothing() {
    local p
    for p in issue pull-request branch dossier lease; do
        done_setup "$current-$p"
        printf '5\tfailed\t%s\n' "$p" >"$cm_dir/prove_out"
        done_run done 5 --container
        [[ "$cm_status" -eq 1 ]] || fail "$p: exit $cm_status"
        grep -qxF "codeo: done: #5 is not finished: $p failed; nothing removed" "$cm_dir/err" || fail "$p: stderr: $cm_err"
        ! grep -q '^docker' "$cm_dir/calls" || fail "$p: docker called"
        ! grep -qE 'cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "$p: recorded"
    done
}

t_done_proves_locally_removes_remotely_and_records_locally() {
    done_setup "$current"
    pool_stub
    echo b >"$cm_dir/holder_out"
    done_run done 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local got
    got=$(grep -E '^(cleanup|intake|codeo-pool)\.sh' "$cm_dir/calls")
    [[ "$got" == "cleanup.sh prove 5 pwd=$cm_dir/clone"$'\n'"codeo-pool.sh holder 5 pwd=$cm_home"$'\n'"codeo-pool.sh run b rm 5 pwd=$cm_home"$'\n'"cleanup.sh record 5 pwd=$cm_dir/clone"$'\n'"intake.sh commit cleanup docs(codeo): cleanup removal recorded for #5 pwd=$cm_dir/clone" ]] ||
        fail "order: $got"
    expect_no_script_but_pool
}

t_done_remote_failure_records_nothing() {
    done_setup "$current"
    pool_stub
    echo b >"$cm_dir/holder_out"
    echo 4 >"$cm_dir/run_rc"
    done_run done 5
    [[ "$cm_status" -eq 4 ]] || fail "exit $cm_status"
    ! grep -qE 'cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "recorded"
}

t_done_removes_nothing_when_the_proof_fails() {
    done_setup "$current"
    pool_stub
    echo b >"$cm_dir/holder_out"
    printf '5\tfailed\tbranch\n' >"$cm_dir/prove_out"
    done_run done 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    ! grep -q '^codeo-pool.sh' "$cm_dir/calls" || fail "asked the pool before the proof: $(cat "$cm_dir/calls")"
    ! grep -qE 'cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "recorded"
}

t_done_local_holder_removes_here() {
    done_setup "$current"
    pool_stub
    done_run done 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "docker rm -f codeo-alice-2bd806c9-5"
    [[ "$(grep -c '^codeo-pool.sh holder' "$cm_dir/calls")" -eq 1 ]] || fail "holder asked twice: $(cat "$cm_dir/calls")"
}

t_done_unsaved_work_still_refuses() {
    done_setup "$current"
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    done_run done 5 --container
    expect_refused abc1234
    grep -qF 'holds work that exists only there' <<<"$cm_err" || fail "not rm's line: $cm_err"
    ! grep -qE 'cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "recorded"
}

t_done_container_not_found_records_nothing() {
    done_setup "$current"
    touch "$cm_dir/gone" "$cm_dir/start_fail"
    done_run done 5 --container
    [[ "$cm_status" -eq 1 ]] && grep -qxF "codeo: no container codeo-alice-2bd806c9-5 found; nothing removed" "$cm_dir/err" || fail "$cm_status $cm_err"
    ! grep -qE 'cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "recorded"
}

t_done_record_failure_warns_and_exits_zero() {
    done_setup "$current"
    touch "$cm_dir/record_fail"
    done_run done 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status"
    grep -qxF "codeo: warning: #5 was removed but the removal was not recorded: cleanup: no origin" "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -q 'intake.sh' "$cm_dir/calls" || fail "committed after a failed record"
}

t_done_passes_the_kind_flag_to_rm() {
    done_setup "$current"
    done_run done 5 --sandbox
    expect_call "codeo-sandbox.sh end 5 pwd=$cm_home"
    ! grep -q -- '--force' "$cm_dir/calls" || fail "force passed"
    local got
    got=$(grep -E '^(cleanup|intake)\.sh (record|commit)' "$cm_dir/calls")
    [[ "$got" == "cleanup.sh record 5 pwd=$cm_dir/clone"$'\n'"intake.sh commit cleanup docs(codeo): cleanup removal recorded for #5 pwd=$cm_dir/clone" ]] || fail "sandbox record calls: $got"
}

t_done_sandbox_end_failure_records_nothing() {
    done_setup "$current"
    echo 7 >"$cm_dir/status"
    done_run done 5 --sandbox
    [[ "$cm_status" -eq 7 ]] || fail "exit $cm_status, want 7"
    ! grep -qE 'cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "recorded"
}

t_done_never_passes_force() {
    done_setup "$current"
    done_run done 5 --force
    [[ "$cm_status" -eq 2 && "$cm_err" == usage:* ]] || fail "$cm_status $cm_err"
    [[ ! -s "$cm_dir/calls" ]] || fail "calls: $(cat "$cm_dir/calls")"
}

t_done_dies_with_codeo_roots_line() {
    done_setup "$current"
    rm -f "$cm_dir/plug/scripts/lock.sh"
    done_run done 5 --container
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$cm_err" == "codeo: codeo-root: CODEO_ROOT=$cm_dir/plug has no scripts/lock.sh" ]] || fail "stderr: $cm_err"
    ! grep -q '^docker' "$cm_dir/calls" || fail "docker called"
}

# execs: the "exec home" calls of the run, one per line, without their pwd.
done_execs() { grep '^codeo-container.sh exec home ' "$cm_dir/calls" | sed -e 's/^codeo-container.sh exec home //' -e 's/ pwd=.*$//' || true; }

t_done_runs_in_the_home_container() {
    done_container_setup "$current"
    cm_cwd="$cm_dir/h"
    done_run done 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local root="$cm_dir/plug" got want
    got=$(done_execs)
    want="bash .devcontainer/scripts/codeo-root.sh"$'\n'"git fetch -q origin"$'\n'"bash $root/scripts/cleanup.sh prove 5"$'\n'"bash $root/scripts/cleanup.sh record 5"$'\n'"bash $root/scripts/intake.sh commit cleanup docs(codeo): cleanup removal recorded for #5"
    [[ "$got" == "$want" ]] || fail "exec calls: $got"
    [[ "$(grep -m1 '^docker ' "$cm_dir/calls")" == "docker ps -a --format {{.Names}}" ]] || fail "first docker call: $(cat "$cm_dir/calls")"
    expect_call "docker rm -f codeo-alice-2bd806c9-5"
    [[ "$(grep -n -m1 'docker rm -f' "$cm_dir/calls" | cut -d: -f1)" -lt "$(grep -n -m1 'cleanup.sh record' "$cm_dir/calls" | cut -d: -f1)" ]] || fail "removal not before record"
    ! grep -qE '^(claude|gh) ' "$cm_dir/calls" || fail "claude or gh called"
}

t_done_precedence_explicit_clone_beats_the_container() {
    done_container_setup "$current"
    CODEO_HOME_CLONE="$cm_dir/clone"
    cm_cwd="$cm_dir/h"
    done_run done 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ -z "$(done_execs)" ]] || fail "used the container: $(done_execs)"
    expect_call "cleanup.sh prove 5 pwd=$cm_dir/clone"
}

t_done_precedence_container_beats_the_current_directory() {
    done_container_setup "$current"
    cm_cwd="$cm_dir/clone"
    done_run done 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(done_execs)" == *"cleanup.sh prove 5"* ]] || fail "not the container: $(cat "$cm_dir/calls")"
}

t_done_uses_the_current_directory_without_a_container() {
    done_container_setup "$current"
    : >"$cm_dir/psnames"
    cm_cwd="$cm_dir/clone"
    done_run done 5 --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ -z "$(done_execs)" ]] || fail "used the container: $(done_execs)"
    expect_call "cleanup.sh prove 5 pwd=$cm_dir/clone"
}

t_done_stopped_home_is_started_by_exec() {
    done_container_setup "$current"
    echo exited >"$cm_dir/dstate"
    cm_cwd="$cm_dir/h"
    done_run done 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ -n "$(done_execs)" ]] || fail "no exec home call"
    ! grep -qE '^docker (start|restart) codeo-alice-2bd806c9-home' "$cm_dir/calls" || fail "done started the home itself: $(cat "$cm_dir/calls")"
}

t_done_locked_keychain_in_container_mode_goes_on() {
    done_container_setup "$current"
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    echo 36 >"$cm_dir/security_status"
    cm_cwd="$cm_dir/h"
    done_run done 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    if grep -q "keychain is locked" <<<"$cm_err"; then fail "keychain line present: $cm_err"; fi
    grep -q 'cleanup.sh prove 5' "$cm_dir/calls" || fail "no prove: $(cat "$cm_dir/calls")"
    ! grep -q '^security' "$cm_dir/calls" || fail "security called: $(cat "$cm_dir/calls")"
}

t_done_locked_keychain_in_clone_mode_goes_on() {
    done_container_setup "$current"
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    echo 36 >"$cm_dir/security_status"
    : >"$cm_dir/psnames"
    cm_cwd="$cm_dir/clone"
    done_run done 5 --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    if grep -q "keychain is locked" <<<"$cm_err"; then fail "keychain line present: $cm_err"; fi
    grep -q 'cleanup.sh prove 5' "$cm_dir/calls" || fail "no prove: $(cat "$cm_dir/calls")"
    ! grep -q '^security' "$cm_dir/calls" || fail "security called: $(cat "$cm_dir/calls")"
}

t_done_without_any_home_says_what_to_run() {
    done_container_setup "$current"
    : >"$cm_dir/psnames"
    cm_cwd="$cm_dir/h"
    done_run done 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF "codeo: done: no home container and no home checkout: run codeo home, sign in to claude in it with codeo shell home, then run this again" "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -q 'cleanup.sh' "$cm_dir/calls" || fail "cleanup called"
}

t_done_docker_down_falls_to_the_clone() {
    done_container_setup "$current"
    touch "$cm_dir/ps_fail"
    cm_cwd="$cm_dir/clone"
    done_run done 5 --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ -z "$(done_execs)" ]] || fail "used the container: $(done_execs)"
    expect_call "cleanup.sh prove 5 pwd=$cm_dir/clone"
}

t_done_legacy_home_name_is_found() {
    done_container_setup "$current"
    printf 'codeo-5\ncodeo-home\n' >"$cm_dir/psnames"
    cm_cwd="$cm_dir/h"
    done_run done 5 --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(done_execs)" == *"cleanup.sh prove 5"* ]] || fail "not the container: $(cat "$cm_dir/calls")"
}

# go_setup: done_setup's home clone and stub plugin root, plus real jq, a claude stub (prints $d/claude_out,
# exits $d/claude_rc, and when it runs moves the lookup state to has_after/branches_after, as a pushed branch
# would) and board.sh/config.sh stubs (board.sh prints $d/board_status, exits $d/board_rc).
go_setup() {
    done_setup "$1"
    rm -f "$cm_dir/bin/jq"
    cat >"$cm_dir/bin/claude" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "claude $* pwd=$(pwd)" >>"$d/calls"
echo "${CODEO_LAUNCH-unset}" >"$d/claude_launch"
if [[ -e "$d/has_after" ]]; then cp "$d/has_after" "$d/has"; cp "$d/branches_after" "$d/branches"; fi
[[ ! -e "$d/claude_err" ]] || cat "$d/claude_err" >&2
cat "$d/claude_out"
exit "$(cat "$d/claude_rc")"
STUB
    chmod +x "$cm_dir/bin/claude"
    printf '{"subtype":"success","is_error":false,"result":"all done","permission_denials":[]}\n' >"$cm_dir/claude_out"
    echo 0 >"$cm_dir/claude_rc"
    printf 'feat/5-x\n' >"$cm_dir/has_after"
    printf 'feat/5-x\n' >"$cm_dir/branches_after"
    echo Ready >"$cm_dir/board_status"
    cat >"$cm_dir/plug/scripts/board.sh" <<'STUB'
#!/bin/bash
d=${0%/plug/*}
echo "board.sh $* pwd=$(pwd)" >>"$d/calls"
[[ ! -e "$d/board_warn" ]] || cat "$d/board_warn" >&2
[[ "$1" != status ]] || cat "$d/board_status"
if [[ "$1" == set && -e "$d/board_set_rc" ]]; then echo "board refused the move" >&2; exit "$(cat "$d/board_set_rc")"; fi
exit "$(cat "$d/board_rc" 2>/dev/null || echo 0)"
STUB
    cat >"$cm_dir/plug/scripts/intake.sh" <<'STUB'
#!/bin/bash
d=${0%/plug/*}
echo "intake.sh $* pwd=$(pwd)" >>"$d/calls"
if [[ "$1" == lease ]]; then
    [[ ! -e "$d/lease_out" ]] || cat "$d/lease_out"
    exit "$(cat "$d/lease_rc" 2>/dev/null || echo 0)"
fi
exit 0
STUB
    cat >"$cm_dir/clone/.devcontainer/scripts/home-launch.sh" <<'STUB'
#!/bin/bash
d=${PWD%/clone}
echo "home-launch.sh $* pwd=$(pwd)" >>"$d/calls"
if [[ "$1" == ping ]]; then
    [[ ! -e "$d/ping_out" ]] || cat "$d/ping_out"
    [[ ! -e "$d/ping_err" ]] || cat "$d/ping_err" >&2
    exit "$(cat "$d/ping_rc" 2>/dev/null || echo 0)"
fi
[[ ! -e "$d/hl_err" ]] || cat "$d/hl_err" >&2
[[ ! -e "$d/hl_lock" ]] || echo 36 >"$d/security_status"
if [[ -e "$d/hl_rc" ]]; then exit "$(cat "$d/hl_rc")"; fi
hl_host=${HL_HOST:-pool2}
[[ ! -e "$d/hl_host" ]] || hl_host=$(cat "$d/hl_host")
echo "home-launch: started on $hl_host"
exit 0
STUB
    cat >"$cm_dir/plug/scripts/config.sh" <<'STUB'
#!/bin/bash
d=${0%/plug/*}
echo "config.sh $*" >>"$d/calls"
case "$2" in
    *ready*) cat "$d/ready_name" 2>/dev/null || echo Ready ;;
    *) cat "$d/backlog_name" 2>/dev/null || echo Backlog ;;
esac
STUB
}

# go_container_setup <name>: go_setup's stubs for a host whose home is the container.
go_container_setup() {
    go_setup "$1"
    done_container_stubs
}

# go_docker_config <json>: the Docker config of the scratch HOME.
go_docker_config() {
    mkdir -p "$cm_dir/h/.docker"
    printf '%s\n' "$1" >"$cm_dir/h/.docker/config.json"
}

# go_locked: a locked login keychain on a Mac.
go_locked() {
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    echo 36 >"$cm_dir/security_status"
}

go_calls() { grep -E '^(security|board\.sh|claude|codeo-container\.sh|home-launch\.sh|intake\.sh lease)' "$cm_dir/calls"; }

t_go_runs_the_steps_in_order() {
    go_setup "$current"
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local want="security show-keychain-info $cm_dir/h/Library/Keychains/login.keychain-db
board.sh status 5 pwd=$cm_dir/clone
intake.sh lease list --tsv pwd=$cm_dir/clone
claude -p /codeo:init #5 --approved --output-format json --permission-prompts none --allowedTools Skill Read Glob Grep Write Edit Bash pwd=$cm_dir/clone
home-launch.sh start 5 feat/5-x --engine claude pwd=$cm_dir/clone"
    [[ "$(go_calls)" == "$want" ]] || fail "calls: $(go_calls)"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "stdout: $cm_out"
}

t_go_ready_card_is_not_moved() {
    go_setup "$current"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -q '^board.sh set' "$cm_dir/calls" || fail "card moved"
    grep -q '^claude ' "$cm_dir/calls" || fail "no claude call"
}

t_go_missing_jq_stops_before_the_board() {
    go_setup "$current"
    rm -f "$cm_dir/bin/jq" "$cm_dir/sys/jq"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF "codeo: go: home: jq is not installed" "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -qE '^(board.sh|claude|codeo-container)' "$cm_dir/calls" || fail "later step ran: $(cat "$cm_dir/calls")"
}

t_go_missing_claude_stops_before_the_board() {
    go_setup "$current"
    rm -f "$cm_dir/bin/claude"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF "codeo: go: home: claude is not installed" "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -qE '^(board.sh|codeo-container)' "$cm_dir/calls" || fail "later step ran: $(cat "$cm_dir/calls")"
}

t_go_without_a_board_skips_the_move() {
    go_setup "$current"
    echo 3 >"$cm_dir/board_rc"
    echo "board: not configured" >"$cm_dir/board_status"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_err" == *"codeo: note: go: board: not configured, skipped"* ]] || fail "stderr: $cm_err"
    ! grep -q '^board.sh set' "$cm_dir/calls" || fail "card moved"
    grep -q '^claude ' "$cm_dir/calls" || fail "no claude call"
}

t_go_existing_branch_stops_before_the_board() {
    go_setup "$current"
    printf 'feat/5-old\n' >"$cm_dir/branches"
    printf 'feat/5-old\n' >"$cm_dir/has"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -q '^codeo: go: branch: .*feat/5-old.*codeo issue 5 feat/5-old.*/codeo:init #5' "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -qE '^(board.sh|claude|codeo-container)' "$cm_dir/calls" || fail "later step ran: $(cat "$cm_dir/calls")"
}

t_go_stops_on_each_init_failure() {
    local c
    for c in exit nonjson subtype denied nobranch two; do
        go_setup "$current-$c"
        case $c in
            exit) echo 1 >"$cm_dir/claude_rc" ;;
            nonjson) echo 'not json at all' >"$cm_dir/claude_out" ;;
            subtype) echo '{"subtype":"error_max_turns","is_error":false,"result":"ran out"}' >"$cm_dir/claude_out" ;;
            denied) rm -f "$cm_dir/has_after" "$cm_dir/branches_after"
                echo '{"subtype":"success","is_error":false,"result":"blocked","permission_denials":[{"tool_name":"Bash"},{"tool_name":"Write"}]}' >"$cm_dir/claude_out" ;;
            nobranch) rm -f "$cm_dir/has_after" "$cm_dir/branches_after"
                echo '{"subtype":"success","is_error":false,"result":"Which scope do you want?"}' >"$cm_dir/claude_out" ;;
            two) printf 'feat/5-x\nfeat/5-y\n' >"$cm_dir/has_after"; cp "$cm_dir/has_after" "$cm_dir/branches_after" ;;
        esac
        done_run go 5
        [[ "$cm_status" -eq 1 ]] || fail "$c: exit $cm_status"
        local c_line
        c_line=$(grep -m1 '^codeo: ' "$cm_dir/err" || true)
        [[ "$c_line" == "codeo: go: init: "* || "$c_line" == "codeo: go: verify: "* ]] || fail "$c: stderr: $cm_err"
        [[ "$(grep -c '^codeo: ' "$cm_dir/err")" -eq 1 ]] || fail "$c: not one codeo line: $cm_err"
        ! grep -q '^codeo-container.sh' "$cm_dir/calls" || fail "$c: container step ran"
        case $c in
            exit) [[ "$c_line" == "codeo: go: init: claude exited 1" ]] || fail "$c: $cm_err" ;;
            nonjson) grep -q 'not JSON' <<<"$cm_err" || fail "$c: $cm_err" ;;
            subtype) grep -q 'error_max_turns' <<<"$cm_err" && grep -q '^    ran out$' "$cm_dir/err" || fail "$c: $cm_err" ;;
            denied) [[ "$c_line" == "codeo: go: init: the run was denied permission (Bash, Write)" ]] && grep -q '^    blocked$' "$cm_dir/err" || fail "$c: $cm_err" ;;
            nobranch) grep -q '^codeo: go: verify: ' "$cm_dir/err" && grep -q '^    Which scope do you want?$' "$cm_dir/err" || fail "$c: $cm_err" ;;
            two) grep -q '^codeo: go: verify: .*feat/5-x feat/5-y' "$cm_dir/err" || fail "$c: $cm_err" ;;
        esac
    done
}

t_go_recovered_denial_starts_the_container() {
    local c want
    for c in one two unknown; do
        go_setup "$current-$c"
        case $c in
            one) want="Bash"
                echo '{"subtype":"success","is_error":false,"result":"all done","permission_denials":[{"tool_name":"Bash"}]}' >"$cm_dir/claude_out" ;;
            two) want="Bash, Write"
                echo '{"subtype":"success","is_error":false,"result":"all done","permission_denials":[{"tool_name":"Bash"},{"tool_name":"Write"}]}' >"$cm_dir/claude_out" ;;
            unknown) want="unknown, unknown"
                echo '{"subtype":"success","is_error":false,"result":"all done","permission_denials":[{"x":1},"Bash"]}' >"$cm_dir/claude_out" ;;
        esac
        done_run go 5
        [[ "$cm_status" -eq 0 ]] || fail "$c: exit $cm_status, err: $cm_err"
        [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "$c: stdout: $cm_out"
        [[ "$(grep -c "^codeo: note: go: init: recovered from permission denial(s) ($want)\$" "$cm_dir/err")" -eq 1 ]] || fail "$c: stderr: $cm_err"
        ! grep -q '^codeo: go: ' "$cm_dir/err" || fail "$c: a failure line: $cm_err"
        ! grep -qi 'jq:' "$cm_dir/err" || fail "$c: raw jq error: $cm_err"
        grep -q '^home-launch.sh start 5 feat/5-x' "$cm_dir/calls" || fail "$c: container not started: $(cat "$cm_dir/calls")"
    done
}

t_go_denied_run_without_a_branch_has_no_sign_out_hint() {
    go_container_setup "$current"
    rm -f "$cm_dir/has_after" "$cm_dir/branches_after"
    echo '{"subtype":"success","is_error":false,"result":"blocked","permission_denials":[{"tool_name":"Bash"}]}' >"$cm_dir/claude_out"
    cm_cwd="$cm_dir/h"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF 'codeo: go: init: the run was denied permission (Bash)' "$cm_dir/err" &&
        grep -qxF '    blocked' "$cm_dir/err" &&
        ! grep -q 'sign in with codeo shell home' "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -q 'home-launch.sh start' "$cm_dir/calls" || fail "container step ran"
}

t_go_denials_with_several_branches_is_the_verify_line() {
    go_setup "$current"
    printf 'feat/5-x\nfeat/5-y\n' >"$cm_dir/has_after"
    cp "$cm_dir/has_after" "$cm_dir/branches_after"
    echo '{"subtype":"success","is_error":false,"result":"all done","permission_denials":[{"tool_name":"Bash"}]}' >"$cm_dir/claude_out"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$(grep -c '^codeo: ' "$cm_dir/err")" -eq 1 ]] || fail "not one codeo line: $cm_err"
    grep -q '^codeo: go: verify: several branches hold .codeo/5/init.md (feat/5-x feat/5-y)' "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -q '^home-launch.sh' "$cm_dir/calls" || fail "container step ran"
}

t_go_unsuccessful_run_in_the_home_container_keeps_the_hint() {
    go_container_setup "$current"
    echo '{"subtype":"error_max_turns","is_error":false,"result":"ran out"}' >"$cm_dir/claude_out"
    cm_cwd="$cm_dir/h"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF "codeo: go: init: the run did not succeed (error_max_turns)" "$cm_dir/err" || fail "stderr: $cm_err"
    [[ "$(tail -n 1 "$cm_dir/err")" == "codeo: go: init: if claude is signed out, sign in with codeo shell home" ]] || fail "stderr: $cm_err"
}

t_go_names_the_retry_when_the_label_read_fails_after_the_start() {
    go_setup "$current"
    echo 3 >"$cm_dir/hl_rc"
    echo codeo-5 >"$cm_dir/psnames"
    touch "$cm_dir/label_fail"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^codeo: go: container: .*the branch is pushed.*codeo go 5 again' <<<"$cm_err" || fail "stderr: $cm_err"
}

t_go_names_the_refusal_when_the_started_container_is_not_the_callers() {
    go_setup "$current"
    echo 3 >"$cm_dir/hl_rc"
    echo codeo-alice-2bd806c9-5 >"$cm_dir/psnames"
    echo bob >"$cm_dir/owner"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q 'belongs to bob' <<<"$cm_err" || fail "no refusal naming the owner: $cm_err"
    grep -q '^codeo: go: container: the container started; see the line above.*codeo go 5 again' <<<"$cm_err" || fail "stderr: $cm_err"
    [[ "$cm_err" != *"owner could not be read"* ]] || fail "misleading line: $cm_err"
}

t_go_container_failure_says_how_to_retry() {
    go_setup "$current"
    echo 3 >"$cm_dir/hl_rc"
    echo 1 >"$cm_dir/status"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_err" == *"codeo: go: container: codeo issue 5 feat/5-x failed; the branch is pushed: retry with codeo issue 5 feat/5-x" ]] || fail "stderr: $cm_err"
}

t_go_fallback_names_an_unanswering_pool_host() {
    go_setup "$current"
    pool_stub
    printf 'role=controller\n' >"$cm_home/serve.conf"
    printf 'b eng 10.0.0.2 22\n' >"$cm_home/pool.conf"
    echo 3 >"$cm_dir/hl_rc"
    echo "home-launch: no host answered" >"$cm_dir/hl_err"
    echo 5 >"$cm_dir/holder_rc"
    echo "codeo: no pool host holds #5 (it may be on a host that did not answer: b); codeo shell|rm|done 5 --sandbox acts on a local sandbox" >"$cm_dir/holder_err"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(tail -n 1 "$cm_dir/err")" == "codeo: go: container: codeo issue 5 feat/5-x failed; the branch is pushed: a pool host did not answer (b): retry with codeo issue 5 feat/5-x once it does, or drop it from the pool with codeo serve remove b" ]] || fail "stderr: $cm_err"
    grep -q 'no pool host holds #5' "$cm_dir/err" || fail "lookup text not relayed: $cm_err"
}

t_go_fallback_failure_without_a_host_that_did_not_answer_is_unchanged() {
    go_setup "$current"
    echo 3 >"$cm_dir/hl_rc"
    echo 1 >"$cm_dir/status"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(tail -n 1 "$cm_dir/err")" == "codeo: go: container: codeo issue 5 feat/5-x failed; the branch is pushed: retry with codeo issue 5 feat/5-x" ]] || fail "stderr: $cm_err"
}

t_go_passes_kind_and_yes_to_issue() {
    go_setup "$current"
    done_run go 5 --sandbox --yes
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh issue 5 feat/5-x --yes pwd=$cm_home"
}

t_go_passes_yes_to_issue_on_the_fallback() {
    go_setup "$current"
    echo 3 >"$cm_dir/hl_rc"
    done_run go 5 --yes
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-container.sh issue 5 feat/5-x --yes pwd=$cm_home"
}

# expect_keychain_refusal <who>: go refused with the locked-keychain line naming <who>, and ran no board.sh, claude,
# intake.sh or home-launch.sh start.
expect_keychain_refusal() {
    local want="codeo: go: home: the login keychain is locked, and $1 reads it; unlock it, then run this again: security -v unlock-keychain ~/Library/Keychains/login.keychain-db"
    [[ "$cm_status" -eq 1 ]] || fail "status $cm_status, err: $cm_err"
    [[ "${cm_err##*$'\n'}" == "$want" ]] || fail "stderr: $cm_err"
    [[ "$cm_err" == *"[1/7] home  failed"* ]] || fail "no failed home step: $cm_err"
    [[ -z "$cm_out" ]] || fail "stdout: $cm_out"
    ! grep -qE '^(board\.sh|claude|intake\.sh|home-launch\.sh start)' "$cm_dir/calls" || fail "a later step ran: $(cat "$cm_dir/calls")"
}

t_go_keychain_locked_clone_mode_refuses_naming_claude() {
    go_setup "$current"
    go_locked
    done_run go 5
    expect_keychain_refusal "claude on this host"
    [[ "$(wc -l <"$cm_dir/calls")" -eq 1 ]] || fail "calls: $(cat "$cm_dir/calls")"
    [[ "$(cat "$cm_dir/calls")" == "security show-keychain-info $cm_dir/h/Library/Keychains/login.keychain-db" ]] || fail "calls: $(cat "$cm_dir/calls")"
}

t_go_keychain_locked_clone_mode_with_sandbox_still_names_claude() {
    go_setup "$current"
    go_locked
    done_run go 5 --sandbox
    expect_keychain_refusal "claude on this host"
}

t_go_keychain_locked_container_sandbox_refuses_naming_sbx() {
    go_container_setup "$current"
    go_locked
    done_run go 5 --sandbox
    expect_keychain_refusal sbx
    ! grep -q '^home-launch.sh ping' "$cm_dir/calls" || fail "ping ran: $(cat "$cm_dir/calls")"
    go_container_setup "$current-d"
    go_locked
    echo sandbox >"$cm_home/default"
    done_run go 5
    expect_keychain_refusal sbx
    ! grep -q '^home-launch.sh ping' "$cm_dir/calls" || fail "ping ran (saved default): $(cat "$cm_dir/calls")"
}

t_go_keychain_locked_container_service_answers_goes_on() {
    go_container_setup "$current"
    go_locked
    go_docker_config '{}'
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local p s
    p=$(grep -n '^home-launch.sh ping' "$cm_dir/calls" | head -n 1 | cut -d: -f1)
    s=$(grep -n '^home-launch.sh start 5 feat/5-x' "$cm_dir/calls" | head -n 1 | cut -d: -f1)
    [[ -n "$p" && -n "$s" && "$p" -lt "$s" ]] || fail "ping/start order: $(cat "$cm_dir/calls")"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "stdout: $cm_out"
}

t_go_keychain_locked_container_local_start_refuses_naming_docker() {
    local rc cfg i=0
    local -a cfgs=('{}' NONE '{"auths":{}}' '{"credsStore":""}' '{"credsStore":"desktop"}'
        '{"credsStore":"osxkeychain","auths":{"a":{}}}' '{"credHelpers":{"x.io":"desktop"},"auths":{"a":{}}}'
        '[]' 'not json' '{"credsStore":5,"auths":{"a":{}}}')
    for rc in 3 127; do
        for cfg in "${cfgs[@]}"; do
            i=$((i + 1))
            go_container_setup "$current-$i"
            go_locked
            echo "$rc" >"$cm_dir/ping_rc"
            [[ "$cfg" == NONE ]] || go_docker_config "$cfg"
            done_run go 5
            expect_keychain_refusal "docker on this host"
            grep -q '^home-launch.sh ping' "$cm_dir/calls" || fail "no ping (rc $rc, config $cfg)"
        done
    done
}

t_go_keychain_locked_container_local_start_with_a_credential_free_config_goes_on() {
    local cfg i=0
    for cfg in '{"auths":{"codeo.invalid":{}}}' '{"credsStore":"pass"}' '{"credHelpers":{"x.io":"ecr-login"}}'; do
        i=$((i + 1))
        go_container_setup "$current-$i"
        go_locked
        echo 3 >"$cm_dir/ping_rc"
        echo 3 >"$cm_dir/hl_rc"
        go_docker_config "$cfg"
        done_run go 5
        [[ "$cm_err" != *"keychain is locked"* ]] || fail "refused with $cfg: $cm_err"
        [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status with $cfg, err: $cm_err"
        grep -q '^codeo-container.sh issue 5 feat/5-x' "$cm_dir/calls" || fail "no local issue with $cfg: $(cat "$cm_dir/calls")"
    done
}

t_go_keychain_locked_fallback_after_a_ping_refuses_naming_docker() {
    local rc i=0
    for rc in 3 127; do
        i=$((i + 1))
        go_container_setup "$current-$i"
        go_locked
        echo 0 >"$cm_dir/ping_rc"
        echo "$rc" >"$cm_dir/hl_rc"
        go_docker_config '{"credsStore":"desktop"}'
        done_run go 5
        [[ "$cm_status" -eq 1 ]] || fail "status $cm_status (rc $rc), err: $cm_err"
        [[ "${cm_err##*$'\n'}" == "codeo: go: container: the login keychain is locked, and docker on this host reads it; unlock it with security -v unlock-keychain ~/Library/Keychains/login.keychain-db; the branch is pushed: then retry with codeo issue 5 feat/5-x" ]] || fail "stderr (rc $rc): $cm_err"
        [[ "${cm_err##*$'\n'}" != *"run this again"* ]] || fail "container line says run this again (rc $rc): $cm_err"
        grep -q '^home-launch.sh start' "$cm_dir/calls" || fail "no start (rc $rc): $(cat "$cm_dir/calls")"
        ! grep -q '^codeo-container.sh issue' "$cm_dir/calls" || fail "local issue ran (rc $rc): $(cat "$cm_dir/calls")"
    done
}

t_go_keychain_locked_fallback_with_a_credential_free_config_goes_on() {
    go_container_setup "$current"
    go_locked
    echo 0 >"$cm_dir/ping_rc"
    echo 3 >"$cm_dir/hl_rc"
    go_docker_config '{"credsStore":"pass"}'
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^codeo-container.sh issue 5 feat/5-x' "$cm_dir/calls" || fail "no local issue: $(cat "$cm_dir/calls")"
}

t_go_keychain_unlocked_fallback_rechecks_once() {
    go_container_setup "$current"
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    echo 0 >"$cm_dir/ping_rc"
    echo 3 >"$cm_dir/hl_rc"
    go_docker_config '{"credsStore":"desktop"}'
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^codeo-container.sh issue 5 feat/5-x' "$cm_dir/calls" || fail "no local issue: $(cat "$cm_dir/calls")"
    # the gate's call, and the fallback's re-check
    [[ "$(grep -c '^security' "$cm_dir/calls")" -eq 2 ]] || fail "security calls: $(cat "$cm_dir/calls")"
}

t_go_keychain_unlocked_at_the_gate_and_locked_at_the_fallback_refuses_naming_docker() {
    go_container_setup "$current"
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    echo 0 >"$cm_dir/ping_rc"
    echo 3 >"$cm_dir/hl_rc"
    : >"$cm_dir/hl_lock"
    go_docker_config '{"credsStore":"desktop"}'
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "status $cm_status, err: $cm_err"
    [[ "${cm_err##*$'\n'}" == "codeo: go: container: the login keychain is locked, and docker on this host reads it; unlock it with security -v unlock-keychain ~/Library/Keychains/login.keychain-db; the branch is pushed: then retry with codeo issue 5 feat/5-x" ]] || fail "stderr: $cm_err"
    ! grep -q '^codeo-container.sh issue' "$cm_dir/calls" || fail "local issue ran: $(cat "$cm_dir/calls")"
}

t_go_keychain_locked_container_ignores_the_callers_docker_config() {
    go_container_setup "$current"
    go_locked
    echo 3 >"$cm_dir/ping_rc"
    go_docker_config '{"credsStore":"desktop"}'
    mkdir -p "$cm_dir/dc"
    echo '{"credsStore":"pass"}' >"$cm_dir/dc/config.json"
    DOCKER_CONFIG="$cm_dir/dc" done_run go 5
    expect_keychain_refusal "docker on this host"
}

t_go_keychain_locked_container_honours_docker_config_env() {
    go_container_setup "$current"
    go_locked
    echo 3 >"$cm_dir/ping_rc"
    echo 3 >"$cm_dir/hl_rc"
    mkdir -p "$cm_dir/dc"
    echo '{"credsStore":"pass"}' >"$cm_dir/dc/config.json"
    go_docker_config '{}'
    CM_DOCKER_CONFIG="$cm_dir/dc" done_run go 5
    [[ "$cm_err" != *"keychain is locked"* ]] || fail "refused: $cm_err"
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    go_container_setup "$current-r"
    go_locked
    echo 3 >"$cm_dir/ping_rc"
    mkdir -p "$cm_dir/dc"
    echo '{}' >"$cm_dir/dc/config.json"
    go_docker_config '{"credsStore":"pass"}'
    CM_DOCKER_CONFIG="$cm_dir/dc" done_run go 5
    expect_keychain_refusal "docker on this host"
}

t_go_keychain_locked_container_without_jq_stops_on_jq() {
    go_container_setup "$current"
    go_locked
    echo 3 >"$cm_dir/ping_rc"
    go_docker_config 'not json'
    rm -f "$cm_dir/bin/jq" "$cm_dir/sys/jq"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    grep -qxF "codeo: go: home: jq is not installed" "$cm_dir/err" || fail "stderr: $cm_err"
    [[ "$cm_err" != *"keychain is locked"* ]] || fail "read the config: $cm_err"
}

t_go_keychain_unlocked_makes_no_extra_call() {
    go_container_setup "$current"
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(grep -c '^security' "$cm_dir/calls")" -eq 1 ]] || fail "security calls: $(cat "$cm_dir/calls")"
    ! grep -q '^home-launch.sh ping' "$cm_dir/calls" || fail "ping ran: $(cat "$cm_dir/calls")"
}

t_go_keychain_locked_ping_shows_a_line() {
    go_container_setup "$current"
    go_locked
    echo 3 >"$cm_dir/ping_rc"
    go_docker_config '{"auths":{"codeo.invalid":{}}}'
    echo 3 >"$cm_dir/hl_rc"
    CODEO_PROGRESS=1 done_run go 5
    [[ "$cm_err" == *"checking keychain..."* ]] || fail "stderr: $cm_err"
}

t_go_keychain_locked_missing_home_script_names_the_download_failure() {
    go_container_setup "$current"
    go_locked
    echo 3 >"$cm_dir/ping_rc"
    go_docker_config '{"auths":{"codeo.invalid":{}}}'
    rm -f "$cm_home/codeo-container.sh"
    : >"$cm_dir/curl_fail"
    CODEO_RAW_URL="file:///nonexistent" done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(tail -n 1 <<<"$cm_err")" == "codeo: go: home: could not download file:///nonexistent/.devcontainer/codeo-container.sh" ]] ||
        fail "stderr: $cm_err"
    [[ "$cm_err" == *"[1/7] home  failed"* ]] || fail "stderr: $cm_err"
    [[ -z "$cm_out" ]] || fail "stdout: $cm_out"
}

t_go_keychain_unlocked_shows_no_checking_line() {
    go_container_setup "$current"
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    CODEO_PROGRESS=1 done_run go 5
    [[ "$cm_err" != *"checking keychain..."* ]] || fail "stderr: $cm_err"
}

t_go_keychain_check_follows_home_pick() {
    go_setup "$current"
    go_locked
    : >"$cm_dir/psnames"
    unset CODEO_HOME_CLONE
    cm_cwd="$cm_dir/h"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^codeo: go: home: no home container and no home checkout: ' <<<"$cm_err" || fail "stderr: $cm_err"
    [[ "$cm_err" != *"keychain is locked"* ]] || fail "stderr: $cm_err"
}

t_go_never_passes_bare() {
    go_setup "$current"
    done_run go 5
    ! grep -qE -- "--bare|--dangerously-skip-permissions" <(grep "^claude " "$cm_dir/calls") || fail "claude called with a banned flag"
}

t_go_odd_claude_output_is_one_init_line() {
    local c
    for c in array string number denials_string subtype_number; do
        go_setup "$current-$c"
        case $c in
            array) echo '[{"type":"result","subtype":"success"}]' >"$cm_dir/claude_out" ;;
            string) echo '"hello"' >"$cm_dir/claude_out" ;;
            number) echo '42' >"$cm_dir/claude_out" ;;
            denials_string) echo '{"subtype":"success","is_error":false,"result":"x","permission_denials":"Bash"}' >"$cm_dir/claude_out" ;;
            subtype_number) echo '{"subtype":7,"is_error":false,"result":"x"}' >"$cm_dir/claude_out" ;;
        esac
        done_run go 5
        [[ "$cm_status" -eq 1 ]] || fail "$c: exit $cm_status"
        [[ "$(grep -c '^codeo: go: init: ' "$cm_dir/err")" -eq 1 ]] || fail "$c: stderr: $cm_err"
        ! grep -qi 'jq:' "$cm_dir/err" || fail "$c: raw jq error: $cm_err"
        ! grep -q '^codeo-container.sh' "$cm_dir/calls" || fail "$c: container step ran"
    done
}

t_go_stderr_warning_on_success_is_not_the_path() {
    go_setup "$current"
    printf '#!/bin/bash\necho "warning: noise" >&2\necho home\n' >"$cm_dir/clone/.devcontainer/scripts/role.sh"
    printf '\necho "warning: root noise" >&2\n' >>"$cm_dir/clone/.devcontainer/scripts/codeo-root.sh"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "stdout: $cm_out"
    expect_call "board.sh status 5 pwd=$cm_dir/clone"
}

t_go_creates_a_missing_home() {
    go_setup "$current"
    cm_home="$cm_dir/fresh/codeo"
    done_run go 5
    [[ -d "$cm_home" ]] || fail "home not created: $cm_err"
    ! grep -q '^codeo: go: branch:' "$cm_dir/err" || fail "branch step failed: $cm_err"
    expect_call "board.sh status 5 pwd=$cm_dir/clone"
}

t_go_home_that_cannot_be_created_is_one_home_line() {
    go_setup "$current"
    : >"$cm_dir/afile"
    cm_home="$cm_dir/afile/codeo"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF "codeo: go: home: could not create $cm_home" "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -qE '^(board.sh|claude)' "$cm_dir/calls" || fail "later step ran"
}

t_go_honours_a_custom_ready_name() {
    go_setup "$current"
    echo Go >"$cm_dir/ready_name"
    echo Go >"$cm_dir/board_status"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -q '^board.sh set' "$cm_dir/calls" || fail "card moved"
    grep -q '^claude ' "$cm_dir/calls" || fail "no claude call"
}

t_go_shows_the_last_claude_stderr_line() {
    go_setup "$current"
    echo 1 >"$cm_dir/claude_rc"
    printf 'first\nnot logged in\n\n' >"$cm_dir/claude_err"
    echo '{"result":"partial"}' >"$cm_dir/claude_out"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF "codeo: go: init: claude exited 1: not logged in" "$cm_dir/err" || fail "stderr: $cm_err"
    [[ "$(grep -c '^codeo: ' "$cm_dir/err")" -eq 1 ]] || fail "not one codeo line: $cm_err"
    grep -q '^    partial$' "$cm_dir/err" || fail "result text missing: $cm_err"
}

t_go_board_stderr_is_not_the_status() {
    go_setup "$current"
    echo "warning: gh is out of date" >"$cm_dir/board_warn"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -q '^board.sh set' "$cm_dir/calls" || fail "card moved"
    grep -q '^claude ' "$cm_dir/calls" || fail "no claude call"
}

t_go_names_a_sandbox_by_kind() {
    go_setup "$current"
    done_run go 5 --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'sandbox: codeo-5\nbranch: feat/5-x\nhost: local' ]] || fail "flag: $cm_out"
    go_setup "$current-saved"
    echo sandbox >"$cm_home/default"
    done_run go 5
    [[ "$cm_out" == $'sandbox: codeo-5\nbranch: feat/5-x\nhost: local' ]] || fail "saved default: $cm_out"
    go_setup "$current-override"
    echo sandbox >"$cm_home/default"
    done_run go 5 --container
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "--container: $cm_out"
}

t_go_refuses_a_card_that_is_not_ready() {
    local s want
    for s in Backlog none unset "In progress"; do
        go_setup "$current-${s// /-}"
        echo "$s" >"$cm_dir/board_status"
        done_run go 5
        [[ "$cm_status" -eq 1 ]] || fail "$s: exit $cm_status"
        case $s in
            none) want="codeo: go: board: the card of #5 is not on the board, not Ready; nothing started: run /codeo:triage and mark it Ready" ;;
            unset) want="codeo: go: board: the card of #5 is without a status, not Ready; nothing started: run /codeo:triage and mark it Ready" ;;
            *) want="codeo: go: board: the card of #5 is $s, not Ready; nothing started: run /codeo:triage and mark it Ready" ;;
        esac
        grep -qxF "$want" "$cm_dir/err" || fail "$s: stderr: $cm_err"
        ! grep -qE '^(board.sh set|claude|home-launch|codeo-container)' "$cm_dir/calls" || fail "$s: later step ran: $(cat "$cm_dir/calls")"
        [[ "$cm_out" == "" ]] || fail "$s: stdout: $cm_out"
    done
}

t_go_custom_ready_name_is_named_in_the_refusal() {
    go_setup "$current"
    echo Go >"$cm_dir/ready_name"
    echo Done >"$cm_dir/board_status"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF "codeo: go: board: the card of #5 is Done, not Go; nothing started: run /codeo:triage and mark it Go" "$cm_dir/err" || fail "stderr: $cm_err"
}

t_go_never_reads_the_backlog_name() {
    local s
    for s in Ready Backlog; do
        go_setup "$current-$s"
        echo "$s" >"$cm_dir/board_status"
        done_run go 5
        ! grep -qi 'backlog' <(grep '^config.sh' "$cm_dir/calls") || fail "$s: read the backlog name: $(cat "$cm_dir/calls")"
        ! grep -q '^board.sh set' "$cm_dir/calls" || fail "$s: board set"
    done
}

t_go_prints_lease_notes_on_stderr() {
    go_setup "$current"
    printf 'held\tmigrations\t7\t2026-12-14\nwaiting\tskill:close\t9\t2026-12-14\nheld\tmigrations\t5\t2026-12-14\n' >"$cm_dir/lease_out"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(grep '^codeo: note:' "$cm_dir/err")" == $'codeo: note: #7 holds migrations\ncodeo: note: #9 waits for skill:close' ]] || fail "stderr: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "stdout: $cm_out"
}

t_go_lease_read_failure_is_one_note() {
    go_setup "$current"
    printf 'lease: no origin\nsecond line\n' >"$cm_dir/lease_out"
    echo 1 >"$cm_dir/lease_rc"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(grep -c '^codeo: note: go: leases:' "$cm_dir/err")" -eq 1 ]] || fail "stderr: $cm_err"
    grep -qxF 'codeo: note: go: leases: could not read the leases: lease: no origin' "$cm_dir/err" || fail "stderr: $cm_err"
}
t_go_missing_home_launch_script_falls_back_to_codeo_issue() {
    go_setup "$current"
    echo 127 >"$cm_dir/hl_rc"
    echo "bash: .devcontainer/scripts/home-launch.sh: No such file or directory" >"$cm_dir/hl_err"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -qxF "codeo: note: go: container: home-launch.sh is not in the home; starting on this machine" "$cm_dir/err" || fail "stderr: $cm_err"
    [[ "$(go_calls | tail -n 1)" == "codeo-container.sh issue 5 feat/5-x pwd=$cm_home" ]] || fail "calls: $(go_calls)"
    [[ "$cm_err" != *"note: starting on this machine"* ]] || fail "pool note printed: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: local' ]] || fail "stdout: $cm_out"
}

t_go_with_the_current_directory_as_the_home() {
    go_container_setup "$current"
    : >"$cm_dir/psnames"
    cm_cwd="$cm_dir/clone"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ -z "$(done_execs)" ]] || fail "used the container: $(done_execs)"
    expect_call "board.sh status 5 pwd=$cm_dir/clone"
    expect_call "claude -p /codeo:init #5 --approved --output-format json --permission-prompts none --allowedTools Skill Read Glob Grep Write Edit Bash pwd=$cm_dir/clone"
    expect_call "home-launch.sh start 5 feat/5-x --engine claude pwd=$cm_dir/clone"
}

t_go_uses_the_claude_in_the_home_not_the_host() {
    go_container_setup "$current"
    mkdir -p "$cm_dir/homebin"
    mv "$cm_dir/bin/claude" "$cm_dir/bin/claude.home"
    printf '#!/bin/bash\nexec "%s/bin/claude.home" "$@"\n' "$cm_dir" >"$cm_dir/homebin/claude"
    chmod +x "$cm_dir/homebin/claude"
    edit_in_place 's|cd "\$d/clone" \&\& exec "\$@"|cd "$d/clone" \&\& PATH="$d/homebin:$PATH" exec "$@"|' "$cm_home/codeo-container.sh"
    grep -q homebin "$cm_home/codeo-container.sh" || fail "stub not patched"
    cm_cwd="$cm_dir/h"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(done_execs)" == *"claude -p /codeo:init #5"* ]] || fail "claude not run through the home: $(done_execs)"
    expect_call "claude -p /codeo:init #5 --approved --output-format json --permission-prompts none --allowedTools Skill Read Glob Grep Write Edit Bash pwd=$cm_dir/clone"
}


t_go_init_runs_without_launching() {
    go_setup "$current"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(cat "$cm_dir/claude_launch")" == caller ]] || fail "CODEO_LAUNCH: $(cat "$cm_dir/claude_launch")"
}

t_go_starts_the_container_through_home_launch() {
    go_setup "$current"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "home-launch.sh start 5 feat/5-x --engine claude pwd=$cm_dir/clone"
    ! grep -q '^codeo-container.sh issue' "$cm_dir/calls" || fail "codeo issue ran"
    [[ "$(tail -n 1 <<<"$cm_out")" == "host: pool2" ]] || fail "stdout: $cm_out"
}

t_go_exit_3_falls_back_to_codeo_issue() {
    go_setup "$current"
    echo 3 >"$cm_dir/hl_rc"
    echo "home-launch: no host answered" >"$cm_dir/hl_err"
    done_run go 5 --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -qxF 'home-launch: no host answered' "$cm_dir/err" || fail "stderr: $cm_err"
    expect_call "codeo-container.sh issue 5 feat/5-x pwd=$cm_home"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: local' ]] || fail "stdout: $cm_out"
}

t_go_fallback_keeps_stdout_clean_and_streams_stderr() {
    go_setup "$current"
    echo 3 >"$cm_dir/hl_rc"
    echo "container-id-abc" >"$cm_dir/stdout_text"
    echo "build step 1" >"$cm_dir/stderr_text"
    done_run go 5 --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: local' ]] || fail "stdout: $cm_out"
    grep -qxF 'container-id-abc' "$cm_dir/err" || fail "stub stdout not on stderr: $cm_err"
    grep -qxF 'build step 1' "$cm_dir/err" || fail "stub stderr not relayed: $cm_err"
}

t_go_fallback_prints_no_pool_note() {
    go_setup "$current"
    printf 'role=controller\n' >"$cm_home/serve.conf"
    printf 'b eng 10.0.0.2 22\n' >"$cm_home/pool.conf"
    echo 3 >"$cm_dir/hl_rc"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-container.sh issue 5 feat/5-x pwd=$cm_home"
    [[ "$cm_err" != *"note: starting on this machine"* ]] || fail "pool note printed: $cm_err"
}

t_go_started_without_a_started_on_line_points_at_shell() {
    go_setup "$current"
    echo 0 >"$cm_dir/hl_rc"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    grep -qxF "codeo: go: container: home-launch.sh did not say where it started the container; the branch is pushed: it may be running: enter it with codeo shell 5, or see codeo list" "$cm_dir/err" || fail "stderr: $cm_err"
}

t_go_other_exit_code_names_the_status() {
    go_setup "$current"
    echo 7 >"$cm_dir/hl_rc"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    grep -qxF "codeo: go: container: home-launch.sh exited 7; the branch is pushed: retry with codeo issue 5 feat/5-x" "$cm_dir/err" || fail "stderr: $cm_err"
}

t_go_exit_1_stops_at_container() {
    go_setup "$current"
    echo 1 >"$cm_dir/hl_rc"
    echo "home-launch: refused: #5 is already on pool1 (codeo-alice-2bd806c9-5)" >"$cm_dir/hl_err"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qE '^codeo: go: container: .*#5 is already on pool1.*the branch is pushed' "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -q '^codeo-container.sh issue' "$cm_dir/calls" || fail "codeo issue ran"
    [[ "$cm_out" == "" ]] || fail "stdout: $cm_out"
}

t_go_sandbox_never_calls_home_launch() {
    go_setup "$current"
    done_run go 5 --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -q '^home-launch.sh' "$cm_dir/calls" || fail "flag: home-launch called"
    expect_call "codeo-sandbox.sh issue 5 feat/5-x pwd=$cm_home"
    go_setup "$current-saved"
    echo sandbox >"$cm_home/default"
    done_run go 5
    ! grep -q '^home-launch.sh' "$cm_dir/calls" || fail "saved default: home-launch called"
    [[ "$cm_out" == $'sandbox: codeo-5\nbranch: feat/5-x\nhost: local' ]] || fail "stdout: $cm_out"
}

t_go_runs_in_the_home_container() {
    go_container_setup "$current"
    cm_cwd="$cm_dir/h"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local root="$cm_dir/plug" got want
    got=$(done_execs)
    want="bash .devcontainer/scripts/codeo-root.sh
bash -c command -v claude
bash $root/scripts/board.sh status 5
bash $root/scripts/config.sh get .board.statuses.ready // \"Ready\"
bash $root/scripts/intake.sh lease list --tsv
env CODEO_LAUNCH=caller claude -p /codeo:init #5 --approved --output-format json --permission-prompts none --allowedTools Skill Read Glob Grep Write Edit Bash
bash .devcontainer/scripts/home-launch.sh start 5 feat/5-x --engine claude"
    [[ "$got" == "$want" ]] || fail "exec calls: $got"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "stdout: $cm_out"
}

t_go_missing_claude_in_the_home_stops_at_home() {
    go_container_setup "$current"
    rm -f "$cm_dir/bin/claude"
    cm_cwd="$cm_dir/h"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF "codeo: go: home: claude is not installed in the home container; run codeo home --rebuild" "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -qE 'board.sh' "$cm_dir/calls" || fail "later step ran"
}

t_go_signed_out_claude_stops_at_init_with_the_hint() {
    go_container_setup "$current"
    echo 1 >"$cm_dir/claude_rc"
    echo "Please run /login" >"$cm_dir/claude_err"
    cm_cwd="$cm_dir/h"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF "codeo: go: init: claude exited 1: Please run /login" "$cm_dir/err" || fail "stderr: $cm_err"
    [[ "$(tail -n 1 "$cm_dir/err")" == "codeo: go: init: if claude is signed out, sign in with codeo shell home" ]] || fail "stderr: $cm_err"
    ! grep -q '^board.sh set' "$cm_dir/calls" || fail "board written"
}

t_go_home_root_error_has_one_prefix() {
    go_setup "$current"
    printf '#!/bin/bash\necho "codeo: could not download the plugin" >&2\nexit 1\n' >"$cm_dir/clone/.devcontainer/scripts/codeo-root.sh"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF "codeo: go: home: could not download the plugin" "$cm_dir/err" || fail "go stderr: $cm_err"
    go_setup "$current-done"
    printf '#!/bin/bash\necho "codeo: could not download the plugin" >&2\nexit 1\n' >"$cm_dir/clone/.devcontainer/scripts/codeo-root.sh"
    done_run done 5
    grep -qxF "codeo: could not download the plugin" "$cm_dir/err" || fail "done stderr: $cm_err"
}

# go_agy_setup <name>: a home-container host with an agy stub beside the claude one. The home's exec runs with its own
# HOME and TMPDIR ($d/chome, $d/ctmp), so the --settings paths can be told from the host's, and it logs the
# CODEO_HOST_MODE codeo-container.sh was run with to $d/exec_mode.
go_agy_setup() {
    go_container_setup "$1"
    cm_cwd="$cm_dir/h"
    mkdir -p "$cm_dir/chome" "$cm_dir/ctmp"
    cat >"$cm_dir/bin/agy" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "agy $* pwd=$(pwd)" >>"$d/calls"
echo "${CODEO_LAUNCH-unset} ${CODEO_HOST_MODE-unset}" >"$d/agy_env"
printf '%s\n' "$@" >"$d/agy_argv"
if [[ -e "$d/has_after" ]]; then cp "$d/has_after" "$d/has"; cp "$d/branches_after" "$d/branches"; fi
cat "$d/agy_out"
exit "$(cat "$d/agy_rc" 2>/dev/null || echo 0)"
STUB
    chmod +x "$cm_dir/bin/agy"
    printf '{"status":"SUCCESS","response":"all done"}\n' >"$cm_dir/agy_out"
    edit_in_place 's|cd "\$d/clone" \&\& exec "\$@"|echo "${CODEO_HOST_MODE-unset}" >>"$d/exec_mode"; cd "$d/clone" \&\& HOME="$d/chome" TMPDIR="$d/ctmp" exec "$@"|' "$cm_home/codeo-container.sh"
    grep -q exec_mode "$cm_home/codeo-container.sh" || fail "stub not patched"
}

t_go_agy_runs_init_and_never_claude() {
    go_agy_setup "$current"
    done_run go 5 --engine agy
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "stdout: $cm_out"
    ! grep -q '^claude ' "$cm_dir/calls" || fail "claude was run"
    local settings want
    settings="{\"permissions\":{\"ask\":[\"command(sudo)\"],\"allow\":[\"command(*)\",\"read_file($cm_dir/chome/.gemini/config/plugins/codeo)\",\"read_file($cm_dir/ctmp)\",\"write_file($cm_dir/ctmp)\"]}}"
    want=$(printf '%s\n' --print "/codeo:init #5 --approved" --output-format json --mode accept-edits --settings "$settings")
    [[ "$(cat "$cm_dir/agy_argv" 2>/dev/null)" == "$want" ]] || fail "argv: $(cat "$cm_dir/agy_argv" 2>/dev/null)"
    [[ "$(cat "$cm_dir/agy_env" 2>/dev/null)" == "caller agy" ]] || fail "env: $(cat "$cm_dir/agy_env" 2>/dev/null)"
    [[ -s "$cm_dir/exec_mode" && "$(sort -u "$cm_dir/exec_mode")" == agy ]] || fail "the engine did not reach the home exec: $(cat "$cm_dir/exec_mode" 2>/dev/null)"
    [[ "$(done_execs)" == *"env CODEO_LAUNCH=caller CODEO_HOST_MODE=agy agy --print /codeo:init #5"* ]] || fail "execs: $(done_execs)"
}

t_go_agy_status_error_stops_at_init() {
    local c want
    for c in error timeout nonjson exit; do
        go_agy_setup "$current-$c"
        rm -f "$cm_dir/has_after" "$cm_dir/branches_after"
        case $c in
            error) want="the run did not succeed (ERROR)"
                echo '{"status":"ERROR","response":"ran out","error":"boom"}' >"$cm_dir/agy_out" ;;
            timeout) want="the run did not succeed (print_timeout)"
                echo '{"status":"SUCCESS","finished_reason":"print_timeout","response":"ran out"}' >"$cm_dir/agy_out" ;;
            nonjson) want="agy's output is not JSON"
                echo 'not json at all' >"$cm_dir/agy_out" ;;
            exit) want="agy exited 3"
                echo 3 >"$cm_dir/agy_rc" ;;
        esac
        done_run go 5 --engine agy
        [[ "$cm_status" -eq 1 ]] || fail "$c: exit $cm_status"
        grep -qxF "codeo: go: init: $want" "$cm_dir/err" || fail "$c: stderr: $cm_err"
        [[ "$(tail -n 1 "$cm_dir/err")" == "codeo: go: init: if agy is signed out, sign in with codeo shell home" ]] || fail "$c: hint: $cm_err"
        [[ "$c" != error && "$c" != timeout ]] || grep -qxF '    ran out' "$cm_dir/err" || fail "$c: no response text: $cm_err"
        ! grep -q '^home-launch.sh start' "$cm_dir/calls" || fail "$c: container step ran"
    done
}

t_go_agy_denied_without_branch_stops_at_init() {
    go_agy_setup "$current"
    rm -f "$cm_dir/has_after" "$cm_dir/branches_after"
    echo '{"status":"SUCCESS","response":"","denied_actions":[{"action":"command","display_name":"Bash"},{"action":"write_file"},7]}' >"$cm_dir/agy_out"
    done_run go 5 --engine agy
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF 'codeo: go: init: the run was denied permission (Bash, write_file, unknown)' "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -q 'signed out' "$cm_dir/err" || fail "sign-out hint: $cm_err"
    ! grep -q '^home-launch.sh start' "$cm_dir/calls" || fail "container step ran"
}

t_go_agy_denied_but_pushed_is_a_note() {
    go_agy_setup "$current"
    echo '{"status":"SUCCESS","response":"all done","denied_actions":[{"action":"command","display_name":"Bash"}]}' >"$cm_dir/agy_out"
    done_run go 5 --engine agy
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -qxF "codeo: note: go: init: init stopped early on a denied Bash; check the issue's card and record" "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -q 'recovered from' "$cm_dir/err" || fail "claims recovery: $cm_err"
    grep -q '^home-launch.sh start 5 feat/5-x' "$cm_dir/calls" || fail "container not started"
}

t_go_agy_error_without_response_shows_the_error() {
    go_agy_setup "$current"
    rm -f "$cm_dir/has_after" "$cm_dir/branches_after"
    echo '{"status":"ERROR","response":"","error":"quota exhausted"}' >"$cm_dir/agy_out"
    done_run go 5 --engine agy
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF 'codeo: go: init: the run did not succeed (ERROR)' "$cm_dir/err" || fail "stderr: $cm_err"
    grep -qxF '    quota exhausted' "$cm_dir/err" || fail "no error text: $cm_err"
}

t_go_agy_with_codeo_home_clone_is_refused() {
    go_agy_setup "$current"
    CODEO_HOME_CLONE="$cm_dir/clone" done_run go 5 --engine agy
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -q '^codeo: go: home: unattended agy init runs only in the home container; ' "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -qE '^(agy|board\.sh|codeo-container\.sh) ' "$cm_dir/calls" || fail "something ran: $(cat "$cm_dir/calls")"
}

t_go_agy_missing_in_the_home_stops_at_home() {
    go_agy_setup "$current"
    rm -f "$cm_dir/bin/agy"
    done_run go 5 --engine agy
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF "codeo: go: home: agy is not installed in the home container; run codeo home --rebuild" "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -q '^board.sh' "$cm_dir/calls" || fail "later step ran"
}

t_go_agy_in_a_home_checkout_is_refused() {
    go_setup "$current"
    clone_sync_stub
    printf '#!/bin/bash\necho "agy $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/bin/agy"
    chmod +x "$cm_dir/bin/agy"
    done_run go 5 --engine agy
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF 'codeo: go: home: unattended agy init runs only in the home container; run agy in this checkout and /codeo:init #5 yourself, or use the home container (codeo home)' "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -qE '^(agy|claude|board\.sh|config\.sh|intake\.sh|home-launch\.sh|home-sync\.sh) ' "$cm_dir/calls" || fail "something ran: $(cat "$cm_dir/calls")"
}

# A retry hint keeps the engine that was given for this run only.
t_go_retry_hint_keeps_a_one_run_engine() {
    go_agy_setup "$current"
    echo 1 >"$cm_dir/hl_rc"
    echo 'home-launch: boom' >"$cm_dir/hl_err"
    done_run go 5 --engine agy
    grep -qxF 'codeo: go: container: home-launch: boom; the branch is pushed: retry with codeo issue 5 feat/5-x --engine agy' "$cm_dir/err" ||
        fail "stderr: $cm_err"
}

t_go_agy_sandbox_is_refused() {
    go_agy_setup "$current"
    done_run go 5 --engine agy --sandbox
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qxF 'codeo: go: --sandbox does not support agy; use --container' "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -qE '^(agy|board\.sh|codeo-container\.sh) ' "$cm_dir/calls" || fail "something ran: $(cat "$cm_dir/calls")"
}

# sync_stub: make the home's codeo-container.sh answer "sync home": it logs the call, prints $d/sync_out (when
# present) on stderr, and exits $d/sync_rc (default 0). Other verbs behave as in done_container_stubs.
sync_stub() {
    cat >"$cm_home/codeo-container.sh" <<'STUB'
#!/bin/bash
d=${PWD%/home}
echo "${0##*/} $* pwd=$(pwd)" >>"$d/calls"
if [[ "${1-}" == sync && "${2-}" == home ]]; then
    [[ ! -e "$d/sync_out" ]] || { cat "$d/sync_out" >&2; echo "SYNC-STDOUT"; }
    exit "$(cat "$d/sync_rc" 2>/dev/null || echo 0)"
fi
if [[ "${1-}" == exec && "${2-}" == home ]]; then
    shift 2
    cd "$d/clone" && exec "$@"
fi
exit "$(cat "$d/status" 2>/dev/null || echo 0)"
STUB
    chmod +x "$cm_home/codeo-container.sh"
}

# clone_sync_stub: a logging home-sync.sh in the home clone; it prints $d/sync_out on stderr and exits $d/sync_rc.
clone_sync_stub() {
    cat >"$cm_dir/clone/.devcontainer/scripts/home-sync.sh" <<'STUB'
#!/bin/bash
d=${PWD%/clone}
echo "home-sync.sh pwd=$(pwd) off=${CODEO_HOME_SYNC-unset}" >>"$d/calls"
[[ ! -e "$d/sync_out" ]] || { cat "$d/sync_out" >&2; echo "SYNC-STDOUT"; }
exit "$(cat "$d/sync_rc" 2>/dev/null || echo 0)"
STUB
    chmod +x "$cm_dir/clone/.devcontainer/scripts/home-sync.sh"
}

t_go_syncs_once_in_container() {
    go_container_setup "$current"
    sync_stub
    cm_cwd="$cm_dir/h"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(grep -c '^codeo-container.sh sync home' "$cm_dir/calls")" -eq 1 ]] || fail "sync calls: $(cat "$cm_dir/calls")"
    [[ "$(grep -n -m1 'sync home' "$cm_dir/calls" | cut -d: -f1)" -lt "$(grep -n -m1 '^board.sh status' "$cm_dir/calls" | cut -d: -f1)" ]] || fail "sync not before the board step"
    expect_call "codeo-container.sh sync home pwd=$cm_home"
}

t_done_syncs_once() {
    done_container_setup "$current"
    sync_stub
    cm_cwd="$cm_dir/h"
    done_run done 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(grep -c '^codeo-container.sh sync home' "$cm_dir/calls")" -eq 1 ]] || fail "sync calls: $(cat "$cm_dir/calls")"
    [[ "$(grep -n -m1 'sync home' "$cm_dir/calls" | cut -d: -f1)" -lt "$(grep -n -m1 'codeo-root.sh' "$cm_dir/calls" | cut -d: -f1)" ]] || fail "sync not first"
}

t_go_stdout_unchanged_with_sync_output() {
    go_container_setup "$current"
    sync_stub
    echo "home: fast-forwarded main (aaaaaaa → bbbbbbb)" >"$cm_dir/sync_out"
    cm_cwd="$cm_dir/h"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "stdout: $cm_out"
    [[ "$cm_err" == *"home: fast-forwarded main (aaaaaaa → bbbbbbb)"* ]] || fail "stderr: $cm_err"
    [[ "$cm_out" != *SYNC-STDOUT* ]] || fail "sync stdout leaked: $cm_out"
}

t_go_clone_mode_runs_script() {
    go_setup "$current"
    clone_sync_stub
    echo "home: fast-forwarded main (aaaaaaa → bbbbbbb)" >"$cm_dir/sync_out"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(grep -c '^home-sync.sh' "$cm_dir/calls")" -eq 1 ]] || fail "sync calls: $(cat "$cm_dir/calls")"
    expect_call "home-sync.sh pwd=$cm_dir/clone off=unset"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "stdout: $cm_out"
    [[ "$cm_err" == *"home: fast-forwarded main"* ]] || fail "stderr: $cm_err"
    [[ "$cm_out" != *SYNC-STDOUT* ]] || fail "sync stdout leaked: $cm_out"
}

t_go_clone_without_script_notice() {
    go_setup "$current"
    rm -f "$cm_dir/clone/.devcontainer/scripts/home-sync.sh"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_err" == *"home: not synced: this clone has no .devcontainer/scripts/home-sync.sh; run git pull in it once"* ]] || fail "stderr: $cm_err"
    [[ "$(grep -c 'run git pull in it once' <<<"$cm_err")" -eq 1 ]] || fail "not one notice: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "stdout: $cm_out"
}

t_go_off_switch_runs_nothing_noisy() {
    go_setup "$current"
    rm -f "$cm_dir/clone/.devcontainer/scripts/home-sync.sh"
    CODEO_HOME_SYNC=off done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -q '^home:' <<<"$cm_err" || fail "home sync noise with off: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "stdout: $cm_out"
}

t_go_and_done_emit_plain_progress_without_ansi_on_pipe() {
    go_setup "$current"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "go: exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "go stdout: $cm_out"
    for step in "[1/7] home" "[2/7] branch" "[3/7] board" "[4/7] leases" "[5/7] init" "[6/7] verify" "[7/7] container"; do
        grep -qF "$step" "$cm_dir/err" || fail "go stderr lacks $step: $cm_err"
    done
    ! grep -q $'\033' "$cm_dir/err" || fail "go non-TTY stderr has ANSI escape: $(cat -v "$cm_dir/err")"
    ! grep -q $'\r' "$cm_dir/err" || fail "go non-TTY stderr has CR: $(cat -v "$cm_dir/err")"
    # CODEO_PROGRESS=0 suppresses step lines while preserving stdout
    go_setup "$current-quiet"
    CODEO_PROGRESS=0 done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "quiet go: exit $cm_status, err: $cm_err"
    ! grep -qF '[1/7] home' "$cm_dir/err" || fail "CODEO_PROGRESS=0 still printed progress: $cm_err"
    # done emits step lines too
    done_setup "$current-done"
    done_run done 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "done: exit $cm_status, err: $cm_err"
    for step in "home" "prove" "remove" "record"; do
        grep -qF "$step" "$cm_dir/err" || fail "done stderr lacks $step: $cm_err"
    done
    ! grep -q $'\033' "$cm_dir/err" || fail "done non-TTY stderr has ANSI escape"
}

t_sync_failure_does_not_stop_go() {
    go_container_setup "$current"
    sync_stub
    echo "home: not synced: diverged from origin/main" >"$cm_dir/sync_out"
    echo 1 >"$cm_dir/sync_rc"
    cm_cwd="$cm_dir/h"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(grep -c '^codeo-container.sh sync home' "$cm_dir/calls")" -eq 1 ]] || fail "sync not attempted once: $(cat "$cm_dir/calls")"
    [[ "$cm_err" == *"diverged from origin/main"* ]] || fail "stderr: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "stdout: $cm_out"
    grep -q '^claude ' "$cm_dir/calls" || fail "go stopped before init"
}

t_go_verbose_streams_home_launch_progress_to_stderr() {
    go_setup "$current"
    cat >"$cm_dir/clone/.devcontainer/scripts/home-launch.sh" <<'STUB'
#!/usr/bin/env bash
echo "building remote image step 1"
echo "remote warning line" >&2
echo "home-launch: started on pool2"
STUB
    chmod +x "$cm_dir/clone/.devcontainer/scripts/home-launch.sh"
    done_run go 5 --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "stdout polluted: $cm_out"
    [[ "$cm_err" == *"building remote image step 1"* && "$cm_err" == *"remote warning line"* ]] || fail "progress missing on stderr: $cm_err"
    [[ "$cm_err" != *"home-launch: started on pool2"* ]] || fail "protocol line leaked to stderr: $cm_err"
}

# go_noise_lines: the raw noise a quiet go must hide, one per line.
go_noise_lines() {
    printf '%s\n' '#6 CACHED' '#7 CACHED' \
        'sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef' \
        'home-launch: no host service configured' \
        '9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08'
}

t_go_quiet_hides_home_launch_noise() {
    go_setup "$current"
    go_noise_lines >"$cm_dir/hl_err"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "stdout: $cm_out"
    grep -q '\[1/7\] home' "$cm_dir/err" || fail "no step 1: $cm_err"
    grep -q '\[7/7\] container  started' "$cm_dir/err" || fail "no settled step 7: $cm_err"
    local noise
    while IFS= read -r noise; do
        ! grep -qF "$noise" "$cm_dir/err" || fail "noise shown: $noise in $cm_err"
    done < <(go_noise_lines)
}

t_go_quiet_shows_todo_lines_beneath_the_step_line() {
    go_setup "$current"
    {
        go_noise_lines
        echo 'devcontainer-start: TODO — add a token'
        echo 'devcontainer-start: what is left to do, in this order:'
        echo '  1. run claude auth login'
        echo 'warning: x'
        echo
        echo '  2. noise'
        echo 'devcontainer-start: to re-run this script: CODEO_HOST_MODE=agy bash .devcontainer/scripts/devcontainer-start.sh'
    } >"$cm_dir/hl_err"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local after
    after=$(sed -n '/\[7\/7\] container  started/,$p' "$cm_dir/err" | tail -n +2)
    [[ "$after" == $'devcontainer-start: TODO — add a token\ndevcontainer-start: what is left to do, in this order:\n  1. run claude auth login\nwarning: x\ndevcontainer-start: to re-run this script: CODEO_HOST_MODE=agy bash .devcontainer/scripts/devcontainer-start.sh' ]] ||
        fail "lines after the step line: $after (stderr: $cm_err)"
    [[ "$cm_err" != *"  2. noise"* ]] || fail "unrelated numbered line shown: $cm_err"
}

t_go_quiet_hides_buildkit_warning_lines() {
    go_setup "$current"
    {
        go_noise_lines
        echo '#9 4.123 warning: unused variable'
        echo "#9 5.0 WARNING: Running pip as the 'root' user"
        echo 'warning: real notice'
    } >"$cm_dir/hl_err"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_err" == *'warning: real notice'* ]] || fail "the real warning is missing: $cm_err"
    [[ "$cm_err" != *'unused variable'* && "$cm_err" != *'Running pip'* ]] || fail "a BuildKit progress line is shown: $cm_err"
}

t_go_quiet_shows_plugins_failure_lines_only() {
    go_setup "$current"
    {
        go_noise_lines
        echo 'plugins: installed superpowers'
        echo 'plugins: superpowers is not installed: check the network, then re-run this script'
        echo 'plugins: refusing o/r@x: bad ref'
        echo 'plugins: superpowers, codeo x'
        echo 'devcontainer-start: TODO — plugins.sh did not finish: fix what it printed, then re-run'
    } >"$cm_dir/hl_err"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_err" == *'devcontainer-start: TODO — plugins.sh did not finish'* ]] || fail "the TODO is missing: $cm_err"
    [[ "$cm_err" == *'plugins: superpowers is not installed: check the network'* ]] || fail "the plugins failure is hidden: $cm_err"
    [[ "$cm_err" == *'plugins: refusing o/r@x: bad ref'* ]] || fail "the refusing line is hidden: $cm_err"
    [[ "$cm_err" != *'installed superpowers'* && "$cm_err" != *'plugins: superpowers, codeo'* ]] || fail "a plugins success line is shown: $cm_err"
}

t_go_quiet_fallback_hides_plumbing() {
    go_setup "$current"
    echo 3 >"$cm_dir/hl_rc"
    printf '%s\n' 'no pool host holds #5' 'codeo-container: building image' 'docker-desktop://x' \
        'devcontainer-start: TODO — x' >"$cm_dir/stderr_text"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -qxF 'devcontainer-start: TODO — x' "$cm_dir/err" || fail "TODO missing: $cm_err"
    [[ "$cm_err" != *"no pool host holds"* && "$cm_err" != *"building image"* && "$cm_err" != *"docker-desktop://"* ]] ||
        fail "plumbing shown: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: local' ]] || fail "stdout: $cm_out"
}

t_go_quiet_surfaces_spillover_on_local_and_silent_on_primary() {
    go_setup "$current-hl"
    {
        go_noise_lines
        echo 'home-launch: spilling over to local (primary workers unavailable: spark down, ubuntu 4/4 containers)'
    } >"$cm_dir/hl_err"
    echo local >"$cm_dir/hl_host"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "hl spillover exit $cm_status, err: $cm_err"
    grep -qxF 'home-launch: spilling over to local (primary workers unavailable: spark down, ubuntu 4/4 containers)' "$cm_dir/err" ||
        fail "home-launch spillover missing on stderr: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: local' ]] || fail "hl stdout: $cm_out"

    # Host-side fallback (codeo issue / codeo-pool.sh) spilling over to local also surfaces on stderr.
    go_setup "$current-pool"
    echo 3 >"$cm_dir/hl_rc"
    printf '%s\n' 'codeo-container: building image' \
        'pool: spilling over to local (primary workers unavailable: spark load 0.92>=0.85)' >"$cm_dir/stderr_text"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "pool spillover exit $cm_status, err: $cm_err"
    grep -qxF 'pool: spilling over to local (primary workers unavailable: spark load 0.92>=0.85)' "$cm_dir/err" ||
        fail "pool spillover missing on stderr: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: local' ]] || fail "pool stdout: $cm_out"

    # When a primary worker is chosen, no spillover notice is printed.
    go_setup "$current-primary"
    {
        go_noise_lines
        echo 'home-launch: spilling over to local (should not appear for primary)'
    } >"$cm_dir/hl_err"
    echo spark >"$cm_dir/hl_host"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "primary exit $cm_status, err: $cm_err"
    [[ "$cm_err" != *"spilling over to local"* ]] || fail "unexpected spillover on primary pick: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: spark' ]] || fail "primary stdout: $cm_out"
}

t_go_quiet_failure_shows_the_capture() {
    go_setup "$current"
    echo 1 >"$cm_dir/hl_rc"
    { seq -f 'line %g' 1 11; echo 'home-launch: boom'; } >"$cm_dir/hl_err"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    local want="codeo: go: container: home-launch: boom; the branch is pushed: retry with codeo issue 5 feat/5-x"
    grep -qxF "$want" "$cm_dir/err" || fail "failure line: $cm_err"
    local i
    for i in 1 6 11; do
        grep -qxF "line $i" "$cm_dir/err" || fail "line $i missing: $cm_err"
    done
    [[ "$(grep -n -xF 'line 11' "$cm_dir/err" | cut -d: -f1)" -lt "$(grep -n -xF "$want" "$cm_dir/err" | cut -d: -f1)" ]] ||
        fail "capture not before the failure line: $cm_err"
    [[ "$cm_out" == "" ]] || fail "stdout: $cm_out"
    # A long capture: the last 40 lines, then the kept file's path.
    go_setup "$current-long"
    echo 1 >"$cm_dir/hl_rc"
    { seq -f 'line %g' 1 99; echo 'home-launch: boom'; } >"$cm_dir/hl_err"
    cm_tmp="$cm_dir/tmp"
    mkdir -p "$cm_tmp"
    done_run go 5
    cm_tmp=""
    [[ "$cm_status" -eq 1 ]] || fail "long: exit $cm_status, err: $cm_err"
    grep -qxF 'line 61' "$cm_dir/err" || fail "long: line 61 (the 40th from the end) missing: $cm_err"
    ! grep -qxF 'line 60' "$cm_dir/err" || fail "long: more than the last 40 lines: $cm_err"
    local kept
    kept=$(sed -n 's/^codeo: go: the full output is kept in //p' "$cm_dir/err")
    [[ -n "$kept" && -f "$kept" ]] || fail "long: no kept file ($kept): $cm_err"
    [[ "$(wc -l <"$kept")" -eq 100 ]] || fail "long: kept file is not the whole output"
    rm -f "$kept"
}

t_go_quiet_fallback_failure_keeps_the_exit_code() {
    go_setup "$current"
    echo 3 >"$cm_dir/hl_rc"
    echo 7 >"$cm_dir/status"
    printf '%s\n' 'fallback line a' 'fallback line b' >"$cm_dir/stderr_text"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(tail -n 1 "$cm_dir/err")" == "codeo: go: container: codeo issue 5 feat/5-x failed; the branch is pushed: retry with codeo issue 5 feat/5-x" ]] ||
        fail "stderr: $cm_err"
    grep -qxF 'fallback line b' "$cm_dir/err" || fail "capture not shown: $cm_err"
}

t_go_codeo_verbose_env_streams() {
    go_setup "$current"
    go_noise_lines >"$cm_dir/hl_err"
    CODEO_VERBOSE=1 done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -qxF '#6 CACHED' "$cm_dir/err" || fail "CODEO_VERBOSE=1 did not stream: $cm_err"
    go_setup "$current-zero"
    go_noise_lines >"$cm_dir/hl_err"
    CODEO_VERBOSE=0 done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "zero: exit $cm_status, err: $cm_err"
    ! grep -qF '#6 CACHED' "$cm_dir/err" || fail "CODEO_VERBOSE=0 streamed: $cm_err"
    go_setup "$current-child"
    echo 3 >"$cm_dir/hl_rc"
    echo 'raw build noise' >"$cm_dir/stderr_text"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "child: exit $cm_status, err: $cm_err"
    [[ "$(cat "$cm_dir/verbose_seen")" == 1 ]] || fail "quiet go: the fallback child sees $(cat "$cm_dir/verbose_seen"), want 1"
    ! grep -qF 'raw build noise' "$cm_dir/err" || fail "quiet go streamed the child's output: $cm_err"
    go_setup "$current-flag"
    echo 3 >"$cm_dir/hl_rc"
    echo 'raw build noise' >"$cm_dir/stderr_text"
    done_run go 5 --verbose
    grep -qxF 'raw build noise' "$cm_dir/err" || fail "go --verbose hid the child's output: $cm_err"
    [[ "$cm_status" -eq 0 ]] || fail "flag: exit $cm_status, err: $cm_err"
    [[ "$(cat "$cm_dir/verbose_seen")" == 1 ]] || fail "the fallback did not see CODEO_VERBOSE=1: $(cat "$cm_dir/verbose_seen")"
}

t_go_quiet_no_started_on_line_shows_the_capture() {
    go_setup "$current"
    echo 0 >"$cm_dir/hl_rc"
    printf '%s\n' 'noise before a silent start' '#6 CACHED' >"$cm_dir/hl_err"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    local want="codeo: go: container: home-launch.sh did not say where it started the container; the branch is pushed: it may be running: enter it with codeo shell 5, or see codeo list"
    grep -qxF "$want" "$cm_dir/err" || fail "failure line: $cm_err"
    grep -qxF 'noise before a silent start' "$cm_dir/err" || fail "capture not shown: $cm_err"
    [[ "$(grep -n -xF '#6 CACHED' "$cm_dir/err" | cut -d: -f1)" -lt "$(grep -n -xF "$want" "$cm_dir/err" | cut -d: -f1)" ]] ||
        fail "capture not before the failure line: $cm_err"
}

t_go_quiet_unfound_container_shows_the_capture() {
    go_setup "$current"
    echo 3 >"$cm_dir/hl_rc"
    echo codeo-5 >"$cm_dir/psnames"
    touch "$cm_dir/label_fail"
    printf '%s\n' 'fallback noise line' >"$cm_dir/stderr_text"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    grep -qxF 'fallback noise line' "$cm_dir/err" || fail "capture not shown: $cm_err"
    local at after
    at=$(grep -n -xF 'fallback noise line' "$cm_dir/err" | cut -d: -f1)
    after=$(grep -n 'the container started; see the line above' "$cm_dir/err" | cut -d: -f1)
    [[ -n "$after" && "$at" -lt "$after" ]] || fail "capture not before the failure line: $cm_err"
}

t_go_quiet_redacts_before_writing() {
    go_setup "$current"
    echo 1 >"$cm_dir/hl_rc"
    { echo 'fetch https://user:secret@example.test/r.git'; seq -f 'line %g' 1 99; echo 'home-launch: boom'; } >"$cm_dir/hl_err"
    cm_tmp="$cm_dir/tmp"
    mkdir -p "$cm_tmp"
    done_run go 5
    cm_tmp=""
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    local kept
    kept=$(sed -n 's/^codeo: go: the full output is kept in //p' "$cm_dir/err")
    [[ -n "$kept" && -f "$kept" ]] || fail "no kept file: $cm_err"
    ! grep -q secret "$kept" || fail "credential reached the kept file: $(head -n 2 "$kept")"
    grep -qF 'fetch https://<redacted>@example.test/r.git' "$kept" || fail "redacted line missing: $(head -n 2 "$kept")"
    ! grep -q secret "$cm_dir/err" || fail "credential on stderr"
    rm -f "$kept"
}

# go_pty_setup <name>: go_setup, with cm_script pointed at a wrapper that runs the launcher on a pty (script(1)): the
# transcript lands in $cm_dir/tty, $cm_dir/typed (when present) is typed once the [y/N] prompt is in the transcript,
# and the launcher's exit status is the wrapper's.
go_pty_setup() {
    go_setup "$1"
    cm_tmp="$cm_dir/tmp"
    mkdir -p "$cm_tmp"
    make_pty_run "$cm_dir/pty_run" "$bash_abs"
    cat >"$cm_dir/pty.sh" <<WRAP
#!/bin/bash
cmd=\$(printf '%q ' "$bash_abs" "$script" "\$@")
{ [[ ! -e "$cm_dir/typed" ]] || { "$scratch/waitfor" "$cm_dir/tty" 'Create another\? \[y/N\]' && cat "$cm_dir/typed"; }; } | "$cm_dir/pty_run" "$cm_dir/tty" "\$cmd" >/dev/null &
wait \$!
WRAP
    cm_script="$cm_dir/pty.sh"
}

t_go_quiet_prompt_is_not_held_back() {
    go_need_script || return 0
    go_pty_setup "$current"
    echo 3 >"$cm_dir/hl_rc"
    cat >"$cm_home/codeo-container.sh" <<'STUB'
#!/bin/bash
d=${0%/home/*}
echo "${0##*/} $* pwd=$(pwd)" >>"$d/calls"
echo "building noise" >&2
printf 'Create another? [y/N] '
IFS= read -r ans
echo "answer=$ans" >"$d/answer"
echo "devcontainer-start: TODO — after the prompt" >&2
exit 0
STUB
    echo y >"$cm_dir/typed"
    done_run go 5
    cm_script=""
    cm_tmp=""
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err; tty: $(cat -v "$cm_dir/tty")"
    [[ "$(cat "$cm_dir/answer" 2>/dev/null)" == "answer=y" ]] || fail "the fallback never got its answer: $(cat -v "$cm_dir/tty")"
    grep -qF 'Create another? [y/N]' "$cm_dir/tty" || fail "prompt not shown: $(cat -v "$cm_dir/tty")"
    grep -qF 'TODO — after the prompt' "$cm_dir/tty" || fail "TODO after the prompt missing: $(cat -v "$cm_dir/tty")"
    local tty_lines
    tty_lines=$(tr '\r' '\n' <"$cm_dir/tty")
    ! grep -qx 'building noise' <<<"$tty_lines" || fail "noise shown: $(cat -v "$cm_dir/tty")"
}

# go_dup_stub: a fallback stub that prints an earlier noise line, the duplicate-container explanation and its prompt.
go_dup_stub() {
    cat >"$cm_home/codeo-container.sh" <<'STUB'
#!/bin/bash
d=${0%/home/*}
echo "#6 CACHED" >&2
echo "Issue #5 already has containers on record:"
echo "  - codeo-5 on hostA (running)"
echo "  - codeo-5b on hostB"
echo "A row on another host is not proof the container still exists."
printf 'Create another? [y/N] '
IFS= read -r ans
echo "answer=$ans" >"$d/answer"
exit 0
STUB
}

t_go_quiet_prompt_shows_the_duplicate_list_first() {
    go_need_script || return 0
    go_pty_setup "$current"
    echo 3 >"$cm_dir/hl_rc"
    go_dup_stub
    echo y >"$cm_dir/typed"
    done_run go 5
    cm_script=""
    cm_tmp=""
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err; tty: $(cat -v "$cm_dir/tty")"
    [[ "$(cat "$cm_dir/answer" 2>/dev/null)" == "answer=y" ]] || fail "no answer: $(cat -v "$cm_dir/tty")"
    local tty_lines p h r a
    tty_lines=$(tr '\r' '\n' <"$cm_dir/tty" | sed -E $'s/\033\\[[0-9;?]*[A-Za-z]//g')
    p=$(awk '!f && /^Create another\? \[y\/N\]/ { print NR; f = 1 }' <<<"$tty_lines")
    h=$(awk '!f && /^Issue #5 already has containers on record:$/ { print NR; f = 1 }' <<<"$tty_lines")
    r=$(awk '!f && /^  - codeo-5b on hostB$/ { print NR; f = 1 }' <<<"$tty_lines")
    a=$(awk '!f && /^A row on another host is not proof/ { print NR; f = 1 }' <<<"$tty_lines")
    [[ -n "$p" && -n "$h" && -n "$r" && -n "$a" ]] || fail "list or prompt missing: $(cat -v "$cm_dir/tty")"
    [[ "$h" -lt "$r" && "$r" -lt "$a" && "$a" -le "$p" ]] || fail "list not before the prompt: $(cat -v "$cm_dir/tty")"
    ! grep -qx '#6 CACHED' <<<"$tty_lines" || fail "unrelated capture shown: $(cat -v "$cm_dir/tty")"
}

t_go_verbose_prompt_shows_the_duplicate_list_once() {
    go_need_script || return 0
    go_pty_setup "$current"
    echo 3 >"$cm_dir/hl_rc"
    go_dup_stub
    echo y >"$cm_dir/typed"
    CODEO_VERBOSE=1 done_run go 5
    cm_script=""
    cm_tmp=""
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err; tty: $(cat -v "$cm_dir/tty")"
    local tty_lines n
    tty_lines=$(tr '\r' '\n' <"$cm_dir/tty" | sed -E $'s/\033\\[[0-9;?]*[A-Za-z]//g')
    n=$(grep -c '^Issue #5 already has containers on record:$' <<<"$tty_lines" || true)
    [[ "$n" -eq 1 ]] || fail "header shown $n times: $(cat -v "$cm_dir/tty")"
    n=$(grep -c '^  - codeo-5b on hostB$' <<<"$tty_lines" || true)
    [[ "$n" -eq 1 ]] || fail "row shown $n times: $(cat -v "$cm_dir/tty")"
}

t_go_tty_quiet_spinner_shows_live_activity() {
    go_need_script || return 0
    go_pty_setup "$current"
    cat >"$cm_dir/clone/.devcontainer/scripts/home-launch.sh" <<'STUB'
#!/usr/bin/env bash
d=${PWD%/clone}
echo "#6 CACHED" >&2
"$d/../waitfor" "$d/tty" '#6 CACHED.*\([1-9][0-9]*s\)'
echo "#7 exporting" >&2
"$d/../waitfor" "$d/tty" 'starting container\.\.\. — #7 exporting'
echo "home-launch: started on pool2"
STUB
    chmod +x "$cm_dir/clone/.devcontainer/scripts/home-launch.sh"
    done_run go 5
    cm_script=""
    cm_tmp=""
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err; tty: $(cat -v "$cm_dir/tty")"
    local frames
    frames=$(tr '\r' '\n' <"$cm_dir/tty")
    grep -E '\[7/7\] container  starting container\.\.\. . #6 CACHED' <<<"$frames" >/dev/null ||
        grep -E 'starting container\.\.\. — #6 CACHED' <<<"$frames" >/dev/null || fail "no frame with #6 CACHED: $(cat -v "$cm_dir/tty")"
    grep -E '#6 CACHED.*\(([1-9][0-9]*)s\)' <<<"$frames" >/dev/null || fail "no elapsed counter on the #6 frame: $(cat -v "$cm_dir/tty")"
    grep -q 'starting container\.\.\. — #7 exporting' <<<"$frames" || fail "no frame with #7 exporting: $(cat -v "$cm_dir/tty")"
    grep -q '\[7/7\] container  started' <<<"$frames" || fail "no settled step: $(cat -v "$cm_dir/tty")"
    # No raw noise as a line of its own (a frame carries it after the label, never alone).
    ! grep -qx '#6 CACHED' <<<"$(tr -d '\033' <<<"$frames" | sed 's/\[K//')" || fail "raw noise line: $(cat -v "$cm_dir/tty")"
}

t_go_non_tty_announces_step_7_once() {
    go_setup "$current"
    go_noise_lines >"$cm_dir/hl_err"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(grep -c '^  \[7/7\] container  starting container\.\.\.$' "$cm_dir/err")" -eq 1 ]] || fail "announce count: $cm_err"
    ! grep -q $'\033' "$cm_dir/err" || fail "escape in non-TTY stderr"
    ! grep -q $'\r' "$cm_dir/err" || fail "CR in non-TTY stderr"
    go_setup "$current-off"
    go_noise_lines >"$cm_dir/hl_err"
    CODEO_PROGRESS=0 done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "off: exit $cm_status, err: $cm_err"
    ! grep -q '\[7/7\]' "$cm_dir/err" || fail "CODEO_PROGRESS=0 printed a step line: $cm_err"
    ! grep -qF '#6 CACHED' "$cm_dir/err" || fail "CODEO_PROGRESS=0 showed noise: $cm_err"
}

t_go_term_stops_spinner_and_removes_label_file() {
    go_need_script || return 0
    go_pty_setup "$current"
    cat >"$cm_dir/clone/.devcontainer/scripts/home-launch.sh" <<'STUB'
#!/usr/bin/env bash
echo "#6 CACHED" >&2
echo $$ >"${PWD%/clone}/hl.pid"
exec sleep 120
STUB
    chmod +x "$cm_dir/clone/.devcontainer/scripts/home-launch.sh"
    # The wrapper records the launcher's PID and TERMs that one process once the spinner has drawn a frame.
    make_pty_run "$cm_dir/pty_run" "$bash_abs"
    cat >"$cm_dir/pty.sh" <<WRAP
#!/bin/bash
cmd=\$(printf '%q ' "$bash_abs" -c 'echo \$\$ >"\$0"; exec "\$@"' "$cm_dir/go.pid" "$bash_abs" "$script" "\$@")
"$cm_dir/pty_run" "$cm_dir/tty" "\$cmd" </dev/null >/dev/null &
sp=\$!
"$scratch/waitfor" "$cm_dir/tty" 'starting container\.\.\. — #6 CACHED'
compgen -G "$cm_dir/tmp/codeo-go-label.*" >"$cm_dir/label_seen" || true
kill -TERM "\$(cat "$cm_dir/go.pid")"
wait \$sp
WRAP
    # Another run of this file has a "codeo go 5" of its own with this command line: the TERM must not reach it.
    mkfifo "$cm_dir/5"
    (cd "$cm_dir" && exec -a "$bash_abs $script go" cat 5) &
    local decoy=$!
    done_run go 5
    cm_script=""
    kill -0 "$decoy" 2>/dev/null || fail "the TERM reached a codeo go 5 this case did not start"
    kill "$decoy" 2>/dev/null || true
    wait "$decoy" 2>/dev/null || true
    [[ "$cm_status" -eq 143 ]] || fail "exit $cm_status, want 143; tty: $(cat -v "$cm_dir/tty")"
    [[ -s "$cm_dir/label_seen" ]] || fail "no codeo-go-label.* file existed before TERM (the check below would be vacuous)"
    local left
    left=$(find "$cm_dir/tmp" -name 'codeo-go-label.*' 2>/dev/null)
    cm_tmp=""
    [[ -z "$left" ]] || fail "label file left behind: $left"
    kill "$(cat "$cm_dir/hl.pid")" 2>/dev/null || true
}

t_go_tty_fallback_spinner_shows_the_build_line() {
    go_need_script || return 0
    go_pty_setup "$current"
    echo 3 >"$cm_dir/hl_rc"
    cat >"$cm_home/codeo-container.sh" <<'STUB'
#!/bin/bash
d=${0%/home/*}
echo "${0##*/} $* pwd=$(pwd)" >>"$d/calls"
echo "#12 [6/9] RUN npm ci" >&2
"$d/../waitfor" "$d/tty" 'starting container\.\.\. — #12 \[6/9\] RUN npm ci \('
exit 0
STUB
    done_run go 5
    cm_script=""
    cm_tmp=""
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err; tty: $(cat -v "$cm_dir/tty")"
    local frames
    frames=$(tr '\r' '\n' <"$cm_dir/tty")
    grep -q 'starting container\.\.\. — #12 \[6/9\] RUN npm ci (' <<<"$frames" ||
        fail "no spinner frame carrying the build line: $(cat -v "$cm_dir/tty")"
    ! grep -qx '#12 \[6/9\] RUN npm ci' <<<"$frames" || fail "raw build line shown: $(cat -v "$cm_dir/tty")"
}

t_go_quiet_unnamed_container_shows_the_capture() {
    go_setup "$current"
    echo 0 >"$cm_dir/hl_rc"
    printf '%s\n' 'noise before the name lookup' 'home-launch: started on pool2' >"$cm_dir/hl_err"
    STUB_LOGIN="" done_run go 5
    [[ "$cm_status" -ne 0 ]] || { echo "skip $current: the stubbed host still names the container"; return 0; }
    grep -qxF 'noise before the name lookup' "$cm_dir/err" || fail "capture not shown: $cm_err"
}

# go_driver <body>: write $scratch/go-tty/driver.sh, which sources every helper of the rendered launcher (all of it but
# the final main call) and then runs <body>.
go_driver() {
    mkdir -p "$scratch/go-tty"
    {
        printf '#!/usr/bin/env bash\n'
        printf 'source <(sed '"'"'$d'"'"' "%s")\n' "$script"
        printf 'waitfor() { "%s" "$@"; }\n' "$scratch/waitfor"
        printf '%s\n' "$1"
    } >"$scratch/go-tty/driver.sh"
    chmod +x "$scratch/go-tty/driver.sh"
}

# go_tty_run [VAR=value ...]: run the driver under script(1) so stderr is a terminal; transcript in $scratch/go-tty/tty.
go_tty_run() {
    rm -f "$scratch/go-tty/tty"
    make_pty_run "$scratch/go-tty/pty_run" "$bash_abs"
    (cd "$scratch/go-tty" && env -i HOME="$scratch/go-tty" PATH="$PATH" "$@" \
        "$scratch/go-tty/pty_run" "$scratch/go-tty/tty" "$bash_abs $scratch/go-tty/driver.sh" </dev/null >/dev/null 2>&1) || true
}

# go_need_script: succeed when script(1) exists; otherwise print the skip line and fail.
go_need_script() {
    command -v script >/dev/null 2>&1 && return 0
    echo "skip $current: tty case (no script(1) on this host)"
    return 1
}

t_waitfor_waits_for_a_frame_and_reports_a_missing_one() {
    local st=0
    printf 'a\rframe two (3s)\r' >"$scratch/probe"
    "$scratch/waitfor" "$scratch/probe" '^frame two \(3s\)$' || fail "a frame after \\r was not found"
    CM_WAIT_MAX=1 "$scratch/waitfor" "$scratch/probe" 'a.*frame' || st=$?
    [[ "$st" -eq 1 ]] || fail "two frames matched as one, or wrong status: $st"
    grep -qF 'never saw /a.*frame/' "$scratch/wait-timeouts" 2>/dev/null || fail "the timeout was not recorded"
    : >"$scratch/wait-timeouts"
}

t_spinner_label_follows_the_label_file() {
    go_need_script || return 0
    go_driver 'lf="$PWD/label"; printf "%s\n" "#12 [6/9] RUN npm ci" >"$lf"
prog_label_file=$lf
prog_spin_start "[7/7] container  starting container..."
waitfor "$PWD/tty" "#12 \[6/9\] RUN npm ci"
printf "%s\n" "#13 exporting layers" >"$lf"
waitfor "$PWD/tty" "#13 exporting layers"
waitfor "$PWD/tty" "\(2s\)"
prog_spin_stop'
    go_tty_run
    grep -q '#12 \[6/9\] RUN npm ci' "$scratch/go-tty/tty" || fail "first label missing: $(cat -v "$scratch/go-tty/tty")"
    grep -q '#13 exporting layers' "$scratch/go-tty/tty" || fail "second label missing: $(cat -v "$scratch/go-tty/tty")"
    grep -Eq '\((2|3)s\)' "$scratch/go-tty/tty" || fail "no elapsed counter: $(cat -v "$scratch/go-tty/tty")"
}

t_spinner_restart_keeps_elapsed() {
    go_need_script || return 0
    go_driver 'prog_spin_start "restarted step" 7
waitfor "$PWD/tty" "\(7s\)"
prog_spin_stop'
    go_tty_run
    grep -Eq '\((7|8)s\)' "$scratch/go-tty/tty" || fail "no (7s) counter: $(cat -v "$scratch/go-tty/tty")"
    ! grep -q '(0s)' "$scratch/go-tty/tty" || fail "counter restarted at 0: $(cat -v "$scratch/go-tty/tty")"
}

t_spinner_label_no_color_has_no_escapes() {
    go_need_script || return 0
    go_driver 'lf="$PWD/label"; printf "%s\n" "#12 [6/9] RUN npm ci" >"$lf"
prog_label_file=$lf
prog_spin_start "[7/7] container  starting container..."
waitfor "$PWD/tty" "#12 \[6/9\] RUN npm ci"
prog_spin_stop'
    go_tty_run NO_COLOR=1
    grep -q '#12 \[6/9\] RUN npm ci' "$scratch/go-tty/tty" || fail "label missing: $(cat -v "$scratch/go-tty/tty")"
    ! grep -q $'\033' "$scratch/go-tty/tty" || fail "escape codes under NO_COLOR: $(cat -v "$scratch/go-tty/tty")"
}

t_redact_line_strips_userinfo() {
    go_driver 'redact_line "fetch https://user:secret@example.test/r.git ok"
redact_line "plain line, no url"
redact_line "a https://u:p@h/x and ssh://git@h2/y done"
redact_line "see https://github.com for codeo@codeo"
redact_line "token ghp_abcdefghijklmnopqrstuvwxyz0123456789 failed"
redact_line "Authorization: Bearer secret-bearer-xyz"'
    local out
    out=$("$bash_abs" "$scratch/go-tty/driver.sh")
    [[ "$(sed -n 1p <<<"$out")" == "fetch https://<redacted>@example.test/r.git ok" ]] || fail "one url: $out"
    [[ "$(sed -n 2p <<<"$out")" == "plain line, no url" ]] || fail "unchanged line: $out"
    [[ "$(sed -n 3p <<<"$out")" == "a https://<redacted>@h/x and ssh://<redacted>@h2/y done" ]] || fail "two urls: $out"
    [[ "$(sed -n 4p <<<"$out")" == "see https://github.com for codeo@codeo" ]] || fail "cross-space: $out"
    [[ "$(sed -n 5p <<<"$out")" == "token <redacted> failed" ]] || fail "ghp token: $out"
    [[ "$(sed -n 6p <<<"$out")" == "Authorization: Bearer <redacted>" ]] || fail "bearer header: $out"
}

t_redact_stream_never_crosses_whitespace() {
    local f fn got
    for f in .devcontainer/codeo .devcontainer/codeo-container.sh .devcontainer/codeo-serve.sh .sbx/codeo-sandbox.sh; do
        fn=$(sed -n '/^redact_stream() {/,/^}/p' "$repo/$f")
        [[ -n "$fn" ]] || { fail "$f: redact_stream not found"; continue; }
        got=$(bash -c "$fn; redact_stream" <<< 'see https://github.com for codeo@codeo')
        [[ "$got" == 'see https://github.com for codeo@codeo' ]] || fail "$f preserved: $got"
        got=$(bash -c "$fn; redact_stream" <<< 'https://user:token@host/path')
        [[ "$got" == 'https://<redacted>@host/path' ]] || fail "$f user:token: $got"
        got=$(bash -c "$fn; redact_stream" <<< 'https://token@host/path')
        [[ "$got" == 'https://<redacted>@host/path' ]] || fail "$f token: $got"
        got=$(bash -c "$fn; redact_stream" <<< 'a https://u:p@h/x and ssh://git@h2/y')
        [[ "$got" == 'a https://<redacted>@h/x and ssh://<redacted>@h2/y' ]] || fail "$f two urls: $got"
        got=$(bash -c "$fn; redact_stream" <<< $'tok ghp_abcdef0123456789\n-----BEGIN RSA PRIVATE KEY-----\nSECRETBODY\n-----END RSA PRIVATE KEY-----\nok')
        [[ "$got" == $'tok <redacted>\n<redacted>\nok' ]] || fail "$f token+pem: $got"
    done
    local ds_line ds_sed
    ds_line=$(grep -F 'plugins_last=' "$repo/.devcontainer/scripts/devcontainer-start.sh" | grep -F 's#://' || true)
    [[ -n "$ds_line" ]] || { fail "devcontainer-start.sh: redaction line not found"; return; }
    ds_sed=$(sed -E "s/.*tail -n 1 \| sed '([^']+)'.*/\1/" <<<"$ds_line")
    got=$(sed "$ds_sed" <<< 'see https://github.com for codeo@codeo')
    [[ "$got" == 'see https://github.com for codeo@codeo' ]] || fail "devcontainer-start.sh preserved: $got"
    got=$(sed "$ds_sed" <<< 'https://user:token@host/path')
    [[ "$got" == 'https://host/path' ]] || fail "devcontainer-start.sh user:token: $got"
    got=$(sed "$ds_sed" <<< 'https://token@host/path')
    [[ "$got" == 'https://host/path' ]] || fail "devcontainer-start.sh token: $got"
}

t_spinner_stops_on_term_and_removes_nothing_it_does_not_own() {
    go_need_script || return 0
    go_driver 'trap "prog_spin_stop; exit 143" TERM
lf="$PWD/label"; printf "%s\n" "#12 building" >"$lf"
prog_label_file=$lf
prog_spin_start "[7/7] container  starting container..."
waitfor "$PWD/tty" "#12 building"
kill -TERM $$
sleep 5 &
wait $!'
    go_tty_run
    [[ -f "$scratch/go-tty/label" ]] || fail "the label file is gone"
    # The transcript's script(1) banner lines are not spinner output; the last thing printed before "Script done" must be the erase.
    local body
    body=$(grep -v '^Script ' "$scratch/go-tty/tty" | tr -d '\n')
    [[ "$body" == *$'\r\033[K' ]] || fail "the spinner line was not erased at the end: $(cat -v "$scratch/go-tty/tty")"
    [[ "${body%$'\r\033[K'}" == *"#12 building"* ]] || fail "the spinner never showed the label: $(cat -v "$scratch/go-tty/tty")"
}

t_spinner_no_color_frame_has_fixed_width() {
    go_need_script || return 0
    go_driver 'lf="$PWD/label"; printf "%s\n" "#12 [6/9] RUN a-very-long-docker-step-line-xxxxxxxxxxxxxxxxx" >"$lf"
prog_label_file=$lf
prog_spin_start "[7/7] container  starting container..."
waitfor "$PWD/tty" "#12 \[6/9\]"
printf "%s\n" "#13 done" >"$lf"
waitfor "$PWD/tty" "#13 done"
prog_spin_stop'
    go_tty_run NO_COLOR=1
    ! grep -q $'\033' "$scratch/go-tty/tty" || fail "escape codes under NO_COLOR: $(cat -v "$scratch/go-tty/tty")"
    local frames first last
    frames=$(grep -v '^Script ' "$scratch/go-tty/tty" | tr '\r' '\n' | sed 's/—/-/' | grep 'starting container')
    first=$(head -n 1 <<<"$frames")
    last=$(tail -n 1 <<<"$frames")
    [[ "$last" == *"#13 done"* ]] || fail "last frame lacks the new text: $last"
    [[ "$last" != *"docker-step"* ]] || fail "last frame keeps the old text: $last"
    # A shorter text must still overwrite the longer one: frames are padded to one width (the counter may grow by a digit).
    [[ $((${#first} - ${#last})) -le 0 ]] || fail "a shorter frame (${#last}) than the first (${#first}) would leave the old tail on screen: $frames"
}

t_spinner_no_color_frame_fits_what_stop_erases() {
    go_need_script || return 0
    go_driver 'prog_spin_start "[7/7] container  starting container..." 99996
waitfor "$PWD/tty" "\(1666m 3[789]s\)"
prog_spin_stop'
    go_tty_run NO_COLOR=1
    local segs widest erase
    segs=$(grep -v '^Script ' "$scratch/go-tty/tty" | tr '\r' '\n' | sed 's/—/-/')
    widest=$(grep 'starting container' <<<"$segs" | awk '{ if (length($0) > m) m = length($0) } END { print m + 0 }')
    erase=$(grep -E '^ +$' <<<"$segs" | awk '{ if (length($0) > m) m = length($0) } END { print m + 0 }')
    [[ "$widest" -gt 0 ]] || fail "no frame was drawn: $(cat -v "$scratch/go-tty/tty")"
    [[ "$erase" -ge "$widest" ]] || fail "stop erases $erase columns but a frame is $widest wide: a tail survives on the next line"
}

t_spinner_term_exits_143() {
    go_driver 'trap "prog_spin_stop; exit 143" TERM
prog_spin_start "[7/7] container  starting container..."
kill -TERM $$
sleep 5 &
wait $!'
    local st=0
    "$bash_abs" "$scratch/go-tty/driver.sh" </dev/null >/dev/null 2>&1 || st=$?
    [[ "$st" -eq 143 ]] || fail "exit status $st, want 143"
}

t_go_forwards_engine_and_verbose_to_home_launch() {
    go_agy_setup "$current"
    done_run go 5 --engine agy --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "home-launch.sh start 5 feat/5-x --engine agy --verbose pwd=$cm_dir/clone"

    # Older host refusal from home-launch.sh surfaces clearly at the container step.
    go_agy_setup "$current-older"
    echo 1 >"$cm_dir/hl_rc"
    echo "home-launch: refused: pool2 rejected the start flags (it may be running an older codeo; run codeo update on pool2)" >"$cm_dir/hl_err"
    done_run go 5 --engine agy
    [[ "$cm_status" -eq 1 ]] || fail "older host rc=$cm_status err=$cm_err"
    grep -qF "codeo: go: container: home-launch: refused: pool2 rejected the start flags (it may be running an older codeo; run codeo update on pool2)" "$cm_dir/err" ||
        fail "older host err: $cm_err"
}

t_go_allow_privileged_refused_on_host_service_and_works_on_fallback() {
    go_setup "$current-pool"
    printf 'local: serve: ok\nworker1: serve: ok\n' >"$cm_dir/ping_out"
    echo 0 >"$cm_dir/ping_rc"
    done_run go 5 --allow-privileged
    [[ "$cm_status" -eq 1 ]] || fail "pool allow-priv expected exit 1: $cm_status err=$cm_err"
    grep -qF "codeo: go: container: --allow-privileged cannot be sent through the host service (local, worker1)" "$cm_dir/err" ||
        fail "pool allow-priv err: $cm_err"
    ! grep -q '^home-launch.sh start' "$cm_dir/calls" || fail "home-launch start ran despite --allow-privileged"
    ! grep -q '^codeo-container.sh issue' "$cm_dir/calls" || fail "local issue ran despite active host service"

    go_setup "$current-host"
    printf 'worker1: serve: ok\n' >"$cm_dir/ping_out"
    echo 0 >"$cm_dir/ping_rc"
    done_run go 5 --host worker1 --allow-privileged
    [[ "$cm_status" -eq 1 ]] || fail "explicit host allow-priv expected exit 1: $cm_status err=$cm_err"
    grep -qF "codeo: go: container: --allow-privileged cannot be sent through the host service to worker1" "$cm_dir/err" ||
        fail "explicit host allow-priv err: $cm_err"

    go_setup "$current-fallback"
    echo 3 >"$cm_dir/ping_rc"
    done_run go 5 --allow-privileged
    [[ "$cm_status" -eq 0 ]] || fail "fallback allow-priv failed: $cm_status err=$cm_err"
    expect_call "codeo-container.sh issue 5 feat/5-x --allow-privileged pwd=$cm_home"
}

t_home_pick_legacy_owner_slug_home_container() {
    # Caller-owned legacy owner-slug home container is picked over the host clone.
    done_container_setup "$current-mine"
    printf 'codeo-alice-home\n' >"$cm_dir/psnames"
    echo Alice >"$cm_dir/owner"
    cm_cwd="$cm_dir/clone"
    done_run done 5 --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "mine exit $cm_status, err: $cm_err"
    [[ "$(done_execs)" == *"cleanup.sh prove 5"* ]] || fail "mine did not use container: $(cat "$cm_dir/calls")"

    # Foreign-owned legacy owner-slug home container is not selected.
    done_container_setup "$current-foreign"
    printf 'codeo-alice-home\n' >"$cm_dir/psnames"
    echo bob >"$cm_dir/owner"
    cm_cwd="$cm_dir/h"
    done_run done 5 --sandbox
    [[ "$cm_status" -eq 1 ]] || fail "foreign exit $cm_status, err: $cm_err"
    grep -q 'no home container and no home checkout' "$cm_dir/err" || fail "foreign stderr: $cm_err"
    [[ -z "$(done_execs)" ]] || fail "foreign used container: $(done_execs)"

    # Unlabelled legacy owner-slug home container is not selected.
    done_container_setup "$current-unlabelled"
    printf 'codeo-alice-home\n' >"$cm_dir/psnames"
    : >"$cm_dir/owner"
    cm_cwd="$cm_dir/h"
    done_run done 5 --sandbox
    [[ "$cm_status" -eq 1 ]] || fail "unlabelled exit $cm_status, err: $cm_err"
    grep -q 'no home container and no home checkout' "$cm_dir/err" || fail "unlabelled stderr: $cm_err"
    [[ -z "$(done_execs)" ]] || fail "unlabelled used container: $(done_execs)"
}

t_go_fallback_reports_remote_pool_host() {
    # --host <worker> taking the codeo issue fallback (container) reports <worker> on [7/7] and stdout host:.
    go_setup "$current-host-container"
    pool_stub
    echo 3 >"$cm_dir/hl_rc"
    echo spark >"$cm_dir/pick_out"
    CODEO_PROGRESS=1 done_run go 5 --host spark
    [[ "$cm_status" -eq 0 ]] || fail "host-container exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: spark' ]] || fail "host-container stdout: $cm_out"
    grep -qF '[7/7] container  started codeo-alice-2bd806c9-5 on spark' "$cm_dir/err" || fail "host-container step: $cm_err"
    grep -q 'codeo-pool.sh start --runtime container --engine claude --verbose spark 5 feat/5-x' "$cm_dir/calls" || fail "host-container calls: $(cat "$cm_dir/calls")"

    # --host <worker> taking the codeo issue fallback (worktree) reports <worker>.
    go_setup "$current-host-worktree"
    pool_stub
    echo 3 >"$cm_dir/hl_rc"
    echo spark >"$cm_dir/pick_out"
    CODEO_PROGRESS=1 done_run go 5 --worktree --host spark
    [[ "$cm_status" -eq 0 ]] || fail "host-worktree exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'worktree: codeo-5\nbranch: feat/5-x\nhost: spark' ]] || fail "host-worktree stdout: $cm_out"
    grep -qF '[7/7] container  started codeo-5 on spark' "$cm_dir/err" || fail "host-worktree step: $cm_err"

    # --caps <tag> taking the codeo issue fallback reports the picked worker.
    go_setup "$current-caps"
    pool_stub
    echo 3 >"$cm_dir/hl_rc"
    echo spark >"$cm_dir/pick_out"
    CODEO_PROGRESS=1 done_run go 5 --caps gpu
    [[ "$cm_status" -eq 0 ]] || fail "caps exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: spark' ]] || fail "caps stdout: $cm_out"
    grep -qF '[7/7] container  started codeo-alice-2bd806c9-5 on spark' "$cm_dir/err" || fail "caps step: $cm_err"

    # Local fallback and sandbox continue to report local.
    go_setup "$current-local"
    pool_stub
    echo 3 >"$cm_dir/hl_rc"
    CODEO_PROGRESS=1 done_run go 5 --host local
    [[ "$cm_status" -eq 0 ]] || fail "local exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-2bd806c9-5\nbranch: feat/5-x\nhost: local' ]] || fail "local stdout: $cm_out"
    grep -qF '[7/7] container  started codeo-alice-2bd806c9-5 on local' "$cm_dir/err" || fail "local step: $cm_err"

    go_setup "$current-sandbox"
    CODEO_PROGRESS=1 done_run go 5 --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "sandbox exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'sandbox: codeo-5\nbranch: feat/5-x\nhost: local' ]] || fail "sandbox stdout: $cm_out"
    grep -qF '[7/7] container  started codeo-5 on local' "$cm_dir/err" || fail "sandbox step: $cm_err"
}

cases=(
    t_waitfor_waits_for_a_frame_and_reports_a_missing_one
    t_go_keychain_locked_fallback_after_a_ping_refuses_naming_docker
    t_go_keychain_locked_fallback_with_a_credential_free_config_goes_on
    t_go_keychain_unlocked_fallback_rechecks_once
    t_go_keychain_unlocked_at_the_gate_and_locked_at_the_fallback_refuses_naming_docker
    t_go_help_lists_seven_steps_and_the_keychain_rule
    t_spinner_label_follows_the_label_file
    t_spinner_restart_keeps_elapsed
    t_spinner_label_no_color_has_no_escapes
    t_redact_line_strips_userinfo
    t_redact_stream_never_crosses_whitespace
    t_spinner_stops_on_term_and_removes_nothing_it_does_not_own
    t_spinner_term_exits_143
    t_spinner_no_color_frame_has_fixed_width
    t_spinner_no_color_frame_fits_what_stop_erases
    t_go_verbose_streams_home_launch_progress_to_stderr
    t_go_quiet_hides_home_launch_noise
    t_go_quiet_shows_todo_lines_beneath_the_step_line
    t_go_quiet_hides_buildkit_warning_lines
    t_go_quiet_shows_plugins_failure_lines_only
    t_go_quiet_fallback_hides_plumbing
    t_go_quiet_surfaces_spillover_on_local_and_silent_on_primary
    t_go_quiet_failure_shows_the_capture
    t_go_quiet_fallback_failure_keeps_the_exit_code
    t_go_codeo_verbose_env_streams
    t_go_quiet_no_started_on_line_shows_the_capture
    t_go_quiet_unfound_container_shows_the_capture
    t_go_quiet_redacts_before_writing
    t_go_quiet_prompt_is_not_held_back
    t_go_quiet_prompt_shows_the_duplicate_list_first
    t_go_verbose_prompt_shows_the_duplicate_list_once
    t_go_tty_quiet_spinner_shows_live_activity
    t_go_tty_fallback_spinner_shows_the_build_line
    t_go_quiet_unnamed_container_shows_the_capture
    t_go_non_tty_announces_step_7_once
    t_go_term_stops_spinner_and_removes_label_file
    t_go_and_done_emit_plain_progress_without_ansi_on_pipe
    t_serve_runs_script
    t_serve_bad_arguments_are_usage_errors
    t_serve_pool_verbs_run_scripts
    t_serve_pool_bad_arguments_are_usage_errors
    t_serve_downloads_missing_pool_script
    t_serve_downloads_missing_script
    t_serve_pool_verbs_fetch_only_the_pool_script
    t_serve_home_beats_codeo_home_for_the_role
    t_go_refuses_an_unowned_container
    t_go_prints_the_resolved_name
    t_done_removes_when_every_proof_passes
    t_done_names_the_failed_proof_and_removes_nothing
    t_done_unsaved_work_still_refuses
    t_done_proves_locally_removes_remotely_and_records_locally
    t_done_remote_failure_records_nothing
    t_done_removes_nothing_when_the_proof_fails
    t_done_local_holder_removes_here
    t_done_container_not_found_records_nothing
    t_done_record_failure_warns_and_exits_zero
    t_done_passes_the_kind_flag_to_rm
    t_done_sandbox_end_failure_records_nothing
    t_done_never_passes_force
    t_done_dies_with_codeo_roots_line
    t_done_runs_in_the_home_container
    t_done_precedence_explicit_clone_beats_the_container
    t_done_precedence_container_beats_the_current_directory
    t_done_uses_the_current_directory_without_a_container
    t_done_stopped_home_is_started_by_exec
    t_done_locked_keychain_in_container_mode_goes_on
    t_done_locked_keychain_in_clone_mode_goes_on
    t_done_without_any_home_says_what_to_run
    t_done_docker_down_falls_to_the_clone
    t_done_legacy_home_name_is_found
    t_go_runs_the_steps_in_order
    t_go_syncs_once_in_container
    t_done_syncs_once
    t_go_stdout_unchanged_with_sync_output
    t_go_clone_mode_runs_script
    t_go_clone_without_script_notice
    t_go_off_switch_runs_nothing_noisy
    t_sync_failure_does_not_stop_go
    t_go_ready_card_is_not_moved
    t_go_missing_jq_stops_before_the_board
    t_go_missing_claude_stops_before_the_board
    t_go_without_a_board_skips_the_move
    t_go_existing_branch_stops_before_the_board
    t_go_stops_on_each_init_failure
    t_go_recovered_denial_starts_the_container
    t_go_denied_run_without_a_branch_has_no_sign_out_hint
    t_go_denials_with_several_branches_is_the_verify_line
    t_go_unsuccessful_run_in_the_home_container_keeps_the_hint
    t_go_container_failure_says_how_to_retry
    t_go_fallback_prints_no_pool_note
    t_go_fallback_names_an_unanswering_pool_host
    t_go_fallback_keeps_stdout_clean_and_streams_stderr
    t_go_fallback_failure_without_a_host_that_did_not_answer_is_unchanged
    t_go_started_without_a_started_on_line_points_at_shell
    t_go_other_exit_code_names_the_status
    t_go_names_the_retry_when_the_label_read_fails_after_the_start
    t_go_names_the_refusal_when_the_started_container_is_not_the_callers
    t_go_passes_kind_and_yes_to_issue
    t_go_keychain_locked_clone_mode_refuses_naming_claude
    t_go_keychain_locked_clone_mode_with_sandbox_still_names_claude
    t_go_keychain_locked_container_sandbox_refuses_naming_sbx
    t_go_keychain_locked_container_service_answers_goes_on
    t_go_keychain_locked_container_local_start_refuses_naming_docker
    t_go_keychain_locked_container_local_start_with_a_credential_free_config_goes_on
    t_go_keychain_locked_container_ignores_the_callers_docker_config
    t_go_keychain_locked_container_honours_docker_config_env
    t_go_keychain_locked_container_without_jq_stops_on_jq
    t_go_keychain_unlocked_makes_no_extra_call
    t_go_keychain_locked_ping_shows_a_line
    t_go_keychain_locked_missing_home_script_names_the_download_failure
    t_go_keychain_unlocked_shows_no_checking_line
    t_go_keychain_check_follows_home_pick
    t_go_never_passes_bare
    t_go_odd_claude_output_is_one_init_line
    t_go_stderr_warning_on_success_is_not_the_path
    t_go_creates_a_missing_home
    t_go_home_that_cannot_be_created_is_one_home_line
    t_go_honours_a_custom_ready_name
    t_go_shows_the_last_claude_stderr_line
    t_go_board_stderr_is_not_the_status
    t_go_names_a_sandbox_by_kind
    t_go_refuses_a_card_that_is_not_ready
    t_go_custom_ready_name_is_named_in_the_refusal
    t_go_never_reads_the_backlog_name
    t_go_prints_lease_notes_on_stderr
    t_go_lease_read_failure_is_one_note
    t_go_init_runs_without_launching
    t_go_starts_the_container_through_home_launch
    t_go_exit_3_falls_back_to_codeo_issue
    t_go_missing_home_launch_script_falls_back_to_codeo_issue
    t_go_with_the_current_directory_as_the_home
    t_go_uses_the_claude_in_the_home_not_the_host
    t_go_exit_1_stops_at_container
    t_go_sandbox_never_calls_home_launch
    t_go_passes_yes_to_issue_on_the_fallback
    t_go_runs_in_the_home_container
    t_go_missing_claude_in_the_home_stops_at_home
    t_go_signed_out_claude_stops_at_init_with_the_hint
    t_go_home_root_error_has_one_prefix
    t_go_agy_runs_init_and_never_claude
    t_go_agy_status_error_stops_at_init
    t_go_agy_denied_without_branch_stops_at_init
    t_go_agy_denied_but_pushed_is_a_note
    t_go_agy_error_without_response_shows_the_error
    t_go_agy_with_codeo_home_clone_is_refused
    t_go_agy_missing_in_the_home_stops_at_home
    t_go_agy_in_a_home_checkout_is_refused
    t_go_agy_sandbox_is_refused
    t_go_retry_hint_keeps_a_one_run_engine
    t_go_forwards_engine_and_verbose_to_home_launch
    t_go_allow_privileged_refused_on_host_service_and_works_on_fallback
    t_home_pick_legacy_owner_slug_home_container
    t_go_fallback_reports_remote_pool_host
)

for current in "${cases[@]}"; do
    "$current"
    expect_no_wait_timeout
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
