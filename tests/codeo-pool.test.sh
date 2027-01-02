#!/usr/bin/env bash
# Guards .devcontainer/codeo-pool.sh: `add` enrols a host (the public key derived inside a container from the volume,
# authorized over the engineer's own ssh login, the host key read from the answer), `remove` takes it back, `hosts`
# lists the pool and `sync` writes pool.conf and known_hosts to the volume on stdin only. Each case is a function named
# in the final cases=( ... ) array; add a case by writing a function and listing it. docker, ssh and ssh-keygen are
# stubs on PATH that log every call to calls and answer from files in $POOL_CTL.
#
#   bash tests/codeo-pool.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
pool="$repo/.devcontainer/codeo-pool.sh"
bash_abs=$(command -v bash)
export STUB_LOGIN=tester

failures=0
current=""

# fail <message>: record one failure against the running case.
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
mkdir -p "$scratch/bin" "$scratch/ctl"
# shellcheck source=fixtures/sleep-ledger.sh
source "$repo/tests/fixtures/sleep-ledger.sh"
sleep_ledger_install "$scratch/bin" "$scratch/sleeps" || {
    echo "FAIL codeo-pool.test.sh: cannot install the sleep ledger"
    exit 1
}
# gh answers `api user -q .login` from STUB_LOGIN (the caller's GitHub login).
printf '#!/bin/bash\n[[ -n "${STUB_LOGIN:-}" ]] || exit 1\necho "$STUB_LOGIN"\n' >"$scratch/bin/gh"
chmod +x "$scratch/bin/gh"
export POOL_CALLS="$scratch/calls" POOL_CTL="$scratch/ctl"
home="$scratch/home"
# vsuf: the volume suffix of that serve home (not the default): -<first 8 hex of its SHA-256>.
vsuf=-$(printf '%s' "$home" | sha256sum | cut -c1-8)

pubkey_blob=AAAAC3NzaC1lZDI1NTE5AAAAIPUBKEYBLOB
hostkey_blob=AAAAC3NzaC1lZDI1NTE5AAAAIHOSTKEYBLOB
# docker: image inspect succeeds; a run that reads the volume read-only (:/d:ro) runs ssh-keygen and prints $POOL_CTL/pub
# (rc from pub_rc); any other run keeps its stdin in run_stdin (rc from run_rc).
cat >"$scratch/bin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$POOL_CALLS"
case "$1" in
    image) exit 0 ;;
    inspect) cat "$POOL_CTL/label" 2>/dev/null || true; exit "$(cat "$POOL_CTL/inspect_rc" 2>/dev/null || echo 0)" ;;
    ps) cat "$POOL_CTL/ps_out" 2>/dev/null || true; exit "$(cat "$POOL_CTL/ps_rc" 2>/dev/null || echo 0)" ;;
    run)
        case "$*" in
            *":/d:ro"*)
                [[ ! -f "$POOL_CTL/pub_rc" ]] || exit "$(cat "$POOL_CTL/pub_rc")"
                cat "$POOL_CTL/pub"
                ;;
            *)
                cat >"$POOL_CTL/run_stdin"
                echo x >>"$POOL_CTL/runs"
                if [[ -f "$POOL_CTL/key_owner" ]]; then
                    # Run the writer's script for real against a scratch volume: /d is rewritten, ls answers the key's
                    # owner from key_owner and chown only logs its arguments.
                    mkdir -p "$POOL_CTL/shim" "$POOL_CTL/vol"
                    printf '#!/bin/bash\necho "-rw------- 1 $(cat "$POOL_CTL/key_owner") 0 Jan 1 00:00 x"\n' >"$POOL_CTL/shim/ls"
                    printf '#!/bin/bash\necho "chown $*" >>"$POOL_CTL/chown_log"\n' >"$POOL_CTL/shim/chown"
                    chmod +x "$POOL_CTL/shim/ls" "$POOL_CTL/shim/chown"
                    PATH="$POOL_CTL/shim:$PATH" bash -c "$(sed "s#/d\\([ /]\\)#$POOL_CTL/vol\\1#g; s#/d\$#$POOL_CTL/vol#" <<<"${*: -1}")" <"$POOL_CTL/run_stdin" || exit 1
                fi
                exit "$(cat "$POOL_CTL/run_rc" 2>/dev/null || echo 0)"
                ;;
        esac
        ;;
esac
STUB
# ssh: logs its arguments one per line; answers from ssh_out (rc from ssh_rc); a file ssh_fail_<verb> makes that verb fail.
cat >"$scratch/bin/ssh" <<'STUB'
#!/bin/bash
{
    printf 'ssh'
    for a in "$@"; do printf ' [%s]' "$a"; done
    echo
} >>"$POOL_CALLS"
case "$*" in
    *deauthorize*) [[ ! -f "$POOL_CTL/ssh_refuse_deauthorize" ]] || exit 1; [[ ! -f "$POOL_CTL/ssh_fail_deauthorize" ]] || exit 255 ;;
esac
case "$*" in
    *'serve env'*) [[ ! -f "$POOL_CTL/ssh_env_out" ]] || { cat "$POOL_CTL/ssh_env_out"; exit 0; } ;;
