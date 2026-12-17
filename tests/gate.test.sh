#!/usr/bin/env bash
# Exercises scripts/gate.sh: argument handling, the effective settings and their validation, the
# refusal of a merging run unless gate.mode is "local", and the flock lock with its gate.run file.
# Uses scratch repositories and stubs for gh, ssh and sleep; makes no network call.
#
#   gate.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
# shellcheck disable=SC2154  # out, err, rc, work and stubs are set by fixtures/gate-lib.sh
set -euo pipefail

scratch=$(mktemp -d)
holder_fifo=
cleanup() {
    [[ -z $holder_fifo ]] || echo x >"$holder_fifo" 2>/dev/null || true
    rm -rf "$scratch"
}
trap cleanup EXIT

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=fixtures/gate-lib.sh
source "$plugin_root/tests/fixtures/gate-lib.sh"

state_dir() { echo "$work/.git/codeo/gate"; }

# Starts a background process that holds gate.lock and writes a gate.run naming PR 9 and pid 4242.
start_holder() {
    local st
    st=$(state_dir)
    mkdir -p "$st"
    printf 'pid=4242\npr=9\nstarted=1\n' >"$st/gate.run"
    holder_fifo=$scratch/holder.fifo
    rm -f "$holder_fifo"
    mkfifo "$holder_fifo"
    flock "$st/gate.lock" bash -c 'read -t 60 -r _ <>"$1"' _ "$holder_fifo" &
    # wait until the holder has the lock

    for _ in $(seq 1 100); do
        flock -n "$st/gate.lock" true 2>/dev/null || return 0
        sleep 0.05
    done
    echo "FAIL: $case_desc — holder never took the lock"
    failures=$((failures + 1))
}
stop_holder() {
    echo x >"$holder_fifo"
    wait
    holder_fifo=
}

t_no_args_and_unknown_subcommand_exit_2() {
    gate_setup
    gate_run
    assert_eq "no args rc" 2 "$rc"
    assert_contains "usage on stderr" "usage:" "$err"
    gate_run frobnicate
    assert_eq "unknown rc" 2 "$rc"
    assert_contains "unknown named" "frobnicate" "$err"
    assert_contains "prefix" "codeo gate: " "$err"
}

t_help_lists_the_five_subcommands() {
    gate_setup
    local flag s
    for flag in -h --help; do
        gate_run "$flag"
        assert_eq "$flag rc" 0 "$rc"
        for s in run next watch status settings; do
            assert_contains "$flag lists $s" "$s" "$out"
        done
    done
}

t_settings_defaults() {
    gate_setup
    gate_run settings
    assert_eq "rc" 0 "$rc"
    assert_eq "settings" $'mode=github\nmacHost=\nmacMode=off\nprReview=off\nlabel=ready-to-merge' "$out"
}

t_settings_mac_host_from_env_and_default_mode() {
    gate_setup '{"mode":"local","macHost":"fromconfig"}'
    gate_run settings
    assert_contains "config host" "macHost=fromconfig" "$out"
    assert_contains "mode defaults to required" "macMode=required" "$out"
    CODEO_GATE_MAC_HOST=studio gate_run settings
    assert_contains "env beats config" "macHost=studio" "$out"
    assert_lacks "config host gone" "fromconfig" "$out"
    gate_setup '{"mode":"local","macHost":"h","macMode":"advisory"}'
    gate_run settings
    assert_contains "explicit macMode kept" "macMode=advisory" "$out"
}

