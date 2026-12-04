#!/usr/bin/env bash
# Guards the request grammar of the host service, .devcontainer/codeo-serve.sh: `request` reads
# SSH_ORIGINAL_COMMAND and accepts only `start <N> <branch>`, `status <N>` and `ping`; everything else
# is refused with one `serve: refused: <reason>` line on stderr and status 2, and runs no docker or git.
# Each case is a function named in the final cases=( ... ) array; add a case by writing a function and
# listing it. The script runs with PATH holding stub docker and git that log every call to calls.
#
#   bash tests/serve.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
serve="$repo/.devcontainer/codeo-serve.sh"
bash_abs=$(command -v bash)

failures=0
current=""

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

mkdir -p "$scratch/bin" "$scratch/home" "$scratch/ctl"
calls="$scratch/calls"
export SERVE_CALLS="$calls" SERVE_CTL="$scratch/ctl"
serve_home="$scratch/home"
# The stubs log every call and take their behaviour from files in $SERVE_CTL: state (what docker inspect
# prints; absent means no such container), lock (present means the lock file exists), lsremote_rc and
# catfile_rc (exit codes of git ls-remote and git cat-file), container_rc and container_out (the stub
# container script's exit code and output).
cat >"$scratch/bin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$SERVE_CALLS"
case "$1" in
    inspect)
        [[ -f "$SERVE_CTL/state" ]] || exit 1
        cat "$SERVE_CTL/state"
        ;;
    exec) [[ -f "$SERVE_CTL/lock" ]] ;;
esac
STUB
cat >"$scratch/bin/git" <<'STUB'
#!/bin/bash
echo "git $*" >>"$SERVE_CALLS"
for a in "$@"; do
    case "$a" in
        ls-remote) exit "$(cat "$SERVE_CTL/lsremote_rc" 2>/dev/null || echo 0)" ;;
        cat-file) exit "$(cat "$SERVE_CTL/catfile_rc" 2>/dev/null || echo 0)" ;;
    esac
done
STUB
cat >"$scratch/home/codeo-container.sh" <<'STUB'
#!/bin/bash
echo "codeo-container.sh $*" >>"$SERVE_CALLS"
if read -r _; then echo "stdin=data" >>"$SERVE_CALLS"; else echo "stdin=eof" >>"$SERVE_CALLS"; fi
cat "$SERVE_CTL/container_out" 2>/dev/null || true
exit "$(cat "$SERVE_CTL/container_rc" 2>/dev/null || echo 0)"
STUB
chmod +x "$scratch/bin/docker" "$scratch/bin/git" "$scratch/home/codeo-container.sh"
printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\n' "$scratch/home/codeo-container.sh" >"$scratch/home/serve.conf"

# req <command>: run `request` with SSH_ORIGINAL_COMMAND set to the command; sets rc, out and err.
req() {
    : >"$calls"
    rc=0
    SSH_ORIGINAL_COMMAND=$1 CODEO_SERVE_HOME="$serve_home" CODEO_SERVE_LOCK_TRIES=3 CODEO_SERVE_LOCK_SLEEP=0 \
        PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
    out=$(<"$scratch/out")
    err=$(<"$scratch/err")
}

# expect_refused <command>: the command is refused cleanly and runs nothing.
expect_refused() {
    req "$1"
    [[ "$rc" == 2 ]] || fail "'$1': exit $rc, want 2"
    [[ "$err" == "serve: refused: "* && "$err" != *$'\n'* ]] || fail "'$1': stderr is not one refusal line: $err"
    [[ -z "$out" ]] || fail "'$1': stdout not empty: $out"
    [[ ! -s "$calls" ]] || fail "'$1': ran a command: $(<"$calls")"
}

t_ping_answers_ok() {
    req "ping"
    [[ "$rc" == 0 && "$out" == "serve: ok" ]] || fail "ping: rc=$rc out=$out"
    [[ ! -s "$calls" ]] || fail "ping ran a command"
    req "  ping  "
    [[ "$rc" == 0 && "$out" == "serve: ok" ]] || fail "padded ping: rc=$rc out=$out"
    expect_refused "ping now"
}

t_start_rejects_bad_number() {
    local n
    for n in 0 007 -1 '1;id' ''; do
        expect_refused "start $n feat/x"
    done
    expect_refused "start"
}

