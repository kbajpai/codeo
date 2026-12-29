#!/usr/bin/env bash
# Exercises the Mac worker of scripts/gate.sh and scripts/gate-mac.sh: the complete bundle streamed over ssh
# (a stub that runs the remote command locally), the mapping of its results, the overlap with the Linux suite
# and the cleanup on every path. Uses scratch repositories and stubs; makes no network call.
#
#   gate-mac.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
# shellcheck disable=SC2154  # out, err, rc, work and stubs are set by fixtures/gate-lib.sh
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

scratch=$(mktemp -d)
cleanup() { rm -rf "$scratch"; }
trap cleanup EXIT

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=fixtures/gate-lib.sh
source "$plugin_root/tests/fixtures/gate-lib.sh"

state_dir() { echo "$work/.git/codeo/gate"; }
ssh_calls() { if [[ -f $stubs/ssh.log ]]; then grep -c . "$stubs/ssh.log"; else echo 0; fi; }

# mac_world <required|advisory|off>: a gate.mode local project with a Mac host, PR 7, a clean ssh stub.
mac_world() {
    unset SSH_EXIT SSH_STREAM_COPY SSH_DETACH FAKE_OLD_BASH REMOTE_PATH
    export OV=$scratch/ov
    rm -rf "$OV"
    mkdir -p "$OV"
    gate_setup '{"mode":"local","macHost":"studio","macMode":"'"$1"'"}'
    shift
    gate_pr 7 "$@"
}

assert_clean() {
    local label=$1
    assert_eq "$label: worktrees" 1 "$(git -C "$work" worktree list | wc -l)"
    assert_eq "$label: refs" "" "$(git -C "$work" for-each-ref refs/codeo-gate)"
    assert_eq "$label: no local dirs" "" "$(find "$(state_dir)" -maxdepth 1 \( -name 'main-*' -o -name 'trial-*' -o -name 'macb-*' \))"
    # the remote's EXIT trap removes its directory asynchronously after the local side is gone: wait (at most 10 s)
    local _
    for _ in $(seq 1 100); do
        [[ -z $(ls "$stubs/remote/tmp" 2>/dev/null || true) ]] && break
        read -r -t 0.1 _ <> <(:) || true # (the sleep on PATH is a stub that returns at once)
    done
    assert_eq "$label: no remote dirs" "" "$(ls "$stubs/remote/tmp" 2>/dev/null || true)"
}

# waits (at most 10 s) for a file to exist
wait_for() {
    local _
    for _ in $(seq 1 200); do
        [[ -e $1 ]] && return 0
        read -r -t 0.05 _ <> <(:) || true
    done
    return 1
}

