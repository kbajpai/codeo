#!/usr/bin/env bash
# Guards .devcontainer/codeo, the host command, for codeo update on a pool controller: it updates the workers
# too (issue #745). The stubbed host, the helpers and the tool mirror live in tests/fixtures/codeo-command-lib.sh.
# Each case is a function named in the final cases=( ... ) array.
#
#   bash tests/codeo-command-update-3.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

# shellcheck source=fixtures/codeo-command-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/fixtures/codeo-command-lib.sh"

# The install directories codeo adds on a worker, held apart so that no line writes them into a PATH (system-path.test.sh).
worker_dirs=/opt/homebrew/bin:/usr/local/bin

# pool_setup <name>: update_setup as a controller with the workers w1 (10.0.0.2) and w2 (10.0.0.3), both at
# 1.0.10, the release 1.0.14 to fetch, and an ssh stub. The stub logs "<address>|<command>" to ssh_calls and its
# other arguments to ssh_args. The found codeo, "$c" in the command, is written codeo in ssh_calls and matched as
# codeo below; ssh_raw holds the command as sent. The stub exits 255 when down_<address> exists; prints
# env_<address> for codeo serve env
# and for the serve.conf read of --check, and banner_<address> then "codeo <ver_address>" for codeo --version (exiting
# vrc_<address>, default 0); codeo update exits rc_<address> (default 0), prints err_<address> to stderr, and on
# success without --check writes the --version number into ver_<address>, and when the command asks for the version
# after the update prints banner_<address>, "codeo-after-update" and "codeo <v>", <v> from after_<address>, else
# ver_<address>. Every call adds its pid to ssh_pids;
# one whose command holds the text in stall_<address> (any command when the file is empty) adds it to stall_pids
# too and sleeps for 60 s.
pool_setup() {
    update_setup "$1"
    printf 'role=controller\n' >"$cm_home/serve.conf"
    printf 'w1 eng 10.0.0.2 22\nw2 eng 10.0.0.3 22\n' >"$cm_home/pool.conf"
    echo 1.0.10 >"$cm_dir/ver_10.0.0.2"
    echo 1.0.10 >"$cm_dir/ver_10.0.0.3"
    update_codeo_body 1.0.14 >"$cm_dir/body_codeo"
    cat >"$cm_dir/bin/ssh" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
args=("$@")
n=${#args[@]}
cmd=${args[n - 1]}
dest=${args[n - 2]}
a=${dest#*@}
echo "${args[*]:0:n-1}" >>"$d/ssh_args"
printf '%s|%s\n' "$a" "$cmd" >>"$d/ssh_raw"
found='"$c"'
cmd=${cmd//"$found"/codeo}
printf '%s|%s\n' "$a" "$cmd" >>"$d/ssh_calls"
[[ ! -e "$d/down_$a" ]] || exit 255
echo $$ >>"$d/ssh_pids"
if [[ -e "$d/stall_$a" && "$cmd" == *"$(cat "$d/stall_$a")"* ]]; then
    echo $$ >>"$d/stall_pids"
    exec sleep 60
fi
case "$cmd" in
    *"codeo serve env"* | *serve.conf*) cat "$d/env_$a" 2>/dev/null || true ;;
    *"codeo update"* | *"codeo --project codeo update"*)
        rc=$(cat "$d/rc_$a" 2>/dev/null || echo 0)
        cat "$d/err_$a" >&2 2>/dev/null || true
        if [[ "$rc" == 0 && "$cmd" != *--check* ]]; then
            v=${cmd#*--version v}
            v=${v%% *}
            echo "${v%\'}" >"$d/ver_$a"
        fi
        if [[ "$rc" == 0 && "$cmd" == *codeo-after-update* ]]; then
            cat "$d/banner_$a" 2>/dev/null || true
            echo codeo-after-update
            echo "codeo $(cat "$d/after_$a" 2>/dev/null || cat "$d/ver_$a")"
        fi
        exit "$rc"
        ;;
    *"codeo --version"*)
        cat "$d/banner_$a" 2>/dev/null || true
        echo "codeo $(cat "$d/ver_$a")"
        exit "$(cat "$d/vrc_$a" 2>/dev/null || echo 0)"
        ;;
esac
exit 0
STUB
    chmod +x "$cm_dir/bin/ssh"
}

# worker_versions: the two workers' versions on one line.
worker_versions() { echo "$(cat "$cm_dir/ver_10.0.0.2") $(cat "$cm_dir/ver_10.0.0.3")"; }

# expect_no_worker_update: no codeo update went over ssh.
expect_no_worker_update() {
    ! grep -qE 'codeo (--project codeo )?update' "$cm_dir/ssh_calls" 2>/dev/null || fail "a worker was updated: $(cat "$cm_dir/ssh_calls")"
}

# expect_new_controller: the installed codeo is the served release's.
expect_new_controller() {
    cmp -s "$cm_dir/body_codeo" "$cm_dir/inst/codeo" || fail "the controller was not updated"
}

t_pool_update_brings_both_workers_to_the_release() {
    pool_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(worker_versions)" == "1.0.14 1.0.14" ]] || fail "versions: $(worker_versions)"
    grep -qxF 'w1: codeo v1.0.10 → v1.0.14' <<<"$cm_out" || fail "w1 line: $cm_out"
    grep -qxF '2 workers: 2 updated, 0 unchanged' <<<"$cm_out" || fail "summary: $cm_out"
    grep -qF "export CODEO_NO_MAN_PAGE=1 GIT_OPTIONAL_LOCKS=0; d=\$HOME/.local/bin:$worker_dirs; c=\$(PATH=\$PATH:\$d; type -P codeo || true); PATH=\$d:\$PATH; export PATH; if [ -n \"\$c\" ]; then if CODEO_UPDATE_REMOTE=1 \"\$c\" update --version v1.0.14 -q; then echo codeo-after-update; \"\$c\" --version || true; else rc=\$?; (exit \"\$rc\"); fi; else (exit 127); fi" "$cm_dir/ssh_raw" || fail "command: $(cat "$cm_dir/ssh_raw")"
    local sent
    for sent in 'serve env' '--version'; do
        grep -qF "export PATH; if [ -n \"\$c\" ]; then \"\$c\" $sent; else (exit 127); fi'" "$cm_dir/ssh_raw" || fail "$sent does not name the found codeo: $(cat "$cm_dir/ssh_raw")"
    done
    grep -qxF -- '-o BatchMode=yes -o ConnectTimeout=5 -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -o ForwardAgent=no -o ClearAllForwardings=yes -p 22 -- eng@10.0.0.2' "$cm_dir/ssh_args" || fail "ssh options: $(cat "$cm_dir/ssh_args")"
    ! grep -q 'another version' <<<"$cm_out" || fail "the drift hint is still printed: $cm_out"
}

t_pool_update_says_a_current_worker_is_current() {
    pool_setup "$current"
    echo 1.0.14 >"$cm_dir/ver_10.0.0.2"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -qxF 'w1: v1.0.14, no version change' <<<"$cm_out" || fail "w1 line: $cm_out"
    grep -qxF '2 workers: 1 updated, 1 unchanged' <<<"$cm_out" || fail "summary: $cm_out"
    # A controller that is already current still updates its workers.
    echo 1.0.10 >"$cm_dir/ver_10.0.0.2"
    cp "$script" "$cm_dir/body_codeo"
    cp "$script" "$cm_dir/inst/codeo"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "second run: exit $cm_status: $cm_err"
    grep -qF 'codeo is already the newest version' <<<"$cm_out" || fail "not current: $cm_out"
    grep -qxF 'w1: codeo v1.0.10 → v1.0.14' <<<"$cm_out" || fail "second w1 line: $cm_out"
}

t_pool_update_version_moves_a_newer_worker_back() {
    pool_setup "$current"
    echo 9.0.0 >"$cm_dir/ver_10.0.0.2"
    cm_run update --version v1.0.13
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(worker_versions)" == "1.0.13 1.0.13" ]] || fail "versions: $(worker_versions)"
}

t_pool_update_names_an_unreachable_worker() {
    pool_setup "$current"
    touch "$cm_dir/down_10.0.0.2"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    [[ "$(cat "$cm_dir/ver_10.0.0.3")" == 1.0.14 ]] || fail "w2 not updated"
    grep -qxF 'w1: failed: could not connect' <<<"$cm_err" || fail "w1 line: $cm_err"
    grep -qxF '2 workers: 1 updated, 0 unchanged; failed: w1' <<<"$cm_err" || fail "summary: $cm_err"
    ! grep -q '^Done in' <<<"$cm_out" || fail "Done printed on a failure: $cm_out"
    expect_new_controller
}

t_pool_update_names_the_reason_of_a_failure() {
    pool_setup "$current"
    echo 127 >"$cm_dir/rc_10.0.0.2"
    echo 124 >"$cm_dir/rc_10.0.0.3"
    cm_run update -q
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -qxF 'w1: failed: codeo not found on its PATH' <<<"$cm_err" || fail "127: $cm_err"
    grep -qxF 'w2: failed: timed out after 300 s' <<<"$cm_err" || fail "124: $cm_err"
    grep -qxF '2 workers: 0 updated, 0 unchanged; failed: w1, w2' <<<"$cm_err" || fail "summary: $cm_err"
}

t_pool_update_shows_a_failed_workers_errors_without_control_characters() {
    pool_setup "$current"
    echo 1 >"$cm_dir/rc_10.0.0.2"
    printf 'codeo: boom\033[31m\302\233x\n' >"$cm_dir/err_10.0.0.2"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -qxF 'w1: failed: codeo update exited 1' <<<"$cm_err" || fail "reason: $cm_err"
    grep -qxF '  w1: codeo: boom[31mx' <<<"$cm_err" || fail "worker stderr: $cm_err"
    ! grep -q $'\033' "$cm_dir/err" || fail "an ESC byte reached the terminal"
}

t_pool_update_quiet_and_cli_only_reach_the_workers() {
    pool_setup "$current"
    echo 1.6.0 >"$cm_dir/ver_10.0.0.2"
    echo 1.6.0 >"$cm_dir/ver_10.0.0.3"
    cm_run update -q --cli-only
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -z "$cm_out" ]] || fail "-q printed: $cm_out"
    grep -qF 'codeo update --version v1.0.14 -q --cli-only' "$cm_dir/ssh_calls" || fail "command: $(cat "$cm_dir/ssh_calls")"
    [[ "$(worker_versions)" == "1.0.14 1.0.14" ]] || fail "versions: $(worker_versions)"
}

t_pool_update_from_a_remote_run_does_not_fan_out() {
    pool_setup "$current"
    printf '#!/bin/bash\nCODEO_UPDATE_REMOTE=1 exec bash "%s/inst/codeo" "$@"\n' "$cm_dir" >"$cm_dir/remote-run"
    cm_script="$cm_dir/remote-run"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    expect_new_controller
    expect_no_worker_update
    ! grep -q 'another version' <<<"$cm_out" || fail "drift hint: $cm_out"
}

t_pool_update_only_on_a_controller() {
    pool_setup "$current"
    printf 'name=w9\n' >"$cm_home/serve.conf"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "worker: exit $cm_status: $cm_err"
    expect_no_worker_update
    pool_setup "$current-unconfigured"
    rm "$cm_home/serve.conf"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "unconfigured: exit $cm_status: $cm_err"
    expect_no_worker_update
}

t_pool_update_ignores_unknown_env_lines() {
    pool_setup "$current"
    printf 'banner\ndocker_host=unix:///x.sock\npath=/bad;rm\n' >"$cm_dir/env_10.0.0.2"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -qF '10.0.0.2|' "$cm_dir/ssh_calls" || fail "no calls"
    grep -qF 'DOCKER_HOST=unix:///x.sock' <(grep '^10\.0\.0\.2|.*codeo update' "$cm_dir/ssh_calls") || fail "setting not passed: $(cat "$cm_dir/ssh_calls")"
    ! grep -qE 'banner|;rm' "$cm_dir/ssh_calls" || fail "an unknown line reached the command: $(cat "$cm_dir/ssh_calls")"
}

t_pool_update_never_sends_the_token() {
    pool_setup "$current"
    GH_TOKEN=ghp_secretsecretsecretsecretsecretsecret cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -qF 'codeo update' "$cm_dir/ssh_calls" || fail "no worker update"
    ! grep -qE 'ghp_secret|GH_TOKEN' "$cm_dir/ssh_calls" "$cm_dir/ssh_args" || fail "the token was sent"
}