t_start_rejects_bad_branch() {
    local b
    # shellcheck disable=SC2016 # the dollar sign and backquote are the literal hostile input
    for b in '../x' '-x' 'a;b' '$(x)' 'x..' 'a..b' '`x`' 'a|b'; do
        expect_refused "start 5 $b"
    done
    expect_refused "start 5 a b"
    expect_refused "start 5"
}

t_start_rejects_extra_words() {
    expect_refused "start 5 b extra"
    expect_refused "start 5 b --rebuild"
}

t_status_rejects_extra_words() {
    expect_refused "status"
    expect_refused "status 5 extra"
    expect_refused "status 0"
    expect_refused "status 5;id"
}

t_valid_requests_pass_validation() {
    req "start 5 feat/5-x"
    [[ "$err" != *"refused"* ]] || fail "valid start refused: $err"
    req "status 5"
    [[ "$err" != *"refused"* ]] || fail "valid status refused: $err"
}

t_unknown_verb_refused() {
    local c
    for c in 'shell 5' 'rm 5' 'docker ps' 'bash' 'START 5 b' 'install'; do
        expect_refused "$c"
    done
}

t_empty_or_interactive_refused() {
    : >"$calls"
    rc=0
    env -u SSH_ORIGINAL_COMMAND PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
    err=$(<"$scratch/err")
    [[ "$rc" == 2 && "$err" == "serve: refused: "* ]] || fail "no command: rc=$rc err=$err"
    expect_refused ""
    expect_refused "   "
}

t_refusal_runs_nothing() {
    local c
    for c in 'start 0 b' 'start 5 ../x' 'start 5 b x' 'status' 'shell 5' 'docker ps' ''; do
        req "$c"
        [[ ! -s "$calls" ]] || fail "'$c' ran: $(<"$calls")"
    done
}

t_newline_and_control_chars_refused() {
    expect_refused $'start 5 b\nid'
    expect_refused $'ping\nping'
    expect_refused $'ping\r'
    expect_refused $'status 5\x01'
    expect_refused $'start 5 b\tx'"$(printf '\033')"
}

t_unknown_subcommand_is_usage() {
    rc=0
    "$bash_abs" "$serve" frob >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 2 ]] || fail "frob: rc=$rc"
    rc=0
    "$bash_abs" "$serve" --help >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 0 && -s "$scratch/out" ]] || fail "--help: rc=$rc"
}

t_stubs_log_calls() {
    : >"$calls"
    PATH="$scratch/bin:$PATH" docker inspect x >/dev/null 2>&1 || true
    PATH="$scratch/bin:$PATH" git ls-remote x >/dev/null 2>&1 || true
    [[ -s "$calls" ]] || fail "the stubs logged nothing, so the 'ran nothing' checks prove nothing"
}

t_start_without_config_refused() {
    local saved=$serve_home
    serve_home="$scratch/empty"
    mkdir -p "$serve_home"
    req "start 5 feat/5-x"
    serve_home=$saved
    [[ "$rc" == 2 && "$err" == "serve: refused: the service is not installed (no serve.conf)" ]] || fail "rc=$rc err=$err"
    [[ ! -s "$calls" ]] || fail "ran a command: $(<"$calls")"
}

t_start_branch_not_on_origin_refused() {
    echo 2 >"$SERVE_CTL/lsremote_rc"
    req "start 5 feat/5-x"
    [[ "$rc" == 2 && "$err" == "serve: refused: branch is not on origin" ]] || fail "rc=$rc err=$err"
    [[ "$(<"$calls")" != *codeo-container* ]] || fail "started the container: $(<"$calls")"
}

t_start_branch_without_init_refused() {
    echo 128 >"$SERVE_CTL/catfile_rc"
    req "start 5 feat/5-x"
    [[ "$rc" == 2 && "$err" == "serve: refused: the branch holds no .codeo/5/init.md" ]] || fail "rc=$rc err=$err"
    [[ "$(<"$calls")" != *codeo-container* ]] || fail "started the container: $(<"$calls")"
}

