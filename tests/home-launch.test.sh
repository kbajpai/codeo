#!/usr/bin/env bash
# Guards the home container's client for the host service: .devcontainer/scripts/home-launch.sh reads the
# key, known_hosts and client.conf that codeo-serve.sh install puts on the codeo-serve volume, validates
# the request locally and asks the host over ssh. Each case is a function named in the final cases=( ... )
# array. The script runs with PATH holding only a stub ssh that logs every call (one line, the arguments
# joined by spaces) and answers from the files ssh_out, ssh_err (what it prints) and ssh_rc (its status).
#
#   bash tests/home-launch.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$repo/.devcontainer/scripts/home-launch.sh"
bash_abs=$(command -v bash)

failures=0
current=""
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# hl_setup <name>: hl_dir with a stub ssh in bin/, a serve dir (key, known_hosts, client.conf) in serve/.
hl_setup() {
    hl_dir="$scratch/$1"
    mkdir -p "$hl_dir/bin" "$hl_dir/serve" "$hl_dir/home"
    : >"$hl_dir/calls"
    : >"$hl_dir/ssh_out"
    : >"$hl_dir/ssh_err"
    echo 0 >"$hl_dir/ssh_rc"
    cat >"$hl_dir/bin/ssh" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "$*" >>"$d/calls"
cat >"$d/ssh_stdin"
cat "$d/ssh_out"
cat "$d/ssh_err" >&2
exit "$(cat "$d/ssh_rc")"
STUB
    chmod +x "$hl_dir/bin/ssh"
    printf 'user=eng\nhost=host.docker.internal\nport=2222\n' >"$hl_dir/serve/client.conf"
    echo key >"$hl_dir/serve/id_ed25519"
    echo kh >"$hl_dir/serve/known_hosts"
}

# hl_run <args...>: run the script; sets hl_rc, hl_out, hl_err.
hl_run() {
    hl_rc=0
    env -i HOME="$hl_dir/home" PATH="$hl_dir/bin:/usr/bin:/bin" CODEO_SERVE_DIR="$hl_dir/serve" \
        "$bash_abs" "$script" "$@" >"$hl_dir/out" 2>"$hl_dir/err" || hl_rc=$?
    hl_out=$(cat "$hl_dir/out")
    hl_err=$(cat "$hl_dir/err")
}

expect_rc() { [[ "$hl_rc" -eq "$1" ]] || fail "exit $hl_rc, want $1 (stderr: $hl_err)"; }
no_calls() { [[ ! -s "$hl_dir/calls" ]] || fail "ssh was called: $(cat "$hl_dir/calls")"; }

t_stub_logs_a_call() {
    hl_setup stub
    hl_run ping
    [[ -s "$hl_dir/calls" ]] || fail "the stub logged no call"
}

t_no_config_falls_back() {
    hl_setup noconf
    rm -rf "$hl_dir/serve"
    hl_run start 5 feat/5-x
    expect_rc 3
    [[ "$hl_err" == *"home-launch: no host service configured"* ]] || fail "stderr: $hl_err"
    no_calls
    hl_setup noconf2
    rm "$hl_dir/serve/client.conf"
    hl_run start 5 feat/5-x
    expect_rc 3
    no_calls
    hl_setup nokey
    rm "$hl_dir/serve/id_ed25519"
    hl_run start 5 feat/5-x
    expect_rc 3
    no_calls
}

t_unreachable_falls_back() {
    hl_setup unreach
    echo 255 >"$hl_dir/ssh_rc"
    echo "ssh: connect to host: refused" >"$hl_dir/ssh_err"
    hl_run start 5 feat/5-x
    expect_rc 3
    [[ "$hl_err" == *"home-launch: the host service did not answer"* ]] || fail "stderr: $hl_err"
    [[ "$hl_err" == "ssh: connect to host: refused"$'\n'"home-launch: the host service did not answer" ]] || fail "ssh line first: $hl_err"
}

t_started_exits_0() {
    hl_setup started
    printf 'building\nserve: started codeo-5\n' >"$hl_dir/ssh_out"
    hl_run start 5 feat/5-x
    expect_rc 0
    [[ "$hl_out" == *"building"* && "$hl_out" == *"serve: started codeo-5"* ]] || fail "stdout: $hl_out"
}

t_refused_relays_the_reason_and_exits_1() {
    hl_setup refused
    echo "serve: refused: no such branch on origin" >"$hl_dir/ssh_err"
    echo 2 >"$hl_dir/ssh_rc"
    hl_run start 5 feat/5-x
    expect_rc 1
    [[ "$hl_err" == *"serve: refused: no such branch on origin"* ]] || fail "stderr: $hl_err"
    hl_setup failed
    printf 'progress\n' >"$hl_dir/ssh_out"
    echo "serve: failed: boom" >"$hl_dir/ssh_err"
    echo 1 >"$hl_dir/ssh_rc"
    hl_run start 5 feat/5-x
    expect_rc 1
    [[ "$hl_err" == *"serve: failed: boom"* && "$hl_out" == *progress* ]] || fail "out: $hl_out err: $hl_err"
}