esac
h=""
for a in "$@"; do case "$a" in *@*) h=${a#*@} ;; esac; done
[[ -z "$h" || ! -f "$POOL_CTL/ssh_hang_$h" ]] || exec sleep 59 # (a hung docker; exec so killing the stub ends the sleep)
[[ -z "$h" || ! -f "$POOL_CTL/ssh_rc_$h" ]] || exit "$(cat "$POOL_CTL/ssh_rc_$h")"
if [[ -n "$h" && -f "$POOL_CTL/ssh_out_$h" ]]; then cat "$POOL_CTL/ssh_out_$h"; else cat "$POOL_CTL/ssh_out" 2>/dev/null || true; fi
exit "$(cat "$POOL_CTL/ssh_rc" 2>/dev/null || echo 0)"
STUB
cat >"$scratch/bin/ssh-keygen" <<'STUB'
#!/bin/bash
echo "ssh-keygen $*" >>"$POOL_CALLS"
exit 1
STUB
# tracker stub: logs its arguments; prints track_out, exits track_rc.
cat >"$scratch/track" <<'STUB'
#!/bin/bash
echo "track $*" >>"$POOL_CALLS"
cat "$POOL_CTL/track_out" 2>/dev/null || true
exit "$(cat "$POOL_CTL/track_rc" 2>/dev/null || echo 0)"
STUB
export CODEO_TRACK="$scratch/track"
chmod +x "$scratch/bin/docker" "$scratch/bin/ssh" "$scratch/bin/ssh-keygen" "$scratch/track"

# reset: a fresh serve home with a serve.conf, an answer that authorizes any name, and no calls.
reset() {
    rm -rf "$home" "$POOL_CTL"
    mkdir -p "$home" "$POOL_CTL"
    printf 'repo_url=x\nuser=eng\nport=22\nowner=tester\nname=local\nkind=installed\n' >"$home/serve.conf"
    printf 'host.docker.internal ssh-ed25519 LOCALHOSTKEY\n' >"$home/serve.known_hosts"
    printf 'ssh-ed25519 %s codeo-serve\n' "$pubkey_blob" >"$POOL_CTL/pub"
    answer linux b
    : >"$POOL_CALLS"
}

# answer <platform> <name> [<hostkey blob>]: what the stub ssh prints for authorize.
answer() {
    printf 'serve: platform %s\nserve: hostkey ssh-ed25519 %s\nserve: authorized %s\n' "$1" "${3:-$hostkey_blob}" "$2" >"$POOL_CTL/ssh_out"
}

# run_pool <args...>: run the script; sets rc, out and err.
run_pool() {
    rc=0
    CODEO_SERVE_HOME="$home" PATH="$scratch/bin:$PATH" "$bash_abs" "$pool" "$@" >"$scratch/out" 2>"$scratch/err" || rc=$?
    out=$(<"$scratch/out")
    err=$(<"$scratch/err")
}

# ssh_calls, docker_calls: the logged calls of that command.
ssh_calls() { grep '^ssh ' "$POOL_CALLS" || true; }
ssh_last() { ssh_calls | tail -n 1; }
docker_calls() { grep '^docker ' "$POOL_CALLS" || true; }

t_add_derives_the_public_key_from_the_volume_only() {
    reset
    run_pool add b eng@10.0.0.5
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    grep -qE 'docker run --rm -v codeo-serve-tester-9bba5c53'"$vsuf"':/d:ro --entrypoint cat ubuntu:26\.04@sha256:[0-9a-f]{64} /d/id_ed25519\.pub' "$POOL_CALLS" ||
        fail "no derivation from the volume via pinned utility image: $(docker_calls)"
    if grep -q '^ssh-keygen ' "$POOL_CALLS"; then fail "ssh-keygen ran on the host"; fi
}

t_add_runs_authorize_with_the_engineers_login() {
    reset
    run_pool add b eng@10.0.0.5
    local calls
    calls=$(ssh_calls)
    [[ "$calls" == *'[-o] [BatchMode=yes]'* ]] || fail "no BatchMode=yes: $calls"
    [[ "$calls" == *'[ConnectTimeout=10]'* ]] || fail "no ConnectTimeout: $calls"
    [[ "$calls" == *'[-o] [ForwardAgent=no]'* ]] || fail "no ForwardAgent=no: $calls"
    [[ "$calls" == *'[-o] [ClearAllForwardings=yes]'* ]] || fail "no ClearAllForwardings=yes: $calls"
    [[ "$calls" == *"[--] [eng@10.0.0.5] [bash -lc '"*"codeo serve authorize ssh-ed25519 $pubkey_blob b tester ;;"*'"${c:-codeo}"'" serve authorize ssh-ed25519 $pubkey_blob b tester ;;"* ]] ||
        fail "the remote command is not exactly the key words, the name and the login: $calls"
    [[ "$(grep -c '^ssh ' "$POOL_CALLS")" == 1 ]] || fail "more than one ssh call: $calls"
    [[ "$out" == "pool: added b (linux)" ]] || fail "out=$out"
}

t_add_refuses_a_login_that_cannot_be_sent() {
    local bad before
    for bad in 'a;b' '-ab' 'a$(x)'; do
        reset
        before=$(cat "$home/pool.conf" 2>&1 || true)
        STUB_LOGIN=$bad run_pool add b eng@10.0.0.5
        [[ "$rc" == 1 ]] || fail "login '$bad': rc=$rc err=$err"
        [[ "$err" == *"cannot be sent to a pool host"* ]] || fail "login '$bad': err=$err"
        [[ -z "$(ssh_calls)" ]] || fail "login '$bad': ssh ran: $(ssh_calls)"
        [[ "$(cat "$home/pool.conf" 2>&1 || true)" == "$before" ]] || fail "login '$bad': pool.conf changed"
    done
}

t_add_records_entry_and_host_key() {
    reset
    run_pool add b eng@10.0.0.5
    [[ "$(<"$home/pool.conf")" == "b eng 10.0.0.5 22" ]] || fail "pool.conf: $(cat "$home/pool.conf" 2>&1)"
    [[ "$(<"$home/pool.known_hosts")" == "10.0.0.5 ssh-ed25519 $hostkey_blob" ]] || fail "pool.known_hosts: $(cat "$home/pool.known_hosts" 2>&1)"
    local p
    for p in "$home/pool.conf" "$home/pool.known_hosts"; do
        [[ "$(ls -ld "$p" | awk '{print substr($1,1,10)}')" == "-rw-------" ]] || fail "$p mode not 0600: $(ls -ld "$p")"
    done
}

t_add_with_port_writes_bracketed_known_hosts_spec() {
    reset
    run_pool add b eng@host.example:2222
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(<"$home/pool.conf")" == "b eng host.example 2222" ]] || fail "pool.conf: $(cat "$home/pool.conf" 2>&1)"
    [[ "$(<"$home/pool.known_hosts")" == "[host.example]:2222 ssh-ed25519 $hostkey_blob" ]] || fail "pool.known_hosts: $(cat "$home/pool.known_hosts" 2>&1)"
    [[ "$(ssh_calls)" == *'[-p] [2222]'* ]] || fail "ssh was not given the port: $(ssh_calls)"
}

t_add_refuses_taken_name_local_and_bad_words() {
    reset
    run_pool add b eng@10.0.0.5
    : >"$POOL_CALLS"
    local a
    for a in 'b eng@10.0.0.6' 'local eng@10.0.0.6' 'B eng@10.0.0.6' '-x eng@10.0.0.6' 'c eng@-h' 'c -o@h' 'c eng@h:0' 'c eng@h:70000' 'c eng@h:22:x' 'c eng' 'c eng@' 'c e;g@h' 'c eng@h;x' 'c eng@h:80x'; do
        # shellcheck disable=SC2086
        run_pool add $a
        [[ "$rc" != 0 ]] || fail "add $a was accepted"
    done
    run_pool add c
    [[ "$rc" == 2 ]] || fail "add with one argument: rc=$rc"
    [[ -z "$(ssh_calls)" ]] || fail "ssh ran for a refused add: $(ssh_calls)"
    [[ "$(<"$home/pool.conf")" == "b eng 10.0.0.5 22" ]] || fail "pool.conf changed"
}

t_add_refuses_when_authorize_answers_otherwise() {
    reset
    local bad
    for bad in 'serve: platform linux\nserve: hostkey ssh-ed25519 AAAA\nserve: authorized other' \
        'serve: platform plan9\nserve: hostkey ssh-ed25519 AAAA\nserve: authorized b' \
        'serve: platform linux\nserve: authorized b' \
        'serve: platform linux\nserve: hostkey ssh-ed25519 A;A\nserve: authorized b' \
        'serve: platform linux\nserve: hostkey ssh-ed25519 AAAA' \
        'something else'; do
        printf "$bad\n" >"$POOL_CTL/ssh_out"
        run_pool add b eng@10.0.0.5
        [[ "$rc" == 1 ]] || fail "answer '$bad': rc=$rc"
        [[ ! -e "$home/pool.conf" ]] || fail "answer '$bad': an entry was written"
        [[ "$err" == *"codeo serve deauthorize ssh-ed25519 $pubkey_blob"* ]] || fail "answer '$bad': no manual deauthorize line: $err"
    done
}

t_an_upgraded_install_without_a_recorded_host_key_is_refused() {
    reset
    run_pool add b eng@10.0.0.5
    run_pool add c eng@10.0.0.6 # a pool of b and c, then the key file goes missing as on an install from before the pool
    rm -f "$home/serve.known_hosts"
    local conf_before
    conf_before=$(<"$home/pool.conf")
    : >"$POOL_CALLS"
    rm -f "$POOL_CTL/runs"
    local cmd
    for cmd in 'add d eng@10.0.0.7' 'sync' 'remove b'; do
        # shellcheck disable=SC2086
        run_pool $cmd
        [[ "$rc" == 1 ]] || fail "$cmd: rc=$rc"
        [[ "$err" == *"codeo serve install"* && "$(printf '%s\n' "$err" | wc -l | tr -d ' ')" == 1 ]] || fail "$cmd: not one line naming install: $err"
        [[ "$(<"$home/pool.conf")" == "$conf_before" ]] || fail "$cmd: pool.conf changed"
        [[ -z "$(ssh_calls)" && ! -e "$POOL_CTL/runs" ]] || fail "$cmd: ssh or the volume was touched: $(<"$POOL_CALLS")"
    done
}

t_add_failure_changes_nothing() {
    reset
    echo 255 >"$POOL_CTL/ssh_rc"
    run_pool add b eng@10.0.0.5
    [[ "$rc" == 1 ]] || fail "ssh failure: rc=$rc"
    [[ ! -e "$home/pool.conf" && ! -e "$home/pool.known_hosts" ]] || fail "a pool file was written"
    [[ ! -e "$POOL_CTL/runs" ]] || fail "the volume was written"
    reset
    echo 1 >"$POOL_CTL/pub_rc"
    run_pool add b eng@10.0.0.5
    [[ "$rc" == 1 ]] || fail "no key: rc=$rc"
    [[ -z "$(ssh_calls)" && ! -e "$home/pool.conf" ]] || fail "something ran without a key"
}

t_remove_deauthorizes_and_drops() {
    reset
    run_pool add b eng@10.0.0.5
    answer macos c
    run_pool add c eng@10.0.0.6
    : >"$POOL_CALLS"
    rm -f "$POOL_CTL/runs"
    run_pool remove b
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(ssh_calls)" == *"[--] [eng@10.0.0.5] [bash -lc '"*"codeo serve deauthorize ssh-ed25519 $pubkey_blob ;;"* ]] || fail "ssh: $(ssh_calls)"
    [[ "$(<"$home/pool.conf")" == "c eng 10.0.0.6 22" ]] || fail "pool.conf: $(cat "$home/pool.conf")"
    [[ "$(<"$home/pool.known_hosts")" == "10.0.0.6 ssh-ed25519 $hostkey_blob" ]] || fail "pool.known_hosts: $(cat "$home/pool.known_hosts")"
    [[ -e "$POOL_CTL/runs" ]] || fail "the volume was not synced"
    [[ "$out" == "pool: removed b" ]] || fail "out=$out"
    run_pool remove b
    [[ "$rc" == 1 ]] || fail "removing an unknown name: rc=$rc"
}

t_remove_drops_an_indented_entry() {
    reset
    run_pool add b eng@10.0.0.5
    answer macos c
    run_pool add c eng@10.0.0.6
    printf '  b eng 10.0.0.5 22\nc eng 10.0.0.6 22\n' >"$home/pool.conf"
    run_pool remove b
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(<"$home/pool.conf")" == "c eng 10.0.0.6 22" ]] || fail "pool.conf: $(cat "$home/pool.conf")"
}

t_remove_unreachable_host_warns_and_still_removes() {
    reset
    run_pool add b eng@10.0.0.5
    touch "$POOL_CTL/ssh_fail_deauthorize"
    run_pool remove b
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$err" == *"warning"* && "$err" == *"codeo serve deauthorize ssh-ed25519 $pubkey_blob"* ]] || fail "no warning with the manual line: $err"
    [[ ! -s "$home/pool.conf" ]] || fail "the entry is still there: $(cat "$home/pool.conf")"
}

t_remove_warns_that_the_host_did_not_take_the_removal() {
    reset
    run_pool add b eng@10.0.0.5
    touch "$POOL_CTL/ssh_fail_deauthorize"
    run_pool remove b
    [[ "$rc" == 0 && "$err" == *"did not take the removal (it did not answer, or refused it)"* ]] || fail "rc=$rc err=$err"
    reset
    run_pool add b eng@10.0.0.5
    touch "$POOL_CTL/ssh_refuse_deauthorize"
    run_pool remove b
    [[ "$rc" == 0 && "$err" == *"did not take the removal (it did not answer, or refused it)"* ]] || fail "refused: rc=$rc err=$err"
    [[ ! -s "$home/pool.conf" ]] || fail "the entry is still there after a refusal"
}

t_add_refuses_a_duplicate_address_and_port() {
    reset
    run_pool add b eng@10.0.0.5
    answer linux c
    run_pool add c eng@10.0.0.5
    [[ "$rc" == 1 && "$err" == *"pool: 10.0.0.5:22 is already in the pool as b"* ]] || fail "same address and port: rc=$rc err=$err"
    [[ "$(<"$home/pool.conf")" == "b eng 10.0.0.5 22" ]] || fail "pool.conf changed: $(<"$home/pool.conf")"
    answer linux d
    run_pool add d eng@10.0.0.5:2200
    [[ "$rc" == 0 ]] || fail "another port was refused: $err"
}

t_add_guards_a_missing_trailing_newline() {
    reset
    printf 'b eng 10.0.0.5 22' >"$home/pool.conf"
    printf '10.0.0.5 ssh-ed25519 %s' "$hostkey_blob" >"$home/pool.known_hosts"
    answer linux c
    run_pool add c eng@10.0.0.6
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(<"$home/pool.conf")" == $'b eng 10.0.0.5 22\nc eng 10.0.0.6 22' ]] || fail "pool.conf: $(<"$home/pool.conf")"
    [[ "$(wc -l <"$home/pool.known_hosts" | tr -d ' ')" == 2 ]] || fail "pool.known_hosts: $(<"$home/pool.known_hosts")"
}

t_add_refuses_wsl1() {
    reset
    answer wsl1 b
    run_pool add b eng@10.0.0.5
    [[ "$rc" == 1 && "$err" == *"WSL1"*"not supported"* ]] || fail "rc=$rc err=$err"
    [[ ! -e "$home/pool.conf" ]] || fail "an entry was written"
    [[ "$err" == *"codeo serve deauthorize ssh-ed25519 $pubkey_blob"* ]] || fail "no manual deauthorize line: $err"
}

t_an_authorize_only_machine_has_no_local_entry() {
    reset
    printf 'repo_url=x\nuser=eng\nport=22\nowner=tester\nname=box\n' >"$home/serve.conf"
    rm -f "$home/serve.known_hosts"
    printf 'b eng 10.0.0.5 22\n' >"$home/pool.conf"
    run_pool hosts
    [[ "$rc" == 1 && "$err" == "pool: this host is a worker (box): run codeo serve hosts on the controller" ]] || fail "legacy worker: rc=$rc err=$err"
    [[ -z "$out" ]] || fail "legacy worker printed: $out"
    printf 'kind=installed\n' >>"$home/serve.conf"
    run_pool hosts --plain
    [[ "$out" == $'local eng@host.docker.internal:22\nb eng@10.0.0.5:22' ]] || fail "installed: $out"
}

t_add_remove_and_hosts_refuse_on_a_worker() {
    reset
    printf 'repo_url=x\nuser=eng\nport=22\nowner=tester\nname=box\nrole=worker\n' >"$home/serve.conf"
    printf 'b eng 10.0.0.5 22\n' >"$home/pool.conf"
    printf 'k\n' >"$home/pool.known_hosts"
    cp "$home/serve.conf" "$scratch/conf.before"
    local verb
    for verb in add remove hosts; do
        case "$verb" in
            add) run_pool add c eng@10.0.0.6 ;;
            remove) run_pool remove b ;;
            hosts) run_pool hosts ;;
        esac
        [[ "$rc" == 1 && "$err" == "pool: this host is a worker (box): run codeo serve $verb on the controller" ]] || fail "$verb: rc=$rc err=$err"
    done
    [[ "$(<"$home/pool.conf")" == 'b eng 10.0.0.5 22' && "$(<"$home/pool.known_hosts")" == k ]] || fail "pool files changed"
    cmp -s "$home/serve.conf" "$scratch/conf.before" || fail "serve.conf changed"
    [[ ! -s "$POOL_CALLS" ]] || fail "calls made: $(<"$POOL_CALLS")"
    printf 'repo_url=x\nuser=eng\nport=22\nowner=tester\nrole=worker\n' >"$home/serve.conf"
    run_pool hosts
    [[ "$err" == "pool: this host is a worker (unnamed): run codeo serve hosts on the controller" ]] || fail "unnamed: $err"
}