t_pool_update_limits_each_worker_update() {
    pool_setup "$current"
    cat >"$cm_dir/bin/timeout" <<'STUB'
#!/bin/bash
echo "$*" >>"${0%/bin/timeout}/timeout_calls"
[[ "$1" != --foreground ]] || shift
shift
exec "$@"
STUB
    chmod +x "$cm_dir/bin/timeout"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep '^--foreground 300 ssh .*"$c" update' "$cm_dir/timeout_calls" >/dev/null || fail "no limit: $(cat "$cm_dir/timeout_calls")"
}

t_pool_update_with_raw_url_leaves_workers_alone() {
    pool_setup "$current"
    CODEO_RAW_URL=https://mirror.example.test/codeo cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -qxF 'codeo: note: CODEO_RAW_URL is set; pool workers were not updated' <<<"$cm_err" || fail "note: $cm_err"
    expect_no_worker_update
}

t_pool_update_without_ssh_fails() {
    pool_setup "$current"
    rm "$cm_dir/bin/ssh"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    grep -qxF 'codeo: ssh is not installed; pool workers were not updated' <<<"$cm_err" || fail "message: $cm_err"
    expect_new_controller
}

installed=$(sed -n 's/^CODEO_VERSION=//p' "$script")

t_host_worker_gets_the_controllers_version_and_nothing_else_changes() {
    pool_setup "$current"
    cm_run update --host w1
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(cat "$cm_dir/ver_10.0.0.2")" == "$installed" ]] || fail "w1"
    [[ "$(cat "$cm_dir/ver_10.0.0.3")" == 1.0.10 ]] || fail "w2 changed"
    cmp -s "$script" "$cm_dir/inst/codeo" || fail "the controller changed"
    ! grep -q '^curl ' "$cm_dir/calls" || fail "something was downloaded"
    ! grep -q 'workers:' <<<"$cm_out" || fail "a summary was printed: $cm_out"
}

t_host_worker_takes_version() {
    pool_setup "$current"
    cm_run update --host w2 --version v1.0.13
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(worker_versions)" == "1.0.10 1.0.13" ]] || fail "versions: $(worker_versions)"
}

t_host_worker_failure_exits_1() {
    pool_setup "$current"
    touch "$cm_dir/down_10.0.0.2"
    cm_run update --host w1
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    grep -qxF 'w1: failed: could not connect' <<<"$cm_err" || fail "w1 line: $cm_err"
}

t_host_local_updates_only_this_machine() {
    pool_setup "$current"
    cm_run update --host local
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    expect_new_controller
    expect_no_worker_update
    grep -qF 'codeo: pool worker(s) on another version than v1.0.14: w1 (v1.0.10), w2 (v1.0.10); run codeo update --host <name> to update one' <<<"$cm_out" || fail "hint: $cm_out"
}

t_host_local_hint_reads_the_version_line_not_a_banner() {
    pool_setup "$current"
    echo 1.0.14 >"$cm_dir/ver_10.0.0.2"
    printf 'hello\033[31m\n' >"$cm_dir/banner_10.0.0.2"
    printf 'hello\033[31m\n' >"$cm_dir/banner_10.0.0.3"
    cm_run update --host local
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -qF 'codeo: pool worker(s) on another version than v1.0.14: w2 (v1.0.10); run codeo update --host <name> to update one' <<<"$cm_out" || fail "hint: $cm_out"
    ! grep -q 'hello' <<<"$cm_out" || fail "the banner reached the hint: $cm_out"
}

# GNU sed's "." stops at a byte that is not UTF-8 and BSD sed fails on one: the version is read bytewise.
t_version_line_with_a_non_utf8_byte_is_read() {
    pool_setup "$current"
    printf '1.0.14 \351\n' >"$cm_dir/ver_10.0.0.2"
    # cm_run clears the environment, so the UTF-8 locale that the sed has to override is set on the way in.
    printf '#!/bin/bash\nLC_ALL=C.UTF-8 exec "${BASH}" "%s/inst/codeo" "$@"\n' "$cm_dir" >"$cm_dir/utf8-run"
    cm_script="$cm_dir/utf8-run"
    cm_run update --host local
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -qF 'another version than v1.0.14: w2 (v1.0.10); run' <<<"$cm_out" || fail "hint: $cm_out"
}

# expect_refusal <message>: status 1 with the message, the controller unchanged and nothing sent over ssh.
expect_refusal() {
    [[ "$cm_status" -eq 1 ]] || fail "$1: exit $cm_status, want 1: $cm_err"
    grep -qxF "codeo: $1" <<<"$cm_err" || fail "want '$1', got: $cm_err"
    cmp -s "$script" "$cm_dir/inst/codeo" || fail "$1: the controller changed"
    [[ ! -e "$cm_dir/ssh_calls" ]] || fail "$1: ssh ran: $(cat "$cm_dir/ssh_calls")"
    ! grep -q '^curl ' "$cm_dir/calls" 2>/dev/null || fail "$1: something was downloaded"
}

t_host_refusals_change_nothing() {
    pool_setup "$current"
    cm_run update --host nope
    expect_refusal '--host nope: no such host in pool.conf; nothing changed'
    printf 'name=w9\n' >"$cm_home/serve.conf"
    cm_run update --host w1
    expect_refusal '--host w1: only a pool controller can update another host; nothing changed'
    rm "$cm_home/serve.conf"
    cm_run update --host w1
    expect_refusal '--host w1: only a pool controller can update another host; nothing changed'
    printf 'role=controller\n' >"$cm_home/serve.conf"
    CODEO_RAW_URL=https://mirror.example.test/codeo cm_run update --host w1
    expect_refusal '--host w1: CODEO_RAW_URL is set and is not used for workers; nothing changed'
    printf 'w1 eng -bad 22\n' >"$cm_home/pool.conf"
    cm_run update --host w1
    expect_refusal '--host w1: no such host in pool.conf; nothing changed'
}

t_host_usage_errors() {
    pool_setup "$current"
    cm_run update --host
    [[ "$cm_status" -eq 2 ]] || fail "--host: exit $cm_status, want 2"
    grep -qF -- '--host needs a pool host name' <<<"$cm_err" || fail "--host: $cm_err"
    cm_run update --host 'Bad Name'
    [[ "$cm_status" -eq 2 ]] || fail "bad name: exit $cm_status, want 2"
    grep -qF "bad host name 'Bad Name'" <<<"$cm_err" || fail "bad name: $cm_err"
    cm_run update --host w1 --host w2
    [[ "$cm_status" -eq 2 ]] || fail "twice: exit $cm_status, want 2"
    grep -qF -- '--host can be given once' <<<"$cm_err" || fail "twice: $cm_err"
    [[ ! -e "$cm_dir/ssh_calls" ]] || fail "twice: ssh ran"
}

t_check_asks_workers_about_the_latest_release() {
    pool_setup "$current"
    echo 100 >"$cm_dir/rc_10.0.0.2"
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "exit $cm_status: $cm_err"
    grep -qF 'codeo update --version v1.0.14 -q --check' "$cm_dir/ssh_calls" || fail "command: $(cat "$cm_dir/ssh_calls")"
    grep -qxF 'w1: codeo v1.0.10 → v1.0.14 (would update)' <<<"$cm_out" || fail "line: $cm_out"
    grep -qxF 'w2: already v1.0.14' <<<"$cm_out" || fail "w2 line: $cm_out"
    grep -qxF '1 of 2 workers would change' <<<"$cm_out" || fail "summary: $cm_out"
    cmp -s "$script" "$cm_dir/inst/codeo" || fail "--check wrote"
    [[ "$(worker_versions)" == "1.0.10 1.0.10" ]] || fail "a worker changed: $(worker_versions)"
}

t_check_names_a_same_version_worker_that_would_change() {
    pool_setup "$current"
    echo 1.0.14 >"$cm_dir/ver_10.0.0.2"
    echo 100 >"$cm_dir/rc_10.0.0.2"
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "exit $cm_status: $cm_err"
    grep -qxF 'w1: v1.0.14, files, plugin or home checkout would change' <<<"$cm_out" || fail "line: $cm_out"
}

# current_controller: update this machine alone, so that --check finds nothing to change on it, with both
# workers at the release.
current_controller() {
    pool_setup "$1"
    cp "$script" "$cm_dir/body_codeo"
    cm_run update --host local
    [[ "$cm_status" -eq 0 ]] || fail "$1 setup: exit $cm_status: $cm_err"
    echo 1.0.14 >"$cm_dir/ver_10.0.0.2"
    echo 1.0.14 >"$cm_dir/ver_10.0.0.3"
}

t_check_exits_0_when_nothing_would_change() {
    current_controller "$current"
    cm_run update --check
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_out $cm_err"
    grep -qxF 'w1: already v1.0.14' <<<"$cm_out" || fail "w1 line: $cm_out"
    grep -qxF '0 of 2 workers would change' <<<"$cm_out" || fail "summary: $cm_out"
}

t_check_exits_100_for_a_worker_alone() {
    current_controller "$current"
    echo 100 >"$cm_dir/rc_10.0.0.3"
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "exit $cm_status: $cm_out $cm_err"
    grep -qF 'codeo is already the newest version' <<<"$cm_out" || fail "controller not current: $cm_out"
}

t_check_failure_beats_would_change() {
    pool_setup "$current"
    touch "$cm_dir/down_10.0.0.2"
    echo 100 >"$cm_dir/rc_10.0.0.3"
    cm_run update --check
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    grep -qxF 'w1: failed: could not connect' <<<"$cm_err" || fail "w1 line: $cm_err"
    grep -qxF '1 of 2 workers would change; failed: w1' <<<"$cm_err" || fail "summary: $cm_err"
}

t_check_host_worker() {
    local rc
    for rc in 100 0; do
        pool_setup "$current-$rc"
        echo "$rc" >"$cm_dir/rc_10.0.0.2"
        cm_run update --check --host w1
        [[ "$cm_status" -eq "$rc" ]] || fail "exit $cm_status, want $rc: $cm_err"
        grep -qF "codeo update --version v$installed -q --check" "$cm_dir/ssh_calls" || fail "command: $(cat "$cm_dir/ssh_calls")"
        ! grep -qF '10.0.0.3' "$cm_dir/ssh_calls" || fail "w2 was asked"
        ! grep -q 'workers would change' <<<"$cm_out" || fail "a summary was printed: $cm_out"
    done
}

t_pool_update_reads_the_version_line_not_a_build_banner() {
    pool_setup "$current"
    echo 'codeo build host' >"$cm_dir/banner_10.0.0.2"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -qxF 'w1: codeo v1.0.10 → v1.0.14' <<<"$cm_out" || fail "w1 line: $cm_out"
}

t_pool_update_passes_path_and_docker_config_from_serve_env() {
    pool_setup "$current"
    printf 'path=/opt/tools/bin\ndocker_config=/home/eng/.docker-pool\n' >"$cm_dir/env_10.0.0.2"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -qF 'PATH=/opt/tools/bin:$PATH DOCKER_CONFIG=/home/eng/.docker-pool CODEO_UPDATE_REMOTE=1 codeo update' "$cm_dir/ssh_calls" || fail "settings not passed: $(cat "$cm_dir/ssh_calls")"
}

t_check_writes_no_man_page_on_a_worker() {
    pool_setup "$current"
    cm_run update --check
    grep -qF 'PATH=$d:$PATH; export PATH; h=${CODEO_SERVE_HOME' "$cm_dir/ssh_calls" || fail "serve.conf read: $(cat "$cm_dir/ssh_calls")"
    grep -qF 'PATH=$d:$PATH; export PATH; if [ -n codeo ]; then codeo --version; else (exit 127); fi' "$cm_dir/ssh_calls" || fail "version: $(cat "$cm_dir/ssh_calls")"
    ! grep -q 'codeo-after-update' "$cm_dir/ssh_calls" || fail "--check read the version back: $(cat "$cm_dir/ssh_calls")"
}

