#!/usr/bin/env bash
# Guards the host record the launchers write: .devcontainer/codeo-container.sh puts codeo-host.sh's
# record into the container's home through stdin (docker exec -i), once, and never fails a launch
# over it. Each case is a function named in the final cases=( ... ) array; add a case by writing a
# function and listing it. The script runs with PATH holding only a stub docker that logs every call,
# answers inspect and exec (the record's presence comes from the rec_rc file, the stdin of
# `exec -i ... cat` is saved to rec_stdin).
#
#   bash tests/host-launch.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail

repo_root() { cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd; }
repo=$(repo_root)
container_script="$repo/.devcontainer/codeo-container.sh"
host_script="$repo/.devcontainer/codeo-host.sh"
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

# hl_setup <name>: a scratch directory hl_dir with a stub docker in bin/. Files: state (missing,
# stopped or running), rec_rc (the status of `test -s` on the record: 1 = none yet, 0 = present),
# write_rc (status of the record write), calls (every call), rec_stdin (the last record written).
hl_setup() {
    hl_dir="$scratch/$1"
    mkdir -p "$hl_dir/bin"
    : >"$hl_dir/calls"
    echo "${2:-missing}" >"$hl_dir/state"
    echo 1 >"$hl_dir/rec_rc"
    echo 0 >"$hl_dir/write_rc"
    cat >"$hl_dir/bin/docker" <<'STUB'
#!/bin/bash
d=${0%/bin/docker}
echo "$*" >>"$d/calls"
state=$(<"$d/state")
case "$1" in
    inspect)
        case "$state" in
            missing) exit 1 ;;
            running) echo true ;;
            *) echo false ;;
        esac
        ;;
    image) exit 0 ;;
    run | start) echo running >"$d/state" ;;
    rm) echo missing >"$d/state" ;;
    exec)
        case "$*" in
            *"test -s"*) exit "$(<"$d/rec_rc")" ;;
            "exec -i "*" cat > "*)
                while IFS= read -r line || [[ -n "$line" ]]; do echo "$line"; done >"$d/rec_stdin"
                rc=$(<"$d/write_rc")
                if ((rc == 0)); then echo 0 >"$d/rec_rc"; fi
                exit "$rc"
                ;;
            *" test -d "*) exit 0 ;;
        esac
        ;;
esac
exit 0
STUB
    chmod +x "$hl_dir/bin/docker"
    # A track script that does nothing, so the tracker never touches the network.
    printf '%s\n' 'exit 0' >"$hl_dir/track.sh"
}

# hl_run <args...>: run the launcher with only the stub on PATH; sets hl_rc, hl_err. HL_HOST sets
# CODEO_HOST (default the real codeo-host.sh).
hl_run() {
    hl_rc=0
    : >"$hl_dir/gitconfig"
    env -i PATH="$hl_dir/bin" HOME="$hl_dir" GIT_CONFIG_GLOBAL="$hl_dir/gitconfig" \
        CODEO_TRACK="$hl_dir/track.sh" CODEO_HOST="${HL_HOST-$host_script}" \
        "$bash_abs" "$container_script" "$@" >"$hl_dir/out" 2>"$hl_dir/err" || hl_rc=$?
    hl_err=$(<"$hl_dir/err")
}

# hl_record_writes: how many times the record was written.
hl_record_writes() { grep -c '^exec -i .* cat > ' "$hl_dir/calls" || true; }

t_home_creation_writes_the_record_once() {
    hl_setup creation
    hl_run home
    [[ "$hl_rc" == 0 ]] || fail "home exited $hl_rc: $hl_err"
    [[ "$(hl_record_writes)" == 1 ]] || fail "expected one record write: $(<"$hl_dir/calls")"
    local first
    first=$(head -n 1 "$hl_dir/rec_stdin" 2>/dev/null || true)
    [[ "$first" == '# codeo host record'* ]] || fail "the record starts with: $first"
    grep -q '^source=host-command$' "$hl_dir/rec_stdin" || fail 'the record lacks source=host-command'
    ! grep -q 'after_creation' "$hl_dir/rec_stdin" || fail 'a fresh creation has after_creation'
    grep -q '^container=codeo-home$' "$hl_dir/rec_stdin" || fail 'the record lacks container=codeo-home'
    grep -q '^image=codeo-dev:codeo-home$' "$hl_dir/rec_stdin" || fail 'the record lacks the image'
}

