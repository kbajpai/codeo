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
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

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
# decoy_pid: the pid of a decoy sleep a case started; the trap kills it so an early exit leaves none behind.
decoy_pid=
cleanup() {
    if [[ -n "$decoy_pid" ]]; then
        kill "$decoy_pid" 2>/dev/null || true
        wait "$decoy_pid" 2>/dev/null || true
    fi
    rm -rf "$scratch"
}
trap cleanup EXIT

# shellcheck source=fixtures/system-mirror.sh
source "$repo/tests/fixtures/system-mirror.sh"
mirror="$scratch/system"
system_mirror "$mirror"

# shellcheck source=fixtures/sleep-ledger.sh
source "$repo/tests/fixtures/sleep-ledger.sh"
sleepbin="$scratch/sleepbin"
sleep_ledger_install "$sleepbin" "$scratch/sleeps" || {
    echo "FAIL home-launch.test.sh: cannot install the sleep ledger"
    exit 1
}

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
    env -i HOME="$hl_dir/home" PATH="$hl_dir/bin:$mirror" CODEO_SERVE_DIR="$hl_dir/serve" ${hl_launch:+CODEO_LAUNCH=$hl_launch} \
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
    [[ "$(cat "$hl_dir/calls")" == *" -p 2222 -- eng@host.docker.internal status 5" ]] || fail "status call: $(cat "$hl_dir/calls")"
    : >"$hl_dir/calls"
    hl_run ping
    [[ "$(cat "$hl_dir/calls")" == *" -p 2222 -- eng@host.docker.internal ping" ]] || fail "ping call: $(cat "$hl_dir/calls")"
}

t_ssh_stdin_is_closed() {
    hl_setup stdin
    echo "serve: ok" >"$hl_dir/ssh_out"
    printf 'leaked\n' | env -i HOME="$hl_dir/home" PATH="$hl_dir/bin:$mirror" CODEO_SERVE_DIR="$hl_dir/serve" \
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
    local want="-F /dev/null -i $hl_dir/serve/id_ed25519 -o BatchMode=yes -o IdentitiesOnly=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=yes -o UserKnownHostsFile=$hl_dir/serve/known_hosts -o ForwardAgent=no -o ClearAllForwardings=yes -p 2222 -- eng@host.docker.internal start 5 feat/5-x --engine claude"
    [[ "$(cat "$hl_dir/calls")" == "$want" ]] || fail "call: $(cat "$hl_dir/calls")"
}

t_home_has_no_engine_calls() {
    current=t_home_has_no_engine_calls
    # The script may repeat the host's words about docker ("docker unavailable"), but never runs the engine.
    if grep -Eqi '(^|[;&|(`]|[$][(])[[:space:]]*docker([[:space:]]|$)|command -v docker|[[:space:]]docker (ps|run|exec|inspect|info|context|volume|image)' "$script"; then fail "the script runs docker"; fi
}

# hp_setup <name> <entries...>: a pool: serve dir with pool.conf (one entry per argument "<name> <user> <address> <port>")
# and a stub ssh that answers from ans/<user@host>.<verb> (stdout), .<verb>.err, .<verb>.rc; ans/<user@host>.down makes
# it exit 255. Every call is logged in calls. The cursor lives in state (CODEO_POOL_STATE).
hp_setup() {
    hl_setup "$1"
    shift
    rm -f "$hl_dir/serve/client.conf"
    mkdir -p "$hl_dir/ans"
    : >"$hl_dir/serve/pool.conf"
    local e
    for e in "$@"; do echo "$e" >>"$hl_dir/serve/pool.conf"; done
    cat >"$hl_dir/bin/ssh" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "$*" >>"$d/calls"
t="" verb=""
for a in "$@"; do
    if [[ -n "$t" && -z "$verb" ]]; then verb=$a; fi
    case "$a" in *@*) [[ -z "$t" ]] && t=$a ;; esac
done
[[ -n "$t" ]] || exit 99
if [[ -e "$d/ans/$t.down" ]]; then
    if [[ -s "$d/ans/$t.down" ]]; then cat "$d/ans/$t.down" >&2; else echo "ssh: connect to host $t: timed out" >&2; fi
    exit 255
fi
if [[ -e "$d/ans/$t.$verb.hang" ]]; then exec sleep 59; fi # (a hung docker; exec so killing the stub ends the sleep)
if [[ -e "$d/ans/$t.$verb.slow" ]]; then sleep "$(cat "$d/ans/$t.$verb.slow")"; fi
[[ -e "$d/ans/$t.$verb" ]] && cat "$d/ans/$t.$verb"
[[ -e "$d/ans/$t.$verb.err" ]] && cat "$d/ans/$t.$verb.err" >&2
if [[ -e "$d/ans/$t.$verb.rc" ]]; then exit "$(cat "$d/ans/$t.$verb.rc")"; fi
exit 0
STUB
    chmod +x "$hl_dir/bin/ssh"
}
# hp_three: the usual pool of a, b, c; every host answers status with missing and start with started.
hp_three() {
    hp_setup "$1" "a ua ha 2201" "b ub hb 2202" "c uc hc 2203"
    local h
    for h in ua@ha ub@hb uc@hc; do hp_answer "$h" status "serve: codeo-N missing"; hp_answer "$h" start "serve: started codeo-N"; done
}
hp_answer() { printf '%s\n' "$3" >"$hl_dir/ans/$1.$2"; }
# hp_run <args...>: hl_run with the cursor file in state.
hp_run() {
    hl_rc=0
    env -i HOME="$hl_dir/home" PATH="$hl_dir/bin:$mirror" CODEO_SERVE_DIR="$hl_dir/serve" \
        CODEO_POOL_STATE="${hp_state:-$hl_dir/state}" ${hl_launch:+CODEO_LAUNCH=$hl_launch} "$bash_abs" "$script" "$@" >"$hl_dir/out" 2>"$hl_dir/err" || hl_rc=$?
    hl_out=$(cat "$hl_dir/out")
    hl_err=$(cat "$hl_dir/err")
}
# hp_starts: the user@host of every logged start call, space separated.
hp_starts() { grep ' start ' "$hl_dir/calls" | sed 's/.* -p [0-9]* -- \([^ ]*\) start .*/\1/' | tr '\n' ' '; }