t_check_reads_serve_conf_without_serve_env() {
    pool_setup "$current"
    printf 'role=worker\npath=/opt/tools/bin\ndocker_host=unix:///x.sock\ndocker_config=/home/eng/.d\ndocker_host=unix:///second.sock\n' >"$cm_dir/env_10.0.0.2"
    cm_run update --check
    [[ "$cm_status" -eq 0 || "$cm_status" -eq 100 ]] || fail "exit $cm_status: $cm_err"
    ! grep -qF 'serve env' "$cm_dir/ssh_calls" || fail "serve env was sent: $(cat "$cm_dir/ssh_calls")"
    local c set='PATH=/opt/tools/bin:$PATH DOCKER_HOST=unix:///x.sock DOCKER_CONFIG=/home/eng/.d'
    for c in "$set codeo --version" "$set CODEO_UPDATE_REMOTE=1 codeo update"; do
        grep -qF "$c" "$cm_dir/ssh_calls" || fail "settings not passed ($c): $(cat "$cm_dir/ssh_calls")"
    done
}

# run_read <home> [<name=value>...]: run the serve.conf read that --check sent to w1, as sshd would, with that HOME and
# environment, and set read_out to what it printed; it must exit 0 and leave the home directory as it was.
run_read() {
    local h=$1 cmd before rc=0
    shift
    cmd=$(sed -n '/^10\.0\.0\.2|.*serve\.conf/{s/^[^|]*|//p;q;}' "$cm_dir/ssh_calls")
    [[ -n "$cmd" ]] || { fail "no serve.conf read was sent"; return 0; }
    before=$(find "$h" | sort)
    read_out=$(cd "$h" && env -i HOME="$h" PATH="$PATH" "$@" bash -c "$cmd" 2>/dev/null) || rc=$?
    [[ "$rc" -eq 0 ]] || fail "read exit $rc ($*)"
    [[ "$(find "$h" | sort)" == "$before" ]] || fail "the read created something ($*): $(find "$h")"
}

t_check_sent_read_finds_serve_conf_as_the_worker_does() {
    pool_setup "$current"
    cm_run update --check
    local h="$cm_dir/worker home" d read_out=""
    mkdir -p "$h"
    run_read "$h"
    [[ -z "$read_out" ]] || fail "no file: $read_out"
    for d in "$h/.local/share/codeo" "$h/xdg/codeo" "$h/pinned" "$h/serving"; do
        mkdir -p "$d"
        echo "path=/${d##"$h"/}" >"$d/serve.conf"
    done
    run_read "$h"
    [[ "$read_out" == path=/.local/share/codeo ]] || fail "default: $read_out"
    run_read "$h" XDG_DATA_HOME="$h/xdg/"
    [[ "$read_out" == path=/xdg/codeo ]] || fail "XDG_DATA_HOME: $read_out"
    run_read "$h" XDG_DATA_HOME=xdg
    [[ "$read_out" == path=/.local/share/codeo ]] || fail "relative XDG_DATA_HOME: $read_out"
    run_read "$h" CODEO_HOME="$h/pinned"
    [[ "$read_out" == path=/pinned ]] || fail "CODEO_HOME: $read_out"
    run_read "$h" CODEO_HOME="$h/pinned" CODEO_SERVE_HOME="$h/serving"
    [[ "$read_out" == path=/serving ]] || fail "CODEO_SERVE_HOME: $read_out"
    mkdir -p "$h/codeo/.git"
    echo path=/checkout >"$h/codeo/serve.conf"
    run_read "$h"
    [[ "$read_out" == path=/.local/share/codeo ]] || fail "git checkout: $read_out"
    rmdir "$h/codeo/.git"
    run_read "$h"
    [[ "$read_out" == path=/checkout ]] || fail "~/codeo: $read_out"
    # The worker's own serve_home takes a ~/codeo that is not a checkout even without a serve.conf.
    rm "$h/codeo/serve.conf"
    run_read "$h"
    [[ -z "$read_out" ]] || fail "~/codeo without serve.conf: $read_out"
}

t_pool_update_shows_a_successful_workers_stderr() {
    pool_setup "$current"
    printf 'codeo: note: could not update host plugin to v1.0.14: boom\033\nmotd noise\n' >"$cm_dir/err_10.0.0.2"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    expect_err_line '  w1: codeo: note: could not update host plugin to v1.0.14: boom'
    expect_err_line '  w1: motd noise'
    pool_setup "$current-quiet"
    printf 'codeo: note: could not update host plugin to v1.0.14: boom\nmotd noise\n' >"$cm_dir/err_10.0.0.2"
    cm_run update -q
    [[ "$cm_status" -eq 0 ]] || fail "-q: exit $cm_status: $cm_err"
    expect_err_line '  w1: codeo: note: could not update host plugin to v1.0.14: boom'
    ! grep -q 'motd' <<<"$cm_err" || fail "-q showed the noise: $cm_err"
}

t_remote_run_reports_a_failed_host_plugin_update_under_quiet() {
    update_setup "$current"
    rm -f "$cm_dir/bin/jq"
    printf '#!/bin/bash\nexit 0\n' >"$cm_dir/bin/claude"
    chmod +x "$cm_dir/bin/claude"
    mkdir -p "$cm_dir/h/.claude/plugins" "$cm_dir/plug/.claude-plugin"
    printf '{"plugins":{"codeo@codeo":[{"installPath":"%s","version":"1.0.13"}]}}\n' "$cm_dir/plug" >"$cm_dir/h/.claude/plugins/installed_plugins.json"
    printf '{"version":"1.0.13"}\n' >"$cm_dir/plug/.claude-plugin/plugin.json"
    printf '#!/bin/bash\necho "install: stub failed" >&2\nexit 1\n' >"$cm_dir/body_install.sh"
    printf '#!/bin/bash\nCODEO_UPDATE_REMOTE=1 exec bash "%s/inst/codeo" "$@"\n' "$cm_dir" >"$cm_dir/remote-run"
    cm_script="$cm_dir/remote-run"
    cm_run update -q
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_err" == 'codeo: note: could not update host plugin to v1.0.14: install: stub failed' ]] || fail "stderr: $cm_err"
}

# remote_wrapper: run the installed codeo as a controller runs a worker's.
remote_wrapper() {
    printf '#!/bin/bash\nCODEO_UPDATE_REMOTE=1 exec bash "%s/inst/codeo" "$@"\n' "$cm_dir" >"$cm_dir/remote-run"
    cm_script="$cm_dir/remote-run"
}

# home_clone <script-line>...: a CODEO_HOME_CLONE at $cm_dir/clone whose home-sync.sh runs these lines.
home_clone() {
    mkdir -p "$cm_dir/clone/.devcontainer/scripts"
    printf '%s\n' '#!/bin/bash' "$@" >"$cm_dir/clone/.devcontainer/scripts/home-sync.sh"
}

t_remote_run_reports_a_checkout_not_synced() {
    # Each run has a setup of its own: an update replaces the installed codeo with the fixture's.
    update_setup "$current-local"
    home_clone 'echo "home: fast-forwarded main (a → b)"' 'echo "home: plugins.sh did not finish: run x"'
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run update -q
    [[ "$cm_status" -eq 0 ]] || fail "local: exit $cm_status: $cm_err"
    [[ -z "$cm_err" ]] || fail "a local -q run printed: $cm_err"
    update_setup "$current"
    home_clone 'echo "home: fast-forwarded main (a → b)"' 'echo "home: plugins.sh did not finish: run x"'
    remote_wrapper
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run update -q
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_err" == "codeo: note: home: plugins.sh did not finish: run x ($cm_dir/clone)" ]] || fail "stderr: $cm_err"
    update_setup "$current-not-synced"
    home_clone 'echo "home: not synced: could not fetch origin/main"'
    remote_wrapper
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run update -q
    [[ "$cm_status" -eq 0 ]] || fail "not synced: exit $cm_status: $cm_err"
    [[ "$cm_err" == "codeo: note: home: not synced: could not fetch origin/main ($cm_dir/clone)" ]] || fail "not synced: $cm_err"
}

t_remote_run_reports_a_failed_home_sync() {
    update_setup "$current"
    home_clone 'echo boom >&2' 'exit 1'
    remote_wrapper
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run update -q
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_err" == "codeo: note: home sync failed ($cm_dir/clone): boom" ]] || fail "stderr: $cm_err"
}

t_remote_run_notes_the_home_containers_sync_lines() {
    update_setup "$current"
    local home=codeo-alice-2bd806c9-home
    echo "$home" >"$cm_dir/docker_out"
    printf '%s\n' 'home: fast-forwarded main (a → b)' 'home: not synced: could not fetch origin/main' \
        'home: plugins.sh did not finish: run x' >"$cm_dir/sync_out"
    # The default docker stub prints docker_out for every call; this one gives the exec home-sync.sh's output.
    cat >"$cm_dir/bin/docker" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "docker $*" >>"$d/calls"
case "$1" in
    ps) cat "$d/docker_out" ;;
    exec) cat "$d/sync_out" ;;
esac
STUB
    remote_wrapper
    cm_run update -q
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q "^docker exec .*$home .*home-sync\.sh\$" "$cm_dir/calls" || fail "no home sync exec: $(grep '^docker ' "$cm_dir/calls")"
    [[ "$cm_err" == "codeo: note: home: not synced: could not fetch origin/main ($home)"$'\n'"codeo: note: home: plugins.sh did not finish: run x ($home)" ]] || fail "stderr: $cm_err"
    [[ -z "$cm_out" ]] || fail "stdout under -q: $cm_out"
}

t_remote_run_reports_a_failed_completion_and_man_page() {
    update_setup "$current"
    mkdir -p "$cm_dir/h/.local/share"
    rm -rf "$cm_dir/h/.local/share/bash-completion" "$cm_dir/h/.local/share/man"
    : >"$cm_dir/h/.local/share/bash-completion"
    : >"$cm_dir/h/.local/share/man"
    remote_wrapper
    cm_run update -q
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q '^codeo: note: .*the bash completion was not updated$' <<<"$cm_err" || fail "completion: $cm_err"
    grep -q '^codeo: note: .*the man page was not updated$' <<<"$cm_err" || fail "man page: $cm_err"
}

t_pool_update_says_a_dropped_update_may_still_run() {
    pool_setup "$current"
    echo 255 >"$cm_dir/rc_10.0.0.2"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    grep -qxF 'w1: failed: connection lost; the update may still be running' <<<"$cm_err" || fail "line: $cm_err"
    pool_setup "$current-check"
    echo 255 >"$cm_dir/rc_10.0.0.2"
    cm_run update --check --host w1
    grep -qxF 'w1: failed: connection lost' <<<"$cm_err" || fail "--check line: $cm_err"
}

t_pool_update_names_a_failed_version_command() {
    pool_setup "$current"
    echo 3 >"$cm_dir/vrc_10.0.0.2"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    grep -qxF 'w1: failed: codeo --version exited 3' <<<"$cm_err" || fail "line: $cm_err"
}

t_host_worker_is_refused_without_codeo_releases() {
    pool_setup "$current"
    adopt_command
    cm_run update --host w1
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    grep -qxF 'codeo: --host w1: this project does not publish codeo releases; nothing changed' <<<"$cm_err" || fail "message: $cm_err"
    [[ ! -e "$cm_dir/ssh_calls" ]] || fail "ssh ran: $(cat "$cm_dir/ssh_calls")"
    ! grep -q '^curl ' "$cm_dir/calls" 2>/dev/null || fail "something was downloaded"
    cm_run update --host local
    ! grep -q 'does not publish' <<<"$cm_err" || fail "--host local was refused: $cm_err"
}

# sent_project <address>: the update sent there named a project.
sent_project() { grep -q "^${1//./\\.}|.*codeo --project codeo update --version" "$cm_dir/ssh_calls"; }

t_old_worker_with_projects_is_sent_the_codeo_project() {
    local v
    for v in 1.9.0 1.10.0; do
        pool_setup "$current-$v"
        echo "$v" >"$cm_dir/ver_10.0.0.2"
        echo 1.11.0 >"$cm_dir/ver_10.0.0.3"
        cm_run update
        [[ "$cm_status" -eq 0 ]] || fail "$v: exit $cm_status: $cm_err"
        sent_project 10.0.0.2 || fail "$v: w1: $(cat "$cm_dir/ssh_calls")"
        grep -qF '"$c" --project codeo update --version' "$cm_dir/ssh_raw" || fail "$v: the found codeo is not named: $(cat "$cm_dir/ssh_raw")"
        ! grep -q '^10\.0\.0\.3|.*--project' "$cm_dir/ssh_calls" || fail "$v: 1.11.0 got --project"
        [[ "$(worker_versions)" == "1.0.14 1.0.14" ]] || fail "$v: versions: $(worker_versions)"
    done
    for v in 1.8.0 garbled; do
        pool_setup "$current-$v"
        echo "$v" >"$cm_dir/ver_10.0.0.2"
        cm_run update
        [[ "$cm_status" -eq 0 ]] || fail "$v: exit $cm_status: $cm_err"
        ! grep -qF -- '--project' "$cm_dir/ssh_calls" || fail "$v got --project: $(cat "$cm_dir/ssh_calls")"
    done
}