t_second_run_does_not_rewrite() {
    hl_setup second
    hl_run home
    cp "$hl_dir/rec_stdin" "$hl_dir/first_record"
    : >"$hl_dir/calls"
    hl_run home
    [[ "$hl_rc" == 0 ]] || fail "second home exited $hl_rc: $hl_err"
    [[ "$(hl_record_writes)" == 0 ]] || fail "the record was rewritten: $(<"$hl_dir/calls")"
    cmp -s "$hl_dir/first_record" "$hl_dir/rec_stdin" || fail 'the saved record changed'
    [[ -z "$hl_err" ]] || fail "second run printed: $hl_err"
}

t_running_container_without_record_gets_a_late_one() {
    hl_setup late running
    hl_run home
    [[ "$hl_rc" == 0 ]] || fail "home exited $hl_rc: $hl_err"
    [[ "$(hl_record_writes)" == 1 ]] || fail 'expected one record write'
    grep -q '^after_creation=yes$' "$hl_dir/rec_stdin" || fail 'a late record lacks after_creation=yes'
    grep -q '^source=host-command$' "$hl_dir/rec_stdin" || fail 'the late record lacks source=host-command'
}

t_shell_on_a_stopped_container_starts_it_then_records() {
    hl_setup shell stopped
    hl_run shell home
    [[ "$hl_rc" == 0 ]] || fail "shell exited $hl_rc: $hl_err"
    local start_line write_line
    start_line=$(grep -n '^start codeo-home' "$hl_dir/calls" | head -n 1 | cut -d: -f1 || true)
    write_line=$(grep -n '^exec -i .* cat > ' "$hl_dir/calls" | head -n 1 | cut -d: -f1 || true)
    [[ -n "$start_line" && -n "$write_line" ]] || fail "no start or no write: $(<"$hl_dir/calls")"
    [[ -z "$start_line" || -z "$write_line" ]] || ((start_line < write_line)) || fail 'the record was written before the start'
    grep -q '^after_creation=yes$' "$hl_dir/rec_stdin" || fail 'the shell record lacks after_creation=yes'
}

t_missing_codeo_host_prints_one_note_and_still_creates() {
    hl_setup nohost
    HL_HOST="$hl_dir/nope.sh" hl_run home
    [[ "$hl_rc" == 0 ]] || fail "home exited $hl_rc: $hl_err"
    [[ "$(hl_record_writes)" == 0 ]] || fail 'a record was written without codeo-host.sh'
    [[ "$(grep -c 'note: codeo-host.sh is not beside this script' "$hl_dir/err")" == 1 ]] || fail "expected one note: $hl_err"
    grep -q '^run ' "$hl_dir/calls" || fail 'the container was not created'
    grep -q 'devcontainer-start.sh' "$hl_dir/calls" || fail 'the start script did not run'
}

t_capture_failure_never_fails_the_launch() {
    hl_setup capfail
    printf '%s\n' 'exit 3' >"$hl_dir/host.sh"
    HL_HOST="$hl_dir/host.sh" hl_run home
    [[ "$hl_rc" == 0 ]] || fail "home exited $hl_rc: $hl_err"
    [[ "$(grep -c 'codeo-container: note:' "$hl_dir/err")" == 1 ]] || fail "expected one note: $hl_err"
    [[ "$(hl_record_writes)" == 0 ]] || fail 'a record was written after a failed capture'
    grep -q 'devcontainer-start.sh' "$hl_dir/calls" || fail 'the start script did not run'
    # A failing write is a note too.
    hl_setup writefail
    echo 1 >"$hl_dir/write_rc"
    hl_run home
    [[ "$hl_rc" == 0 ]] || fail "home with a failing write exited $hl_rc: $hl_err"
    [[ "$(grep -c 'codeo-container: note:' "$hl_dir/err")" == 1 ]] || fail "expected one note for the write: $hl_err"
}

t_the_record_is_passed_through_stdin_not_on_the_command_line() {
    hl_setup stdin
    hl_run home
    local key
    for key in captured= host_name= host_user= host_os= host_arch= lan_ip= wifi= 'codeo host record'; do
        ! grep -qF -- "$key" "$hl_dir/calls" || fail "docker's argv carries $key: $(<"$hl_dir/calls")"
    done
    grep -q '^host_os=' "$hl_dir/rec_stdin" || fail 'the record on stdin lacks host_os'
}

cases=(
    t_home_creation_writes_the_record_once
    t_second_run_does_not_rewrite
    t_running_container_without_record_gets_a_late_one
    t_shell_on_a_stopped_container_starts_it_then_records
    t_missing_codeo_host_prints_one_note_and_still_creates
    t_capture_failure_never_fails_the_launch
    t_the_record_is_passed_through_stdin_not_on_the_command_line
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