t_add_and_remove_refuse_on_an_unconfigured_host() {
    reset
    rm -f "$home/serve.conf" "$home/serve.known_hosts"
    printf 'b eng 10.0.0.5 22\n' >"$home/pool.conf"
    run_pool add c eng@10.0.0.6
    [[ "$rc" == 1 && "$err" == "pool: this host is not a controller: run codeo serve install here first" ]] || fail "add: rc=$rc err=$err"
    run_pool remove b
    [[ "$rc" == 1 && "$err" == "pool: this host is not a controller: run codeo serve install here first" ]] || fail "remove: rc=$rc err=$err"
    [[ "$(<"$home/pool.conf")" == 'b eng 10.0.0.5 22' ]] || fail "pool.conf changed"
    [[ ! -s "$POOL_CALLS" ]] || fail "calls made: $(<"$POOL_CALLS")"
}

t_hosts_on_an_unconfigured_host_lists_the_pool_only() {
    reset
    rm -f "$home/serve.conf" "$home/serve.known_hosts"
    printf 'b eng 10.0.0.5 22\n' >"$home/pool.conf"
    run_pool hosts --plain
    [[ "$rc" == 0 && "$out" == "b eng@10.0.0.5:22" ]] || fail "rc=$rc out=$out err=$err"
}

t_an_install_from_before_kind_keeps_its_local_line() {
    reset
    printf 'repo_url=x\nuser=eng\nport=22\nowner=tester\nname=local\n' >"$home/serve.conf"
    run_pool add b eng@10.0.0.5
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    run_pool hosts --plain
    [[ "$out" == $'local eng@host.docker.internal:22\nb eng@10.0.0.5:22' ]] || fail "hosts: $out"
}

t_add_compares_the_address_without_case() {
    reset
    run_pool add b eng@host.example
    answer linux c
    run_pool add c eng@Host.example
    [[ "$rc" == 1 && "$err" == *"is already in the pool as b"* ]] || fail "rc=$rc err=$err"
}

t_a_lone_install_writes_no_pool_conf() {
    reset
    run_pool sync
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(<"$POOL_CTL/run_stdin")" == $'0\nhost.docker.internal ssh-ed25519 LOCALHOSTKEY' ]] || fail "stdin: $(<"$POOL_CTL/run_stdin")"
    # The writer removes the file when it has no lines: an empty pool.conf on the volume would send home-launch.sh down the pool path and end it with "no host service configured".
    grep -qF 'rm -f /d/pool.conf' "$POOL_CALLS" || fail "the writer does not remove a stale pool.conf"
    run_pool hosts --plain
    [[ "$out" == "local eng@host.docker.internal:22" ]] || fail "hosts: $out"
}

t_add_after_install_writes_the_local_line() {
    reset
    run_pool add b eng@10.0.0.5
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(<"$POOL_CTL/run_stdin")" == $'2\nlocal eng host.docker.internal 22\nb eng 10.0.0.5 22\n'* ]] || fail "stdin: $(<"$POOL_CTL/run_stdin")"
}

t_hosts_lists_local_and_pool() {
    reset
    run_pool add b eng@10.0.0.5
    answer linux c
    run_pool add c eng@h.example:2200
    run_pool hosts --plain
    [[ "$out" == $'local eng@host.docker.internal:22\nb eng@10.0.0.5:22\nc eng@h.example:2200' ]] || fail "out=$out"
    rm -f "$home/serve.conf"
    run_pool hosts --plain
    [[ "$out" == $'b eng@10.0.0.5:22\nc eng@h.example:2200' ]] || fail "without serve.conf: out=$out"
}

t_sync_sends_pool_and_known_hosts_on_stdin_only() {
    reset
    run_pool add b eng@10.0.0.5
    : >"$POOL_CALLS"
    run_pool sync
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    local stdin d
    stdin=$(<"$POOL_CTL/run_stdin")
    [[ "$stdin" == $'2\nlocal eng host.docker.internal 22\nb eng 10.0.0.5 22\nhost.docker.internal ssh-ed25519 LOCALHOSTKEY\n10.0.0.5 ssh-ed25519 '"$hostkey_blob" ]] || fail "stdin: $stdin"
    d=$(docker_calls)
    [[ "$d" == *'run --rm -i -u 0 -v codeo-serve-tester-9bba5c53'"$vsuf"':/d --entrypoint bash ubuntu:26.04@sha256:'*' -c '* ]] || fail "docker call: $d"
    [[ "$d" != *10.0.0.5* && "$d" != *LOCALHOSTKEY* && "$d" != *"$hostkey_blob"* && "$d" != *eng* ]] || fail "data in a docker argument: $d"
    grep -qF 'chown "$u:$u"' "$POOL_CALLS" || fail "no chown in the script"
    # Run twice: the same stdin, and without serve.conf there is no local entry.
    rm -f "$home/serve.conf" "$home/serve.known_hosts"
    run_pool sync
    [[ "$(<"$POOL_CTL/run_stdin")" == $'1\nb eng 10.0.0.5 22\n10.0.0.5 ssh-ed25519 '"$hostkey_blob" ]] || fail "stdin without local: $(cat "$POOL_CTL/run_stdin")"
}