t_cli_only_is_not_sent_to_a_worker_without_it() {
    local v
    for v in 0.9.0 1.0.10 1.5.1; do
        pool_setup "$current-$v"
        echo "$v" >"$cm_dir/ver_10.0.0.2"
        echo 1.6.0 >"$cm_dir/ver_10.0.0.3"
        cm_run update -q --cli-only
        [[ "$cm_status" -eq 1 ]] || fail "$v: exit $cm_status, want 1: $cm_err"
        grep -qxF "w1: failed: its codeo v$v has no --cli-only; update it without --cli-only" <<<"$cm_err" || fail "$v: $cm_err"
        ! grep -q '^10\.0\.0\.2|.*codeo update' "$cm_dir/ssh_calls" || fail "$v: w1 was sent an update"
        [[ "$(worker_versions)" == "$v 1.0.14" ]] || fail "$v: versions: $(worker_versions)"
    done
}

# expect_err_line <line>: stderr holds exactly this line.
expect_err_line() { grep -qxF -- "$1" <<<"$cm_err" || fail "want '$1', got: $cm_err"; }

t_bad_pool_line_fails_the_run_even_under_quiet() {
    pool_setup "$current"
    echo 'Build_2 eng 10.0.0.4 22' >>"$cm_home/pool.conf"
    cm_run update -q
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    expect_err_line 'codeo: pool.conf line 3 (Build_2): invalid, worker not updated'
    expect_err_line '3 workers: 2 updated, 0 unchanged; failed: line 3'
    [[ "$(cat "$cm_dir/ver_10.0.0.2")" == 1.0.14 ]] || fail "valid worker skipped"
    ! grep -qF '10.0.0.4' "$cm_dir/ssh_calls" || fail "the bad line reached ssh"
}

t_bad_pool_line_counts_blank_lines_and_prints_no_control_characters() {
    pool_setup "$current"
    printf '# pool\n\nb\033[31md eng 10.0.0.4 22\n' >"$cm_home/pool.conf"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    expect_err_line 'codeo: pool.conf line 3 (b[31md): invalid, worker not updated'
}

t_unreadable_pool_conf_fails_the_run() {
    pool_setup "$current-directory"
    rm "$cm_home/pool.conf"
    mkdir "$cm_home/pool.conf"
    cm_run update -q
    [[ "$cm_status" -eq 1 ]] || fail "directory: exit $cm_status, want 1: $cm_err"
    expect_err_line "codeo: cannot read $cm_home/pool.conf; pool workers were not updated"
    pool_setup "$current-check"
    rm "$cm_home/pool.conf"
    mkdir "$cm_home/pool.conf"
    cm_run update --check
    [[ "$cm_status" -eq 1 ]] || fail "--check: exit $cm_status, want 1: $cm_err"
    expect_err_line "codeo: cannot read $cm_home/pool.conf; pool workers would not be updated"
    [[ "$(id -u)" != 0 ]] || return 0
    pool_setup "$current-mode"
    chmod 000 "$cm_home/pool.conf"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "mode 000: exit $cm_status, want 1: $cm_err"
    expect_err_line "codeo: cannot read $cm_home/pool.conf; pool workers were not updated"
    expect_no_worker_update
}

t_bad_pool_line_beats_would_change_under_check() {
    pool_setup "$current"
    echo 'Build_2 eng 10.0.0.4 22' >>"$cm_home/pool.conf"
    echo 100 >"$cm_dir/rc_10.0.0.2"
    cm_run update --check
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    expect_err_line 'codeo: pool.conf line 3 (Build_2): invalid, worker not checked'
    expect_err_line '1 of 3 workers would change; failed: line 3'
}

t_bad_pool_line_elsewhere_is_only_a_note() {
    pool_setup "$current"
    echo 'Build_2 eng 10.0.0.4 22' >>"$cm_home/pool.conf"
    cm_run update --host w1
    [[ "$cm_status" -eq 0 ]] || fail "--host w1: exit $cm_status: $cm_err"
    expect_err_line 'codeo: note: pool.conf line 3 (Build_2): invalid, worker not updated'
    cm_run update --host local
    [[ "$cm_status" -eq 0 ]] || fail "--host local: exit $cm_status: $cm_err"
    expect_err_line 'codeo: note: pool.conf line 3 (Build_2): invalid, worker not updated'
}

t_bad_pool_line_fails_the_run_when_workers_are_left_alone() {
    pool_setup "$current"
    echo 'Build_2 eng 10.0.0.4 22' >>"$cm_home/pool.conf"
    CODEO_RAW_URL=https://mirror.example.test/codeo cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    expect_err_line 'codeo: pool.conf line 3 (Build_2): invalid, worker not updated'
    expect_no_worker_update
}

t_hint_advice_fits_a_controller_that_cannot_update_workers() {
    local tail='pool worker(s) on another version than v1.0.14: w1 (v1.0.10), w2 (v1.0.10); run codeo update on each'
    pool_setup "$current-raw"
    CODEO_RAW_URL=https://mirror.example.test/codeo cm_run update --host local
    grep -qxF "codeo: $tail" <<<"$cm_out" || fail "raw url: $cm_out $cm_err"
    pool_setup "$current-unconfigured"
    rm "$cm_home/serve.conf"
    cm_run update
    grep -qxF "codeo: $tail" <<<"$cm_out" || fail "unconfigured: $cm_out $cm_err"
    pool_setup "$current-adopted"
    adopt_command
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "adopted: exit $cm_status: $cm_err"
    grep -qxF "codeo: $tail" <<<"$cm_out" || fail "adopted: $cm_out $cm_err"
    expect_no_worker_update
}

# limit_workers <seconds>: give the installed codeo that limit for each command on a worker. No case here has a
# timeout program on its PATH, save one that puts a stub there, so codeo's own watchdog keeps the limit.
limit_workers() {
    sed "s/^readonly UPD_WORKER_LIMIT=.*/readonly UPD_WORKER_LIMIT=$1/" "$cm_dir/inst/codeo" >"$cm_dir/limited"
    cp "$cm_dir/limited" "$cm_dir/inst/codeo"
    grep -qx "readonly UPD_WORKER_LIMIT=$1" "$cm_dir/inst/codeo" || fail "the limit was not set"
}

# A limit no other process is likely to sleep for, so that ps can tell this run's watchdog and its sleep.
own_limit=$((4000 + $$ % 997))

# timers <seconds>: the watchdogs of that limit and their sleeps still running in the process group of start_group's
# run, one "<pgid> <command line>" each. -ww keeps macOS from cutting the line to 79 columns.
timers() {
    local all
    all=$(ps -A -ww -o pgid=,args=)
    grep -E "^ *$run_pid +([^ ]*/)?sleep $1\$|^ *$run_pid .*watchdog $1 " <<<"$all" || true
}

# expect_nothing_left <seconds>: no ssh stub is running, nor a watchdog or sleep of that limit from start_group's run.
expect_nothing_left() {
    local pid left
    while read -r pid; do
        ! kill -0 "$pid" 2>/dev/null || fail "ssh $pid is still running"
    done <"$cm_dir/ssh_pids"
    left=$(timers "$1")
    [[ -z "$left" ]] || fail "left behind: $left"
}

# start_group <args...>: cm_run in the background, in a process group of its own (run_pid), as a terminal would
# run it; its status goes to the file status.
start_group() {
    rm -f "$cm_dir/status"
    set -m
    (
        trap : INT TERM
        cm_run "$@"
        echo "$cm_status" >"$cm_dir/status"
    ) &
    run_pid=$!
    set +m
}

# wait_group <seconds>: wait for start_group's run and set cm_status, cm_out and cm_err; one still going after that
# long is killed and fails the case, so that a regression does not stall the suite.
wait_group() {
    local i=0
    while [[ ! -s "$cm_dir/status" ]] && ((i < $1 * 10)); do
        sleep 0.1
        i=$((i + 1))
    done
    if [[ ! -s "$cm_dir/status" ]]; then
        fail "still running after $1 s"
        kill -KILL -- "-$run_pid" 2>/dev/null || true
    fi
    wait "$run_pid" 2>/dev/null || true
    cm_status=$(cat "$cm_dir/status" 2>/dev/null || echo killed)
    cm_out=$(cat "$cm_dir/out")
    cm_err=$(cat "$cm_dir/err")
}

t_stalled_worker_times_out_and_the_next_one_is_updated() {
    local at
    # "" stalls every command, "codeo update" only the update itself.
    for at in "" "codeo update"; do
        pool_setup "$current-${at:+update}"
        limit_workers 2
        printf '%s' "$at" >"$cm_dir/stall_10.0.0.2"
        start_group update
        wait_group 30
        [[ "$cm_status" == 1 ]] || fail "'$at': exit $cm_status, want 1: $cm_err"
        expect_err_line 'w1: failed: timed out after 2 s'
        [[ "$(cat "$cm_dir/ver_10.0.0.3")" == 1.0.14 ]] || fail "'$at': w2 not updated"
        ! grep -q 'Terminated' <<<"$cm_err" || fail "'$at': a job message: $cm_err"
        [[ -s "$cm_dir/stall_pids" ]] || fail "'$at': nothing stalled"
        expect_nothing_left 2
    done
}