t_rotates_across_three_hosts() {
    hp_three rot
    local n
    for n in 1 2 3 4; do hp_run start "$n" "feat/$n-x"; expect_rc 0; done
    [[ "$(hp_starts)" == "ua@ha ub@hb uc@hc ua@ha " ]] || fail "starts: $(hp_starts)"
    [[ "$hl_out" == *"home-launch: started on a" ]] || fail "stdout: $hl_out"
    [[ "$hl_out" == *"serve: started"*$'\n'"home-launch: started on a" ]] || fail "order: $hl_out"
}

t_down_host_is_skipped_and_reported() {
    hp_three skip
    : >"$hl_dir/ans/ub@hb.down"
    local n
    for n in 1 2 3; do
        hp_run start "$n" "feat/$n-x"
        expect_rc 0
        [[ "$hl_err" == *"home-launch: skipped b: did not answer"* ]] || fail "stderr: $hl_err"
        [[ "$(grep -c 'skipped b' <<<"$hl_err")" == 1 ]] || fail "skipped lines: $hl_err"
    done
    [[ "$(hp_starts)" == "ua@ha uc@hc ua@ha " ]] || fail "starts: $(hp_starts)"
}

t_down_host_shows_ssh_last_line() {
    hp_three diag
    printf 'Warning: noise\nHost key verification failed.\n\n' >"$hl_dir/ans/ub@hb.down"
    hp_run start 1 feat/1-x
    expect_rc 0
    [[ "$hl_err" == *"home-launch: b: Host key verification failed."* ]] || fail "ssh line: $hl_err"
    [[ "$hl_err" != *"noise"* ]] || fail "more than the last line: $hl_err"
    [[ "$(grep -c 'skipped b: did not answer' <<<"$hl_err")" == 1 ]] || fail "skipped line: $hl_err"
    [[ "$(hp_starts)" == "ua@ha " ]] || fail "starts: $(hp_starts)"
    hp_run start 2 feat/2-x
    [[ "$(hp_starts)" == "ua@ha uc@hc " ]] || fail "next healthy host: $(hp_starts)"
}

t_skipped_host_does_not_move_the_cursor_past_the_used_one() {
    hp_three cur
    echo a >"$hl_dir/state"
    : >"$hl_dir/ans/ub@hb.down"
    hp_run start 1 feat/1-x
    expect_rc 0
    [[ "$(cat "$hl_dir/state")" == c ]] || fail "cursor: $(cat "$hl_dir/state")"
    rm "$hl_dir/ans/ub@hb.down"
    : >"$hl_dir/ans/uc@hc.down"
    hp_run start 2 feat/2-x
    expect_rc 0
    [[ "$(cat "$hl_dir/state")" == a ]] || fail "cursor after c down: $(cat "$hl_dir/state")"
}

t_all_down_exits_3_and_starts_nothing() {
    hp_three alld
    : >"$hl_dir/ans/ua@ha.down"
    : >"$hl_dir/ans/ub@hb.down"
    : >"$hl_dir/ans/uc@hc.down"
    hp_run start 1 feat/1-x
    expect_rc 3
    [[ "$hl_err" == *"home-launch: no host answered"* ]] || fail "stderr: $hl_err"
    [[ -z "$(hp_starts)" ]] || fail "a start was sent"
    [[ ! -e "$hl_dir/state" ]] || fail "the cursor was written"
}

t_held_elsewhere_refuses_before_any_start() {
    hp_three held
    hp_answer ub@hb status "serve: codeo-7 stopped"
    hp_run start 7 feat/7-x
    expect_rc 1
    [[ "$hl_err" == *"home-launch: refused: #7 is already on b (codeo-7 stopped)"* ]] || fail "stderr: $hl_err"
    if grep -q ' start ' "$hl_dir/calls"; then fail "a start was sent: $(cat "$hl_dir/calls")"; fi
    hp_answer ub@hb status "serve: codeo-7 running lock not taken"
    hp_run start 7 feat/7-x
    expect_rc 1
    [[ "$hl_err" == *"#7 is already on b (codeo-7 running)"* ]] || fail "running: $hl_err"
    hp_answer ub@hb status "serve: surprise"
    hp_run start 7 feat/7-x
    expect_rc 1
    [[ "$hl_err" == *"serve: surprise"* ]] || fail "odd answer not printed: $hl_err"
    if grep -q ' start ' "$hl_dir/calls"; then fail "a start was sent after an odd answer"; fi
}