# is_alive <pid>: the process exists and is not a zombie
is_alive() {
    local st
    st=$(ps -o stat= -p "$1" 2>/dev/null) || return 1
    st=${st//[[:space:]]/}
    [[ -n $st && $st != Z* ]]
}

# wait_gone <pid>: waits (at most 10 s) for the process to end
wait_gone() {
    local _
    for _ in $(seq 1 200); do
        is_alive "$1" || return 0
        read -r -t 0.05 _ <> <(:) || true
    done
    return 1
}

# a mac-check body that records its pid, then runs for 30 s (a read loop: the sleep on PATH is a stub)
long_mac_check() { echo "tests/mac-check.sh=echo \$\$ >$1; for _ in \$(seq 1 300); do read -r -t 0.1 _ <> <(:) || true; done"; }

t_mac_required_pass() {
    mac_world required
    export SSH_STREAM_COPY=$stubs/stream.tar
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "one ssh call" 1 "$(ssh_calls)"
    assert_contains "BatchMode" "-o BatchMode=yes" "$(cat "$stubs/ssh.log")"
    assert_contains "ConnectTimeout" "-o ConnectTimeout=10" "$(cat "$stubs/ssh.log")"
    assert_contains "ServerAliveInterval" "-o ServerAliveInterval=30" "$(cat "$stubs/ssh.log")"
    assert_contains "ServerAliveCountMax" "-o ServerAliveCountMax=3" "$(cat "$stubs/ssh.log")"
    assert_contains "host after --" " -- studio " "$(cat "$stubs/ssh.log")"
    assert_eq "the stream holds exactly three files" $'gate-mac.sh\nrepo.bundle\nsuites.tsv' "$(tail -n +2 "$stubs/stream.tar" | tar -t -f - | sort)"
    assert_eq "mac-check ran once" 1 "$(grep -c '^MAC ' "$GATE_LOG")"
    assert_contains "mac-check ran in the checkout" "/repo " "$(grep '^MAC ' "$GATE_LOG")"
    assert_eq "no other gate ran on the mac" 4 "$(grep -vc '^MAC ' "$GATE_LOG")"
    assert_contains "proof has the mac row" "| mac | pass |" "$(gh_comments 7)"
    assert_clean "after a pass"
}

t_the_mac_pipeline_starts_with_setsid_wait() {
    local real
    mac_world required
    real=$(PATH="$scratch/mirror" command -v setsid)
    cat >"$stubs/setsid" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"\$(dirname "\$0")/setsid.log"
exec "$real" "\$@"
STUB
    chmod +x "$stubs/setsid"
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "the pipeline is started with --wait" 1 "$(grep -c '^--wait bash -c ' "$stubs/setsid.log")"
}

t_mac_required_failure_exit_1() {
    mac_world required "FAIL_MAC=1"
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    assert_contains "failure comment" '`mac` failed' "$(gh_comments 7)"
    assert_contains "table has the mac row" "| mac | fail |" "$(gh_comments 7)"
    assert_contains "mac log in the comment" "log line from MAC" "$(gh_comments 7)"
    assert_contains "label removed" "--remove-label ready-to-merge" "$(gh_calls)"
    assert_lacks "not merged" "pr merge" "$(gh_calls)"
    assert_clean "after a mac failure"
}

t_mac_advisory_failure_is_noted_and_merges() {
    mac_world advisory "FAIL_MAC=1"
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_contains "merged" "pr merge 7" "$(gh_calls)"
    assert_contains "noted in the proof" "| mac | advisory-fail |" "$(gh_comments 7)"
    assert_contains "noted on stderr" "advisory" "$err"
}

t_mac_off_makes_no_ssh_call() {
    mac_world off
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "no ssh" 0 "$(ssh_calls)"
    assert_lacks "no mac row" "| mac |" "$(gh_comments 7)"
    assert_eq "no mac-check" 0 "$(grep -c '^MAC ' "$GATE_LOG")"
}

t_mac_unreachable_required_exit_4_label_kept() {
    mac_world required
    export SSH_EXIT=255
    gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_eq "no github write" "" "$(gh_writes)"
    assert_contains "named" "mac" "$err"
    assert_clean "after an unreachable mac"
}

t_mac_unreachable_advisory_is_noted() {
    mac_world advisory
    export SSH_EXIT=255
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_contains "merged" "pr merge 7" "$(gh_calls)"
    assert_contains "noted" "| mac | advisory-infra |" "$(gh_comments 7)"
}

t_mac_without_bash_43_is_infra() {
    mac_world required
    mkdir -p "$scratch/oldbash"
    printf '#!/bin/sh\nexit 1\n' >"$scratch/oldbash/bash"
    chmod +x "$scratch/oldbash/bash"
    export FAKE_OLD_BASH=$scratch/oldbash
    gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_contains "says why" "bash 4.3 or later not found" "$err"
    assert_eq "no github write" "" "$(gh_writes)"
    assert_eq "mac-check did not run" 0 "$(grep -c '^MAC ' "$GATE_LOG")"
}

t_mac_without_flock_is_infra() {
    mac_world required
    local noflock
    noflock=$(PATH="$gate_path" path_without "$scratch/noflock-mac" flock)
    export REMOTE_PATH=$noflock
    gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_contains "says why" "flock not found" "$err"
    assert_contains "names brew install flock" "brew install flock" "$err"
    assert_eq "no github write" "" "$(gh_writes)"
    assert_eq "mac-check did not run" 0 "$(grep -c '^MAC ' "$GATE_LOG")"
    rm -rf "$scratch/noflock-mac"
}

t_the_mac_log_tail_on_stderr_has_no_control_characters() {
    mac_world required
    cat >"$stubs/ssh" <<'SSH'
#!/usr/bin/env bash
printf 'bad \033[31mred\033[0m\r\a end\n' >&2
exit 255
SSH
    chmod +x "$stubs/ssh"
    gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_contains "the text is kept" "bad [31mred" "$err"
    assert_lacks "no escape" $'\x1b' "$err"
    assert_lacks "no carriage return" $'\r' "$err"
    assert_lacks "no bell" $'\a' "$err"
}

t_mac_timeout_is_infra() {
    mac_world required
    export SSH_EXIT=124
    gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_eq "no github write" "" "$(gh_writes)"
}

t_mac_timeout_kill_137_is_infra() {
    mac_world required
    export SSH_EXIT=137
    gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_eq "no github write" "" "$(gh_writes)"
}

t_a_failing_mac_check_beats_nothing_but_a_failing_suite_wins() {
    mac_world required "FAIL_TESTS=1" "FAIL_MAC=1"
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    assert_contains "the suite is the reported gate" '`tests` failed' "$(gh_comments 7)"
    assert_clean "after both failed"
}

t_a_pr_without_mac_check_is_a_mac_failure() {
    mac_world required
    git -C "$work" checkout -q -b rm7 main
    git -C "$work" rm -q tests/mac-check.sh
    git -C "$work" commit -q -m rm
    git -C "$work" push -q origin HEAD:refs/pull/7/head -f 2>/dev/null
    gh_pr_edit 7 ".headRefOid=\"$(git -C "$work" rev-parse HEAD)\""
    git -C "$work" checkout -q main
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    assert_contains "mac gate named" '`mac` failed' "$(gh_comments 7)"
    assert_contains "label removed" "--remove-label ready-to-merge" "$(gh_calls)"
}

t_a_mac_check_exiting_127_is_a_mac_failure() {
    mac_world required "tests/mac-check.sh=exit 127"
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    assert_contains "mac gate named" '`mac` failed' "$(gh_comments 7)"
    assert_contains "label removed" "--remove-label ready-to-merge" "$(gh_calls)"
}

t_a_mac_check_exiting_3_124_or_255_is_a_mac_failure_not_infrastructure() {
    local code
    for code in 3 124 137 255; do
        mac_world required "tests/mac-check.sh=exit $code"
        gate_run run 7
        assert_eq "rc for a mac-check exiting $code" 1 "$rc"
        assert_contains "mac gate named ($code)" '`mac` failed' "$(gh_comments 7)"
        assert_contains "label removed ($code)" "--remove-label ready-to-merge" "$(gh_calls)"
    done
}

t_mac_check_ignoring_term_is_killed_after_grace() {
    local pidfile=$scratch/mac-pid job
    mac_world required \
        "tests/run.sh=for _ in \$(seq 1 200); do [[ -e $pidfile ]] && exit 1; read -r -t 0.05 _ <> <(:) || true; done; exit 1" \
        "tests/mac-check.sh=trap '' TERM; echo \$\$ >$pidfile; for _ in \$(seq 1 300); do read -r -t 0.1 _ <> <(:) || true; done"
    export SSH_DETACH=1 CODEO_MAC_KILL_GRACE=5
    gate_run run 7
    unset CODEO_MAC_KILL_GRACE
    assert_eq "rc" 1 "$rc"
    assert_eq "the mac job had started" yes "$([[ -e $pidfile ]] && echo yes || echo no)"
    job=$(cat "$pidfile")
    wait_gone "$job" || { echo "FAIL: $case_desc — the TERM-ignoring remote job still runs after grace"; failures=$((failures + 1)); }
    assert_clean "after killing a TERM-ignoring mac-check"
}

t_mac_check_does_not_inherit_fd_3() {
    mac_world required 'tests/mac-check.sh=if (: >&3) 2>/dev/null; then echo "fd 3 leaked" >&2; exit 1; fi; exit 0'
    gate_run run 7
    assert_eq "rc" 0 "$rc"
}

t_a_timeout_without_foreground_runs_unbounded() {
    mac_world required
    printf '#!/bin/sh\n[ "$1" = --foreground ] && exit 125\nexit 0\n' >"$stubs/timeout"
    chmod +x "$stubs/timeout"
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "one ssh call" 1 "$(ssh_calls)"
    assert_lacks "no timeout in the pipeline" "125" "$err"
}

t_mac_runs_beside_the_linux_suite() {
    local wait_body="for _ in \$(seq 1 200); do [[ -e \"$OV/OTHER\" ]] && exit 0; read -r -t 0.1 _ <> <(:) || true; done; exit 1"
    mac_world required \
        "tests/run.sh=: >\"$OV/linux\"; ${wait_body//OTHER/mac}" \
        "tests/mac-check.sh=: >\"$OV/mac\"; ${wait_body//OTHER/linux}"
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "both ran and met" "linux mac" "$(cd "$OV" && echo *)"
}

t_a_mac_failure_stops_nothing_early_but_the_suite_failure_cancels_the_mac() {
    local pidfile=$scratch/mac-pid rpid job
    mac_world required "FAIL_TESTS=1" \
        "tests/mac-check.sh=echo \$\$ >$pidfile.tmp && mv $pidfile.tmp $pidfile; for _ in \$(seq 1 300); do read -r -t 0.1 _ <> <(:) || true; done"
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    assert_clean "after a suite failure with the mac running"
    if [[ -s $stubs/ssh-remote.pids ]]; then
        while IFS= read -r rpid; do
            [[ -n $rpid ]] || continue
            wait_gone "$rpid" || { echo "FAIL: $case_desc — remote shell $rpid still runs"; failures=$((failures + 1)); }
        done <"$stubs/ssh-remote.pids"
    fi
    if [[ -s $pidfile ]]; then
        job=$(cat "$pidfile")
        wait_gone "$job" || { echo "FAIL: $case_desc — mac-check $job still runs"; failures=$((failures + 1)); }
    fi
}

t_mac_temp_files_removed_after_term() {
    local pidfile=$scratch/mac-pid pid wrc=0 job
    mac_world required "$(long_mac_check "$pidfile")"
    export SSH_DETACH=1
    (cd "$work" && PATH="$gate_path" exec bash "$plugin_root/scripts/gate.sh" run 7 >/dev/null 2>&1) &
    pid=$!
    wait_for "$pidfile" || { echo "FAIL: $case_desc — the mac check never started"; failures=$((failures + 1)); }
    assert_eq "remote dir exists while running" 1 "$(ls "$stubs/remote/tmp" | wc -l)"
    job=$(cat "$pidfile")
    kill -TERM "$pid"
    wait "$pid" || wrc=$?
    assert_eq "exit code of a TERMed run" 143 "$wrc"
    wait_gone "$job" || { echo "FAIL: $case_desc — the remote job still runs after TERM"; failures=$((failures + 1)); }
    assert_clean "after TERM mid-mac"
    flock -n "$(state_dir)/gate.lock" true || {
        echo "FAIL: $case_desc — lock still held after TERM"
        failures=$((failures + 1))
    }
    assert_eq "no github write" "" "$(gh_writes)"
}

t_a_suite_failure_stops_the_remote_job_and_removes_its_directory() {
    local pidfile=$scratch/mac-pid job
    # the Linux suite fails only once the Mac job is running, so the cancel always has a job to stop
    mac_world required \
        "tests/run.sh=for _ in \$(seq 1 200); do [[ -e $pidfile ]] && exit 1; read -r -t 0.05 _ <> <(:) || true; done; exit 1" \
        "$(long_mac_check "$pidfile")"
    export SSH_DETACH=1
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    assert_eq "the mac job had started" yes "$([[ -e $pidfile ]] && echo yes || echo no)"
    job=$(cat "$pidfile")
    wait_gone "$job" || { echo "FAIL: $case_desc — the remote job still runs after the cancel"; failures=$((failures + 1)); }
    assert_clean "after a cancel with a detached remote"
}

t_a_healthy_remote_job_is_not_stopped_by_the_watchdog() {
    local done_file=$scratch/mac-done
    mac_world required \
        "tests/mac-check.sh=for _ in \$(seq 1 20); do read -r -t 0.1 _ <> <(:) || true; done; : >$done_file"
    export SSH_DETACH=1
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "the job ran to its end" yes "$([[ -e $done_file ]] && echo yes || echo no)"
    assert_contains "proof has the mac row" "| mac | pass |" "$(gh_comments 7)"
    assert_clean "after a healthy detached run"
}

t_the_remote_command_ends_its_job_when_stdin_closes() {
    local started=$scratch/remote-started job pid n fifo=$scratch/stdin
    mac_world required
    mkdir -p "$scratch/pkg"
    # the job records its pid, then blocks (the sleep on PATH is a stub, so it reads a fifo)
    printf '#!/bin/sh\necho $$ >"%s"\nread -r _ <%s\n' "$started" "$scratch/pkg/never" >"$scratch/pkg/gate-mac.sh"
    mkfifo "$scratch/pkg/never" "$fifo"
    tar -c -f "$scratch/pkg.tar" -C "$scratch/pkg" gate-mac.sh
    n=$(wc -c <"$scratch/pkg.tar")
    # shellcheck source=../scripts/gate.sh
    source "$plugin_root/scripts/gate.sh"
    # the remote: a session of its own, no signal, stdin from a fifo the test holds open and then closes
    (export HOME=$stubs/remote/home TMPDIR=$stubs/remote/tmp
     mkdir -p "$HOME" "$TMPDIR"
     exec setsid sh -c "$(mac_remote_cmd deadbeef)" <"$fifo") >/dev/null 2>&1 &
    pid=$!
    exec 8>"$fifo"
    { printf '%s\n' "$n"; cat "$scratch/pkg.tar"; } >&8
    wait_for "$started" || { echo "FAIL: $case_desc — the remote script never started"; failures=$((failures + 1)); }
    assert_contains "remote dir made" "codeo-gate." "$(ls "$stubs/remote/tmp")"
    job=$(cat "$started")
    assert_eq "the job runs while stdin is open" yes "$(is_alive "$job" && echo yes || echo no)"
    exec 8>&-
    wait_gone "$job" || { echo "FAIL: $case_desc — the job still runs after stdin closed"; failures=$((failures + 1)); }
    wait "$pid" || true
    assert_eq "remote dir removed" "" "$(ls "$stubs/remote/tmp")"
}

t_the_local_bundle_is_removed_on_every_path() {
    mac_world required
    gate_run run 7
    assert_clean "after a pass"
    mac_world required "FAIL_MAC=1"
    gate_run run 7
    assert_clean "after a mac failure"
    mac_world required
    SSH_EXIT=255 gate_run run 7
    assert_clean "after ssh 255"
    mac_world required "FAIL_QC_VERDICT=1"
    gate_run run 7
    assert_clean "after an earlier gate failed"
    assert_eq "no ssh when an earlier gate failed" 0 "$(ssh_calls)"
}

t_the_bundle_is_complete() {
    mac_world required
    export SSH_STREAM_COPY=$stubs/stream.tar
    gate_run run 7 --no-merge
    assert_eq "rc" 0 "$rc"
    local trial pkg=$scratch/pkg bare=$scratch/bundle-only
    trial=$(sed -n 's/^- trial merge: `\(.*\)`$/\1/p' <<<"$(gh_comments 7)")
    assert_eq "the proof names a trial sha" 40 "${#trial}"
    mkdir -p "$pkg" "$bare"
    tail -n +2 "$stubs/stream.tar" | tar -x -f - -C "$pkg"
    # a repository that has nothing but the bundle: the gatekeeper's repository is not reachable from it
    (
        cd "$bare"
        git init -q .
        git fetch -q "$pkg/repo.bundle" refs/codeo-gate/trial
        git checkout -q --detach FETCH_HEAD
        assert_eq "checked out the trial commit" "$trial" "$(git rev-parse HEAD)"
        assert_eq "the PR's file is there" "pr 7" "$(cat pr-7.txt)"
        assert_eq "the base's file is there" "base" "$(cat README)"
        assert_eq "no missing objects" "" "$(git fsck --connectivity-only 2>&1 | grep -i 'missing\|error' || true)"
    )
    assert_eq "the repository has no remote" "" "$(git -C "$bare" remote)"
}

t_gate_mac_runs_standalone_with_the_stream_as_the_mac_gets_it() {
    mac_world required
    export SSH_STREAM_COPY=$stubs/stream.tar
    gate_run run 7 --no-merge
    local pkg=$scratch/pkg2 sha
    mkdir -p "$pkg"
    tail -n +2 "$stubs/stream.tar" | tar -x -f - -C "$pkg"
    sha=$(sed -n 's/^- trial merge: `\(.*\)`$/\1/p' <<<"$(gh_comments 7)")
    local mrc=0
    PATH="$gate_path" sh "$pkg/gate-mac.sh" "$pkg" "$sha" >/dev/null 2>&1 || mrc=$?
    assert_eq "standalone rc" 0 "$mrc"
    assert_eq "the marker is in the checkout" ran "$(cat "$pkg/repo/mac-ran")"
    PATH="$gate_path" sh "$pkg/gate-mac.sh" "$pkg" "not-a-sha" >/dev/null 2>&1 || mrc=$?
    assert_eq "a bad sha is exit 3" 3 "$mrc"
}

t_gate_mac_sanitizes_suite_env() {
    mac_world required "tests/mac-check.sh=env | sort > \"$scratch/mac-env.seen\""
    export SSH_AUTH_SOCK=/tmp/fake-agent.sock GH_TOKEN=ghp_secret1234567890 GITHUB_TOKEN=ghp_other1234567890 AWS_SECRET_ACCESS_KEY=aws-secret-value
    gate_run run 7 --dry-run
    unset SSH_AUTH_SOCK GH_TOKEN GITHUB_TOKEN AWS_SECRET_ACCESS_KEY
    assert_eq "rc" 0 "$rc"
    local seen
    seen=$(cat "$scratch/mac-env.seen")
    assert_lacks "SSH_AUTH_SOCK stripped" "SSH_AUTH_SOCK=" "$seen"
    assert_lacks "GH_TOKEN stripped" "GH_TOKEN=" "$seen"
    assert_lacks "GITHUB_TOKEN stripped" "GITHUB_TOKEN=" "$seen"
    assert_lacks "AWS_SECRET_ACCESS_KEY stripped" "AWS_SECRET_ACCESS_KEY=" "$seen"
    assert_contains "CODEO_GATE_CACHE_DIR preserved" "CODEO_GATE_CACHE_DIR=" "$seen"
    assert_contains "PATH preserved" "PATH=" "$seen"
}

t_gate_mac_serializes_concurrent_runs_with_flock() {
    local pkg1=$scratch/pkg-lock1 pkg2=$scratch/pkg-lock2 sha events=$scratch/lock-events.log
    local enter1=$scratch/lock1.entered release1=$scratch/lock1.release
    mac_world required
    rm -f "$events" "$enter1" "$release1"
    mkdir -p "$pkg1" "$pkg2"
    cp "$plugin_root/scripts/gate-mac.sh" "$pkg1/gate-mac.sh"
    cp "$plugin_root/scripts/gate-mac.sh" "$pkg2/gate-mac.sh"
    # Build a tiny repo bundle with a fast check script that logs ENTER/EXIT around a shared cache file.
    local tmp_repo=$scratch/lock-repo
    mkdir -p "$tmp_repo"
    git -C "$tmp_repo" init -q -b main
    cat >"$tmp_repo/run-slow.sh" <<SCRIPT
#!/usr/bin/env bash
set -euo pipefail
if [[ -e "\$CODEO_GATE_CACHE_DIR/busy" ]]; then
    echo "OVERLAP" >> "$events"
    exit 1
fi
: > "\$CODEO_GATE_CACHE_DIR/busy"
echo "ENTER" >> "$events"
: > "$enter1"
for _ in \$(seq 1 200); do
    [[ -e "$release1" ]] && break
    read -r -t 0.05 _ <> <(:) || true
done
rm -f "\$CODEO_GATE_CACHE_DIR/busy"
echo "EXIT" >> "$events"
SCRIPT
    cat >"$tmp_repo/run-fast.sh" <<SCRIPT
#!/usr/bin/env bash
set -euo pipefail
if [[ -e "\$CODEO_GATE_CACHE_DIR/busy" ]]; then
    echo "OVERLAP" >> "$events"
    exit 1
fi
echo "ENTER2" >> "$events"
echo "EXIT2" >> "$events"
SCRIPT
    chmod +x "$tmp_repo/run-slow.sh" "$tmp_repo/run-fast.sh"
    git -C "$tmp_repo" add -A
    git -C "$tmp_repo" commit -q -m init
    sha=$(git -C "$tmp_repo" rev-parse HEAD)
    git -C "$tmp_repo" update-ref refs/codeo-gate/trial "$sha"
    git -C "$tmp_repo" bundle create -q "$pkg1/repo.bundle" refs/codeo-gate/trial
    cp "$pkg1/repo.bundle" "$pkg2/repo.bundle"
    printf 'ios\x1ftrue\x1fbash run-slow.sh\x1fDerivedData\n' >"$pkg1/suites.tsv"
    printf 'ios\x1ftrue\x1fbash run-fast.sh\x1fDerivedData\n' >"$pkg2/suites.tsv"

    local cache_home=$scratch/mac-cache-home
    mkdir -p "$cache_home"
    (XDG_CACHE_HOME="$cache_home" PATH="$gate_path" sh "$pkg1/gate-mac.sh" "$pkg1" "$sha" "o-r") >/dev/null 2>&1 &
    local p1=$!
    wait_for "$enter1" || { echo "FAIL: $case_desc — first run never entered"; failures=$((failures + 1)); }
    (XDG_CACHE_HOME="$cache_home" PATH="$gate_path" sh "$pkg2/gate-mac.sh" "$pkg2" "$sha" "o-r") >/dev/null 2>&1 &
    local p2=$!
    # Give run 2 a moment to block on the flock while run 1 still holds it.
    for _ in $(seq 1 10); do read -r -t 0.05 _ <> <(:) || true; done
    assert_eq "second run blocked while first holds flock" "ENTER" "$(cat "$events")"
    : >"$release1"
    local rc1=0 rc2=0
    wait "$p1" || rc1=$?
    wait "$p2" || rc2=$?
    assert_eq "first run rc" 0 "$rc1"
    assert_eq "second run rc" 0 "$rc2"
    assert_eq "strictly serialized order" $'ENTER\nEXIT\nENTER2\nEXIT2' "$(cat "$events")"
    assert_lacks "no overlap detected" "OVERLAP" "$(cat "$events")"
    rm -rf "$pkg1" "$pkg2" "$tmp_repo" "$cache_home" "$events" "$enter1" "$release1"
}

t_gate_mac_preserves_stderr_on_failure_and_subsequent_suites() {
    local pkg=$scratch/pkg-stderr tmp_repo=$scratch/stderr-repo cache_home=$scratch/stderr-cache sha
    local merr mrc
    mac_world required
    mkdir -p "$pkg" "$tmp_repo" "$cache_home"
    cp "$plugin_root/scripts/gate-mac.sh" "$pkg/gate-mac.sh"
    git -C "$tmp_repo" init -q -b main
    printf 'ok\n' >"$tmp_repo/README"
    git -C "$tmp_repo" add -A
    git -C "$tmp_repo" commit -q -m init
    sha=$(git -C "$tmp_repo" rev-parse HEAD)
    git -C "$tmp_repo" update-ref refs/codeo-gate/trial "$sha"
    git -C "$tmp_repo" bundle create -q "$pkg/repo.bundle" refs/codeo-gate/trial

    # Case 1: single failing suite emits its own stderr, FAIL line, and preserves non-infra exit code (2).
    printf 'only\x1ftrue\x1fecho "only-suite-err" >&2; exit 2\x1f\n' >"$pkg/suites.tsv"
    mrc=0
    merr=$(XDG_CACHE_HOME="$cache_home" PATH="$gate_path" sh "$pkg/gate-mac.sh" "$pkg" "$sha" "o-r" 2>&1 >/dev/null) || mrc=$?
    assert_eq "single failing suite rc" 2 "$mrc"
    assert_contains "single failing suite stderr" "only-suite-err" "$merr"
    assert_contains "single failing suite FAIL line" "gate-mac: suite only FAIL (exit 2)" "$merr"

    # Case 2: two suites — first passes, second writes to stderr and fails.
    rm -rf "$pkg/repo"
    printf 'first\x1ftrue\x1ftrue\x1f\nsecond\x1ftrue\x1fecho "second-suite-err" >&2; exit 4\x1f\n' >"$pkg/suites.tsv"
    mrc=0
    merr=$(XDG_CACHE_HOME="$cache_home" PATH="$gate_path" sh "$pkg/gate-mac.sh" "$pkg" "$sha" "o-r" 2>&1 >/dev/null) || mrc=$?
    assert_eq "second failing suite rc" 4 "$mrc"
    assert_contains "second failing suite stderr" "second-suite-err" "$merr"
    assert_contains "second failing suite FAIL line" "gate-mac: suite second FAIL (exit 4)" "$merr"

    # Case 3: mapped infra exit code (3) still maps to 1 while emitting FAIL line and stderr.
    rm -rf "$pkg/repo"
    printf 'first\x1ftrue\x1ftrue\x1f\nsecond\x1ftrue\x1fecho "mapped-suite-err" >&2; exit 3\x1f\n' >"$pkg/suites.tsv"
    mrc=0
    merr=$(XDG_CACHE_HOME="$cache_home" PATH="$gate_path" sh "$pkg/gate-mac.sh" "$pkg" "$sha" "o-r" 2>&1 >/dev/null) || mrc=$?
    assert_eq "mapped failing suite rc" 1 "$mrc"
    assert_contains "mapped failing suite stderr" "mapped-suite-err" "$merr"
    assert_contains "mapped failing suite FAIL line" "gate-mac: suite second FAIL (exit 3)" "$merr"

    rm -rf "$pkg" "$tmp_repo" "$cache_home"
}

cases=(
    t_mac_required_pass
    t_the_mac_pipeline_starts_with_setsid_wait
    t_mac_required_failure_exit_1
    t_mac_advisory_failure_is_noted_and_merges
    t_mac_off_makes_no_ssh_call
    t_mac_unreachable_required_exit_4_label_kept
    t_mac_unreachable_advisory_is_noted
    t_mac_without_bash_43_is_infra
    t_mac_without_flock_is_infra
    t_mac_timeout_is_infra
    t_mac_timeout_kill_137_is_infra
    t_the_mac_log_tail_on_stderr_has_no_control_characters
    t_a_failing_mac_check_beats_nothing_but_a_failing_suite_wins
    t_a_pr_without_mac_check_is_a_mac_failure
    t_a_mac_check_exiting_127_is_a_mac_failure
    t_a_mac_check_exiting_3_124_or_255_is_a_mac_failure_not_infrastructure
    t_mac_check_ignoring_term_is_killed_after_grace
    t_mac_check_does_not_inherit_fd_3
    t_a_timeout_without_foreground_runs_unbounded
    t_mac_runs_beside_the_linux_suite
    t_a_mac_failure_stops_nothing_early_but_the_suite_failure_cancels_the_mac
    t_mac_temp_files_removed_after_term
    t_a_suite_failure_stops_the_remote_job_and_removes_its_directory
    t_a_healthy_remote_job_is_not_stopped_by_the_watchdog
    t_the_remote_command_ends_its_job_when_stdin_closes
    t_the_local_bundle_is_removed_on_every_path
    t_the_bundle_is_complete
    t_gate_mac_runs_standalone_with_the_stream_as_the_mac_gets_it
    t_gate_mac_sanitizes_suite_env
    t_gate_mac_serializes_concurrent_runs_with_flock
    t_gate_mac_preserves_stderr_on_failure_and_subsequent_suites
)
for c in "${cases[@]}"; do
    case_desc=$c
    rm -rf "$scratch/work" "$scratch/origin.git" "$scratch/stubs" "$scratch/ghstate" "$scratch/pkg" "$scratch/pkg2" "$scratch/bundle-only" "$scratch/mac-started" "$scratch/remote-started" "$scratch/mac-pid" "$scratch/mac-pid.tmp" "$scratch/mac-done" "$scratch/pkg.tar" "$scratch/stdin"
    [[ -z ${GATE_TRACE:-} ]] || echo "case $c" >&2
    "$c"
done

if ((failures > 0)); then
    echo "$failures failure(s)"
    exit 1
fi
echo "all cases passed"