t_watchdog_leaves_nothing_after_a_normal_run() {
    pool_setup "$current"
    limit_workers "$own_limit"
    start_group update
    wait_group 30
    [[ "$cm_status" == 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
    [[ "$(worker_versions)" == "1.0.14 1.0.14" ]] || fail "versions: $(worker_versions)"
    expect_nothing_left "$own_limit"
}

t_interrupt_stops_the_worker_call_and_its_watchdog() {
    local sig at want i
    for sig in INT:130 TERM:143; do
        want=${sig#*:}
        sig=${sig%:*}
        # "" stalls the first call, made inside $(...); "codeo update" one that is not.
        for at in "" "codeo update"; do
            pool_setup "$current-$sig-${at:+update}"
            limit_workers "$own_limit"
            printf '%s' "$at" >"$cm_dir/stall_10.0.0.2"
            start_group update
            i=0
            while [[ ! -s "$cm_dir/stall_pids" ]] && ((i < 200)); do
                sleep 0.1
                i=$((i + 1))
            done
            [[ -s "$cm_dir/stall_pids" ]] || fail "$sig '$at': the stub never stalled"
            sleep 0.3
            [[ "$(timers "$own_limit" | wc -l)" -ge 2 ]] || fail "$sig '$at': no watchdog with its sleep: $(timers "$own_limit")"
            kill "-$sig" -- "-$run_pid"
            wait_group 10
            [[ "$cm_status" == "$want" ]] || fail "$sig '$at': exit $cm_status, want $want: $cm_err"
            ! grep -q '10\.0\.0\.3' "$cm_dir/ssh_calls" || fail "$sig '$at': the run went on to w2"
            expect_nothing_left "$own_limit"
            kill -KILL -- "-$run_pid" 2>/dev/null || true
        done
    done
}

# SIGTERM to the codeo process alone, as a supervisor sends it, not to its process group: bash holds a trap back
# while a foreground command or $(...) runs, so each worker call has to be one it can answer during. Ctrl-C (SIGINT
# to the group) stops the same calls; with timeout in between, that needs a call which does not ignore it.
t_signal_stops_the_worker_call_at_once() {
    local sig limiter i spec at args left want
    for sig in TERM INT; do
        want=143
        [[ "$sig" == TERM ]] || want=130
        for limiter in watchdog timeout; do
            [[ "$limiter" != timeout ]] || command -v timeout >/dev/null 2>&1 || continue
            # <the command that stalls>|<the arguments>: the serve env read ("" is the first call), the version and the
            # update of a worker, --host's run, and the hint's probe.
            for spec in '|update' 'codeo --version|update' 'codeo update|update' 'codeo update|update --host w1' \
                'codeo --version|update --host local'; do
                at=${spec%|*}
                args=${spec#*|}
                pool_setup "$current-$sig-$limiter-${at// /}-${args// /}"
                limit_workers "$own_limit"
                [[ "$limiter" != timeout ]] || ln -s "$(command -v timeout)" "$cm_dir/bin/timeout"
                printf '#!/bin/bash\necho $$ >"%s/codeo_pid"\nexec "${BASH}" "%s/inst/codeo" "$@"\n' "$cm_dir" "$cm_dir" >"$cm_dir/run"
                cm_script="$cm_dir/run"
                printf '%s' "$at" >"$cm_dir/stall_10.0.0.2"
                # shellcheck disable=SC2086 # the arguments are words
                start_group $args
                i=0
                while [[ ! -s "$cm_dir/stall_pids" ]] && ((i < 200)); do
                    sleep 0.1
                    i=$((i + 1))
                done
                [[ -s "$cm_dir/stall_pids" ]] || fail "$sig $limiter '$spec': the stub never stalled"
                sleep 0.3
                if [[ "$sig" == TERM ]]; then
                    kill -TERM "$(cat "$cm_dir/codeo_pid")"
                else
                    kill -INT -- "-$run_pid"
                fi
                wait_group 10
                [[ "$cm_status" == "$want" ]] || fail "$sig $limiter '$spec': exit $cm_status, want $want: $cm_err"
                ! grep -q '10\.0\.0\.3' "$cm_dir/ssh_calls" || fail "$sig $limiter '$spec': the run went on to w2"
                ! grep -q 'Terminated' <<<"$cm_err" || fail "$sig $limiter '$spec': a job message: $cm_err"
                # Nothing of the run's process group is left: no ssh, timeout, watchdog or sleep.
                left=$(ps -A -ww -o pgid=,args= | grep -E "^ *$run_pid " || true)
                [[ -z "$left" ]] || fail "$sig $limiter '$spec': left behind: $left"
                kill -KILL -- "-$run_pid" 2>/dev/null || true
            done
        done
    done
}

# An INT or TERM during a worker call exits while that call's 2>/dev/null or 2>errf is in effect: what the EXIT
# trap's cleanup then prints must still reach the run's own stderr (issue #758). rm is made to fail on the staging
# directory: only on cleanup's own rm -rf of it, as the run also removes files inside it before the signal. No exit
# status is asserted: the failing rm sets its own.
t_interrupt_shows_a_cleanup_error() {
    local sig i spec at args left via redirect
    for sig in TERM INT; do
        for spec in '|update' 'codeo --version|update' 'codeo update|update' 'codeo update|update --host w1' \
            'codeo --version|update --host local'; do
            at=${spec%|*}
            args=${spec#*|}
            # "pipe": stderr goes through a pipe, which no process may hold open after the run.
            for via in file pipe; do
                [[ "$via" == file || "$sig $spec" == 'TERM codeo update|update' ]] || continue
                pool_setup "$current-$sig-${at// /}-${args// /}-$via"
                # The failing rm keeps the staging directory of --host, which is made under TMPDIR: keep it in the case's own.
                cm_tmp="$cm_dir/tmp"
                mkdir -p "$cm_tmp"
                limit_workers "$own_limit"
                cat >"$cm_dir/bin/rm" <<STUB
#!/bin/bash
case "\$*" in "-rf "*/.update.?????? | "-rf "*/codeo-check.?????? | "-rf "*/codeo-host.??????) echo "rm: stub: cannot remove" >&2; exit 1 ;; esac
exec "$cm_dir/sys/rm" "\$@"
STUB
                chmod +x "$cm_dir/bin/rm"
                # Redirected by an exec of its own: on the command's line, bash would leave it the >(...) pipe on a second descriptor.
                redirect=""
                [[ "$via" != pipe ]] || redirect="exec 2> >(cat >\"$cm_dir/piped_err\"; : >\"$cm_dir/piped_end\")"$'\n'
                printf '#!/bin/bash\necho $$ >"%s/codeo_pid"\n%sexec "${BASH}" "%s/inst/codeo" "$@"\n' \
                    "$cm_dir" "$redirect" "$cm_dir" >"$cm_dir/run"
                cm_script="$cm_dir/run"
                printf '%s' "$at" >"$cm_dir/stall_10.0.0.2"
                # shellcheck disable=SC2086 # the arguments are words
                start_group $args
                i=0
                while [[ ! -s "$cm_dir/stall_pids" ]] && ((i < 200)); do
                    sleep 0.1
                    i=$((i + 1))
                done
                [[ -s "$cm_dir/stall_pids" ]] || fail "$sig '$spec': the stub never stalled"
                sleep 0.3
                if [[ "$sig" == TERM ]]; then
                    kill -TERM "$(cat "$cm_dir/codeo_pid")"
                else
                    kill -INT -- "-$run_pid"
                fi
                wait_group 10
                if [[ "$via" == pipe ]]; then
                    i=0
                    while [[ ! -e "$cm_dir/piped_end" ]] && ((i < 100)); do
                        sleep 0.1
                        i=$((i + 1))
                    done
                    [[ -e "$cm_dir/piped_end" ]] || fail "$sig '$spec': the stderr pipe is still held open"
                    grep -qxF 'rm: stub: cannot remove' "$cm_dir/piped_err" ||
                        fail "$sig '$spec': the cleanup error is not on the stderr pipe: $(cat "$cm_dir/piped_err")"
                else
                    grep -qxF 'rm: stub: cannot remove' "$cm_dir/err" || fail "$sig '$spec': the cleanup error is not on stderr: $cm_err"
                    ! grep -q 'Terminated' <<<"$cm_err" || fail "$sig '$spec': a job message: $cm_err"
                fi
                ! grep -q '10\.0\.0\.3' "$cm_dir/ssh_calls" || fail "$sig '$spec': the run went on to w2"
                left=$(ps -A -ww -o pgid=,args= | grep -E "^ *$run_pid " || true)
                # The >(...) that writes piped_end is in the run's process group and may not have been reaped yet.
                i=0
                while [[ "$via" == pipe && -n "$left" ]] && ((i < 10)); do
                    sleep 0.1
                    i=$((i + 1))
                    left=$(ps -A -ww -o pgid=,args= | grep -E "^ *$run_pid " || true)
                done
                [[ -z "$left" ]] || fail "$sig '$spec': left behind: $left"
                kill -KILL -- "-$run_pid" 2>/dev/null || true
            done
        done
    done
    cm_tmp=""
}

t_interrupt_outside_a_worker_call_shows_a_cleanup_error() {
    local where sig want
    for where in download login; do
        for sig in TERM INT; do
            update_setup "$current-$where-$sig"
            cm_tmp="$cm_dir/tmp"
            mkdir -p "$cm_tmp"
            want=143
            [[ "$sig" == TERM ]] || want=130
            cat >"$cm_dir/bin/rm" <<STUB
#!/bin/bash
case "\$*" in "-rf "*/codeo-check.??????) echo "rm: stub: cannot remove" >&2 ;; esac
exec "$cm_dir/sys/rm" "\$@"
STUB
            printf '#!/bin/bash\necho $$ >"%s/codeo_pid"\nexec "${BASH}" "%s/inst/codeo" "$@"\n' \
                "$cm_dir" "$cm_dir" >"$cm_dir/run"
            cm_script="$cm_dir/run"
            if [[ "$where" == download ]]; then
                mv "$cm_dir/bin/curl" "$cm_dir/bin/curl.real"
                cat >"$cm_dir/bin/curl" <<STUB
#!/bin/bash
if [[ "\$*" == *codeo-container.sh* ]]; then
    : >"$cm_dir/signalled"
    kill -$sig "\$(cat "$cm_dir/codeo_pid")"
fi
exec "$cm_dir/bin/curl.real" "\$@"
STUB
            else
                printf '#!/bin/bash\necho codeo-alice-2bd806c9-home\n' >"$cm_dir/bin/docker"
                mv "$cm_dir/bin/gh" "$cm_dir/bin/gh.real"
                cat >"$cm_dir/bin/gh" <<STUB
#!/bin/bash
if [[ "\$*" == "api user"* ]]; then
    : >"$cm_dir/signalled"
    kill -$sig "\$(cat "$cm_dir/codeo_pid")"
fi
exec "$cm_dir/bin/gh.real" "\$@"
STUB
            fi
            chmod +x "$cm_dir/bin/rm" "$cm_dir/bin/curl" "$cm_dir/bin/docker" "$cm_dir/bin/gh"
            cm_run update --check
            [[ -e "$cm_dir/signalled" ]] || fail "$where $sig: the stub never sent the signal"
            [[ "$cm_status" == "$want" ]] || fail "$where $sig: exit $cm_status, want $want: $cm_err"
            grep -qxF 'rm: stub: cannot remove' "$cm_dir/err" || fail "$where $sig: the cleanup error is not on stderr: $cm_err"
            [[ -z "$(find "$cm_tmp" -mindepth 1 -maxdepth 1)" ]] || fail "$where $sig: the staging directory was left"
        done
    done
    cm_tmp=""
}

# Keeping stderr for cleanup must not stop a run that has none. The wrapper closes it and sources codeo: "2>&-" on
# codeo itself leaves fd 2 open, as bash's own handle on the script it reads lands there.
t_closed_stderr_does_not_stop_the_run() {
    local args want
    for args in update 'update --host w1'; do
        pool_setup "$current-${args// /}"
        printf '#!/bin/bash\nexec 2>&-\nsource "%s/inst/codeo"\n' "$cm_dir" >"$cm_dir/run"
        cm_script="$cm_dir/run"
        # shellcheck disable=SC2086 # the arguments are words
        cm_run $args
        [[ "$cm_status" == 0 ]] || fail "'$args': exit $cm_status: $cm_out"
        want="1.0.14 1.0.14"
        [[ "$args" == update ]] || want="$installed 1.0.10"
        [[ "$(worker_versions)" == "$want" ]] || fail "'$args': versions: $(worker_versions)"
    done
}

# A process that outlives the run, left behind by the home sync (git's detached maintenance) or by a worker call (an
# ssh control master), must not hold the caller's stderr pipe open through the descriptor kept for cleanup (#758).
t_no_child_holds_stderr_after_the_run() {
    local from i pid
    for from in sync ssh; do
        pool_setup "$current-$from"
        cm_tmp="$cm_dir/tmp"
        mkdir -p "$cm_tmp"
        # Redirected by an exec of its own: on the command's line, bash would leave it the >(...) pipe on a second descriptor.
        printf '#!/bin/bash\nexec 2> >(cat >"%s/piped_err"; : >"%s/piped_end")\nexec "${BASH}" "%s/inst/codeo" "$@"\n' \
            "$cm_dir" "$cm_dir" "$cm_dir" >"$cm_dir/run"
        cm_script="$cm_dir/run"
        if [[ "$from" == sync ]]; then
            mkdir -p "$cm_dir/clone/.devcontainer/scripts"
            printf '#!/bin/bash\nsleep 20 </dev/null >/dev/null 2>&1 &\necho $! >>"%s/linger_pids"\n' "$cm_dir" \
                >"$cm_dir/clone/.devcontainer/scripts/home-sync.sh"
            CODEO_HOME_CLONE="$cm_dir/clone" cm_run update
        else
            mv "$cm_dir/bin/ssh" "$cm_dir/bin/ssh.real"
            printf '#!/bin/bash\nsleep 20 </dev/null >/dev/null 2>&1 &\necho $! >>"%s/linger_pids"\nexec "%s/bin/ssh.real" "$@"\n' \
                "$cm_dir" "$cm_dir" >"$cm_dir/bin/ssh"
            chmod +x "$cm_dir/bin/ssh"
            cm_run update
        fi
        [[ "$cm_status" == 0 ]] || fail "$from: exit $cm_status: $cm_out"
        [[ -s "$cm_dir/linger_pids" ]] || fail "$from: nothing was left behind"
        i=0
        while [[ ! -e "$cm_dir/piped_end" ]] && ((i < 30)); do
            sleep 0.1
            i=$((i + 1))
        done
        [[ -e "$cm_dir/piped_end" ]] || fail "$from: a process left behind holds the stderr pipe"
        kill -0 "$(tail -n 1 "$cm_dir/linger_pids")" 2>/dev/null || fail "$from: the process left behind had already ended"
        [[ "$(worker_versions)" == "1.0.14 1.0.14" ]] || fail "$from: versions: $(worker_versions)"
        while read -r pid; do
            kill "$pid" 2>/dev/null || true
        done <"$cm_dir/linger_pids"
    done
    cm_tmp=""
}

# bash 4.3 and 4.4 lose a signal sent to a job that has not yet reset the run's traps, and any child can be slow or
# deaf to one. A TERM sent once would leave the run waiting, with INT and TERM ignored. No bash does this on demand,
# so the miss is made: in an installed copy the run is signalled just before the job starts and the job consumes one
# TERM ("fork"), ssh consumes one ("once") or all of them ("deaf"), and the watchdog's sleep consumes one ("sleep").
t_a_missed_signal_still_stops_the_run() {
    local limiter miss i left real_sleep
    real_sleep=$(command -v sleep)
    for limiter in watchdog timeout; do
        [[ "$limiter" != timeout ]] || command -v timeout >/dev/null 2>&1 || continue
        for miss in fork once deaf sleep; do
            [[ "$miss" != sleep || "$limiter" == watchdog ]] || continue
            pool_setup "$current-$limiter-$miss"
            limit_workers "$own_limit"
            # ps lists what a job that will not end has started.
            ln -s "$(command -v ps)" "$cm_dir/bin/ps"
            [[ "$limiter" != timeout ]] || ln -s "$(command -v timeout)" "$cm_dir/bin/timeout"
            printf '#!/bin/bash\necho $$ >"%s/codeo_pid"\nexec "${BASH}" "%s/inst/codeo" "$@"\n' "$cm_dir" "$cm_dir" >"$cm_dir/run"
            cm_script="$cm_dir/run"
            : >"$cm_dir/stall_10.0.0.2"
            case "$miss" in
                fork)
                    awk -v d="$cm_dir" '
                        /^    upd_remote_job \$\{limit/ { print "    kill -TERM $$" }
                        /^    \[\[ -z "\$sig" \]\] \|\| upd_remote_stop/ { print "    sleep 0.2" }
                        { print }
                        /^upd_remote_job\(\) \{$/ { print "    trap : TERM; : >\"" d "/stall_pids\"; sleep 0.5; trap - TERM" }
                    ' "$cm_dir/inst/codeo" >"$cm_dir/missing"
                    cp "$cm_dir/missing" "$cm_dir/inst/codeo"
                    [[ "$(grep -cE '^    (kill -TERM \$\$|sleep 0\.2$|trap : TERM; )' "$cm_dir/inst/codeo")" == 3 ]] || fail "$miss: not injected"
                    ;;
                once) sed 's/^    exec sleep 60$/    trap "trap - TERM" TERM; for ((i = 0; i < 600; i++)); do sleep 0.1; done/' "$cm_dir/bin/ssh" >"$cm_dir/ssh" ;;
                deaf) sed 's/^    exec sleep 60$/    trap "" TERM; exec sleep 60/' "$cm_dir/bin/ssh" >"$cm_dir/ssh" ;;
                sleep)
                    printf '#!/bin/bash\nif [[ "$1" == %s ]]; then trap : TERM; "%s" 3; trap - TERM; fi\nexec "%s" "$@"\n' \
                        "$own_limit" "$real_sleep" "$real_sleep" >"$cm_dir/bin/sleep"
                    chmod +x "$cm_dir/bin/sleep"
                    ;;
            esac
            if [[ "$miss" == once || "$miss" == deaf ]]; then
                cp "$cm_dir/ssh" "$cm_dir/bin/ssh"
                ! grep -q '^    exec sleep 60$' "$cm_dir/bin/ssh" || fail "$miss: the stub was not changed"
            fi
            start_group update
            i=0
            while [[ ! -e "$cm_dir/stall_pids" ]] && ((i < 200)); do
                sleep 0.1
                i=$((i + 1))
            done
            if [[ "$miss" != fork ]]; then
                sleep 0.3
                kill -TERM "$(cat "$cm_dir/codeo_pid")"
            fi
            wait_group 15
            [[ "$cm_status" == 143 ]] || fail "$limiter $miss: exit $cm_status, want 143: $cm_err"
            left=$(ps -A -ww -o pgid=,args= | grep -E "^ *$run_pid " || true)
            [[ -z "$left" ]] || fail "$limiter $miss: left behind: $left"
            kill -KILL -- "-$run_pid" 2>/dev/null || true
        done
    done
}

t_timeout_without_foreground_still_limits_a_worker() {
    pool_setup "$current"
    limit_workers 1
    # As BusyBox: no --foreground, and when the time is up the status of the command it stopped, not 124: OpenSSH
    # stopped by TERM in a session exits 255.
    cat >"$cm_dir/bin/timeout" <<'STUB'
#!/bin/bash
[[ "$1" != --foreground ]] || exit 1
echo "$*" >>"${0%/bin/timeout}/timeout_calls"
secs=$1
shift
if [[ "$*" == *10.0.0.2*'"$c" update'* ]]; then
    sleep "$secs"
    exit 255
fi
exec "$@"
STUB
    chmod +x "$cm_dir/bin/timeout"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    expect_err_line 'w1: failed: timed out after 1 s'
    grep -q '^1 ssh .*"$c" update' "$cm_dir/timeout_calls" || fail "no limit: $(cat "$cm_dir/timeout_calls")"
}

t_hint_probe_has_a_short_limit() {
    pool_setup "$current"
    cat >"$cm_dir/bin/timeout" <<'STUB'
#!/bin/bash
echo "$*" >>"${0%/bin/timeout}/timeout_calls"
[[ "$1" != --foreground ]] || shift
shift
exec "$@"
STUB
    chmod +x "$cm_dir/bin/timeout"
    cm_run update --host local
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    # The probe for --foreground is generous, so that a loaded host is not taken for BusyBox.
    grep -q '^--foreground 60 .* -c :$' "$cm_dir/timeout_calls" || fail "short probe: $(cat "$cm_dir/timeout_calls")"
    grep -q '^--foreground 20 ssh .*"$c" --version' "$cm_dir/timeout_calls" || fail "no limit: $(cat "$cm_dir/timeout_calls")"
}

t_worker_errors_lose_nested_c1_characters() {
    pool_setup "$current"
    echo 1 >"$cm_dir/rc_10.0.0.2"
    printf 'codeo: a\302\302\233\233b\n' >"$cm_dir/err_10.0.0.2"
    cm_run update
    expect_err_line '  w1: codeo: ab'
    ! LC_ALL=C grep -q $'\302\233' "$cm_dir/err" || fail "a C1 character reached the terminal"
}

t_check_passes_no_settings_when_one_is_bad() {
    local bad
    for bad in 'path=rel' 'docker_host=bad host' 'docker_config=-x'; do
        pool_setup "$current-${bad%%=*}"
        { [[ "$bad" == path=* ]] || echo 'path=/opt/tools/bin'; echo "$bad"; [[ "$bad" == docker_host=* ]] || echo 'docker_host=unix:///x.sock'; } >"$cm_dir/env_10.0.0.2"
        cm_run update --check
        grep -q '^10\.0\.0\.2|.*codeo update' "$cm_dir/ssh_calls" || fail "$bad: w1 was not checked: $cm_err"
        ! grep -qE '/opt/tools/bin|DOCKER_' "$cm_dir/ssh_calls" || fail "$bad: settings passed: $(cat "$cm_dir/ssh_calls")"
    done
}

t_pool_update_takes_the_last_serve_env_line_of_a_key() {
    pool_setup "$current"
    printf 'path=/from/a/banner\npath=/opt/tools/bin\ndocker_host=unix:///banner.sock\ndocker_host=\n' >"$cm_dir/env_10.0.0.2"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -qF 'PATH=/opt/tools/bin:$PATH CODEO_UPDATE_REMOTE=1' "$cm_dir/ssh_calls" || fail "settings: $(cat "$cm_dir/ssh_calls")"
    ! grep -qE 'banner|DOCKER_HOST' "$cm_dir/ssh_calls" || fail "an earlier line won: $(cat "$cm_dir/ssh_calls")"
}

# real_shell_worker: after pool_setup, w1 and w2 run the sent command in a real shell, each with a home of its own
# whose login PATH starts with ~/login.
real_shell_worker() {
    local a
    for a in 10.0.0.2 10.0.0.3; do
        mkdir -p "$cm_dir/w_$a/login" "$cm_dir/w_$a/.local/bin"
        # shellcheck disable=SC2016 # $HOME is for the worker's login shell to expand; no host PATH, so no real codeo is found
        printf 'PATH="$HOME/login:%s"\n' "$cm_dir/bin:$cm_dir/sys" >"$cm_dir/w_$a/.profile"
    done
    cat >"$cm_dir/bin/ssh" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
args=("$@")
n=${#args[@]}
a=${args[n - 2]#*@}
printf '%s|%s\n' "$a" "${args[n - 1]}" >>"$d/ssh_calls"
cmd=${args[n - 1]}
[[ ! -f "$d/install_dirs" ]] || cmd=${cmd//"$(<"$d/install_dirs")"/$d/empty1:$d/empty2}
unset CODEO_HOME CODEO_SERVE_HOME
HOME="$d/w_$a" exec bash -c "$cmd"
STUB
}

# worker_codeo <path> <version>: a codeo there that keeps its version in <path>.ver; its update exits <path>.rc.
worker_codeo() {
    cat >"$1" <<'FAKE'
#!/bin/bash
case "$*" in
    --version) echo "codeo $(cat "$0.ver")" ;;
    "serve env") cat "$0.env" 2>/dev/null || true ;;
    "update --version v"*)
        [[ ! -e "$0.rc" ]] || exit "$(cat "$0.rc")"
        a=$*
        v=${a#update --version v}
        echo "${v%% *}" >"$0.ver"
        ;;
esac
FAKE
    chmod +x "$1"
    echo "$2" >"$1.ver"
}

t_pool_update_updates_the_codeo_the_login_path_finds() {
    pool_setup "$current"
    real_shell_worker
    local a
    for a in 10.0.0.2 10.0.0.3; do
        worker_codeo "$cm_dir/w_$a/login/codeo" 1.0.10
        worker_codeo "$cm_dir/w_$a/.local/bin/codeo" 1.0.10
    done
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    for a in 10.0.0.2 10.0.0.3; do
        [[ "$(cat "$cm_dir/w_$a/login/codeo.ver")" == 1.0.14 ]] || fail "$a login codeo: $(cat "$cm_dir/w_$a/login/codeo.ver")"
        [[ "$(cat "$cm_dir/w_$a/.local/bin/codeo.ver")" == 1.0.10 ]] || fail "$a ~/.local/bin codeo: $(cat "$cm_dir/w_$a/.local/bin/codeo.ver")"
    done
}

t_pool_update_finds_codeo_outside_the_login_path() {
    pool_setup "$current"
    real_shell_worker
    local a
    for a in 10.0.0.2 10.0.0.3; do
        worker_codeo "$cm_dir/w_$a/.local/bin/codeo" 1.0.10
    done
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    for a in 10.0.0.2 10.0.0.3; do
        [[ "$(cat "$cm_dir/w_$a/.local/bin/codeo.ver")" == 1.0.14 ]] || fail "$a: $(cat "$cm_dir/w_$a/.local/bin/codeo.ver")"
    done
}

t_pool_update_fails_a_worker_left_on_another_version() {
    pool_setup "$current"
    echo 1.0.10 >"$cm_dir/after_10.0.0.2"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    expect_err_line 'w1: failed: its codeo is v1.0.10 after the update, not v1.0.14'
    expect_err_line '2 workers: 1 updated, 0 unchanged; failed: w1'
    ! grep -q '^w1: codeo' <<<"$cm_out" || fail "w1 was reported updated: $cm_out"
    # The first run replaced the controller's codeo with the fixture's, so -q needs a setup of its own.
    pool_setup "$current-quiet"
    echo 1.0.10 >"$cm_dir/after_10.0.0.2"
    cm_run update -q
    [[ "$cm_status" -eq 1 ]] || fail "-q: exit $cm_status, want 1: $cm_err"
    expect_err_line 'w1: failed: its codeo is v1.0.10 after the update, not v1.0.14'
}

t_pool_update_fails_a_worker_whose_version_cannot_be_read() {
    pool_setup "$current"
    : >"$cm_dir/after_10.0.0.2"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    expect_err_line 'w1: failed: could not read its version after the update'
}

t_pool_update_reads_the_version_after_the_marker() {
    pool_setup "$current"
    echo 'codeo 9.9.9 build' >"$cm_dir/banner_10.0.0.2"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -qxF 'w1: codeo v9.9.9 → v1.0.14' <<<"$cm_out" || fail "w1 line: $cm_out"
}

t_pool_update_runs_codeo_with_a_new_enough_bash() {
    pool_setup "$current"
    real_shell_worker
    local a w
    for a in 10.0.0.2 10.0.0.3; do
        w="$cm_dir/w_$a"
        worker_codeo "$w/login/codeo" 1.0.10
        sed '1s|.*|#!/usr/bin/env bash|' "$w/login/codeo" >"$w/codeo.new"
        cat "$w/codeo.new" >"$w/login/codeo"
        # The login bash stands for one too old for codeo; the install directory holds a new enough one.
        printf '#!/bin/sh\nexit 2\n' >"$w/login/bash"
        printf '#!/bin/sh\nexec "%s" "$@"\n' "$BASH" >"$w/.local/bin/bash"
        chmod +x "$w/login/bash" "$w/.local/bin/bash"
    done
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    for a in 10.0.0.2 10.0.0.3; do
        [[ "$(cat "$cm_dir/w_$a/login/codeo.ver")" == 1.0.14 ]] || fail "$a: $(cat "$cm_dir/w_$a/login/codeo.ver")"
    done
}

t_pool_update_updates_the_codeo_serve_conf_path_finds() {
    pool_setup "$current"
    real_shell_worker
    local a w
    for a in 10.0.0.2 10.0.0.3; do
        w="$cm_dir/w_$a"
        mkdir -p "$w/tools"
        worker_codeo "$w/login/codeo" 1.0.10
        worker_codeo "$w/tools/codeo" 1.0.10
        echo "path=$w/tools" >"$w/login/codeo.env"
    done
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    for a in 10.0.0.2 10.0.0.3; do
        [[ "$(cat "$cm_dir/w_$a/tools/codeo.ver")" == 1.0.14 ]] || fail "$a tools codeo: $(cat "$cm_dir/w_$a/tools/codeo.ver")"
        [[ "$(cat "$cm_dir/w_$a/login/codeo.ver")" == 1.0.10 ]] || fail "$a login codeo: $(cat "$cm_dir/w_$a/login/codeo.ver")"
    done
}

t_pool_update_passes_over_a_function_named_codeo() {
    pool_setup "$current"
    real_shell_worker
    local a w
    for a in 10.0.0.2 10.0.0.3; do
        w="$cm_dir/w_$a"
        worker_codeo "$w/login/codeo" 1.0.10
        worker_codeo "$w/.local/bin/codeo" 1.0.10
        # shellcheck disable=SC2016 # $@ is for the worker's login shell to expand
        echo 'codeo() { command codeo "$@"; }' >>"$w/.profile"
    done
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    for a in 10.0.0.2 10.0.0.3; do
        [[ "$(cat "$cm_dir/w_$a/login/codeo.ver")" == 1.0.14 ]] || fail "$a login codeo: $(cat "$cm_dir/w_$a/login/codeo.ver")"
        [[ "$(cat "$cm_dir/w_$a/.local/bin/codeo.ver")" == 1.0.10 ]] || fail "$a ~/.local/bin codeo: $(cat "$cm_dir/w_$a/.local/bin/codeo.ver")"
    done
}

t_pool_update_passes_over_an_alias_named_codeo() {
    pool_setup "$current"
    real_shell_worker
    local a w
    for a in 10.0.0.2 10.0.0.3; do
        w="$cm_dir/w_$a"
        worker_codeo "$w/login/codeo" 1.0.10
        printf 'shopt -s expand_aliases\nalias codeo=codeo\n' >>"$w/.profile"
    done
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    for a in 10.0.0.2 10.0.0.3; do
        [[ "$(cat "$cm_dir/w_$a/login/codeo.ver")" == 1.0.14 ]] || fail "$a: $(cat "$cm_dir/w_$a/login/codeo.ver")"
    done
}

t_pool_update_names_a_worker_without_codeo_under_set_e() {
    local a
    pool_setup "$current"
    real_shell_worker
    # The worker command also looks in these, so the stub swaps them for empty directories: no codeo of this
    # machine is found there.
    mkdir -p "$cm_dir/empty1" "$cm_dir/empty2"
    printf '%s' "$worker_dirs" >"$cm_dir/install_dirs"
    for a in 10.0.0.2 10.0.0.3; do
        echo 'set -e' >>"$cm_dir/w_$a/.profile"
    done
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    expect_err_line 'w1: failed: codeo not found on its PATH'
}

t_pool_update_keeps_the_status_of_a_failed_update() {
    pool_setup "$current"
    real_shell_worker
    local a
    for a in 10.0.0.2 10.0.0.3; do
        worker_codeo "$cm_dir/w_$a/login/codeo" 1.0.10
    done
    echo 3 >"$cm_dir/w_10.0.0.2/login/codeo.rc"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    expect_err_line 'w1: failed: codeo update exited 3'
}

t_remote_run_notes_unreadable_gh_and_unusable_home_clone_under_quiet() {
    # Worker side under CODEO_UPDATE_REMOTE=1 and -q: running home container + failing gh still syncs clone and notes.
    update_setup "$current-gh"
    echo codeo-alice-2bd806c9-home >"$cm_dir/docker_out"
    printf '#!/bin/bash\nexit 1\n' >"$cm_dir/bin/gh"
    chmod +x "$cm_dir/bin/gh"
    home_clone 'echo "home-sync ran" >>"'"$cm_dir"'/calls"'
    remote_wrapper
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run update -q --cli-only
    [[ "$cm_status" -eq 0 ]] || fail "gh: exit $cm_status, want 0: $cm_err"
    grep -qxF 'home-sync ran' "$cm_dir/calls" || fail "gh: CODEO_HOME_CLONE did not sync"
    grep -qF 'codeo: note: home container was not synced: cannot tell who you are' <<<"$cm_err" || fail "gh: missing note: $cm_err"
    # Worker side under CODEO_UPDATE_REMOTE=1 and -q: missing or unusable CODEO_HOME_CLONE emits a note.
    update_setup "$current-missing"
    remote_wrapper
    CODEO_HOME_CLONE="$cm_dir/no-such-dir" cm_run update -q --cli-only
    [[ "$cm_status" -eq 0 ]] || fail "missing: exit $cm_status, want 0: $cm_err"
    grep -qF "codeo: note: home checkout was not synced ($cm_dir/no-such-dir): directory does not exist" <<<"$cm_err" ||
        fail "missing: missing note: $cm_err"
    update_setup "$current-nosync"
    mkdir -p "$cm_dir/no-script"
    remote_wrapper
    CODEO_HOME_CLONE="$cm_dir/no-script" cm_run update -q --cli-only
    [[ "$cm_status" -eq 0 ]] || fail "nosync: exit $cm_status, want 0: $cm_err"
    grep -qF "codeo: note: home checkout was not synced ($cm_dir/no-script): no .devcontainer/scripts/home-sync.sh" <<<"$cm_err" ||
        fail "nosync: missing note: $cm_err"
    # Controller side under -q: counts worker updated and forwards both notes.
    pool_setup "$current-ctl"
    printf 'codeo: note: home container was not synced: cannot tell who you are\ncodeo: note: home checkout was not synced (/x): directory does not exist\n' >"$cm_dir/err_10.0.0.2"
    cm_run update -q
    [[ "$cm_status" -eq 0 ]] || fail "ctl: exit $cm_status, want 0: $cm_err"
    [[ "$(worker_versions)" == "1.0.14 1.0.14" ]] || fail "ctl: versions: $(worker_versions)"
    expect_err_line '  w1: codeo: note: home container was not synced: cannot tell who you are'
    expect_err_line '  w1: codeo: note: home checkout was not synced (/x): directory does not exist'
}

t_pool_update_finds_codeo_only_in_serve_conf_path() {
    pool_setup "$current"
    real_shell_worker
    mkdir -p "$cm_dir/empty1" "$cm_dir/empty2"
    printf '%s' "$worker_dirs" >"$cm_dir/install_dirs"
    local a w
    for a in 10.0.0.2 10.0.0.3; do
        w="$cm_dir/w_$a"
        mkdir -p "$w/tools" "$w/.local/share/codeo"
        worker_codeo "$w/tools/codeo" 1.0.10
        printf 'role=worker\npath=%s/tools\n' "$w" >"$w/.local/share/codeo/serve.conf"
    done
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, want 0: $cm_err"
    for a in 10.0.0.2 10.0.0.3; do
        [[ "$(cat "$cm_dir/w_$a/tools/codeo.ver")" == 1.0.14 ]] || fail "$a tools codeo: $(cat "$cm_dir/w_$a/tools/codeo.ver")"
    done
}

t_pool_update_refuses_function_or_alias_when_no_codeo_file_exists() {
    local kind a w
    for kind in function alias; do
        pool_setup "$current-$kind"
        real_shell_worker
        mkdir -p "$cm_dir/empty1" "$cm_dir/empty2"
        printf '%s' "$worker_dirs" >"$cm_dir/install_dirs"
        for a in 10.0.0.2 10.0.0.3; do
            w="$cm_dir/w_$a"
            if [[ $kind == function ]]; then
                # shellcheck disable=SC2016 # $HOME expands in the worker's login shell
                printf 'codeo() { echo ran >"$HOME/ran"; echo "codeo 1.0.14"; }\n' >>"$w/.profile"
            else
                # shellcheck disable=SC2016 # $HOME expands in the worker's login shell
                printf 'shopt -s expand_aliases\nalias codeo="echo ran >\\$HOME/ran; echo codeo 1.0.14"\n' >>"$w/.profile"
            fi
        done
        cm_run update
        [[ "$cm_status" -eq 1 ]] || fail "$kind: exit $cm_status, want 1: $cm_err"
        expect_err_line 'w1: failed: codeo not found on its PATH'
        for a in 10.0.0.2 10.0.0.3; do
            [[ ! -e "$cm_dir/w_$a/ran" ]] || fail "$kind: $a ran the $kind named codeo"
        done
    done
}

t_pool_update_ignores_bash_logout_on_failed_update() {
    pool_setup "$current"
    real_shell_worker
    local a w
    for a in 10.0.0.2 10.0.0.3; do
        w="$cm_dir/w_$a"
        worker_codeo "$w/login/codeo" 1.0.10
        printf 'echo LOGOUT_RAN >&2\nexit 9\n' >"$w/.bash_logout"
    done
    echo 3 >"$cm_dir/w_10.0.0.2/login/codeo.rc"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    expect_err_line 'w1: failed: codeo update exited 3'
    ! grep -qF 'LOGOUT_RAN' <<<"$cm_err" || fail "bash_logout ran: $cm_err"
}

t_cleanup_failure_runs_all_removals_and_keeps_exit_status() {
    # Direct EXIT-trap checks of upd_cleanup with a failing first removal (upd_tmp) and a live second removal (upd_new).
    update_setup "$current-direct"
    local body mode want rc err_out
    body=$(awk '/^upd_cleanup\(\) \{/,/^\}/' "$cm_dir/inst/codeo")
    [[ -n "$body" ]] || fail "could not extract upd_cleanup from codeo"
    cat >"$cm_dir/bin/rm" <<STUB
#!/bin/bash
case "\$*" in
    "-rf "*/first-tmp) echo "rm: stub: first removal failed" >&2; exit 1 ;;
esac
exec "$cm_dir/sys/rm" "\$@"
STUB
    chmod +x "$cm_dir/bin/rm"
    for mode in ok int term other; do
        case "$mode" in
            ok) want=0 ;;
            int)
                if [[ "$(trap -p INT)" == *"''"* ]]; then continue; fi
                want=130
                ;;
            term) want=143 ;;
            other) want=7 ;;
        esac
        mkdir -p "$cm_dir/first-tmp"
        : >"$cm_dir/second-new"
        rc=0
        err_out=$(
            PATH="$cm_dir/bin:$cm_dir/sys" "$BASH" -c '
                set -euo pipefail
                upd_err_fd=""
                upd_tmp=$1
                upd_new=$2
                prog_spin_stop() { :; }
                eval "$3"
                trap upd_cleanup EXIT
                trap "exit 130" INT
                trap "exit 143" TERM
                case "$4" in
                    ok) exit 0 ;;
                    int) kill -INT $$ ;;
                    term) kill -TERM $$ ;;
                    other) exit 7 ;;
                esac
            ' _ "$cm_dir/first-tmp" "$cm_dir/second-new" "$body" "$mode" 2>&1
        ) || rc=$?
        [[ "$rc" -eq "$want" ]] || fail "$mode: exit $rc, want $want: $err_out"
        [[ ! -e "$cm_dir/second-new" ]] || fail "$mode: second removal (upd_new) was skipped"
        grep -qxF 'rm: stub: first removal failed' <<<"$err_out" || fail "$mode: stderr missing rm error: $err_out"
    done

    # End-to-end: failing rm on upd_tmp leaves a successful update at exit 0 and a --check with updates at exit 100.
    update_setup "$current-e2e-check"
    cm_tmp="$cm_dir/tmp"
    mkdir -p "$cm_tmp"
    cat >"$cm_dir/bin/rm" <<STUB