t_start_failure_is_not_retried_on_the_next_host() {
    hp_three fail
    echo "serve: refused: no such branch on origin" >"$hl_dir/ans/ua@ha.start.err"
    : >"$hl_dir/ans/ua@ha.start"
    echo 2 >"$hl_dir/ans/ua@ha.start.rc"
    hp_run start 1 feat/1-x
    expect_rc 1
    [[ "$hl_err" == *"serve: refused: no such branch on origin"* ]] || fail "stderr: $hl_err"
    [[ "$(hp_starts)" == "ua@ha " ]] || fail "starts: $(hp_starts)"
    [[ "$(cat "$hl_dir/state")" == a ]] || fail "the cursor did not move past the failing host: $(cat "$hl_dir/state" 2>&1)"
    # The next start goes to the next host, so one failing host does not pin every start.
    hp_run start 2 feat/2-x
    expect_rc 0
    [[ "$(hp_starts)" == "ua@ha ub@hb " ]] || fail "next start: $(hp_starts)"
    [[ "$(cat "$hl_dir/state")" == b ]] || fail "cursor after the next start: $(cat "$hl_dir/state")"
}

t_docker_unavailable_host_is_skipped_and_reported() {
    hp_three dockerdown
    hp_answer ub@hb status "serve: codeo-N docker unavailable"
    local n
    for n in 1 2 3; do
        hp_run start "$n" "feat/$n-x"
        expect_rc 0
        [[ "$hl_err" == *"home-launch: skipped b: docker did not answer"* ]] || fail "stderr: $hl_err"
        [[ "$hl_err" != *"skipped b: did not answer"* ]] || fail "reported as a down host: $hl_err"
    done
    [[ "$(hp_starts)" == "ua@ha uc@hc ua@ha " ]] || fail "starts: $(hp_starts)"
}

t_all_docker_unavailable_exits_3_and_starts_nothing() {
    local h
    hp_three alldockerdown
    hp_answer ua@ha status "serve: codeo-N docker unavailable"
    hp_answer ub@hb status "serve: codeo-N docker unavailable"
    hp_answer uc@hc status "serve: codeo-N docker unavailable"
    hp_run start 1 feat/1-x
    expect_rc 3
    [[ "$hl_err" == *"home-launch: no host answered"* ]] || fail "stderr: $hl_err"
    # Every host is named first, so the line never reads as "all were down" when they were up with docker not answering.
    for h in a b c; do
        [[ "$hl_err" == *"home-launch: skipped $h: docker did not answer"* ]] || fail "no skipped line for $h: $hl_err"
    done
    [[ "$hl_err" == *"skipped c: docker did not answer"*"home-launch: no host answered"* ]] || fail "skipped lines after the verdict: $hl_err"
    [[ -z "$(hp_starts)" ]] || fail "a start was sent"
    [[ ! -e "$hl_dir/state" ]] || fail "the cursor was written"
    # One down and two docker-unavailable is the same: nobody can start it.
    : >"$hl_dir/ans/ua@ha.down"
    hp_run start 1 feat/1-x
    expect_rc 3
}

t_single_host_docker_unavailable_is_a_clear_refusal() {
    hl_setup singledocker
    echo "serve: codeo-tester-5 docker unavailable" >"$hl_dir/ssh_out"
    hl_run status 5
    expect_rc 1
    [[ "$hl_err" == *"home-launch: refused: codeo-tester-5 docker is unavailable on the host"* ]] || fail "stderr: $hl_err"
}

t_cursor_is_read_and_written_in_the_state_directory() {
    hp_three state
    hp_state="$hl_dir/st/pool"
    mkdir -p "$hl_dir/st"
    echo b >"$hp_state"
    hp_run start 1 feat/1-x
    expect_rc 0
    [[ "$(hp_starts)" == "uc@hc " ]] || fail "starts: $(hp_starts)"
    [[ "$(cat "$hp_state")" == c ]] || fail "cursor: $(cat "$hp_state")"
    echo nosuch >"$hp_state"
    : >"$hl_dir/calls"
    hp_run start 2 feat/2-x
    [[ "$(hp_starts)" == "ua@ha " ]] || fail "unknown name did not start at the first: $(hp_starts)"
    hp_state=""
}

t_unwritable_cursor_is_a_warning_not_a_failure() {
    hp_three nowrite
    hp_state="$hl_dir/no/such/dir/pool"
    hp_run start 1 feat/1-x
    expect_rc 0
    [[ "$hl_err" == *"home-launch: warning"* ]] || fail "no warning: $hl_err"
    [[ "$hl_out" == *"home-launch: started on a" ]] || fail "stdout: $hl_out"
    hp_state=""
}