# The sync keeps the key's owner (the image user's id install chose) instead of resetting it to 1000.
t_sync_chowns_to_the_keys_owner() {
    reset
    run_pool add b eng@10.0.0.5
    echo 1234 >"$POOL_CTL/key_owner"
    rm -f "$POOL_CTL/chown_log"
    run_pool sync
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(<"$POOL_CTL/chown_log")" == "chown 1234:1234 $POOL_CTL/vol $POOL_CTL/vol/pool.conf $POOL_CTL/vol/known_hosts" ]] || fail "owner 1234: $(cat "$POOL_CTL/chown_log" 2>&1)"
    echo x >"$POOL_CTL/key_owner"
    rm -f "$POOL_CTL/chown_log"
    run_pool sync
    [[ "$(<"$POOL_CTL/chown_log")" == "chown 1000:1000 "* ]] || fail "owner x: $(cat "$POOL_CTL/chown_log" 2>&1)"
    rm -f "$POOL_CTL/key_owner"
}

t_pool_conf_with_bad_fields_is_refused_on_read() {
    reset
    local line
    for line in 'b eng 10.0.0.5' 'b eng 10.0.0.5 22 extra' 'B eng 10.0.0.5 22' 'local eng 10.0.0.5 22' 'b e;g 10.0.0.5 22' \
        'b eng -h 22' 'b eng a$b 22' 'b eng 10.0.0.5 0' 'b eng 10.0.0.5 022' 'b eng 10.0.0.5 99999x'; do
        printf '# a comment\n\n%s\n' "$line" >"$home/pool.conf"
        : >"$POOL_CALLS"
        rm -f "$POOL_CTL/runs"
        local verb
        for verb in hosts sync; do
            run_pool "$verb"
            [[ "$rc" == 1 ]] || fail "$verb accepted '$line': rc=$rc"
        done
        [[ ! -e "$POOL_CTL/runs" ]] || fail "'$line' reached the volume"
    done
    printf '# a comment\n\nb eng 10.0.0.5 22\nb eng 10.0.0.6 22\n' >"$home/pool.conf"
    run_pool hosts
    [[ "$rc" == 1 ]] || fail "a repeated name was accepted"
}

t_add_sync_failure_restores_the_pool_files() {
    reset
    answer linux a
    run_pool add a eng@10.0.0.4
    answer linux b
    cp "$home/pool.conf" "$scratch/conf.before"
    cp "$home/pool.known_hosts" "$scratch/known.before"
    echo 1 >"$POOL_CTL/run_rc"
    run_pool add b eng@10.0.0.5
    [[ "$rc" == 1 ]] || fail "rc=$rc"
    cmp -s "$home/pool.conf" "$scratch/conf.before" || fail "pool.conf changed: $(cat "$home/pool.conf")"
    cmp -s "$home/pool.known_hosts" "$scratch/known.before" || fail "pool.known_hosts changed"
    [[ "$err" == *"codeo serve deauthorize ssh-ed25519 $pubkey_blob"* ]] || fail "no manual deauthorize line: $err"
    rm -f "$POOL_CTL/run_rc"
    run_pool add b eng@10.0.0.5
    [[ "$rc" == 0 ]] || fail "a retry was refused: rc=$rc err=$err"
    # First add on an empty pool: the files are absent again after a failure.
    reset
    echo 1 >"$POOL_CTL/run_rc"
    run_pool add b eng@10.0.0.5
    [[ ! -e "$home/pool.conf" && ! -e "$home/pool.known_hosts" ]] || fail "files left after a failed first add"
}

t_remove_keeps_shared_host_key_and_authorization() {
    reset
    run_pool add b eng@10.0.0.5
    # add refuses a second name for one address and port, so a hand-edited pool.conf makes the shared entry.
    printf 'c eng 10.0.0.5 22\n' >>"$home/pool.conf"
    printf '10.0.0.5 ssh-ed25519 %s\n' "$hostkey_blob" >>"$home/pool.known_hosts"
    : >"$POOL_CALLS"
    run_pool remove b
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(ssh_calls)" != *deauthorize* ]] || fail "deauthorized a host another entry uses: $(ssh_calls)"
    [[ "$(grep -c '^10.0.0.5 ' "$home/pool.known_hosts")" == 2 ]] || fail "host key lines: $(cat "$home/pool.known_hosts")"
    run_pool remove c
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(ssh_calls)" == *deauthorize* ]] || fail "last remove did not deauthorize"
    [[ ! -s "$home/pool.known_hosts" ]] || fail "host key left: $(cat "$home/pool.known_hosts")"
}

# pool3: a pool of b, c and d (ports 22, 2222, 22), and no answer from any of them yet.
pool3() {
    reset
    printf 'b eng 10.0.0.2 22\nc eng 10.0.0.3 2222\nd eng 10.0.0.4 22\n' >"$home/pool.conf"
    : >"$POOL_CALLS"
    : >"$POOL_CTL/ssh_env_out" # a host that records no docker setting
}

t_holder_is_local_without_a_pool() {
    reset
    run_pool holder 5
    [[ "$rc" == 0 && "$out" == local ]] || fail "rc=$rc out=$out err=$err"
    [[ -z "$(ssh_calls)" && -z "$(docker_calls)" ]] || fail "asked something: $(cat "$POOL_CALLS")"
}

t_holder_is_local_when_this_docker_has_it() {
    pool3
    printf 'other\ncodeo-tester-9bba5c53-5\n' >"$POOL_CTL/ps_out"
    run_pool holder 5
    [[ "$rc" == 0 && "$out" == local ]] || fail "rc=$rc out=$out err=$err"
    [[ -z "$(ssh_calls)" ]] || fail "asked a host: $(ssh_calls)"
    printf 'codeo-6\n' >"$POOL_CTL/ps_out"
    printf 'tester\n' >"$POOL_CTL/label"
    run_pool holder 6
    rm -f "$POOL_CTL/label"
    [[ "$out" == local ]] || fail "legacy name: out=$out"
    printf 'codeo-tester-9bba5c53-55\n' >"$POOL_CTL/ps_out"
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    run_pool holder 5
    [[ "$rc" != 0 ]] || fail "codeo-tester-9bba5c53-55 matched #5"
}

t_local_has_counts_a_legacy_container_only_when_it_is_mine() {
    pool3
    printf 'codeo-6\n' >"$POOL_CTL/ps_out"
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    run_pool holder 6
    [[ "$rc" != 0 ]] || fail "an unlabelled legacy container was held: $out"
    printf 'TESTER\n' >"$POOL_CTL/label"
    run_pool holder 6
    [[ "$rc" == 0 && "$out" == local ]] || fail "own label: rc=$rc out=$out err=$err"
    printf 'someone-else\n' >"$POOL_CTL/label"
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    run_pool holder 6
    rm -f "$POOL_CTL/label"
    [[ "$rc" != 0 ]] || fail "another owner's legacy container was held: $out"
}

t_holder_names_the_container_for_the_github_login() {
    pool3
    printf 'other\ncodeo-bob-smith-365b77fb-5\n' >"$POOL_CTL/ps_out"
    STUB_LOGIN=Bob.Smith run_pool holder 5
    [[ "$rc" == 0 && "$out" == local ]] || fail "login name: rc=$rc out=$out err=$err"
    # CODEO_OWNER and serve.conf's owner do not name anyone
    printf 'owner=mallory\n' >"$home/serve.conf"
    printf 'codeo-mallory-5\n' >"$POOL_CTL/ps_out"
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    CODEO_OWNER=mallory STUB_LOGIN=Bob.Smith run_pool holder 5
    [[ "$rc" != 0 ]] || fail "a CODEO_OWNER or serve.conf owner container was found: $out"
    # a container named for the OS user does not count
    printf 'codeo-%s-5\n' "$(id -un)" >"$POOL_CTL/ps_out"
    STUB_LOGIN=Bob.Smith run_pool holder 5
    [[ "$rc" != 0 ]] || fail "a container named for the OS user was held: $out"
}

t_pool_without_a_login_refuses() {
    pool3
    printf 'codeo-tester-5\n' >"$POOL_CTL/ps_out"
    STUB_LOGIN= run_pool holder 5
    [[ "$rc" == 1 && "$err" == *"cannot tell who you are: gh could not answer. Sign in with gh auth login; on a macOS host reached over ssh the token must not sit in the locked login keychain (gh auth login --insecure-storage)"* ]] || fail "rc=$rc err=$err"
}

t_holder_from_the_tracking_comment_is_verified() {
    pool3
    echo c >"$POOL_CTL/track_out"
    echo 'serve: holds codeo-tester-5' >"$POOL_CTL/ssh_out"
    run_pool holder 5
    [[ "$rc" == 0 && "$out" == c ]] || fail "rc=$rc out=$out err=$err"
    [[ "$(grep -c '^ssh ' "$POOL_CALLS")" == 1 ]] || fail "more than the one confirming ssh: $(ssh_calls)"
    [[ "$(ssh_calls)" == *"[-p] [2222] [--] [eng@10.0.0.3] [bash -lc '"*"codeo serve holds 5 ;;"* ]] || fail "ssh: $(ssh_calls)"
    grep -qx 'track holder 5' "$POOL_CALLS" || fail "tracker not asked: $(cat "$POOL_CALLS")"
}