#!/bin/bash
case "\$*" in "-rf "*/codeo-check.??????) echo "rm: stub: cannot remove check tmp" >&2; exit 1 ;; esac
exec "$cm_dir/sys/rm" "\$@"
STUB
    chmod +x "$cm_dir/bin/rm"
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "update --check: exit $cm_status, want 100: $cm_err"
    grep -qxF 'rm: stub: cannot remove check tmp' <<<"$cm_err" || fail "update --check: missing rm error: $cm_err"

    update_setup "$current-e2e-ok"
    cm_tmp="$cm_dir/tmp"
    mkdir -p "$cm_tmp"
    cat >"$cm_dir/bin/rm" <<STUB
#!/bin/bash
case "\$*" in "-rf "*/.update.??????) echo "rm: stub: cannot remove update tmp" >&2; exit 1 ;; esac
exec "$cm_dir/sys/rm" "\$@"
STUB
    chmod +x "$cm_dir/bin/rm"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "update: exit $cm_status, want 0: $cm_err"
    grep -qxF 'rm: stub: cannot remove update tmp' <<<"$cm_err" || fail "update: missing rm error: $cm_err"
    cm_tmp=""
}

t_behind_hint_checks_worker_with_codeo_only_in_serve_conf_path() {
    pool_setup "$current"
    real_shell_worker
    mkdir -p "$cm_dir/empty1" "$cm_dir/empty2"
    printf '%s' "$worker_dirs" >"$cm_dir/install_dirs"
    local w1="$cm_dir/w_10.0.0.2" w2="$cm_dir/w_10.0.0.3"
    mkdir -p "$w1/tools" "$w1/.local/share/codeo" "$w2/tools" "$w2/.local/share/codeo"
    worker_codeo "$w1/tools/codeo" 1.0.10
    worker_codeo "$w2/tools/codeo" 1.0.14
    printf 'role=worker\npath=%s/tools\n' "$w1" >"$w1/.local/share/codeo/serve.conf"
    printf 'role=worker\npath=%s/tools\n' "$w2" >"$w2/.local/share/codeo/serve.conf"
    cm_run update --host local
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    ! grep -qF 'could not check pool worker' <<<"$cm_err" || fail "unexpected could-not-check note: $cm_err"
    grep -qxF 'codeo: pool worker(s) on another version than v1.0.14: w1 (v1.0.10); run codeo update --host <name> to update one' <<<"$cm_out" ||
        fail "hint: $cm_out"
    ! grep -qF 'serve env' "$cm_dir/ssh_calls" || fail "behind hint ran serve env instead of reading serve.conf: $(cat "$cm_dir/ssh_calls")"
}