t_no_pool_file_behaves_as_before() {
    hl_setup nopool
    echo "serve: started codeo-5" >"$hl_dir/ssh_out"
    hl_run start 5 feat/5-x
    expect_rc 0
    [[ "$hl_out" == "serve: started codeo-5"$'\n'"home-launch: started on host.docker.internal" ]] || fail "stdout: $hl_out"
    [[ "$(cat "$hl_dir/calls")" == *" -p 2222 -- eng@host.docker.internal start 5 feat/5-x --engine claude" ]] || fail "call: $(cat "$hl_dir/calls")"
    [[ "$(wc -l <"$hl_dir/calls" | tr -d ' ')" == 1 ]] || fail "more than one call"
}

t_status_and_ping_cover_every_host() {
    hp_three cover
    hp_answer ua@ha status "serve: codeo-5 missing"
    hp_answer ub@hb status "serve: codeo-5 running lock taken"
    : >"$hl_dir/ans/uc@hc.down"
    hp_run status 5
    expect_rc 0
    [[ "$hl_out" == "a: serve: codeo-5 missing"$'\n'"b: serve: codeo-5 running lock taken" ]] || fail "stdout: $hl_out"
    [[ "$hl_err" == *"c: did not answer"* ]] || fail "stderr: $hl_err"
    for h in ua@ha ub@hb uc@hc; do hp_answer "$h" ping "serve: ok"; done
    hp_run ping
    expect_rc 0
    [[ "$hl_out" == "a: serve: ok"$'\n'"b: serve: ok" ]] || fail "ping stdout: $hl_out"
    : >"$hl_dir/ans/ua@ha.down"
    : >"$hl_dir/ans/ub@hb.down"
    hp_run ping
    expect_rc 3
    hp_run status 5
    expect_rc 3
}