t_holder_believes_a_tracked_local_only_when_this_machine_lists_it() {
    pool3
    # A tracked local is believed only when this machine's docker says so; it did not, so the pool is asked.
    echo local >"$POOL_CTL/track_out"
    printf 'serve: holds codeo-tester-5\n' >"$POOL_CTL/ssh_out_10.0.0.3"
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    run_pool holder 5
    [[ "$rc" == 0 && "$out" == c ]] || fail "tracked local, not held here: rc=$rc out=$out err=$err"
    [[ -n "$(ssh_calls)" ]] || fail "the pool was not asked"
    rm -f "$POOL_CTL/ssh_out_10.0.0.3"
    echo codeo-tester-9bba5c53-5 >"$POOL_CTL/ps_out"
    : >"$POOL_CALLS"
    run_pool holder 5
    [[ "$rc" == 0 && "$out" == local && -z "$(ssh_calls)" ]] || fail "held here: rc=$rc out=$out"
    rm -f "$POOL_CTL/ps_out"
    printf 'x; rm -rf\n' >"$POOL_CTL/track_out"
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    run_pool holder 5
    [[ "$rc" != 0 && "$err" == *'no pool host holds #5'* ]] || fail "bad name: rc=$rc err=$err"
}

t_holder_falls_back_to_asking_every_host() {
    pool3
    printf 'track: not recorded\n' >"$POOL_CTL/track_out"
    echo 3 >"$POOL_CTL/track_rc"
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    echo 'serve: holds codeo-tester-5' >"$POOL_CTL/ssh_out_10.0.0.4"
    run_pool holder 5
    [[ "$rc" == 0 && "$out" == d ]] || fail "rc=$rc out=$out err=$err"
    [[ "$(grep -c '^ssh ' "$POOL_CALLS")" == 3 ]] || fail "not every host asked: $(ssh_calls)"
    # A tracker naming a host that does not hold it falls back too.
    pool3
    echo b >"$POOL_CTL/track_out"
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    echo 'serve: holds codeo-tester-5' >"$POOL_CTL/ssh_out_10.0.0.3"
    run_pool holder 5
    [[ "$rc" == 0 && "$out" == c ]] || fail "stale tracker: rc=$rc out=$out err=$err"
}

t_a_down_tracked_host_is_asked_once() {
    pool3
    echo b >"$POOL_CTL/track_out"
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    echo 255 >"$POOL_CTL/ssh_rc_10.0.0.2"
    run_pool holder 5
    [[ "$rc" == 5 ]] || fail "rc=$rc out=$out err=$err"
    [[ "$(grep -c '10\.0\.0\.2' "$POOL_CALLS")" == 1 ]] || fail "the tracked host was asked more than once: $(ssh_calls)"
    [[ "$(grep -c '^ssh ' "$POOL_CALLS")" == 3 ]] || fail "not every host asked once: $(ssh_calls)"
}

t_holder_names_down_hosts_when_none_holds() {
    pool3
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    echo 255 >"$POOL_CTL/ssh_rc_10.0.0.3"
    run_pool holder 5
    [[ "$rc" == 5 && -z "$out" ]] || fail "rc=$rc out=$out"
    [[ "$err" == *'codeo: skipped c: did not answer'* ]] || fail "no skipped line: $err"
    [[ "$err" == *'no pool host holds #5'* && "$err" == *' c'* ]] || fail "down host not named: $err"
    pool3
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    run_pool holder 5
    [[ "$rc" == 3 && "$err" == *'pool: no pool host holds #5' && "$err" != *skipped* ]] || fail "all answered: rc=$rc err=$err"
}

t_holder_gives_up_on_a_hung_host_with_exit_5() {
    pool3
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    : >"$POOL_CTL/ssh_hang_10.0.0.3"
    local t0 left
    t0=$(date +%s)
    CODEO_POOL_TIMEOUT=1 run_pool holder 5
    [[ "$rc" == 5 && -z "$out" ]] || fail "rc=$rc out=$out err=$err"
    [[ "$err" == *'codeo: skipped c: docker did not answer'* ]] || fail "no skipped line: $err"
    [[ "$err" == *'; codeo shell|rm|done 5 --sandbox acts on a local sandbox' ]] || fail "message: $err"
    (($(date +%s) - t0 < 10)) || fail "took too long"
    left=$(sleep_ledger_left "$scratch/sleeps")
    [[ "$left" == 0 ]] || fail "$left sleep process(es) left behind"
}

# A sleep this file did not start (another test file's, running in parallel) is not a straggler of this file (#338).
t_holder_hung_host_check_ignores_sleeps_it_did_not_start() {
    : >"$scratch/sleeps"
    sleep 59 &
    local d=$!
    decoy_pid=$d
    pool3
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    : >"$POOL_CTL/ssh_hang_10.0.0.3"
    local left
    CODEO_POOL_TIMEOUT=1 run_pool holder 5
    [[ "$rc" == 5 ]] || fail "rc=$rc err=$err"
    [[ -s "$scratch/sleeps" ]] || fail "the run's sleeps never went through the stub"
    left=$(sleep_ledger_left "$scratch/sleeps")
    [[ "$left" == 0 ]] || fail "$left sleep process(es) left behind"
    kill "$d"
    wait "$d" 2>/dev/null || true
}

t_holder_bound_needs_no_pkill() {
    pool3
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    : >"$POOL_CTL/ssh_hang_10.0.0.3"
    local t0 mirror
    # shellcheck source=fixtures/path-without.sh
    source "$repo/tests/fixtures/path-without.sh"
    mirror=$(path_without "$scratch/nopkill" pkill pgrep)
    t0=$(date +%s)
    CODEO_POOL_TIMEOUT=1 PATH="$scratch/bin:$mirror" run_pool holder 5
    [[ "$rc" == 5 ]] || fail "rc=$rc err=$err"
    (($(date +%s) - t0 < 10)) || fail "took too long without pkill"
}

t_holder_refuses_when_two_hosts_hold_it() {
    pool3
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    echo 'serve: holds codeo-tester-5' >"$POOL_CTL/ssh_out_10.0.0.2"
    echo 'serve: holds codeo-tester-5' >"$POOL_CTL/ssh_out_10.0.0.4"
    run_pool holder 5
    [[ "$rc" == 1 && -z "$out" && "$err" == *'more than one pool host holds #5: b d'* ]] || fail "rc=$rc out=$out err=$err"
}

# A docker that is installed but does not answer is told apart from "no host holds it": exit 4 and its own line, after
# the hosts were asked; a host that holds it still wins.
t_holder_names_this_docker_when_it_did_not_answer() {
    pool3
    echo 1 >"$POOL_CTL/ps_rc"
    printf 'serve: none\n' >"$POOL_CTL/ssh_out"
    run_pool holder 5
    [[ "$rc" == 4 && -z "$out" && "$err" == *"pool: this machine's docker did not answer"* ]] || fail "rc=$rc out=$out err=$err"
    echo 'serve: holds codeo-tester-5' >"$POOL_CTL/ssh_out_10.0.0.2"
    run_pool holder 5
    [[ "$rc" == 0 && "$out" == b ]] || fail "a holding host lost to a docker error: rc=$rc out=$out err=$err"
}

t_run_builds_the_remote_command_from_fixed_words() {
    pool3
    run_pool run c shell 7
    [[ "$rc" == 0 ]] || fail "shell rc=$rc err=$err"
    [[ "$(ssh_last)" == "ssh [-t] [-o] [BatchMode=yes] [-o] [ConnectTimeout=10] [-o] [ForwardAgent=no] [-o] [ClearAllForwardings=yes] [-p] [2222] [--] [eng@10.0.0.3] [bash -lc '"*"codeo shell 7 --container ;;"* ]] ||
        fail "shell: $(ssh_calls)"
    : >"$POOL_CALLS"
    run_pool run b rm 7 --force
    [[ "$(ssh_last)" == "ssh [-o] [BatchMode=yes] [-o] [ConnectTimeout=10] [-o] [ForwardAgent=no] [-o] [ClearAllForwardings=yes] [--] [eng@10.0.0.2] [bash -lc '"*"codeo rm 7 --force --container ;;"* ]] ||
        fail "rm --force: $(ssh_calls)"
    : >"$POOL_CALLS"
    run_pool run b rm 7
    [[ "$(ssh_last)" == *"[bash -lc '"*"codeo rm 7 --container ;;"* ]] || fail "rm: $(ssh_calls)"
    [[ "$(ssh_last)" != *StrictHostKeyChecking* ]] || fail "weakened host key checking"
    echo 42 >"$POOL_CTL/ssh_rc"
    run_pool run b rm 7
    [[ "$rc" == 42 ]] || fail "ssh status not returned: $rc"
}

t_run_applies_the_hosts_docker_settings() {
    pool3
    printf 'path=/opt/orbstack/bin\ndocker_host=\ndocker_config=\n' >"$POOL_CTL/ssh_env_out"
    run_pool run b rm 5
    [[ "$rc" == 0 ]] || fail "rm rc=$rc err=$err"
    [[ "$(ssh_calls)" == *'codeo serve env ;;'* ]] || fail "env not asked: $(ssh_calls)"
    [[ "$(ssh_last)" == *'p=/opt/orbstack/bin;'*'codeo rm 5 --container ;;'* ]] || fail "rm: $(ssh_last)"
    [[ "$(ssh_last)" != *DOCKER_* ]] || fail "names another variable: $(ssh_last)"
    printf 'path=/a/bin:/b\ndocker_host=unix:///run/d.sock\ndocker_config=/cfg\n' >"$POOL_CTL/ssh_env_out"
    run_pool run b shell 5
    [[ "$(ssh_last)" == *'p=/a/bin:/b;'*'export DOCKER_HOST=unix:///run/d.sock; export DOCKER_CONFIG=/cfg; codeo shell 5 --container ;;'* ]] ||
        fail "shell: $(ssh_last)"
    local bad
    for bad in "path=/a'b" 'docker_host=a b' 'docker_config=$(id)'; do
        printf '%s\n' "$bad" >"$POOL_CTL/ssh_env_out"
        : >"$POOL_CALLS"
        run_pool run b rm 5
        [[ "$rc" != 0 && "$err" == *"pool: the host's docker setting is not valid"* ]] || fail "accepted '$bad': rc=$rc err=$err"
        [[ "$(ssh_calls)" != *'codeo rm'* ]] || fail "ran with '$bad': $(ssh_calls)"
    done
}