t_status_and_ping_use_the_contract() {
    hl_setup status
    echo "serve: codeo-5 running lock taken" >"$hl_dir/ssh_out"
    hl_run status 5
    expect_rc 0
    [[ "$hl_out" == *"serve: codeo-5 running"* ]] || fail "stdout: $hl_out"
    grep -q ' status 5$' "$hl_dir/calls" || fail "call: $(cat "$hl_dir/calls")"
    hl_setup ping
    echo "serve: ok" >"$hl_dir/ssh_out"
    hl_run ping
    expect_rc 0
    echo 255 >"$hl_dir/ssh_rc"
    hl_run ping
    expect_rc 3
}

t_status_and_ping_call_lines() {
    hl_setup lines
    echo "serve: ok" >"$hl_dir/ssh_out"
    hl_run status 5
    [[ "$(cat "$hl_dir/calls")" == *" -p 2222 eng@host.docker.internal status 5" ]] || fail "status call: $(cat "$hl_dir/calls")"
    : >"$hl_dir/calls"
    hl_run ping
    [[ "$(cat "$hl_dir/calls")" == *" -p 2222 eng@host.docker.internal ping" ]] || fail "ping call: $(cat "$hl_dir/calls")"
}

t_ssh_stdin_is_closed() {
    hl_setup stdin
    echo "serve: ok" >"$hl_dir/ssh_out"
    printf 'leaked\n' | env -i HOME="$hl_dir/home" PATH="$hl_dir/bin:/usr/bin:/bin" CODEO_SERVE_DIR="$hl_dir/serve" \
        "$bash_abs" "$script" ping >/dev/null 2>&1 || true
    [[ -s "$hl_dir/calls" ]] || fail "ssh was not called"
    [[ ! -s "$hl_dir/ssh_stdin" ]] || fail "ssh read stdin: $(cat "$hl_dir/ssh_stdin")"
}

t_ssh_ok_without_started_line_exits_1() {
    hl_setup nostart
    echo "something else" >"$hl_dir/ssh_out"
    hl_run start 5 feat/5-x
    expect_rc 1
}

t_ssh_failed_with_started_line_exits_1() {
    hl_setup failstart
    echo "serve: started codeo-5" >"$hl_dir/ssh_out"
    echo 1 >"$hl_dir/ssh_rc"
    hl_run start 5 feat/5-x
    expect_rc 1
}

t_bad_number_never_calls_ssh() {
    hl_setup badn
    local n
    for n in 0 05 x "5;x" "" -1; do
        hl_run start "$n" feat/x
        expect_rc 1
        [[ "$hl_err" == "home-launch: refused: "* ]] || fail "'$n': stderr: $hl_err"
    done
    hl_run status abc
    expect_rc 1
    no_calls
}

t_bad_branch_never_calls_ssh() {
    hl_setup badb
    local b
    for b in "-x" "a..b" "a b" 'a;b' "\$(x)" "" "/x"; do
        hl_run start 5 "$b"
        expect_rc 1
        [[ "$hl_err" == "home-launch: refused: "* ]] || fail "'$b': stderr: $hl_err"
    done
    no_calls
}

t_malicious_conf_is_refused() {
    hl_setup evil1
    printf 'user=-oProxyCommand=x\nhost=host.docker.internal\nport=22\n' >"$hl_dir/serve/client.conf"
    hl_run ping
    expect_rc 1
    no_calls
    hl_setup evil2
    printf 'user=eng\nhost=host.docker.internal\nport=22;x\n' >"$hl_dir/serve/client.conf"
    hl_run ping
    expect_rc 1
    no_calls
    hl_setup evil3
    printf 'user=eng\nhost=a b;c\nport=22\n' >"$hl_dir/serve/client.conf"
    hl_run ping
    expect_rc 1
    no_calls
}

t_ssh_options_pin_the_key_and_host() {
    hl_setup opts
    echo "serve: started codeo-5" >"$hl_dir/ssh_out"
    hl_run start 5 feat/5-x
    local want="-i $hl_dir/serve/id_ed25519 -o BatchMode=yes -o IdentitiesOnly=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=yes -o UserKnownHostsFile=$hl_dir/serve/known_hosts -p 2222 eng@host.docker.internal start 5 feat/5-x"
    [[ "$(cat "$hl_dir/calls")" == "$want" ]] || fail "call: $(cat "$hl_dir/calls")"
}

t_home_has_no_engine_calls() {
    current=t_home_has_no_engine_calls
    if grep -qi docker "$script"; then fail "the script names docker"; fi
}

cases=(
    t_stub_logs_a_call
    t_no_config_falls_back
    t_unreachable_falls_back
    t_started_exits_0
    t_refused_relays_the_reason_and_exits_1
    t_status_and_ping_use_the_contract
    t_status_and_ping_call_lines
    t_ssh_stdin_is_closed
    t_ssh_ok_without_started_line_exits_1
    t_ssh_failed_with_started_line_exits_1
    t_bad_number_never_calls_ssh
    t_bad_branch_never_calls_ssh
    t_malicious_conf_is_refused
    t_ssh_options_pin_the_key_and_host
    t_home_has_no_engine_calls
)
for current in "${cases[@]}"; do
    "$current"
done
if ((failures > 0)); then exit 1; fi
echo "all cases passed"