t_start_runs_only_container_issue() {
    : >"$SERVE_CTL/lock"
    req "start 5 feat/5-x"
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    local n
    n=$(grep -c '^codeo-container.sh ' "$calls" || true)
    [[ "$n" == 1 ]] || fail "container script ran $n times"
    grep -qx 'codeo-container.sh issue 5 feat/5-x' "$calls" || fail "wrong container call: $(<"$calls")"
    if grep -v -e '^codeo-container.sh issue 5 feat/5-x$' -e '^stdin=' -e '^git ' -e '^docker inspect ' -e '^docker exec codeo-5 test ' "$calls"; then
        fail "an unexpected command ran"
    fi
    grep -q 'ls-remote' "$calls" || fail "no ls-remote"
    grep -q 'https://example.invalid/codeo.git' "$calls" || fail "the repo url from serve.conf was not used"
}

t_start_existing_container_refused_like_issue() {
    echo "codeo-5 already exists" >"$SERVE_CTL/container_out"
    echo 1 >"$SERVE_CTL/container_rc"
    req "start 5 feat/5-x"
    [[ "$rc" == 1 ]] || fail "rc=$rc"
    [[ "$err" == "serve: failed: codeo-5 already exists" ]] || fail "err=$err"
    [[ "$out" == "codeo-5 already exists" ]] || fail "progress not passed through: $out"
}

t_start_reports_started_when_lock_taken() {
    : >"$SERVE_CTL/lock"
    echo "lock: took the lock for #5 on feat/5-x" >"$SERVE_CTL/container_out"
    req "start 5 feat/5-x"
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$out" == *"lock: took the lock for #5 on feat/5-x"* ]] || fail "progress missing: $out"
    [[ "$out" == *$'\n'"serve: started codeo-5" ]] || fail "no started line: $out"
    grep -q '^docker exec codeo-5 test -s /workspaces/codeo-5/.codeo/active$' "$calls" || fail "no lock check: $(<"$calls")"
}

t_start_without_lock_fails() {
    req "start 5 feat/5-x"
    [[ "$rc" == 1 && "$err" == "serve: failed: the container started but its lock was not taken" ]] || fail "rc=$rc err=$err"
}

t_start_stdin_is_closed() {
    : >"$SERVE_CTL/lock"
    : >"$calls"
    echo "data" | SSH_ORIGINAL_COMMAND="start 5 feat/5-x" CODEO_SERVE_HOME="$serve_home" CODEO_SERVE_LOCK_TRIES=1 \
        CODEO_SERVE_LOCK_SLEEP=0 PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >/dev/null 2>&1 || true
    grep -qx 'stdin=eof' "$calls" || fail "the container script's stdin was not closed: $(<"$calls")"
}

t_status_reports_each_state() {
    req "status 5"
    [[ "$rc" == 0 && "$out" == "serve: codeo-5 missing" ]] || fail "missing: rc=$rc out=$out"
    echo false >"$SERVE_CTL/state"
    req "status 5"
    [[ "$rc" == 0 && "$out" == "serve: codeo-5 stopped" ]] || fail "stopped: rc=$rc out=$out"
    echo true >"$SERVE_CTL/state"
    req "status 5"
    [[ "$rc" == 0 && "$out" == "serve: codeo-5 running lock not taken" ]] || fail "running: rc=$rc out=$out"
    : >"$SERVE_CTL/lock"
    req "status 5"
    [[ "$rc" == 0 && "$out" == "serve: codeo-5 running lock taken" ]] || fail "locked: rc=$rc out=$out"
    grep -q '^docker ' "$calls" || fail "no docker call"
    if grep -q '^git ' "$calls"; then fail "status ran git"; fi
}

t_repo_url_comes_from_config_not_request() {
    expect_refused "start 5 https://x/y.git"
    expect_refused "start 5 git@x:y.git"
}

cases=(
    t_ping_answers_ok
    t_start_rejects_bad_number
    t_start_rejects_bad_branch
    t_start_rejects_extra_words
    t_status_rejects_extra_words
    t_valid_requests_pass_validation
    t_unknown_verb_refused
    t_empty_or_interactive_refused
    t_refusal_runs_nothing
    t_newline_and_control_chars_refused
    t_unknown_subcommand_is_usage
    t_stubs_log_calls
    t_start_without_config_refused
    t_start_branch_not_on_origin_refused
    t_start_branch_without_init_refused
    t_start_runs_only_container_issue
    t_start_existing_container_refused_like_issue
    t_start_reports_started_when_lock_taken
    t_start_without_lock_fails
    t_start_stdin_is_closed
    t_status_reports_each_state
    t_repo_url_comes_from_config_not_request
)

for current in "${cases[@]}"; do
    rm -f "$SERVE_CTL"/*
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