t_behind_hint_reports_version_of_codeo_that_pool_update_updates() {
    local a w

    # 1. path= vs login PATH vs ~/.local/bin: behind hint reports the path= install's version.
    pool_setup "$current-path"
    real_shell_worker
    local w1="$cm_dir/w_10.0.0.2" w2="$cm_dir/w_10.0.0.3"
    mkdir -p "$w1/tools" "$w1/.local/share/codeo" "$w2/tools" "$w2/.local/share/codeo"
    worker_codeo "$w1/tools/codeo" 1.0.14
    worker_codeo "$w1/login/codeo" 1.0.10
    worker_codeo "$w1/.local/bin/codeo" 1.0.9
    printf 'role=worker\npath=%s/tools\n' "$w1" >"$w1/.local/share/codeo/serve.conf"
    worker_codeo "$w2/tools/codeo" 1.0.11
    worker_codeo "$w2/login/codeo" 1.0.14
    worker_codeo "$w2/.local/bin/codeo" 1.0.14
    printf 'role=worker\npath=%s/tools\n' "$w2" >"$w2/.local/share/codeo/serve.conf"
    cm_run update --host local
    [[ "$cm_status" -eq 0 ]] || fail "path=: exit $cm_status: $cm_err"
    ! grep -qF 'could not check pool worker' <<<"$cm_err" || fail "path=: unexpected note: $cm_err"
    grep -qxF 'codeo: pool worker(s) on another version than v1.0.14: w2 (v1.0.11); run codeo update --host <name> to update one' <<<"$cm_out" ||
        fail "path=: hint: $cm_out"

    # 2. Without path=: login PATH beats ~/.local/bin, matching pool update.
    pool_setup "$current-login"
    real_shell_worker
    w1="$cm_dir/w_10.0.0.2" w2="$cm_dir/w_10.0.0.3"
    worker_codeo "$w1/login/codeo" 1.0.14
    worker_codeo "$w1/.local/bin/codeo" 1.0.10
    worker_codeo "$w2/login/codeo" 1.0.12
    worker_codeo "$w2/.local/bin/codeo" 1.0.14
    cm_run update --host local
    [[ "$cm_status" -eq 0 ]] || fail "login: exit $cm_status: $cm_err"
    grep -qxF 'codeo: pool worker(s) on another version than v1.0.14: w2 (v1.0.12); run codeo update --host <name> to update one' <<<"$cm_out" ||
        fail "login: hint: $cm_out"

    # 3. End-to-end: after a plain pool update brings the path= install to v1.0.14 (leaving login PATH at v1.0.10),
    # a follow-up --host local behind hint reports no worker behind.
    pool_setup "$current-e2e"
    real_shell_worker
    for a in 10.0.0.2 10.0.0.3; do
        w="$cm_dir/w_$a"
        mkdir -p "$w/tools" "$w/.local/share/codeo"
        worker_codeo "$w/tools/codeo" 1.0.10
        worker_codeo "$w/login/codeo" 1.0.10
        echo "path=$w/tools" >"$w/login/codeo.env"
        printf 'role=worker\npath=%s/tools\n' "$w" >"$w/.local/share/codeo/serve.conf"
    done
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "e2e update: exit $cm_status: $cm_err"
    # Keep the real controller script (update replaced inst/codeo with the stub body_codeo) for the follow-up check.
    cp "$script" "$cm_dir/inst/codeo"
    cp "$script" "$cm_dir/body_codeo"
    sed 's/^CODEO_VERSION=.*/CODEO_VERSION=1.0.14/' "$script" >"$cm_dir/body_codeo"
    cp "$cm_dir/body_codeo" "$cm_dir/inst/codeo"
    cm_run update --host local
    [[ "$cm_status" -eq 0 ]] || fail "e2e --host local: exit $cm_status: $cm_err"
    ! grep -qF 'another version' <<<"$cm_out" || fail "e2e: worker still named behind after pool update: $cm_out"
    ! grep -qF 'could not check pool worker' <<<"$cm_err" || fail "e2e: unexpected note: $cm_err"
}