t_settings_invalid_values_exit_2() {
    local gate key
    local pair
    for pair in 'mode|{"mode":"foo"}' 'macMode|{"macMode":"bar","macHost":"h"}' 'prReview|{"prReview":"baz"}' \
        'macMode|{"macMode":"required"}' 'macHost|{"macHost":"-oProxyCommand=x"}'; do
        key=${pair%%|*}
        gate=${pair#*|}
        gate_setup "$gate"
        gate_run settings
        assert_eq "$gate rc" 2 "$rc"
        assert_contains "$gate names key" "gate.$key" "$err"
        assert_contains "$gate prefix" "codeo gate: " "$err"
    done
}

t_merging_run_refused_unless_local() {
    local cfg
    for cfg in '' '{"mode":"github"}'; do
        gate_setup "$cfg"
        gate_run run 7
        assert_eq "run rc [$cfg]" 2 "$rc"
        assert_contains "run message [$cfg]" 'gate.mode is "github"; set it to "local"' "$err"
        gate_run run 7 --no-merge
        assert_eq "no-merge rc [$cfg]" 2 "$rc"
        gate_run next
        assert_eq "next rc [$cfg]" 2 "$rc"
        assert_contains "next message [$cfg]" 'gate.mode is "github"; set it to "local"' "$err"
        assert_eq "no gh call [$cfg]" "" "$(gh_calls)"
        gate_run run 7 --dry-run
        assert_eq "dry-run not refused [$cfg]" 0 "$rc"
        gate_run status
        assert_eq "status not refused [$cfg]" 0 "$rc"
        assert_eq "still no gh call [$cfg]" "" "$(gh_calls)"
    done
}

t_run_argument_errors_exit_2() {
    gate_setup '{"mode":"local"}'
    gate_run run
    assert_eq "no PR" 2 "$rc"
    gate_run run abc
    assert_eq "non-numeric" 2 "$rc"
    gate_run run 0
    assert_eq "zero" 2 "$rc"
    gate_run run 7 --dry-run --no-merge
    assert_eq "exclusive flags" 2 "$rc"
    gate_run run 7 --bogus
    assert_eq "unknown flag" 2 "$rc"
}

t_flock_missing_exit_2() {
    gate_setup '{"mode":"local"}'
    local saved=$gate_path
    gate_path="$stubs:$(PATH="$saved" path_without "$scratch/noflock" flock)"
    gate_run run 7 --dry-run
    assert_eq "rc" 2 "$rc"
    assert_contains "names flock" "flock" "$err"
    gate_path=$saved
}

t_second_run_is_busy_75() {
    gate_setup '{"mode":"local"}'
    start_holder
    gate_run run 7 --dry-run
    assert_eq "rc" 75 "$rc"
    assert_contains "holder named" "busy: PR #9 by pid 4242" "$out$err"
    stop_holder
}

t_busy_run_leaves_the_holders_run_file_alone() {
    gate_setup '{"mode":"local"}'
    start_holder
    local before after
    before=$(<"$(state_dir)/gate.run")
    gate_run run 7 --dry-run
    after=$(<"$(state_dir)/gate.run")
    assert_eq "rc" 75 "$rc"
    assert_eq "gate.run untouched" "$before" "$after"
    stop_holder
}

t_lock_info_written_after_the_lock_and_removed_on_exit() {
    gate_setup '{"mode":"local"}'
    local st seen
    st=$(state_dir)
    # Source gate.sh and observe inside run_pr: the lock is held and gate.run is written.
    seen=$(
        cd "$work"
        export PATH="$gate_path"
        # shellcheck source=../scripts/gate.sh
        source "$plugin_root/scripts/gate.sh"
        run_pr() {
            local held=no
            flock -n 8 8>"$st/gate.lock" 2>/dev/null || held=yes
            printf 'held=%s run=%s\n' "$held" "$(cat "$st/gate.run" 2>/dev/null | tr '\n' ' ')"
        }
        main run 7 --dry-run
    ) || true
    assert_contains "lock held during run" "held=yes" "$seen"
    assert_contains "pid written" "pid=" "$seen"
    assert_contains "pr written" "pr=7" "$seen"
    assert_contains "start written" "started=" "$seen"
    assert_eq "gate.run removed after" "no" "$([[ -e $st/gate.run ]] && echo yes || echo no)"
    gate_run run 7 --dry-run
    assert_eq "lock free after" 0 "$rc"
}

cases=(
    t_no_args_and_unknown_subcommand_exit_2
    t_help_lists_the_five_subcommands
    t_settings_defaults
    t_settings_mac_host_from_env_and_default_mode
    t_settings_invalid_values_exit_2
    t_merging_run_refused_unless_local
    t_run_argument_errors_exit_2
    t_flock_missing_exit_2
    t_second_run_is_busy_75
    t_busy_run_leaves_the_holders_run_file_alone
    t_lock_info_written_after_the_lock_and_removed_on_exit
)
for c in "${cases[@]}"; do
    case_desc=$c
    rm -rf "$scratch/work" "$scratch/origin.git" "$scratch/stubs" "$scratch/noflock"
    [[ -z ${GATE_TRACE:-} ]] || echo "case $c" >&2
    "$c"
done

if ((failures > 0)); then
    echo "$failures failure(s)"
    exit 1
fi
echo "all cases passed"