t_remote_run_ignores_banner_lines_in_serve_env() {
    pool3
    printf 'Welcome to host\nmotd: x=y\nnew_key=1\npath=/opt/orbstack/bin\ndocker_host=\n' >"$POOL_CTL/ssh_env_out"
    run_pool run b rm 5
    [[ "$rc" == 0 ]] || fail "rm rc=$rc err=$err"
    [[ "$(ssh_last)" == *'p=/opt/orbstack/bin;'*'codeo rm 5 --container ;;'* ]] || fail "rm: $(ssh_last)"
    run_pool run b shell 5
    [[ "$rc" == 0 ]] || fail "shell rc=$rc err=$err"
    [[ "$(ssh_last)" == *'p=/opt/orbstack/bin;'*'codeo shell 5 --container ;;'* ]] || fail "shell: $(ssh_last)"
}

t_run_rejects_other_verbs_and_flags() {
    pool3
    local args
    for args in "b ls 7" "b rm 7 --yes" "b shell 7 --force" "b rm x" "b rm 0" "b rm 7; id" "zz rm 7" "local rm 7" "B rm 7" "b rm 7 --force extra"; do
        # shellcheck disable=SC2086
        run_pool run $args
        [[ "$rc" != 0 ]] || fail "accepted: run $args"
    done
    [[ -z "$(ssh_calls)" ]] || fail "ssh ran for a refused call: $(ssh_calls)"
}

t_help_and_usage() {
    reset
    run_pool --help
    [[ "$rc" == 0 && "$out" == *SYNOPSIS* ]] || fail "help: rc=$rc"
    run_pool frob
    [[ "$rc" == 2 && "$err" == *'usage: codeo-pool.sh'* ]] || fail "usage: rc=$rc err=$err"
    run_pool hosts extra
    [[ "$rc" == 2 ]] || fail "extra argument: rc=$rc"
}

t_pool_list_queries_workers_and_handles_unreachable_and_hung() {
    pool3
    printf '1\t42\t#42\tcontainer\tcodeo-tester-42\tcodeo-tester-42\trunning\t2 hours\tclean\tfeat/42\n' >"$POOL_CTL/ssh_out_10.0.0.2"
    echo 255 >"$POOL_CTL/ssh_rc_10.0.0.3"
    : >"$POOL_CTL/ssh_hang_10.0.0.4"
    CODEO_POOL_TIMEOUT=1 run_pool list
    [[ "$rc" == 1 ]] || fail "rc=$rc out=$out err=$err"
    [[ "$out" == $'b\t1\t42\t#42\tcontainer\tcodeo-tester-42\tcodeo-tester-42\trunning\t2 hours\tclean\tfeat/42' ]] || fail "out=$out"
    [[ "$err" == *"codeo: skipped c: did not answer"* ]] || fail "missing down worker: $err"
    [[ "$err" == *"codeo: skipped d: docker did not answer"* ]] || fail "missing hung worker: $err"
    # F27: legacy worker (name=box1, no role=/kind=) with lingering serve.known_hosts is a worker, so hosts refuses.
    reset
    printf 'host.docker.internal ssh-ed25519 AAAAHOST\n' >"$scratch/home/serve.known_hosts"
    printf 'name=box1\nuser=dev\nport=22\n' >"$scratch/home/serve.conf"
    run_pool hosts
    [[ "$rc" == 1 && "$err" == *"this host is a worker (box1)"* ]] || fail "F27 hosts on worker: rc=$rc err=$err"
}

t_start_forwards_engine_rebuild_allow_privileged_and_verbose() {
    pool3
    : >"$POOL_CALLS"
    run_pool start --engine agy --rebuild --allow-privileged --verbose b 42 feat/42-flags
    [[ "$rc" == 0 ]] || fail "all flags: rc=$rc err=$err"
    [[ "$(ssh_last)" == *"[bash -lc '"*"codeo issue 42 feat/42-flags --container --yes --engine agy --rebuild --allow-privileged --verbose ;;"* ]] ||
        fail "all flags cmd: $(ssh_last)"

    : >"$POOL_CALLS"
    run_pool start --project backend --runtime worktree --engine claude --verbose b 7 feat/7-wt
    [[ "$rc" == 0 ]] || fail "worktree flags: rc=$rc err=$err"
    [[ "$(ssh_last)" == *"[bash -lc '"*"codeo --project backend issue 7 feat/7-wt --worktree --yes --engine claude --verbose ;;"* ]] ||
        fail "worktree flags cmd: $(ssh_last)"
}

t_start_rejects_bad_flags_and_worktree_container_only_flags() {
    pool3
    : >"$POOL_CALLS"
    local bad
    for bad in \
        "--engine gemini b 42 feat/42-x" \
        "--engine b 42 feat/42-x" \
        "--engine claude --engine agy b 42 feat/42-x" \
        "--rebuild --rebuild b 42 feat/42-x" \
        "--allow-privileged --allow-privileged b 42 feat/42-x" \
        "--verbose --verbose b 42 feat/42-x" \
        "--runtime worktree --rebuild b 42 feat/42-x" \
        "--runtime worktree --allow-privileged b 42 feat/42-x" \
        "--bogus b 42 feat/42-x"; do
        # shellcheck disable=SC2086
        run_pool start $bad
        [[ "$rc" == 2 ]] || fail "expected exit 2 for '$bad': rc=$rc err=$err"
    done
    [[ -z "$(ssh_calls)" ]] || fail "ssh ran on invalid start flags: $(ssh_calls)"
}

t_start_older_host_exit_2_fails_clearly_naming_host() {
    pool3
    echo 2 >"$POOL_CTL/ssh_rc_10.0.0.2"
    run_pool start --engine agy --rebuild b 42 feat/42-x
    [[ "$rc" == 1 ]] || fail "older host rc=$rc err=$err"
    [[ "$err" == *"pool: b rejected the start command (--engine, --rebuild)"* && "$err" == *"older codeo"* && "$err" == *"codeo update on b"* ]] ||
        fail "older host err: $err"
}

t_legacy_serve_volume_fallback_in_hosts_sync_and_add_and_refuses_foreign() {
    reset
    local ldir="$scratch/legacy-pool-case"
    local lbin="$ldir/bin" lssh="$ldir/ssh" lcalls="$ldir/calls"
    rm -rf "$ldir"
    mkdir -p "$lbin" "$lssh"
    local hvol="codeo-serve-tester-9bba5c53$vsuf"
    local lvol="codeo-serve-tester$vsuf"
    local my_pub="ssh-ed25519 $pubkey_blob"
    local other_pub="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOTHERPOOLKEY999"

    printf 'restrict,command="CODEO_SERVE_HOME=%s bash /opt/codeo-serve.sh request" %s codeo-serve\n' "$home" "$my_pub" >"$lssh/authorized_keys"
    chmod 600 "$lssh/authorized_keys"

    cat >"$lbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$LCALLS"
case "$1" in
    info) exit 0 ;;
    image) exit 0 ;;
    volume)
        case "$2" in
            inspect)
                vol="${*: -1}"
                if [[ "$*" == *"--format"* ]]; then
                    exit 0
                fi
                if [[ "$vol" == "$LVOL" ]]; then exit 0; fi
                exit 1
                ;;
        esac
        ;;
    run)
        case "$*" in
            *"--entrypoint cat"*"/d/id_ed25519.pub"*)
                if [[ "$*" == *"-v $LVOL:/d:ro"* ]]; then
                    cat "$LDIR/lvol_pub"
                    exit 0
                fi
                exit 1
                ;;
            *"-v $LVOL:/d:ro"*)
                cat >/dev/null
                printf 'local\tup\tok\t0\tlinux/amd64\t1.11.0\t0\t8\t0.10\t0.01\n'
                exit 0
                ;;
            *"-v $LVOL:/d "*)
                cat >/dev/null
                exit 0
                ;;
        esac
        cat >/dev/null
        exit 1
        ;;