cases=(
    t_behind_hint_checks_worker_with_codeo_only_in_serve_conf_path
    t_behind_hint_reports_version_of_codeo_that_pool_update_updates
    t_stalled_worker_times_out_and_the_next_one_is_updated
    t_watchdog_leaves_nothing_after_a_normal_run
    t_interrupt_stops_the_worker_call_and_its_watchdog
    t_signal_stops_the_worker_call_at_once
    t_interrupt_shows_a_cleanup_error
    t_interrupt_outside_a_worker_call_shows_a_cleanup_error
    t_closed_stderr_does_not_stop_the_run
    t_no_child_holds_stderr_after_the_run
    t_a_missed_signal_still_stops_the_run
    t_timeout_without_foreground_still_limits_a_worker
    t_hint_probe_has_a_short_limit
    t_worker_errors_lose_nested_c1_characters
    t_check_passes_no_settings_when_one_is_bad
    t_pool_update_takes_the_last_serve_env_line_of_a_key
    t_old_worker_with_projects_is_sent_the_codeo_project
    t_cli_only_is_not_sent_to_a_worker_without_it
    t_bad_pool_line_fails_the_run_even_under_quiet
    t_bad_pool_line_counts_blank_lines_and_prints_no_control_characters
    t_unreadable_pool_conf_fails_the_run
    t_bad_pool_line_beats_would_change_under_check
    t_bad_pool_line_elsewhere_is_only_a_note
    t_bad_pool_line_fails_the_run_when_workers_are_left_alone
    t_hint_advice_fits_a_controller_that_cannot_update_workers
    t_check_writes_no_man_page_on_a_worker
    t_host_worker_is_refused_without_codeo_releases
    t_pool_update_brings_both_workers_to_the_release
    t_pool_update_says_a_current_worker_is_current
    t_pool_update_version_moves_a_newer_worker_back
    t_pool_update_names_an_unreachable_worker
    t_pool_update_names_the_reason_of_a_failure
    t_pool_update_shows_a_failed_workers_errors_without_control_characters
    t_pool_update_quiet_and_cli_only_reach_the_workers
    t_pool_update_from_a_remote_run_does_not_fan_out
    t_pool_update_only_on_a_controller
    t_pool_update_ignores_unknown_env_lines
    t_pool_update_never_sends_the_token
    t_pool_update_limits_each_worker_update
    t_pool_update_with_raw_url_leaves_workers_alone
    t_pool_update_without_ssh_fails
    t_host_worker_gets_the_controllers_version_and_nothing_else_changes
    t_host_worker_takes_version
    t_host_worker_failure_exits_1
    t_host_local_updates_only_this_machine
    t_host_local_hint_reads_the_version_line_not_a_banner
    t_version_line_with_a_non_utf8_byte_is_read
    t_host_refusals_change_nothing
    t_host_usage_errors
    t_check_asks_workers_about_the_latest_release
    t_check_names_a_same_version_worker_that_would_change
    t_check_exits_0_when_nothing_would_change
    t_check_exits_100_for_a_worker_alone
    t_check_failure_beats_would_change
    t_check_host_worker
    t_pool_update_reads_the_version_line_not_a_build_banner
    t_pool_update_passes_path_and_docker_config_from_serve_env
    t_check_reads_serve_conf_without_serve_env
    t_check_sent_read_finds_serve_conf_as_the_worker_does
    t_pool_update_shows_a_successful_workers_stderr
    t_remote_run_reports_a_failed_host_plugin_update_under_quiet
    t_remote_run_reports_a_checkout_not_synced
    t_remote_run_reports_a_failed_home_sync
    t_remote_run_notes_the_home_containers_sync_lines
    t_remote_run_reports_a_failed_completion_and_man_page
    t_pool_update_says_a_dropped_update_may_still_run
    t_pool_update_names_a_failed_version_command
    t_pool_update_updates_the_codeo_the_login_path_finds
    t_pool_update_finds_codeo_outside_the_login_path
    t_pool_update_fails_a_worker_left_on_another_version
    t_pool_update_fails_a_worker_whose_version_cannot_be_read
    t_pool_update_reads_the_version_after_the_marker
    t_pool_update_keeps_the_status_of_a_failed_update
    t_pool_update_runs_codeo_with_a_new_enough_bash
    t_pool_update_updates_the_codeo_serve_conf_path_finds
    t_pool_update_passes_over_a_function_named_codeo
    t_pool_update_passes_over_an_alias_named_codeo
    t_pool_update_names_a_worker_without_codeo_under_set_e
    t_remote_run_notes_unreadable_gh_and_unusable_home_clone_under_quiet
    t_pool_update_finds_codeo_only_in_serve_conf_path
    t_pool_update_refuses_function_or_alias_when_no_codeo_file_exists
    t_pool_update_ignores_bash_logout_on_failed_update
    t_cleanup_failure_runs_all_removals_and_keeps_exit_status
)
for current in "${cases[@]}"; do
    "$current"
    # The watchdog cases are first and bound their own runs. A broken watchdog would stall every later case, so stop.
    [[ "$current" != t_interrupt_stops_the_worker_call_and_its_watchdog ]] || ((failures == 0)) || break
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
