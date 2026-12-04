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

mkdir -p "$scratch/bin"
calls="$scratch/calls"
for tool in docker git; do
    cat >"$scratch/bin/$tool" <<STUB
#!/bin/bash
echo "$tool \$*" >>"$calls"
STUB
    chmod +x "$scratch/bin/$tool"
done

# req <command>: run `request` with SSH_ORIGINAL_COMMAND set to the command; sets rc, out and err.
req() {
    : >"$calls"
    rc=0
    SSH_ORIGINAL_COMMAND=$1 PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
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
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