esac
exit 0
STUB
    chmod +x "$lbin/docker"

    # 1. Verified legacy volume: hosts probes cleanly via $lvol.
    printf '%s\n' "$my_pub" >"$ldir/lvol_pub"
    : >"$lcalls"
    local lrc=0 lout="" lerr=""
    lout=$(LDIR="$ldir" LCALLS="$lcalls" HVOL="$hvol" LVOL="$lvol" \
        CODEO_SERVE_HOME="$home" CODEO_SSH_DIR="$lssh" CODEO_TRACK="$scratch/track" \
        PATH="$lbin:$scratch/bin:$PATH" "$bash_abs" "$pool" hosts 2>"$ldir/err") || lrc=$?
    lerr=$(<"$ldir/err")
    [[ "$lrc" == 0 && "$lerr" != *"is missing"* && "$lout" == *"local"* && "$lout" == *"up"* ]] ||
        fail "legacy hosts failed: rc=$lrc out=$lout err=$lerr"
    grep -qF -- "-v $lvol:/d:ro" "$lcalls" || fail "legacy hosts did not mount $lvol: $(<"$lcalls")"

    # 2. Verified legacy volume: sync writes to $lvol.
    : >"$lcalls"
    lrc=0
    lout=$(LDIR="$ldir" LCALLS="$lcalls" HVOL="$hvol" LVOL="$lvol" \
        CODEO_SERVE_HOME="$home" CODEO_SSH_DIR="$lssh" CODEO_TRACK="$scratch/track" \
        PATH="$lbin:$scratch/bin:$PATH" "$bash_abs" "$pool" sync 2>&1) || lrc=$?
    [[ "$lrc" == 0 ]] || fail "legacy sync failed: rc=$lrc out=$lout"
    grep -qF -- "-v $lvol:/d " "$lcalls" || fail "legacy sync did not write $lvol: $(<"$lcalls")"

    # 3. Verified legacy volume: add reads public key from $lvol and syncs $lvol.
    : >"$lcalls"
    lrc=0
    lout=$(LDIR="$ldir" LCALLS="$lcalls" HVOL="$hvol" LVOL="$lvol" \
        CODEO_SERVE_HOME="$home" CODEO_SSH_DIR="$lssh" CODEO_TRACK="$scratch/track" \
        PATH="$lbin:$scratch/bin:$PATH" "$bash_abs" "$pool" add b eng@10.0.0.9 2>&1) || lrc=$?
    [[ "$lrc" == 0 ]] || fail "legacy add failed: rc=$lrc out=$lout"
    grep -qF -- "-v $lvol:/d:ro --entrypoint cat" "$lcalls" || fail "legacy add did not read pubkey from $lvol: $(<"$lcalls")"
    grep -qF -- "-v $lvol:/d " "$lcalls" || fail "legacy add did not sync $lvol: $(<"$lcalls")"

    # 4. Foreign/colliding legacy volume (key mismatch): hosts refuses to adopt it.
    printf '%s\n' "$other_pub" >"$ldir/lvol_pub"
    : >"$lcalls"
    lrc=0
    lout=$(LDIR="$ldir" LCALLS="$lcalls" HVOL="$hvol" LVOL="$lvol" \
        CODEO_SERVE_HOME="$home" CODEO_SSH_DIR="$lssh" CODEO_TRACK="$scratch/track" \
        PATH="$lbin:$scratch/bin:$PATH" "$bash_abs" "$pool" hosts 2>"$ldir/err") || lrc=$?
    lerr=$(<"$ldir/err")
    [[ "$lerr" == *"pool: could not probe hosts: serve volume $hvol is missing"* ]] ||
        fail "foreign legacy hosts not refused: rc=$lrc err=$lerr out=$lout"
}

# real_worker_env <dir> <log_file>: build a bin dir with an ssh stub that executes the sent remote command in a real
# login shell (HOME=$dir/worker) and mirrors system tools without leaking any real host codeo.
real_worker_ssh_install() {
    local rdir=$1 rbin="$1/bin" whome="$1/worker" wsys worker_dirs
    worker_dirs=/opt/homebrew/bin:/usr/local/bin
    # shellcheck source=fixtures/system-mirror.sh
    source "$repo/tests/fixtures/system-mirror.sh"
    wsys="$rdir/wsys"; system_mirror "$wsys"
    ln -sf "$bash_abs" "$wsys/bash"
    mkdir -p "$rbin" "$whome/login" "$whome/.local/bin" "$rdir/empty1" "$rdir/empty2"
    printf 'PATH="%s/login:%s"\n' "$whome" "$wsys" >"$whome/.profile"
    cat >"$rbin/ssh" <<STUB
#!/usr/bin/env bash
args=("\$@")
cmd="\${args[\${#args[@]}-1]}"
cmd=\${cmd//"$worker_dirs"/"$rdir/empty1:$rdir/empty2"}
unset CODEO_HOME CODEO_SERVE_HOME
HOME="$whome" exec "$bash_abs" -c "\$cmd"
STUB
    chmod +x "$rbin/ssh"
}

# make_fake_worker_codeo <path> <tag> <log_file>: executable codeo script using #!/usr/bin/env bash that records
# "<tag>|<args>" and answers serve env / serve holds / list --pool-rows / open --print-path / authorize / deauthorize.
make_fake_worker_codeo() {
    local target=$1 tag=$2 logf=$3
    mkdir -p "$(dirname "$target")"
    cat >"$target" <<FAKE
#!/usr/bin/env bash
printf '%s|%s\n' "$tag" "\$*" >>"$logf"
case "\$*" in
    "serve env")
        [[ ! -f "$target.env" ]] || cat "$target.env"
        ;;
    "serve holds 5"*)
        echo "serve: holds codeo-tester-5 worktree"
        ;;
    "serve authorize "*)
        echo "serve: platform linux"
        echo "serve: hostkey ssh-ed25519 $hostkey_blob"
        echo "serve: authorized b"
        ;;
    "serve deauthorize "*)
        ;;
    "list --pool-rows"*)
        printf '1\t5\t#5\tcontainer\tcodeo-tester-5\tcodeo-tester-5\trunning\t1 hour\tclean\tfix/5\n'
        ;;
    "open 5 --worktree --print-path")
        echo "/tmp/wt/codeo-tester-5"
        ;;
    "issue "* | "shell "* | "rm "*)
        ;;
esac
FAKE
    chmod +x "$target"
}

t_pool_commands_find_codeo_in_install_dir_outside_login_path() {
    reset
    local rdir="$scratch/real-install-dir" logf="$scratch/real-install-dir/worker.log"
    rm -rf "$rdir"
    real_worker_ssh_install "$rdir"
    # Only codeo on the worker lives in ~/.local/bin (outside login PATH). A failing bash in login/ and a working
    # bash in ~/.local/bin/ prove codeo also runs with a new enough bash on macOS workers.
    printf '#!/bin/sh\necho OLD_BASH >&2; exit 2\n' >"$rdir/worker/login/bash"
    printf '#!/bin/sh\nexec "%s" "$@"\n' "$bash_abs" >"$rdir/worker/.local/bin/bash"
    chmod +x "$rdir/worker/login/bash" "$rdir/worker/.local/bin/bash"
    make_fake_worker_codeo "$rdir/worker/.local/bin/codeo" "local-bin" "$logf"
    printf 'b eng 10.0.0.2 22\n' >"$home/pool.conf"

    local prc=0 pout="" perr=""
    run_real_pool() {
        prc=0
        pout=$(CODEO_SERVE_HOME="$home" PATH="$rdir/bin:$scratch/bin:$PATH" "$bash_abs" "$pool" "$@" 2>"$rdir/err") || prc=$?
        perr=$(<"$rdir/err")
    }

    # list
    run_real_pool list
    [[ "$prc" == 0 && "$pout" == $'b\t1\t5\t#5\tcontainer\tcodeo-tester-5'* ]] || fail "list: rc=$prc out='$pout' err='$perr'"
    grep -qxF 'local-bin|list --pool-rows' "$logf" || fail "list did not run ~/.local/bin/codeo: $(cat "$logf")"

    # issue (start)
    run_real_pool start b 5 fix/5
    [[ "$prc" == 0 ]] || fail "start: rc=$prc out='$pout' err='$perr'"
    grep -qxF 'local-bin|issue 5 fix/5 --container --yes' "$logf" || fail "start did not run ~/.local/bin/codeo: $(cat "$logf")"

    # holder (used by shell, open, rm)
    run_real_pool holder --kind 5
    [[ "$prc" == 0 && "$pout" == "b worktree" ]] || fail "holder: rc=$prc out='$pout' err='$perr'"
    grep -qxF 'local-bin|serve holds 5' "$logf" || fail "holder did not run ~/.local/bin/codeo: $(cat "$logf")"

    # shell
    run_real_pool run b shell 5
    [[ "$prc" == 0 ]] || fail "shell: rc=$prc out='$pout' err='$perr'"
    grep -qxF 'local-bin|shell 5 --container' "$logf" || fail "shell did not run ~/.local/bin/codeo: $(cat "$logf")"

    # open (open-path)
    run_real_pool run --runtime worktree b open-path 5
    [[ "$prc" == 0 && "$pout" == $'eng@10.0.0.2\t22\t/tmp/wt/codeo-tester-5' ]] || fail "open-path: rc=$prc out='$pout' err='$perr'"
    grep -qxF 'local-bin|open 5 --worktree --print-path' "$logf" || fail "open-path did not run ~/.local/bin/codeo: $(cat "$logf")"

    # rm
    run_real_pool run b rm 5
    [[ "$prc" == 0 ]] || fail "rm: rc=$prc out='$pout' err='$perr'"
    grep -qxF 'local-bin|rm 5 --container' "$logf" || fail "rm did not run ~/.local/bin/codeo: $(cat "$logf")"

    # remove + add (authorize / deauthorize)
    run_real_pool remove b
    [[ "$prc" == 0 ]] || fail "remove: rc=$prc out='$pout' err='$perr'"
    grep -q '^local-bin|serve deauthorize ' "$logf" || fail "remove did not run ~/.local/bin/codeo: $(cat "$logf")"
    run_real_pool add b eng@10.0.0.2
    [[ "$prc" == 0 ]] || fail "add: rc=$prc out='$pout' err='$perr'"
    grep -q '^local-bin|serve authorize ' "$logf" || fail "add did not run ~/.local/bin/codeo: $(cat "$logf")"
}