t_pool_fields_are_validated_on_read() {
    local bad field i=0
    for bad in "A ua ha 22|name" "a -x ha 22|user" "a u;x ha 22|user" "a ua -ha 22|address" "a ua h\$a 22|address" "a ua ha 0|port" "a ua ha 99999x|port" "a ua ha 022|port"; do
        i=$((i + 1))
        field=${bad##*|}
        hp_setup "val$i" "${bad%|*}"
        hp_run ping
        expect_rc 1
        [[ "$hl_err" == *"home-launch: refused: pool.conf has an invalid $field"* ]] || fail "'$bad' stderr: $hl_err"
        no_calls
    done
}

t_ssh_options_are_unchanged_per_host() {
    hp_setup opts2 "a ua ha 2201" "local eng host.docker.internal 2222"
    hp_answer ua@ha status "serve: codeo-5 missing"
    hp_answer eng@host.docker.internal status "serve: codeo-5 missing"
    hp_run status 5
    local pre="-F /dev/null -i $hl_dir/serve/id_ed25519 -o BatchMode=yes -o IdentitiesOnly=yes -o ConnectTimeout=3 -o ConnectionAttempts=1 -o StrictHostKeyChecking=yes -o UserKnownHostsFile=$hl_dir/serve/known_hosts -o ForwardAgent=no -o ClearAllForwardings=yes"
    local want got
    want=$(printf '%s\n%s\n' "$pre -p 2201 -- ua@ha status 5" "$pre -p 2222 -- eng@host.docker.internal status 5" | sort)
    got=$(sort "$hl_dir/calls")
    [[ "$got" == "$want" ]] || fail "calls: $got (want: $want)"
}

# hp_hang <user@host> <verb>: that host's verb never finishes (the stub sleeps 59 s).
hp_hang() { : >"$hl_dir/ans/$1.$2.hang"; }
# hp_timed <args...>: hp_run with CODEO_POOL_TIMEOUT=1; sets hp_secs (whole seconds the call took).
hp_timed() {
    local t0
    t0=$(date +%s)
    hl_rc=0
    env -i HOME="$hl_dir/home" PATH="$hl_dir/bin:$sleepbin:$mirror" CODEO_SERVE_DIR="$hl_dir/serve" CODEO_POOL_TIMEOUT="${hp_to-1}" \
        CODEO_POOL_STATE="$hl_dir/state" "$bash_abs" "$script" "$@" >"$hl_dir/out" 2>"$hl_dir/err" || hl_rc=$?
    hp_secs=$(($(date +%s) - t0))
    hl_out=$(cat "$hl_dir/out")
    hl_err=$(cat "$hl_dir/err")
}
# no_stragglers: none of the sleeps this run started (the stub's 59 s, the watchdog's 1 s) is left running. It counts
# the run's own sleeps, from the ledger the stub in $sleepbin keeps, not every sleep on the machine (#338).
no_stragglers() {
    local left
    left=$(sleep_ledger_left "$scratch/sleeps")
    [[ "$left" == 0 ]] || fail "$left sleep process(es) left behind"
}

t_a_hung_docker_host_is_abandoned_and_the_next_host_starts() {
    hp_setup hang "a ua ha 2201" "b ub hb 2202"
    local h
    for h in ua@ha ub@hb; do hp_answer "$h" status "serve: codeo-N missing"; hp_answer "$h" start "serve: started codeo-N"; done
    hp_hang ua@ha status
    hp_timed start 1 feat/1-x
    expect_rc 0
    [[ "$hl_err" == *"home-launch: skipped a: docker did not answer"* ]] || fail "stderr: $hl_err"
    [[ "$(hp_starts)" == "ub@hb " ]] || fail "starts: $(hp_starts)"
    ((hp_secs < 10)) || fail "took $hp_secs s"
    no_stragglers
}

t_every_host_hung_exits_3() {
    hp_setup allhang "a ua ha 2201" "b ub hb 2202"
    hp_hang ua@ha status
    hp_hang ub@hb status
    hp_timed start 1 feat/1-x
    expect_rc 3
    [[ "$hl_err" == *"skipped a: docker did not answer"* && "$hl_err" == *"skipped b: docker did not answer"* ]] || fail "stderr: $hl_err"
    [[ "$hl_err" == *"home-launch: no host answered"* ]] || fail "stderr: $hl_err"
    [[ -z "$(hp_starts)" ]] || fail "a start was sent"
    ((hp_secs < 10)) || fail "took $hp_secs s"
    no_stragglers
}

t_a_hung_host_in_ping_is_listed_not_waited_for() {
    hp_setup pinghang "a ua ha 2201" "b ub hb 2202"
    hp_answer ub@hb ping "serve: ok"
    hp_hang ua@ha ping
    hp_timed ping
    expect_rc 0
    [[ "$hl_out" == *"a: serve: docker did not answer"*"b: serve: ok"* ]] || fail "stdout: $hl_out"
    ((hp_secs < 10)) || fail "took $hp_secs s"
    no_stragglers
}

t_a_refusing_host_is_skipped_not_fatal() {
    hp_setup refuse "a ua ha 2201" "b ub hb 2202"
    local h
    for h in ua@ha ub@hb; do hp_answer "$h" status "serve: codeo-N missing"; hp_answer "$h" start "serve: started codeo-N"; done
    hp_answer ua@ha status "serve: refused: bad path"
    hp_run start 1 feat/1-x
    expect_rc 0
    [[ "$hl_err" == *"home-launch: skipped a: refused: bad path"* ]] || fail "stderr: $hl_err"
    [[ "$(hp_starts)" == "ub@hb " ]] || fail "starts: $(hp_starts)"
    # status and ping still show the line as an answer
    hp_run status 1
    [[ "$hl_out" == *"a: serve: refused: bad path"* ]] || fail "status stdout: $hl_out"
}

t_only_refusing_hosts_exit_3() {
    hp_setup refuseall "a ua ha 2201" "b ub hb 2202"
    hp_answer ua@ha status "serve: refused: bad path"
    hp_answer ub@hb status "serve: refused"
    hp_run start 1 feat/1-x
    expect_rc 3
    [[ "$hl_err" == *"skipped a: refused: bad path"* && "$hl_err" == *"skipped b: refused"* ]] || fail "stderr: $hl_err"
    [[ "$hl_err" == *"home-launch: no host answered"* ]] || fail "stderr: $hl_err"
    [[ -z "$(hp_starts)" ]] || fail "a start was sent"
}

t_the_start_call_is_not_bounded() {
    hp_setup unbounded "a ua ha 2201"
    hp_answer ua@ha status "serve: codeo-N missing"
    hp_answer ua@ha start "serve: started codeo-N"
    echo 3 >"$hl_dir/ans/ua@ha.start.slow"
    hp_timed start 1 feat/1-x
    expect_rc 0
    [[ "$hl_out" == *"home-launch: started on a" ]] || fail "stdout: $hl_out"
    ((hp_secs >= 3)) || fail "the start did not take its 3 s ($hp_secs)"
}

t_a_bad_timeout_value_means_20() {
    local v
    for v in x 1x -3 0 ""; do
        hp_setup badto "a ua ha 2201"
        hp_answer ua@ha status "serve: codeo-N missing"
        echo 2 >"$hl_dir/ans/ua@ha.status.slow"
        hp_to=$v hp_timed start 1 feat/1-x
        # (a 2 s answer is inside 20 s but not inside the 1 s a bad value must not turn into)
        [[ "$hl_err" != *"docker did not answer"* ]] || fail "value '$v' was read as a short bound: $hl_err"
        [[ -n "$(hp_starts)" ]] || fail "value '$v': no start"
    done
}

# The watchdog is a fresh bash, not a fork of the script: a fork inherits the script's EXIT trap (rm -rf "$tmp") and ran it
# when bounded stopped the watchdog early (a host that answers at once), deleting the script's own temp directory.
t_bounded_never_runs_the_callers_exit_trap() {
    local d="$scratch/boundedtrap"
    mkdir -p "$d"
    {
        echo 'set -u'
        sed -n '/^bounded() {/,/^}/p;/^pool_timeout() {/,/^}/p' "$script"
        echo "trap 'echo ran >>\"$d/marker\"' EXIT"
        echo 'for i in $(seq 1 400); do bounded 5 true || exit 9; done'
        echo 'trap - EXIT'
    } >"$d/run.sh"
    : >"$d/marker"
    # A forked watchdog "( ... ) &" is what inherits the trap; it is a bash of its own (the race itself is a few in a thousand).
    ! sed -n '/^bounded() {/,/^}/p' "$script" | grep '^    ( *$' >/dev/null || fail "bounded forks a subshell watchdog"
    PATH="$sleepbin:$PATH" bash "$d/run.sh" >"$d/log" 2>&1 || fail "the loop failed: $(tail -5 "$d/log")"
    [[ ! -s "$d/marker" ]] || fail "the caller's EXIT trap ran in the watchdog $(wc -l <"$d/marker") time(s)"
    sleep 1
    no_stragglers
}

# A sleep this file did not start (another test file's, running in parallel) is not a straggler of this file (#338).
t_the_straggler_check_ignores_sleeps_it_did_not_start() {
    : >"$scratch/sleeps"
    sleep 59 &
    local d=$!
    decoy_pid=$d
    hp_setup decoy "a ua ha 2201" "b ub hb 2202"
    local h
    for h in ua@ha ub@hb; do hp_answer "$h" status "serve: codeo-N missing"; hp_answer "$h" start "serve: started codeo-N"; done
    hp_hang ua@ha status
    hp_timed start 1 feat/1-x
    expect_rc 0
    [[ -s "$scratch/sleeps" ]] || fail "the run's sleeps never went through the stub"
    no_stragglers
    kill "$d"
    wait "$d" 2>/dev/null || true
}

t_caller_launch_leaves_start_to_the_caller() {
    hp_three callerl
    hl_launch=caller hp_run start 5 feat/5-x
    expect_rc 3
    [[ "$hl_err" == "home-launch: left to the caller" ]] || fail "stderr: $hl_err"
    [[ -z "$hl_out" ]] || fail "stdout: $hl_out"
    no_calls
    hl_setup callers
    hl_launch=caller hl_run start 5 feat/5-x
    expect_rc 3
    [[ "$hl_err" == "home-launch: left to the caller" ]] || fail "single-host stderr: $hl_err"
    no_calls
}

t_caller_launch_does_not_touch_status_or_ping() {
    hp_three callersp
    hp_answer ua@ha status "serve: codeo-5 running"
    hl_launch=caller hp_run status 5
    expect_rc 0
    [[ "$hl_out" == *"a: serve: codeo-5 running"* ]] || fail "status: $hl_out"
    hp_answer ua@ha ping "serve: ok"
    hl_launch=caller hp_run ping
    expect_rc 0
    [[ "$hl_out" == *"a: serve: ok"* ]] || fail "ping: $hl_out"
    hl_setup callersp1
    echo "serve: codeo-5 missing" >"$hl_dir/ssh_out"
    hl_launch=caller hl_run status 5
    expect_rc 0
    [[ "$hl_out" == *"serve: codeo-5 missing"* ]] || fail "single status: $hl_out"
}

t_other_launch_values_change_nothing() {
    local v
    for v in x "" ; do
        hl_setup "otherl-${v:-unset}"
        echo "serve: started codeo-5" >"$hl_dir/ssh_out"
        hl_launch=$v hl_run start 5 feat/5-x
        expect_rc 0
        [[ -s "$hl_dir/calls" ]] || fail "'$v': start did not reach ssh"
    done
    hp_three otherp
    hl_launch=x hp_run start 5 feat/5-x
    expect_rc 0
    [[ "$(hp_starts)" == "ua@ha " ]] || fail "pool starts: $(hp_starts)"
}

t_caller_launch_still_validates_words() {
    hl_setup callerv
    hl_launch=caller hl_run start 0 b
    expect_rc 1
    [[ "$hl_err" == "home-launch: refused: "* ]] || fail "stderr: $hl_err"
    hl_launch=caller hl_run start 5 "a..b"
    expect_rc 1
    no_calls
}

t_single_host_start_names_the_host() {
    hl_setup namehost
    printf 'user=eng\nhost=build1\nport=2222\n' >"$hl_dir/serve/client.conf"
    printf 'building\nserve: started codeo-5\n' >"$hl_dir/ssh_out"
    hl_run start 5 feat/5-x
    expect_rc 0
    [[ "$hl_out" == *"serve: started codeo-5"$'\n'"home-launch: started on build1" ]] || fail "stdout: $hl_out"
    hl_setup namehost2
    echo "serve: codeo-5 missing" >"$hl_dir/ssh_out"
    hl_run status 5
    [[ "$hl_out" != *"started on"* ]] || fail "status named a host: $hl_out"
}

t_start_forwards_engine_from_flag_env_and_antigravity() {
    hl_setup eng_flag
    echo "serve: started codeo-5" >"$hl_dir/ssh_out"
    hl_run start 5 feat/5-x --engine agy
    expect_rc 0
    [[ "$(cat "$hl_dir/calls")" == *" start 5 feat/5-x --engine agy" ]] || fail "flag agy: $(cat "$hl_dir/calls")"

    : >"$hl_dir/calls"
    hl_rc=0
    env -i HOME="$hl_dir/home" PATH="$hl_dir/bin:$mirror" CODEO_SERVE_DIR="$hl_dir/serve" CODEO_HOST_MODE=agy \
        "$bash_abs" "$script" start 5 feat/5-x >"$hl_dir/out" 2>"$hl_dir/err" || hl_rc=$?
    expect_rc 0
    [[ "$(cat "$hl_dir/calls")" == *" start 5 feat/5-x --engine agy" ]] || fail "env agy: $(cat "$hl_dir/calls")"

    : >"$hl_dir/calls"
    hl_rc=0
    env -i HOME="$hl_dir/home" PATH="$hl_dir/bin:$mirror" CODEO_SERVE_DIR="$hl_dir/serve" ANTIGRAVITY_AGENT=1 \
        "$bash_abs" "$script" start 5 feat/5-x >"$hl_dir/out" 2>"$hl_dir/err" || hl_rc=$?
    expect_rc 0
    [[ "$(cat "$hl_dir/calls")" == *" start 5 feat/5-x --engine agy" ]] || fail "antigravity agy: $(cat "$hl_dir/calls")"

    : >"$hl_dir/calls"
    hl_rc=0
    env -i HOME="$hl_dir/home" PATH="$hl_dir/bin:$mirror" CODEO_SERVE_DIR="$hl_dir/serve" CODEO_HOST_MODE=claude ANTIGRAVITY_AGENT=1 \
        "$bash_abs" "$script" start 5 feat/5-x >"$hl_dir/out" 2>"$hl_dir/err" || hl_rc=$?
    expect_rc 0
    [[ "$(cat "$hl_dir/calls")" == *" start 5 feat/5-x --engine claude" ]] || fail "env claude over antigravity: $(cat "$hl_dir/calls")"

    : >"$hl_dir/calls"
    hl_run start 5 feat/5-x --engine gemini
    expect_rc 1
    [[ "$hl_err" == *"home-launch: refused: invalid engine 'gemini'"* ]] || fail "bad flag engine: $hl_err"
    no_calls

    hl_rc=0
    env -i HOME="$hl_dir/home" PATH="$hl_dir/bin:$mirror" CODEO_SERVE_DIR="$hl_dir/serve" CODEO_HOST_MODE=bogus \
        "$bash_abs" "$script" start 5 feat/5-x >"$hl_dir/out" 2>"$hl_dir/err" || hl_rc=$?
    hl_err=$(cat "$hl_dir/err")
    expect_rc 1
    [[ "$hl_err" == *"home-launch: refused: CODEO_HOST_MODE must be claude or agy"* ]] || fail "bad env engine: $hl_err"
    no_calls
}

t_start_forwards_verbose_from_flag_and_env() {
    hl_setup verb_single
    echo "serve: started codeo-5" >"$hl_dir/ssh_out"
    hl_run start 5 feat/5-x --verbose
    expect_rc 0
    [[ "$(cat "$hl_dir/calls")" == *" start 5 feat/5-x --engine claude --verbose" ]] || fail "flag verbose: $(cat "$hl_dir/calls")"

    : >"$hl_dir/calls"
    hl_rc=0
    env -i HOME="$hl_dir/home" PATH="$hl_dir/bin:$mirror" CODEO_SERVE_DIR="$hl_dir/serve" CODEO_VERBOSE=1 \
        "$bash_abs" "$script" start 5 feat/5-x >"$hl_dir/out" 2>"$hl_dir/err" || hl_rc=$?
    expect_rc 0
    [[ "$(cat "$hl_dir/calls")" == *" start 5 feat/5-x --engine claude --verbose" ]] || fail "env verbose: $(cat "$hl_dir/calls")"

    : >"$hl_dir/calls"
    hl_rc=0
    env -i HOME="$hl_dir/home" PATH="$hl_dir/bin:$mirror" CODEO_SERVE_DIR="$hl_dir/serve" CODEO_VERBOSE=0 \
        "$bash_abs" "$script" start 5 feat/5-x >"$hl_dir/out" 2>"$hl_dir/err" || hl_rc=$?
    expect_rc 0
    [[ "$(cat "$hl_dir/calls")" == *" start 5 feat/5-x --engine claude" ]] || fail "CODEO_VERBOSE=0 sent --verbose: $(cat "$hl_dir/calls")"

    hp_three verb_pool
    hp_run start 5 feat/5-x --engine agy --verbose
    expect_rc 0
    grep -q ' ua@ha start 5 feat/5-x --engine agy --verbose$' "$hl_dir/calls" || fail "pool call: $(cat "$hl_dir/calls")"
}

t_start_refuses_allow_privileged_and_rebuild() {
    hl_setup refuse_flags
    hl_run start 5 feat/5-x --allow-privileged --host worker1
    expect_rc 1
    [[ "$hl_err" == *"home-launch: refused: --allow-privileged cannot be sent through the host service to worker1"* ]] || fail "allow-priv err: $hl_err"
    no_calls

    hl_run start 5 feat/5-x --rebuild --host worker1
    expect_rc 1
    [[ "$hl_err" == *"home-launch: refused: --rebuild cannot be sent through the host service to worker1"* ]] || fail "rebuild err: $hl_err"
    no_calls
}

t_start_older_host_refusal_names_host() {
    hl_setup older_single
    printf 'user=eng\nhost=build1\nport=2222\n' >"$hl_dir/serve/client.conf"
    echo "serve: refused: usage: start <N> <branch> [<project>]" >"$hl_dir/ssh_err"
    echo 2 >"$hl_dir/ssh_rc"
    hl_run start 5 feat/5-x --engine agy
    expect_rc 1
    [[ "$hl_err" == *"home-launch: refused: build1 rejected the start flags (it may be running an older codeo; run codeo update on build1)"* ]] || fail "single older err: $hl_err"

    hp_three older_pool
    echo "serve: refused: usage: start <N> <branch> [<project>]" >"$hl_dir/ans/ua@ha.start.err"
    : >"$hl_dir/ans/ua@ha.start"
    echo 2 >"$hl_dir/ans/ua@ha.start.rc"
    hp_run start 5 feat/5-x --engine agy
    expect_rc 1
    [[ "$hl_err" == *"home-launch: refused: a rejected the start flags (it may be running an older codeo; run codeo update on a)"* ]] || fail "pool older err: $hl_err"
}

t_priority_load_aware_and_controller_fallback_spillover() {
    # Primary worker (i9) + secondary worker (spark) + fallback controller (local):
    # 1. With healthy workers, least-loaded primary worker wins over local even when local is listed first.
    hp_setup sched "local eng host.docker.internal 2222" "spark us hspark 2201 priority=10 max_containers=4 max_load=0.85" "i9 ui hi9 2202 priority=10 max_containers=4 max_load=0.85"
    local h
    for h in eng@host.docker.internal us@hspark ui@hi9; do
        hp_answer "$h" status "serve: codeo-N missing"
        hp_answer "$h" start "serve: started codeo-N"
    done
    hp_answer eng@host.docker.internal info $'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.10.0\ncores=8\nload1=0.10\nload_norm=0.01'
    hp_answer us@hspark info $'serve: info\ndocker=ok\nrunning=3\nstopped=0\nplatform=linux/arm64\ncodeo=1.10.0\ncores=16\nload1=9.60\nload_norm=0.60'
    hp_answer ui@hi9 info $'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.10.0\ncores=20\nload1=2.00\nload_norm=0.10'
    hp_run start 10 feat/10-x
    expect_rc 0
    [[ "$(hp_starts)" == "ui@hi9 " ]] || fail "expected least-loaded primary worker i9: $(hp_starts)"
    [[ "$hl_out" == *"home-launch: started on i9"* ]] || fail "stdout: $hl_out"

    # 2. When i9 is offline (dual-boot Windows) and spark is above max_containers, spill over to local with clear notice.
    : >"$hl_dir/calls"
    : >"$hl_dir/ans/ui@hi9.down"
    hp_answer us@hspark info $'serve: info\ndocker=ok\nrunning=4\nstopped=0\nplatform=linux/arm64\ncodeo=1.10.0\ncores=16\nload1=3.20\nload_norm=0.20'
    hp_run start 11 feat/11-x
    expect_rc 0
    [[ "$(hp_starts)" == "eng@host.docker.internal " ]] || fail "expected spillover to local: $(hp_starts)"
    [[ "$hl_err" == *"home-launch: spilling over to local (primary workers unavailable:"* ]] || fail "missing spillover notice: $hl_err"
    [[ "$hl_err" == *"spark 4/4 containers"* && "$hl_err" == *"i9 unreachable"* ]] || fail "missing threshold reason in spillover notice: $hl_err"

    # 3. Explicit --host local targets local directly without spillover notice even when primary worker is idle.
    rm -f "$hl_dir/ans/ui@hi9.down"
    : >"$hl_dir/calls"
    hp_run start 12 feat/12-x --host local
    expect_rc 0
    [[ "$(hp_starts)" == "eng@host.docker.internal " ]] || fail "expected --host local: $(hp_starts)"
    [[ "$hl_err" != *"spilling over to local"* ]] || fail "unexpected spillover notice on --host local: $hl_err"
}

cases=(
    t_priority_load_aware_and_controller_fallback_spillover
    t_start_forwards_engine_from_flag_env_and_antigravity
    t_start_forwards_verbose_from_flag_and_env
    t_start_refuses_allow_privileged_and_rebuild
    t_start_older_host_refusal_names_host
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
    t_rotates_across_three_hosts
    t_down_host_is_skipped_and_reported
    t_down_host_shows_ssh_last_line
    t_skipped_host_does_not_move_the_cursor_past_the_used_one
    t_all_down_exits_3_and_starts_nothing
    t_held_elsewhere_refuses_before_any_start
    t_start_failure_is_not_retried_on_the_next_host
    t_docker_unavailable_host_is_skipped_and_reported
    t_all_docker_unavailable_exits_3_and_starts_nothing
    t_single_host_docker_unavailable_is_a_clear_refusal
    t_cursor_is_read_and_written_in_the_state_directory
    t_unwritable_cursor_is_a_warning_not_a_failure
    t_no_pool_file_behaves_as_before
    t_status_and_ping_cover_every_host
    t_pool_fields_are_validated_on_read
    t_ssh_options_are_unchanged_per_host
    t_a_hung_docker_host_is_abandoned_and_the_next_host_starts
    t_every_host_hung_exits_3
    t_a_hung_host_in_ping_is_listed_not_waited_for
    t_a_refusing_host_is_skipped_not_fatal
    t_only_refusing_hosts_exit_3
    t_the_start_call_is_not_bounded
    t_a_bad_timeout_value_means_20
    t_bounded_never_runs_the_callers_exit_trap
    t_the_straggler_check_ignores_sleeps_it_did_not_start
    t_caller_launch_leaves_start_to_the_caller
    t_caller_launch_does_not_touch_status_or_ping
    t_other_launch_values_change_nothing
    t_caller_launch_still_validates_words
    t_single_host_start_names_the_host
)
for current in "${cases[@]}"; do
    "$current"
done
if ((failures > 0)); then exit 1; fi
echo "all cases passed"