t_pool_commands_follow_serve_conf_path_then_login_path_then_install_dirs() {
    local prc=0 pout="" perr=""

    # 1. Worker whose ONLY codeo is in serve.conf path= works for holder, list, start, shell, open-path, rm.
    reset
    local rdir="$scratch/real-path-only" logf="$scratch/real-path-only/worker.log"
    rm -rf "$rdir"
    real_worker_ssh_install "$rdir"
    mkdir -p "$rdir/worker/.local/share/codeo" "$rdir/worker/tools"
    printf 'role=worker\npath=%s/worker/tools\n' "$rdir" >"$rdir/worker/.local/share/codeo/serve.conf"
    make_fake_worker_codeo "$rdir/worker/tools/codeo" "path-dir" "$logf"
    printf 'path=%s/worker/tools\n' "$rdir" >"$rdir/worker/tools/codeo.env"
    printf 'b eng 10.0.0.2 22\n' >"$home/pool.conf"

    prc=0
    pout=$(CODEO_SERVE_HOME="$home" PATH="$rdir/bin:$scratch/bin:$PATH" "$bash_abs" "$pool" list 2>"$rdir/err") || prc=$?
    [[ "$prc" == 0 && "$pout" == $'b\t1\t5\t#5'* ]] || fail "path-only list: rc=$prc out='$pout' err='$(cat "$rdir/err")'"
    prc=0
    pout=$(CODEO_SERVE_HOME="$home" PATH="$rdir/bin:$scratch/bin:$PATH" "$bash_abs" "$pool" holder 5 2>"$rdir/err") || prc=$?
    [[ "$prc" == 0 && "$pout" == "b" ]] || fail "path-only holder: rc=$prc out='$pout' err='$(cat "$rdir/err")'"
    prc=0
    CODEO_SERVE_HOME="$home" PATH="$rdir/bin:$scratch/bin:$PATH" "$bash_abs" "$pool" run b rm 5 >"$rdir/out" 2>"$rdir/err" || prc=$?
    [[ "$prc" == 0 ]] || fail "path-only rm: rc=$prc err='$(cat "$rdir/err")'"
    grep -qxF 'path-dir|rm 5 --container' "$logf" || fail "path-only rm log: $(cat "$logf")"

    # 2. Precedence: serve.conf path= beats login PATH and ~/.local/bin.
    make_fake_worker_codeo "$rdir/worker/login/codeo" "login-dir" "$logf"
    make_fake_worker_codeo "$rdir/worker/.local/bin/codeo" "local-dir" "$logf"
    : >"$logf"
    prc=0
    CODEO_SERVE_HOME="$home" PATH="$rdir/bin:$scratch/bin:$PATH" "$bash_abs" "$pool" run b rm 5 >"$rdir/out" 2>"$rdir/err" || prc=$?
    [[ "$prc" == 0 ]] || fail "precedence path= rm: rc=$prc err='$(cat "$rdir/err")'"
    grep -qxF 'path-dir|rm 5 --container' "$logf" || fail "path= did not beat login PATH: $(cat "$logf")"
    ! grep -q '^login-dir|\|^local-dir|' "$logf" || fail "lower-priority install ran: $(cat "$logf")"

    # 3. Precedence without path=: login PATH beats ~/.local/bin.
    rm -f "$rdir/worker/.local/share/codeo/serve.conf"
    : >"$logf"
    prc=0
    CODEO_SERVE_HOME="$home" PATH="$rdir/bin:$scratch/bin:$PATH" "$bash_abs" "$pool" run b rm 5 >"$rdir/out" 2>"$rdir/err" || prc=$?
    [[ "$prc" == 0 ]] || fail "precedence login rm: rc=$prc err='$(cat "$rdir/err")'"
    grep -qxF 'login-dir|rm 5 --container' "$logf" || fail "login PATH did not beat ~/.local/bin: $(cat "$logf")"
    ! grep -q '^local-dir|' "$logf" || fail "~/.local/bin beat login PATH: $(cat "$logf")"

    # 4. Out-of-scope invariant: profile function or alias named codeo still wins for codeo-pool.sh.
    local kind
    for kind in function alias; do
        : >"$logf"
        cp "$rdir/worker/.profile" "$rdir/worker/.profile.bak"
        if [[ "$kind" == function ]]; then
            printf 'codeo() { printf "func|%%s\\n" "$*" >>"%s"; }\n' "$logf" >>"$rdir/worker/.profile"
        else
            printf 'shopt -s expand_aliases\nalias codeo="printf \\"alias|%%s\\\\n\\" >>\\"%s\\" --"\n' "$logf" >>"$rdir/worker/.profile"
        fi
        prc=0
        CODEO_SERVE_HOME="$home" PATH="$rdir/bin:$scratch/bin:$PATH" "$bash_abs" "$pool" run b rm 5 >"$rdir/out" 2>"$rdir/err" || prc=$?
        mv "$rdir/worker/.profile.bak" "$rdir/worker/.profile"
        [[ "$prc" == 0 ]] || fail "$kind rm: rc=$prc err='$(cat "$rdir/err")'"
        if [[ "$kind" == function ]]; then
            grep -qxF 'func|rm 5 --container' "$logf" || fail "function did not win: $(cat "$logf")"
        else
            grep -qF 'alias|' "$logf" || fail "alias did not win: $(cat "$logf")"
        fi
    done

    # 5. Missing codeo under set -e in .profile exits 127 cleanly.
    rm -f "$rdir/worker/login/codeo" "$rdir/worker/.local/bin/codeo" "$rdir/worker/tools/codeo"
    echo 'set -e' >>"$rdir/worker/.profile"
    prc=0
    CODEO_SERVE_HOME="$home" PATH="$rdir/bin:$scratch/bin:$PATH" "$bash_abs" "$pool" run b rm 5 >"$rdir/out" 2>"$rdir/err" || prc=$?
    [[ "$prc" == 127 ]] || fail "missing codeo under set -e: rc=$prc err='$(cat "$rdir/err")'"
}

cases=(
    t_pool_commands_find_codeo_in_install_dir_outside_login_path
    t_pool_commands_follow_serve_conf_path_then_login_path_then_install_dirs
    t_start_forwards_engine_rebuild_allow_privileged_and_verbose
    t_start_rejects_bad_flags_and_worktree_container_only_flags
    t_start_older_host_exit_2_fails_clearly_naming_host
    t_legacy_serve_volume_fallback_in_hosts_sync_and_add_and_refuses_foreign
    t_pool_list_queries_workers_and_handles_unreachable_and_hung
    t_an_install_from_before_kind_keeps_its_local_line
    t_add_compares_the_address_without_case
    t_add_refuses_a_duplicate_address_and_port
    t_add_guards_a_missing_trailing_newline
    t_add_refuses_wsl1
    t_an_authorize_only_machine_has_no_local_entry
    t_add_remove_and_hosts_refuse_on_a_worker
    t_add_and_remove_refuse_on_an_unconfigured_host
    t_hosts_on_an_unconfigured_host_lists_the_pool_only
    t_a_lone_install_writes_no_pool_conf
    t_add_after_install_writes_the_local_line
    t_local_has_counts_a_legacy_container_only_when_it_is_mine
    t_sync_chowns_to_the_keys_owner
    t_add_derives_the_public_key_from_the_volume_only
    t_add_runs_authorize_with_the_engineers_login
    t_add_refuses_a_login_that_cannot_be_sent
    t_add_records_entry_and_host_key
    t_add_with_port_writes_bracketed_known_hosts_spec
    t_add_refuses_taken_name_local_and_bad_words
    t_add_refuses_when_authorize_answers_otherwise
    t_an_upgraded_install_without_a_recorded_host_key_is_refused
    t_add_failure_changes_nothing
    t_remove_deauthorizes_and_drops
    t_remove_drops_an_indented_entry
    t_remove_unreachable_host_warns_and_still_removes
    t_remove_warns_that_the_host_did_not_take_the_removal
    t_hosts_lists_local_and_pool
    t_sync_sends_pool_and_known_hosts_on_stdin_only
    t_pool_conf_with_bad_fields_is_refused_on_read
    t_add_sync_failure_restores_the_pool_files
    t_remove_keeps_shared_host_key_and_authorization
    t_holder_is_local_without_a_pool
    t_holder_is_local_when_this_docker_has_it
    t_holder_names_the_container_for_the_github_login
    t_pool_without_a_login_refuses
    t_holder_from_the_tracking_comment_is_verified
    t_holder_believes_a_tracked_local_only_when_this_machine_lists_it
    t_holder_falls_back_to_asking_every_host
    t_a_down_tracked_host_is_asked_once
    t_holder_names_down_hosts_when_none_holds
    t_holder_gives_up_on_a_hung_host_with_exit_5
    t_holder_bound_needs_no_pkill
    t_holder_hung_host_check_ignores_sleeps_it_did_not_start
    t_holder_refuses_when_two_hosts_hold_it
    t_holder_names_this_docker_when_it_did_not_answer
    t_run_builds_the_remote_command_from_fixed_words
    t_run_applies_the_hosts_docker_settings
    t_remote_run_ignores_banner_lines_in_serve_env
    t_run_rejects_other_verbs_and_flags
    t_help_and_usage
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
