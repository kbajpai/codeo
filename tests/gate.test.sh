#!/usr/bin/env bash
# Exercises scripts/gate.sh: argument handling, the effective settings and their validation, the
# refusal of a merging run unless gate.mode is "local", and the flock lock with its gate.run file.
# Uses scratch repositories and stubs for gh, ssh and sleep; makes no network call.
#
#   gate.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
# shellcheck disable=SC2154  # out, err, rc, work and stubs are set by fixtures/gate-lib.sh
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"
unset CODEO_TEST_TIMES CODEO_TEST_PROGRESS CODEO_TEST_TIMEOUT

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
# shellcheck source=portable-helpers.sh
source "$plugin_root/tests/portable-helpers.sh"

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
        for s in run next watch queue unqueue status settings; do
            assert_contains "$flag lists $s" "$s" "$out"
        done
    done
}

t_settings_defaults() {
    gate_setup
    gate_run settings
    assert_eq "rc" 0 "$rc"
    assert_eq "settings" $'mode=github\nmacHost=\nmacMode=off\nlinuxHost=\nlinuxMode=off\nprReview=off\nlabel=ready-to-merge' "$out"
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
        gate_pr 7
        gate_run run 7 --dry-run
        assert_eq "dry-run not refused [$cfg]" 0 "$rc"
        assert_eq "dry-run writes nothing [$cfg]" "" "$(gh_writes)"
        gate_run status
        assert_eq "status not refused [$cfg]" 0 "$rc"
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
    gate_pr 7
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
    assert_contains "holder named" "busy: PR #9 by pid 4242" "$out"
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
    gate_pr 7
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
            printf 'held=%s run=%s\n' "$held" "$(tr '\n' ' ' 2>/dev/null <"$st/gate.run" || true)"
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

# Runs the gate in a sourced shell with run_gates replaced by the body $1, so a test can look inside a run.
run_with_gates() {
    local body=$1 shift_args=("${@:2}")
    out=$(
        cd "$work"
        export PATH="$gate_path"
        # shellcheck source=../scripts/gate.sh
        source "$plugin_root/scripts/gate.sh"
        eval "run_gates() { $body; }"
        main run "${shift_args[@]}" 2>"$scratch/err"
    ) && rc=0 || rc=$?
    err=$(<"$scratch/err")
}

assert_clean() {
    local label=$1
    assert_eq "$label: worktrees" 1 "$(git -C "$work" worktree list | wc -l)"
    assert_eq "$label: refs" "" "$(git -C "$work" for-each-ref refs/codeo-gate)"
    assert_eq "$label: no dirs" "" "$(find "$(state_dir)" -maxdepth 1 \( -name 'main-*' -o -name 'trial-*' \))"
}

# Puts a git wrapper first on PATH: it logs "worktree add" calls to $stubs/git-wt.log and, when FAKE_MERGE_FAIL
# is set, fails any merge with a non-conflict error.
install_git_wrapper() {
    local real
    real=$(PATH="$scratch/mirror" command -v git)
    cat >"$stubs/git" <<WRAP
#!/usr/bin/env bash
for a in "\$@"; do
    [[ \$a == worktree ]] && w=1
    [[ \$a == add && -n \${w:-} ]] && echo "\$*" >>"$stubs/git-wt.log"
    if [[ \$a == merge && -n \${FAKE_MERGE_FAIL:-} ]]; then
        echo "fatal: forced merge failure" >&2
        exit 128
    fi
done
exec "$real" "\$@"
WRAP
    chmod +x "$stubs/git"
}

t_refused_prs_exit_2() {
    gate_setup '{"mode":"local"}'
    install_git_wrapper
    local spec n=10 label filter
    for spec in 'closed|.state="CLOSED"' 'draft|.isDraft=true' 'wrong base|.baseRefName="dev"' \
        'fork|.isCrossRepository=true'; do
        label=${spec%%|*}
        filter=${spec#*|}
        n=$((n + 1))
        gate_pr "$n"
        gh_pr_edit "$n" "$filter"
        gate_run run "$n" --dry-run
        assert_eq "$label rc" 2 "$rc"
        assert_contains "$label refused" "codeo gate: refused" "$err"
        assert_eq "$label: no worktree was made" "" "$(cat "$stubs/git-wt.log" 2>/dev/null)"
        # A --dry-run never posts a status, so only a merging run can show that a refusal posts none.
        gate_run run "$n"
        assert_eq "$label, merging run rc" 2 "$rc"
        assert_eq "$label: no status written" "" "$(gh_statuses)"
    done
    n=$((n + 1))
    gate_pr "$n"
    gh_perm dev read
    gate_run run "$n" --dry-run
    assert_eq "read permission rc" 2 "$rc"
    assert_contains "read permission named" '"read"' "$err"
    assert_eq "read permission: no worktree was made" "" "$(cat "$stubs/git-wt.log" 2>/dev/null)"
    gh_perm dev triage
    gate_run run "$n"
    assert_eq "triage rc" 2 "$rc"
    assert_eq "triage: no worktree was made" "" "$(cat "$stubs/git-wt.log" 2>/dev/null)"
    assert_eq "triage: no status written" "" "$(gh_statuses)"
    assert_eq "no gh write" "" "$(gh_writes)"
    assert_clean "refused"
}

t_permission_levels_accepted() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    local p
    for p in write maintain admin; do
        gh_perm dev "$p"
        gate_run run 7 --dry-run
        assert_eq "$p rc" 0 "$rc"
    done
}

t_permission_read_failure_fails_closed() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gh_perm dev fail
    gate_run run 7 --dry-run
    assert_eq "rc" 4 "$rc"
    assert_contains "says failing closed" "failing closed" "$err"
    assert_clean "failed read"
}

t_gh_pr_view_failure_is_infra_4() {
    gate_setup '{"mode":"local"}'
    gate_run run 99 --dry-run
    assert_eq "rc" 4 "$rc"
    assert_contains "prefix" "codeo gate: " "$err"
}

t_head_differs_between_api_and_fetch_exit_3() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gh_pr_edit 7 '.headRefOid="'"$(printf '%040d' 1)"'"'
    gate_run run 7 --dry-run
    assert_eq "rc" 3 "$rc"
    assert_contains "says moved" "moved" "$err"
    assert_eq "no gh write" "" "$(gh_writes)"
    assert_clean "moved head"
}

t_trial_merge_conflict_exit_1_and_main_untouched() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 README=from-the-pr
    echo changed-on-main >"$work/README"
    git -C "$work" commit -q -am "main moves"
    git -C "$work" push -q origin main 2>/dev/null
    local before after
    before=$(git -C "$scratch/origin.git" rev-parse main)
    gate_run run 7 --dry-run
    after=$(git -C "$scratch/origin.git" rev-parse main)
    assert_eq "rc" 1 "$rc"
    assert_contains "conflicting file named" "README" "$err"
    assert_eq "origin main untouched" "$before" "$after"
    assert_eq "work main untouched" "$before" "$(git -C "$work" rev-parse main)"
    assert_clean "conflict"
}

t_dry_run_builds_the_trial_merge_and_cleans_up() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 extra.txt=hello
    local st seen
    st=$(state_dir)
    # shellcheck disable=SC2016  # the body is evaluated later, inside the run
    run_with_gates 'git worktree list; echo "refs: $(git for-each-ref --format="%(refname)" refs/codeo-gate | tr "\n" " ")";
        echo "trial: $(cat "$trial_wt/extra.txt") parents=$(git -C "$trial_wt" rev-list --parents -n 1 HEAD | wc -w)";
        echo "author: $(git -C "$trial_wt" log -1 --format=%an)"; echo "mainwt: $(git -C "$main_wt" rev-parse HEAD)=$BASE_SHA"' 7 --dry-run
    seen=$out
    assert_eq "rc" 0 "$rc"
    assert_contains "main worktree listed" "$st/main-" "$seen"
    assert_contains "trial worktree listed" "$st/trial-7" "$seen"
    assert_contains "ref made" "refs/codeo-gate/pr-7" "$seen"
    assert_contains "trial holds the PR file" "trial: hello parents=3" "$seen"
    assert_contains "gate identity" "author: codeo-gate" "$seen"
    assert_clean "after dry-run"
    assert_eq "no gh write" "" "$(gh_writes)"
    assert_eq "work tree has no PR file" "no" "$([[ -e $work/extra.txt ]] && echo yes || echo no)"
}

t_term_mid_run_cleans_up() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    local fifo=$scratch/term.fifo ready=$scratch/term.ready pid
    mkfifo "$fifo"
    cat >"$scratch/term-driver.sh" <<DRIVER
cd "$work"
export PATH="$gate_path"
source "$plugin_root/scripts/gate.sh"
run_gates() { : >"$ready"; read -r -t 60 _ <>"$fifo" 9>&- & wait \$!; }
main run 7 --dry-run
DRIVER
    bash "$scratch/term-driver.sh" >/dev/null 2>&1 &
    pid=$!
    for _ in $(seq 1 200); do
        [[ -e $ready ]] && break
        sleep 0.05
    done
    assert_eq "run reached the gates" yes "$([[ -e $ready ]] && echo yes || echo no)"
    assert_eq "worktrees exist mid-run" 3 "$(git -C "$work" worktree list | wc -l)"
    kill -TERM "$pid"
    local wrc=0
    wait "$pid" || wrc=$?
    assert_eq "exit code of a TERMed run" 143 "$wrc"
    assert_clean "after TERM"
    assert_eq "gate.run removed" no "$([[ -e $(state_dir)/gate.run ]] && echo yes || echo no)"
    flock -n "$(state_dir)/gate.lock" true || {
        echo "FAIL: $case_desc — lock still held after TERM"
        failures=$((failures + 1))
    }
    echo x >"$fifo" # release the orphaned reader, if any
}

t_stale_worktrees_of_a_crashed_run_are_swept() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    local st
    st=$(state_dir)
    mkdir -p "$st"
    git -C "$work" worktree add -q --detach "$st/trial-3" main
    git -C "$work" worktree add -q --detach "$st/main-deadbeef" main
    git -C "$work" update-ref refs/codeo-gate/pr-3 main
    # shellcheck disable=SC2016  # the body is evaluated later, inside the run
    run_with_gates 'git worktree list; echo "refs: $(git for-each-ref --format="%(refname)" refs/codeo-gate | tr "\n" " ")"' 7 --dry-run
    assert_eq "rc" 0 "$rc"
    assert_lacks "stale trial-3 swept before the run" "trial-3" "$out"
    assert_lacks "stale main-deadbeef swept before the run" "main-deadbeef" "$out"
    assert_lacks "stale ref swept before the run" "pr-3" "$out"
    assert_contains "current trial-7 present" "trial-7" "$out"
    assert_contains "current main worktree present" "$st/main-" "$out"
    assert_eq "exactly three worktrees inside the run" 3 "$(grep -c 'detached HEAD\|\[main\]' <<<"$out")"
    assert_clean "after sweep"
}

t_non_conflict_merge_failure_is_infra_4() {
    gate_setup '{"mode":"local"}'
    install_git_wrapper
    gate_pr 7
    FAKE_MERGE_FAIL=1 gate_run run 7 --dry-run
    assert_eq "rc" 4 "$rc"
    assert_contains "message" "codeo gate: trial merge failed: fatal: forced merge failure" "$err"
    assert_lacks "not called a conflict" "conflict" "$err"
    assert_eq "no gh write" "" "$(gh_writes)"
    assert_clean "merge failure"
}

gate_log_names() { awk '{print $1}' "$GATE_LOG" | tr '\n' ' '; }

t_dry_run_green_runs_the_gates_in_order() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gate_run run 7 --dry-run
    assert_eq "rc" 0 "$rc"
    assert_eq "order" "QC_VERDICT CONTAINERS SHELLCHECK TESTS " "$(gate_log_names)"
    local st qc
    st=$(state_dir)
    qc=$(sed -n 1p "$GATE_LOG")
    assert_contains "qc-verdict script from plugin root" " $scratch/root/scripts/qc-verdict.sh $st/trial-7 " "$qc"
    assert_contains "qc args" " $(git -C "$scratch/origin.git" rev-parse main) $(jq -r .headRefOid "$GH_STATE/pr-7.json")" "$qc"
    assert_contains "containers in trial" " $st/trial-7 --check" "$(sed -n 2p "$GATE_LOG")"
    assert_contains "shellcheck in trial" " $st/trial-7" "$(sed -n 3p "$GATE_LOG")"
    assert_contains "suite in trial" " $st/trial-7" "$(sed -n 4p "$GATE_LOG")"
    assert_eq "no gh write" "" "$(gh_writes)"
    assert_clean "green"
}

t_qc_verdict_failure_stops_the_rest() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 FAIL_QC_VERDICT=
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    assert_eq "only qc-verdict ran" "QC_VERDICT " "$(gate_log_names)"
    assert_contains "label removed" "pr edit 7 --repo o/r --remove-label ready-to-merge" "$(gh_calls)"
    assert_eq "one comment" 1 "$(gh_calls | grep -c '^pr comment')"
    local body
    body=$(<"$(state_dir)/logs/7/comment.md")
    assert_contains "marker" "<!-- codeo-gate -->" "$body"
    assert_contains "log tail" "log line from QC_VERDICT" "$body"
    assert_contains "table" "| containers | skip |" "$body"
    assert_contains "table fail" "| qc-verdict | fail |" "$body"
    assert_clean "qc failure"
}

t_containers_check_failure() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 FAIL_CONTAINERS=
    gate_run run 7 --no-merge
    assert_eq "rc" 1 "$rc"
    assert_eq "stops after containers" "QC_VERDICT CONTAINERS " "$(gate_log_names)"
    assert_contains "failing gate named" "containers" "$(<"$(state_dir)/logs/7/comment.md")"
    assert_eq "one edit" 1 "$(gh_calls | grep -c '^pr edit')"
}

t_suite_failure() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 "FAIL_TESTS=" "tests/run.sh=$(printf 'for i in $(seq 1 100); do echo "suite line $i"; done\nexit 1')"
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    local body
    body=$(<"$(state_dir)/logs/7/comment.md")
    assert_contains "last line kept" "suite line 100" "$body"
    assert_lacks "line 60 dropped" "suite line 60" "$body"
    assert_eq "40 lines in the fence" 40 "$(grep -c '^suite line' <<<"$body")"
}

t_tests_gate_runs_without_host_codeo_variables() {
    gate_setup '{"mode":"local","macMode":"off"}'
    gate_pr 7 "tests/run.sh=$(printf 'env | grep "^CODEO_" | sort > "%s/env.seen"' "$scratch")"
    out=$(cd "$work" && CODEO_GATE_MAC_HOST=nowhere.invalid CODEO_SBX=true CODEO_TEST_JOBS=3 PATH="$gate_path" bash "$gate_bin" run 7 2>"$scratch/err") && rc=0 || rc=$?
    assert_eq "rc" 0 "$rc"
    assert_eq "only the runner's knobs survive" $'CODEO_TEST_JOBS=3\nCODEO_TEST_PROGRESS=1' "$(<"$scratch/env.seen")"
}

t_a_pr_cannot_replace_the_qc_verdict_script() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 scripts/qc-verdict.sh="exit 0" FAIL_QC_VERDICT=
    gate_run run 7 --dry-run
    assert_eq "rc" 1 "$rc"
    assert_eq "plugin's copy ran and failed" "QC_VERDICT " "$(gate_log_names)"
    assert_contains "script path is under plugin root" " $scratch/root/scripts/qc-verdict.sh " "$(sed -n 1p "$GATE_LOG")"
}

t_dry_run_failure_makes_no_github_write() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 FAIL_SHELLCHECK=
    gate_run run 7 --dry-run
    assert_eq "rc" 1 "$rc"
    assert_eq "no gh write" "" "$(gh_writes)"
    assert_contains "stderr names the gate" "shellcheck failed" "$err"
}

t_conflict_now_removes_the_label_and_comments() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 README=from-the-pr
    echo changed-on-main >"$work/README"
    git -C "$work" commit -q -am "main moves"
    git -C "$work" push -q origin main 2>/dev/null
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    assert_contains "label removed" "pr edit 7 --repo o/r --remove-label ready-to-merge" "$(gh_calls)"
    assert_contains "comment" "pr comment 7 --repo o/r --body-file" "$(gh_calls)"
    assert_contains "marker and files" "README" "$(<"$(state_dir)/logs/7/comment.md")"
    assert_eq "no gate ran" "" "$(gate_log_names)"
}

t_term_mid_gate_cleans_up() {
    gate_setup '{"mode":"local"}'
    local fifo=$scratch/gterm.fifo ready=$scratch/gterm.ready pid
    mkfifo "$fifo"
    gate_pr 7 "tests/run.sh=: >$ready; read -r -t 60 _ <>$fifo"
    (cd "$work" && PATH="$gate_path" exec bash "$plugin_root/scripts/gate.sh" run 7 >/dev/null 2>&1) &
    pid=$!
    for _ in $(seq 1 200); do
        [[ -e $ready ]] && break
        sleep 0.05
    done
    assert_eq "suite is running" yes "$([[ -e $ready ]] && echo yes || echo no)"
    kill -TERM "$pid"
    local wrc=0
    wait "$pid" || wrc=$?
    assert_eq "exit code" 143 "$wrc"
    assert_clean "after TERM in a gate"
    assert_eq "states" "pending " "$(status_states)"
    flock -n "$(state_dir)/gate.lock" true || {
        echo "FAIL: $case_desc — lock still held after TERM"
        failures=$((failures + 1))
    }
}

pid_is_sleep() {
    local info
    info=$(ps -o stat=,args= -p "$1" 2>/dev/null) || return 1
    info=${info#"${info%%[![:space:]]*}"}
    [[ $info != Z* && $info == *"sleep 61.457"* ]]
}

t_term_kills_the_gates_grandchildren() {
    gate_setup '{"mode":"local"}'
    local pidfile=$scratch/gc.pid pid gpid=''
    # a real sleep is needed: the stub sleep on the gate PATH exits at once
    gate_pr 7 "tests/run.sh=bash -c 'echo \$\$ >\"$pidfile.tmp\" && mv \"$pidfile.tmp\" \"$pidfile\"; exec $(PATH="$scratch/mirror" command -v sleep) 61.457' & wait"
    (cd "$work" && PATH="$gate_path" exec bash "$plugin_root/scripts/gate.sh" run 7 --dry-run >/dev/null 2>&1) &
    pid=$!
    for _ in $(seq 1 600); do
        [[ -s $pidfile ]] && break
        read -r -t 0.05 _ <> <(:) || true
    done
    assert_eq "suite is running" yes "$([[ -s $pidfile ]] && echo yes || echo no)"
    if [[ -s $pidfile ]]; then
        gpid=$(<"$pidfile")
        for _ in $(seq 1 600); do
            pid_is_sleep "$gpid" && break
            read -r -t 0.05 _ <> <(:) || true
        done
    fi
    assert_eq "grandchild alive before TERM" yes "$([[ -n $gpid ]] && pid_is_sleep "$gpid" && echo yes || echo no)"
    kill -TERM "$pid"
    local wrc=0
    wait "$pid" || wrc=$?
    assert_eq "exit code" 143 "$wrc"
    assert_clean "after TERM with a grandchild"
    assert_eq "grandchild gone" no "$([[ -n $gpid ]] && pid_is_sleep "$gpid" && echo yes || echo no)"
    flock -n "$(state_dir)/gate.lock" true || {
        echo "FAIL: $case_desc — lock still held"
        failures=$((failures + 1))
    }
}

t_repository_path_with_a_space() {
    gate_setup '{"mode":"local"}'
    mv "$work" "$scratch/my work"
    work="$scratch/my work"
    git -C "$work" remote set-url origin "$scratch/origin.git"
    gate_pr 7
    gate_run run 7 --dry-run
    assert_eq "rc" 0 "$rc"
    assert_eq "all four gates ran" "QC_VERDICT CONTAINERS SHELLCHECK TESTS " "$(gate_log_names)"
}

origin_main() { git -C "$scratch/origin.git" rev-parse main; }

# a suite that moves the PR head on GitHub while it runs
move_head_script() {
    printf 'jq '\''.headRefOid="%s"'\'' "%s/pr-7.json" >"%s/x" && mv "%s/x" "%s/pr-7.json"\n' \
        "$(printf '%040d' 7)" "$GH_STATE" "$GH_STATE" "$GH_STATE" "$GH_STATE"
}

# a suite that pushes a new commit to the scratch origin's main while it runs
move_main_script() {
    # shellcheck disable=SC2016  # evaluated by the PR's suite
    echo 'c=$(GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com git commit-tree "HEAD^{tree}" -p refs/codeo-gate/base -m moved) && git push -q "$(git remote get-url origin)" "$c:refs/heads/main"'
}

t_green_run_merges_with_match_head_commit() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    local head
    head=$(jq -r .headRefOid "$GH_STATE/pr-7.json")
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_contains "merge call" "pr merge 7 --squash --delete-branch --match-head-commit $head --repo o/r" "$(gh_calls)"
    assert_eq "one merge" 1 "$(gh_calls | grep -c '^pr merge')"
    assert_eq "one comment" 1 "$(gh_calls | grep -c '^pr comment')"
    assert_eq "comment after merge" "pr merge pr comment" "$(gh_writes | awk '{print $1" "$2}' | tr '\n' ' ' | sed 's/ $//')"
    local body
    body=$(gh_comments 7)
    assert_contains "base sha" "$(origin_main)" "$body"
    assert_contains "head sha" "$head" "$body"
    assert_contains "wall" "wall time" "$body"
    assert_contains "qc-verdict row" "| qc-verdict | pass |" "$body"
    assert_contains "containers row" "| containers | pass |" "$body"
    assert_contains "shellcheck row" "| shellcheck | pass |" "$body"
    assert_contains "tests row" "| tests | pass |" "$body"
    assert_contains "merged" "validated and merged" "$body"
    assert_lacks "no label removal" "remove-label" "$(gh_calls)"
    assert_clean "merged"
}

status_states() { gh_statuses | awk '{print $2}' | uniq | tr '\n' ' '; }

t_green_run_posts_pending_then_success_before_the_merge() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    local head success_line merge_line
    head=$(jq -r .headRefOid "$GH_STATE/pr-7.json")
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "states" "pending success " "$(status_states)"
    assert_eq "every status on the head" "$head" "$(gh_statuses | awk '{print $1}' | sort -u)"
    success_line=$(gh_calls | grep -n 'state=success' | cut -d: -f1 || true)
    merge_line=$(gh_calls | grep -n '^pr merge' | cut -d: -f1 || true)
    assert_eq "success before the merge" yes "$([[ -n $success_line && -n $merge_line ]] && ((success_line < merge_line)) && echo yes || echo no)"
    assert_contains "context" "context=codeo/gate" "$(gh_calls)"
}

t_gate_failure_posts_failure() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 FAIL_TESTS=
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    assert_eq "states" "pending failure " "$(status_states)"
    assert_contains "description" "gate tests failed" "$(gh_statuses)"
}

t_conflict_posts_failure() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 README=from-the-pr
    echo changed-on-main >"$work/README"
    git -C "$work" commit -q -am "main moves"
    git -C "$work" push -q origin main 2>/dev/null
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    assert_eq "states" "pending failure " "$(status_states)"
}

t_no_merge_never_posts_success() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gate_run run 7 --no-merge
    assert_eq "rc" 0 "$rc"
    assert_eq "states" "pending " "$(status_states)"
    assert_contains "description" "validated with --no-merge; not merged" "$(gh_statuses)"
}

t_dry_run_posts_no_status() {
    local files
    for files in '' 'FAIL_TESTS='; do
        gate_setup '{"mode":"local"}'
        gate_pr 7 ${files:+"$files"}
        gate_run run 7 --dry-run
        assert_eq "no status [$files]" "" "$(gh_statuses)"
        assert_eq "no gh write [$files]" "" "$(gh_writes)"
    done
}

t_moved_leaves_pending() {
    local mover
    for mover in move_head_script move_main_script; do
        gate_setup '{"mode":"local"}'
        gate_pr 7 "tests/run.sh=$("$mover")"
        gate_run run 7
        assert_eq "$mover rc" 3 "$rc"
        assert_eq "$mover states" "pending " "$(status_states)"
        assert_contains "$mover description" "re-validation pending" "$(gh_statuses)"
    done
}

t_status_description_is_capped_at_140() {
    gate_setup '{"mode":"local"}'
    (
        cd "$work"
        export PATH="$gate_path"
        # shellcheck source=../scripts/gate.sh
        source "$plugin_root/scripts/gate.sh"
        # shellcheck disable=SC2034  # read by gate_status
        gate_repo=o/r
        # shellcheck disable=SC2034
        gate_status_sha=$(printf 'a%.0s' {1..40})
        gate_status error "$(printf 'x%.0s' {1..300})"
    ) || true
    local desc
    desc=$(gh_statuses | cut -d' ' -f3-)
    assert_eq "length" 140 "${#desc}"
}

t_success_write_failure_exit_4_nothing_merged() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    : >"$GH_STATE/status-fail-success"
    gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_eq "no merge" 0 "$(gh_calls | grep -c '^pr merge')"
    assert_eq "label kept" 0 "$(gh_calls | grep -c '^pr edit')"
    assert_contains "stderr" "could not post the codeo/gate success status" "$err"
    assert_contains "GitHub's message" "HTTP 403" "$err"
    assert_eq "states" "pending success error " "$(status_states)"
}

t_pending_write_failure_is_a_warning() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    echo 'gh: bad gateway (HTTP 502)' >"$GH_STATE/status-fail-pending"
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "merged" 1 "$(gh_calls | grep -c '^pr merge')"
    assert_contains "warning" "warning: could not post the codeo/gate pending status" "$err"
}

t_pending_permission_failure_exits_4_before_gates() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    : >"$GH_STATE/status-fail-pending"
    gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_eq "no gates ran" 0 "$(wc -l <"$GATE_LOG" | tr -d ' ')"
    assert_eq "no merge" 0 "$(gh_calls | grep -c '^pr merge')"
    assert_eq "only pending attempted" "pending " "$(status_states)"
    assert_contains "says stopping before gates" "stopping before gates" "$err"
    gate_run run 7 --dry-run
    assert_eq "dry-run rc" 0 "$rc"
    assert_eq "dry-run adds no status write" "pending " "$(status_states)"
}

t_failure_write_failure_changes_nothing_else() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 FAIL_TESTS=
    : >"$GH_STATE/status-fail-failure"
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    assert_contains "label removed" "pr edit 7 --repo o/r --remove-label ready-to-merge" "$(gh_calls)"
    assert_eq "one comment" 1 "$(gh_calls | grep -c '^pr comment')"
    assert_contains "warning" "warning: could not post the codeo/gate failure status" "$err"
}

t_infrastructure_exit_posts_error() {
    gate_setup '{"mode":"local","prReview":"required"}'
    gate_stub_review
    export REVIEW_EXIT=12
    gate_pr 7
    gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_eq "states" "pending error " "$(status_states)"
    assert_contains "description" "run stopped before the merge; not merged" "$(gh_statuses)"
}

t_merge_failure_overwrites_success() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    echo 'GraphQL: Pull request is not mergeable' >"$GH_STATE/merge-fail"
    gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_eq "states" "pending success error " "$(status_states)"
    assert_eq "not retried" 1 "$(gh_calls | grep -c '^pr merge')"
}

t_merge_head_moved_overwrites_success() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    echo 'GraphQL: Head branch was modified.' >"$GH_STATE/merge-fail"
    gate_run run 7
    assert_eq "rc" 3 "$rc"
    assert_eq "states" "pending success pending " "$(status_states)"
}

t_merge_retries_while_github_has_not_counted_the_status() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    echo 'the base branch policy prohibits the merge' >"$GH_STATE/merge-fail-once"
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "two merge calls" 2 "$(gh_calls | grep -c '^pr merge')"
    assert_eq "waited" 5 "$(cat "$stubs/sleep.log" 2>/dev/null)"
    assert_eq "states" "pending success " "$(status_states)"
}

t_merge_gives_up_after_three_retries() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    echo 'the base branch policy prohibits the merge' >"$GH_STATE/merge-fail"
    gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_eq "four merge calls" 4 "$(gh_calls | grep -c '^pr merge')"
    assert_eq "states" "pending success error " "$(status_states)"
}

# sighup_is_ignored: returns 0 iff SIGHUP is ignored on entry (POSIX non-interactive shells cannot
# re-trap a signal that was ignored when the shell started).
sighup_is_ignored() {
    local probe_rc=0
    bash -c 'trap "exit 42" HUP; kill -HUP $$ 2>/dev/null; exit 0' || probe_rc=$?
    [[ $probe_rc -ne 42 ]]
}

# signal_while_blocked <fifo> <marker> <signal>: starts `run 7`, signals it once the gh stub has touched
# $GH_STATE/<marker>, then releases the fifo (only then: with no reader the write would hang); sets wrc
# (or wrc=skip when $3 is HUP, SIGHUP is ignored on entry, and no tool can restore SIG_DFL).
signal_while_blocked() {
    local fifo=$GH_STATE/$1 marker=$GH_STATE/$2 pid probe_rc
    mkfifo "$fifo"
    if [[ $3 == HUP ]] && sighup_is_ignored; then
        probe_rc=0
        env --default-signal=HUP bash -c 'trap "exit 42" HUP; kill -HUP $$ 2>/dev/null; exit 0' >/dev/null 2>&1 || probe_rc=$?
        if [[ $probe_rc -eq 42 ]]; then
            (cd "$work" && exec env --default-signal=HUP PATH="$gate_path" bash "$plugin_root/scripts/gate.sh" run 7 >/dev/null 2>&1) &
            pid=$!
        else
            probe_rc=0
            if command -v perl >/dev/null 2>&1; then
                perl -e '$SIG{HUP} = "DEFAULT"; exec @ARGV' bash -c 'trap "exit 42" HUP; kill -HUP $$ 2>/dev/null; exit 0' >/dev/null 2>&1 || probe_rc=$?
            fi
            if [[ $probe_rc -eq 42 ]]; then
                (cd "$work" && exec perl -e '$SIG{HUP} = "DEFAULT"; $ENV{PATH} = shift; exec @ARGV' "$gate_path" bash "$plugin_root/scripts/gate.sh" run 7 >/dev/null 2>&1) &
                pid=$!
            else
                rm -f "$fifo"
                echo "SKIP: $case_desc — SIGHUP is ignored on entry and cannot be restored to default disposition"
                wrc=skip
                return 0
            fi
        fi
    else
        (cd "$work" && PATH="$gate_path" exec bash "$plugin_root/scripts/gate.sh" run 7 >/dev/null 2>&1) &
        pid=$!
    fi
    for _ in $(seq 1 200); do
        [[ -e $marker ]] && break
        sleep 0.05
    done
    assert_eq "$2" yes "$([[ -e $marker ]] && echo yes || echo no)"
    kill "-$3" "$pid" 2>/dev/null || true
    [[ ! -e $marker ]] || echo x >"$fifo"
    wrc=0
    wait "$pid" || wrc=$?
}

t_signal_after_success_overwrites_it() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    local wrc
    echo 'GraphQL: Pull request is not mergeable' >"$GH_STATE/merge-fail"
    signal_while_blocked merge-block merge-blocked TERM
    assert_eq "exit code" 143 "$wrc"
    assert_eq "states" "pending success error " "$(status_states)"
}

t_signal_during_merge_that_lands_keeps_success() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    local wrc
    : >"$GH_STATE/merge-lands-before-block"
    signal_while_blocked merge-block merge-blocked TERM
    assert_eq "exit code" 143 "$wrc"
    assert_eq "states keep success without error" "pending success " "$(status_states)"
}

t_signal_during_the_success_write_overwrites_it() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    local wrc
    signal_while_blocked status-block-success status-blocked TERM
    assert_eq "exit code" 143 "$wrc"
    assert_eq "no merge" 0 "$(gh_calls | grep -c '^pr merge')"
    assert_eq "states" "pending success error " "$(status_states)"
}

t_hangup_after_success_overwrites_it() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    local wrc
    echo 'GraphQL: Pull request is not mergeable' >"$GH_STATE/merge-fail"
    signal_while_blocked merge-block merge-blocked HUP
    if [[ $wrc == skip ]]; then
        return 0
    fi
    assert_eq "exit code" 129 "$wrc"
    assert_eq "states" "pending success error " "$(status_states)"
}

t_hangup_under_ignored_sighup_passes() {
    local out rc=0
    out=$(trap '' HUP; GATE_ONLY=t_hangup_after_success bash "$plugin_root/tests/gate.test.sh" 2>&1) || rc=$?
    assert_eq "ignored HUP rc" 0 "$rc"
    assert_contains "ignored HUP passed" "all cases passed" "$out"
}

t_main_moving_during_a_merge_retry_stops_the_merge() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    echo 'the base branch policy prohibits the merge' >"$GH_STATE/merge-fail-once"
    # main moves while the gate waits to retry
    printf '#!/usr/bin/env bash\n%s\n' "$(move_main_script)" >"$stubs/sleep"
    gate_run run 7
    assert_eq "rc" 3 "$rc"
    assert_eq "one merge call" 1 "$(gh_calls | grep -c '^pr merge')"
    assert_eq "states" "pending success pending " "$(status_states)"
}

t_no_merge_comments_but_never_merges() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gate_run run 7 --no-merge
    assert_eq "rc" 0 "$rc"
    assert_eq "no merge call" 0 "$(gh_calls | grep -c '^pr merge' || true)"
    assert_eq "one comment" 1 "$(gh_calls | grep -c '^pr comment')"
    assert_contains "says not merged" "validated, not merged" "$(gh_comments 7)"
}

t_no_merge_failure_removes_the_label_like_a_merging_run() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 FAIL_TESTS=
    gate_run run 7 --no-merge
    assert_eq "rc" 1 "$rc"
    assert_contains "label removed" "pr edit 7 --repo o/r --remove-label ready-to-merge" "$(gh_calls)"
    assert_eq "no merge" 0 "$(gh_calls | grep -c '^pr merge' || true)"
}

t_dry_run_never_merges_or_comments() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gate_run run 7 --dry-run
    assert_eq "rc" 0 "$rc"
    assert_eq "no gh write" "" "$(gh_writes)"
    # a moved head in a dry run is still exit 3 and still no write
    gate_setup '{"mode":"local"}'
    gate_pr 7 "tests/run.sh=$(move_head_script)"
    gate_run run 7 --dry-run
    assert_eq "moved rc" 3 "$rc"
    assert_eq "no gh write when moved" "" "$(gh_writes)"
}

t_head_moved_during_validation_exit_3() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 "tests/run.sh=$(move_head_script)"
    local before
    before=$(origin_main)
    gate_run run 7
    assert_eq "rc" 3 "$rc"
    assert_eq "no merge call" 0 "$(gh_calls | grep -c '^pr merge' || true)"
    assert_eq "label kept" 0 "$(gh_calls | grep -c '^pr edit' || true)"
    assert_eq "exactly one comment" 1 "$(gh_calls | grep -c '^pr comment')"
    assert_contains "re-validated" "re-validated" "$(gh_comments 7)"
    assert_eq "origin main untouched" "$before" "$(origin_main)"
    assert_clean "head moved"
}

t_origin_main_moved_during_validation_exit_3() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 "tests/run.sh=$(move_main_script)"
    local before
    before=$(origin_main)
    gate_run run 7
    assert_eq "rc" 3 "$rc"
    assert_eq "no merge call" 0 "$(gh_calls | grep -c '^pr merge' || true)"
    assert_eq "label kept" 0 "$(gh_calls | grep -c '^pr edit' || true)"
    assert_eq "exactly one comment" 1 "$(gh_calls | grep -c '^pr comment')"
    assert_contains "re-validated" "re-validated" "$(gh_comments 7)"
    assert_contains "stderr names main" "main moved" "$err"
    assert_eq "origin main only moved by the hook" "no" "$([[ $(origin_main) == "$before" ]] && echo yes || echo no)"
    assert_clean "main moved"
}

t_github_reports_a_head_mismatch_exit_3() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    echo "GraphQL: Head branch was modified. Review and try the merge again." >"$GH_STATE/merge-fail"
    local before
    before=$(origin_main)
    gate_run run 7
    assert_eq "rc" 3 "$rc"
    assert_eq "merge attempted once" 1 "$(gh_calls | grep -c '^pr merge')"
    assert_eq "label kept" 0 "$(gh_calls | grep -c '^pr edit' || true)"
    assert_eq "exactly one comment" 1 "$(gh_calls | grep -c '^pr comment')"
    assert_contains "re-validated" "re-validated" "$(gh_comments 7)"
    assert_eq "origin main untouched" "$before" "$(origin_main)"
}

t_a_merge_call_that_fails_after_merging_is_a_merge() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    echo "failed to delete local branch pr-7" >"$GH_STATE/merge-fail"
    : >"$GH_STATE/merge-lands"
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_contains "says it merged" "merged PR #7" "$out"
    assert_contains "names the failed call" "failed to delete local branch" "$err"
    assert_contains "proof comment posted" "validated and merged" "$(gh_comments 7)"
    assert_eq "label kept by the gate" 0 "$(gh_calls | grep -c '^pr edit' || true)"
}

t_any_other_merge_failure_exit_4_label_kept() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    echo "GraphQL: Pull request is not mergeable" >"$GH_STATE/merge-fail"
    local before
    before=$(origin_main)
    gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_contains "stderr" "codeo gate: gh pr merge failed for PR #7: GraphQL: Pull request is not mergeable" "$err"
    assert_eq "label kept" 0 "$(gh_calls | grep -c '^pr edit' || true)"
    assert_eq "no comment" 0 "$(gh_calls | grep -c '^pr comment' || true)"
    assert_eq "origin main untouched" "$before" "$(origin_main)"
    assert_clean "merge failure"
}

t_comment_failure_after_a_merge_is_a_warning() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    : >"$GH_STATE/comment-fail"
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "merged" 1 "$(gh_calls | grep -c '^pr merge')"
    assert_contains "warning" "codeo gate: warning: could not post the proof comment on PR #7" "$err"
}

t_origin_main_is_never_pushed_by_the_gate() {
    local before spec
    for spec in "" FAIL_TESTS= FAIL_QC_VERDICT=; do
        gate_setup '{"mode":"local"}'
        gate_pr 7 ${spec:+"$spec"}
        before=$(origin_main)
        gate_run run 7
        assert_eq "origin main after [$spec]" "$before" "$(origin_main)"
        assert_eq "no push to refs/heads" "" "$(git -C "$scratch/origin.git" for-each-ref refs/heads | grep -v ' commit.refs/heads/main$' || true)"
    done
}

t_comment_fence_outgrows_the_longest_backtick_run() {
    local f=$scratch/c.md log=$scratch/c.log body
    printf 'a\n`````\nb\n```\nc\n' >"$log"
    (
        cd "$work" 2>/dev/null || cd "$scratch"
        # shellcheck source=../scripts/gate.sh
        source "$plugin_root/scripts/gate.sh"
        gate_compose_comment "$f" "HEAD" "Last lines:" "$log"
    )
    body=$(<"$f")
    assert_contains "six-backtick fence" $'\n``````\na\n`````\nb\n```\nc\n``````' "$body"
    assert_contains "label" "Last lines:" "$body"
    printf 'plain\n' >"$log"
    (
        # shellcheck source=../scripts/gate.sh
        source "$plugin_root/scripts/gate.sh"
        gate_compose_comment "$f" "HEAD" "L:" "$log"
    )
    assert_contains "three-backtick minimum" $'\n```\nplain\n```' "$(<"$f")"
}

t_comment_body_is_capped_at_60000_bytes() {
    local f=$scratch/c.md log=$scratch/c.log i bytes
    for i in $(seq 1 3000); do echo "line $i $(printf 'x%.0s' $(seq 1 90))"; done >"$log"
    (
        # shellcheck source=../scripts/gate.sh
        source "$plugin_root/scripts/gate.sh"
        gate_compose_comment "$f" "HEAD" "L:" "$log" 3000
    )
    bytes=$(wc -c <"$f" | tr -d ' ')
    assert_eq "cap respected" 1 "$((bytes <= 60000))"
    assert_eq "cap is used" 1 "$((bytes > 50000))"
    assert_contains "truncated marker" "[truncated]" "$(<"$f")"
    assert_contains "tail kept" "line 3000 " "$(<"$f")"
    assert_lacks "head of the log dropped" "line 1 x" "$(<"$f")"
}

t_failure_comment_uses_the_shared_fence_and_cap() {
    gate_setup '{"mode":"local"}'
    # 40 log lines of 2000 bytes (80000 in all), the last one a run of six backticks
    gate_pr 7 FAIL_TESTS= "tests/run.sh=$(printf 'for i in $(seq 1 39); do printf "row %%s " "$i"; head -c 2000 /dev/zero | tr "\\0" y; echo; done; echo "\`\`\`\`\`\`"; exit 1')"
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    local body
    body=$(gh_comments 7)
    assert_eq "capped" 1 "$(($(printf '%s' "$body" | wc -c) <= 60001))"
    assert_contains "truncated" "[truncated]" "$body"
    assert_contains "fence longer than the six in the log" $'\n```````\n' "$body"
    assert_contains "end of the log kept" $'\n``````\n```````' "$body"
}

t_head_differs_between_api_and_fetch_comments_once_and_keeps_the_label() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gh_pr_edit 7 '.headRefOid="'"$(printf '%040d' 1)"'"'
    gate_run run 7
    assert_eq "rc" 3 "$rc"
    assert_eq "label kept" 0 "$(gh_calls | grep -c '^pr edit' || true)"
    assert_eq "exactly one comment" 1 "$(gh_calls | grep -c '^pr comment')"
    assert_contains "re-validated" "re-validated" "$(gh_comments 7)"
    assert_eq "no merge" 0 "$(gh_calls | grep -c '^pr merge' || true)"
    assert_clean "moved head"
}

t_unknown_flag_merge_failure_is_exit_4_not_a_head_move() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    echo "unknown flag: --match-head-commit" >"$GH_STATE/merge-fail"
    gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_eq "no comment" 0 "$(gh_calls | grep -c '^pr comment' || true)"
    assert_eq "label kept" 0 "$(gh_calls | grep -c '^pr edit' || true)"
}

t_compose_comment_leaves_lc_all_alone() {
    local f=$scratch/c.md log=$scratch/c.log got
    echo hi >"$log"
    got=$(
        unset LC_ALL
        # shellcheck source=../scripts/gate.sh
        source "$plugin_root/scripts/gate.sh"
        gate_compose_comment "$f" "HEAD" "L:" "$log"
        echo "[${LC_ALL-unset}]"
    )
    assert_eq "LC_ALL untouched" "[unset]" "$got"
}

t_run_pr_resets_the_previous_results() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    out=$(
        cd "$work"
        export PATH="$gate_path"
        # shellcheck source=../scripts/gate.sh
        source "$plugin_root/scripts/gate.sh"
        # shellcheck disable=SC2034  # read by run_pr
        RES_mac=pass SECS_mac=9 RES_review=pass RES_tests=fail
        gate_settings
        # shellcheck disable=SC2034  # read by run_pr
        gate_state=$(gate_state_dir)
        gate_prereqs
        gate_lock_take 7
        run_pr 7 dry-run >/dev/null 2>&1
        echo "mac=[${RES_mac:-}] review=[${RES_review:-}] tests=[${RES_tests:-}]"
    )
    assert_eq "stale results gone" "mac=[] review=[] tests=[pass]" "$out"
}

# Replaces the sleep stub: logs its arguments to $stubs/sleep.log and, at its <n>th call, sends TERM to its
# parent (the watch loop), which is how a test ends `gate watch`.
install_watch_sleep() {
    cat >"$stubs/sleep" <<SLEEP
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$stubs/sleep.log"
n=\$(wc -l <"$stubs/sleep.log")
if ((n >= $1)); then kill -TERM "\$PPID"; fi
exit 0
SLEEP
    chmod +x "$stubs/sleep"
}
# Replaces the sleep stub: logs to $stubs/sleep.log, runs the shell command $1 (in the watch loop's cwd and
# environment) at its first call and sends TERM to its parent at its third, so an unfixed `gate watch` ends by
# TERM and never hangs.
install_mutating_sleep() {
    cat >"$stubs/sleep" <<SLEEP
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$stubs/sleep.log"
n=\$(wc -l <"$stubs/sleep.log")
if ((n == 1)); then $1; fi
if ((n >= 3)); then kill -TERM "\$PPID"; fi
exit 0
SLEEP
    chmod +x "$stubs/sleep"
}
# gate_run for the watch cases: bounded, so a regression cannot hang the suite.
watch_run() {
    out=$(cd "$work" && PATH="$gate_path" timeout 20 bash "$gate_bin" watch --interval 5 2>"$scratch/err") && rc=0 || rc=$?
    err=$(<"$scratch/err")
}
sleep_calls() { [[ -f $stubs/sleep.log ]] && wc -l <"$stubs/sleep.log" || echo 0; }
list_calls() { gh_calls | grep -c '^pr list' || true; }
lock_is_free() {
    flock -n "$(state_dir)/gate.lock" true || {
        echo "FAIL: $case_desc — lock still held"
        failures=$((failures + 1))
    }
}

t_next_runs_the_oldest_labelled_pr() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gate_pr 8
    gh_queue "7:2026-01-02T00:00:00Z" "8:2026-01-01T00:00:00Z"
    gate_run next
    assert_eq "rc" 0 "$rc"
    assert_contains "list query" "pr list --repo o/r --label ready-to-merge --state open --base main --limit 1000 --json number,createdAt" "$(gh_calls)"
    assert_contains "PR 8 merged" "pr merge 8 --squash" "$(gh_calls)"
    assert_lacks "PR 7 untouched" "pr merge 7" "$(gh_calls)"
    assert_clean "next"
    lock_is_free
}

t_next_skips_refused_prs_and_serves_the_oldest_acceptable_one() {
    gate_setup '{"mode":"local"}'
    gate_pr 6
    gate_pr 7
    gate_pr 8
    gh_pr_edit 6 '.isDraft=true'
    gh_pr_edit 7 '.isCrossRepository=true'
    gh_queue "6:2026-01-01T00:00:00Z" "7:2026-01-02T00:00:00Z" "8:2026-01-03T00:00:00Z"
    gate_run next
    assert_eq "rc" 0 "$rc"
    assert_contains "PR 8 merged" "pr merge 8 --squash" "$(gh_calls)"
    assert_eq "one skip line for the draft" 1 "$(grep -c '^codeo gate: skipping PR #6: ' <<<"$err")"
    assert_contains "the reason is named" "is a draft" "$err"
    assert_eq "one skip line for the fork" 1 "$(grep -c '^codeo gate: skipping PR #7: ' <<<"$err")"
    assert_lacks "no label change on a skipped PR" "pr edit 6" "$(gh_calls)"
    assert_lacks "no comment on a skipped PR" "pr comment 6" "$(gh_calls)"
    assert_lacks "no label change on the fork" "pr edit 7" "$(gh_calls)"
    assert_lacks "no comment on the fork" "pr comment 7" "$(gh_calls)"
    assert_clean "next with refused PRs"
}

t_next_with_only_refused_prs_exits_0_idle() {
    gate_setup '{"mode":"local"}'
    gate_pr 6
    gh_pr_edit 6 '.isDraft=true'
    gh_queue "6:2026-01-01T00:00:00Z"
    gate_run next
    assert_eq "rc" 0 "$rc"
    assert_contains "says nothing can be served" "nothing queued that can be validated" "$out"
    assert_contains "skip line" "codeo gate: skipping PR #6: " "$err"
    assert_eq "no gh write" "" "$(gh_writes)"
    assert_eq "no run file" no "$([[ -e $(state_dir)/gate.run ]] && echo yes || echo no)"
}

t_next_with_nothing_queued_exits_0() {
    gate_setup '{"mode":"local"}'
    gate_run next
    assert_eq "rc" 0 "$rc"
    assert_eq "message" "codeo gate: nothing queued" "$out"
    assert_eq "no gh write" "" "$(gh_writes)"
    assert_eq "no stale run file" no "$([[ -e $(state_dir)/gate.run ]] && echo yes || echo no)"
}

t_next_is_refused_unless_local() {
    gate_setup '{"mode":"github"}'
    gate_run next
    assert_eq "rc" 2 "$rc"
    assert_contains "message" 'gate.mode is "github"' "$err"
    assert_eq "no gh call" "" "$(gh_calls)"
}

t_next_busy_75() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gh_queue "7:2026-01-01T00:00:00Z"
    start_holder
    gate_run next
    assert_eq "rc" 75 "$rc"
    assert_contains "holder named" "busy: PR #9 by pid 4242" "$out"
    assert_eq "no queue read" 0 "$(list_calls)"
    stop_holder
}

t_next_read_failure_exit_4() {
    gate_setup '{"mode":"local"}'
    : >"$GH_STATE/list-fail"
    gate_run next
    assert_eq "rc" 4 "$rc"
    assert_contains "message" "codeo gate: " "$err"
    assert_eq "no gh write" "" "$(gh_writes)"
    lock_is_free
}

t_next_does_not_skip_oldest_pr_on_permission_read_failure() {
    gate_setup '{"mode":"local"}'
    gate_pr 6
    gate_pr 7
    gh_pr_edit 6 '.author.login="alice"'
    gh_perm alice fail
    gh_queue "6:2026-01-01T00:00:00Z" "7:2026-01-02T00:00:00Z"
    gate_run next
    assert_eq "rc" 4 "$rc"
    assert_contains "says failing closed" "failing closed" "$err"
    assert_lacks "younger PR not merged" "pr merge 7" "$(gh_calls)"
    assert_eq "no gh write" "" "$(gh_writes)"
    lock_is_free
}

t_moved_comment_is_not_duplicated_across_consecutive_cycles() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gh_pr_edit 7 '.headRefOid="'"$(printf '%040d' 5)"'"'
    gate_run run 7
    assert_eq "first moved rc" 3 "$rc"
    assert_eq "one moved comment after first run" 1 "$(grep -c 'will be re-validated' <<<"$(gh_comments 7)" || true)"
    gate_run run 7
    assert_eq "second moved rc" 3 "$rc"
    assert_eq "still one moved comment after second consecutive run" 1 "$(grep -c 'will be re-validated' <<<"$(gh_comments 7)" || true)"
}

t_watch_once_is_next() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gh_queue "7:2026-01-01T00:00:00Z"
    gate_run watch --once
    assert_eq "rc" 0 "$rc"
    assert_contains "PR 7 merged" "pr merge 7 --squash" "$(gh_calls)"
    assert_eq "no sleep" 0 "$(sleep_calls)"
    gate_setup '{"mode":"local"}'
    gate_run watch --once
    assert_eq "idle rc" 0 "$rc"
    assert_contains "idle message" "nothing queued" "$out"
    assert_eq "idle: no sleep" 0 "$(sleep_calls)"
    gate_setup '{"mode":"local"}'
    gate_pr 7 "FAIL_TESTS=1"
    gh_queue "7:2026-01-01T00:00:00Z"
    gate_run watch --once
    assert_eq "failing PR rc" 1 "$rc"
    assert_eq "no sleep after a failure" 0 "$(sleep_calls)"
}

t_watch_sleeps_the_interval_when_idle() {
    gate_setup '{"mode":"local"}'
    install_watch_sleep 2
    gate_run watch
    assert_eq "rc after TERM" 0 "$rc"
    assert_eq "default interval twice" $'60\n60' "$(<"$stubs/sleep.log")"
    gate_setup '{"mode":"local"}'
    install_watch_sleep 1
    gate_run watch --interval 5
    assert_eq "rc" 0 "$rc"
    assert_eq "interval honoured" "5" "$(<"$stubs/sleep.log")"
}

t_watch_sleeps_after_exits_3_4_75_but_not_after_0_or_1() {
    local what
    for what in 0 1 3 4 75; do
        gate_setup '{"mode":"local"}'
        install_watch_sleep 2
        case $what in
            0) gate_pr 7 ;;
            1) gate_pr 7 "FAIL_TESTS=1" ;;
            3)
                gate_pr 7
                gh_pr_edit 7 '.headRefOid="'"$(printf '%040d' 5)"'"'
                ;;
            *) gate_pr 7 ;;
        esac
        gh_queue "7:2026-01-01T00:00:00Z"
        [[ $what != 4 ]] || : >"$GH_STATE/list-fail"
        [[ $what != 75 ]] || start_holder
        gate_run watch
        [[ $what != 75 ]] || stop_holder
        assert_eq "[$what] rc after TERM" 0 "$rc"
        assert_eq "[$what] two sleeps ended it" 2 "$(sleep_calls)"
        case $what in
            0 | 1)
                # a run, then two idle polls: three queue reads, the sleeps came only after idle
                assert_eq "[$what] queue reads" 3 "$(list_calls)"
                ;;
            3 | 4) assert_eq "[$what] queue reads" 2 "$(list_calls)" ;;
            75) assert_eq "[$what] no queue read while busy" 0 "$(list_calls)" ;;
        esac
        [[ $what == 0 || $what == 1 ]] || assert_contains "[$what] exit reported" "next exited $what" "$out$err"
    done
}

t_watch_stops_with_exit_2_when_the_user_unsets_the_mode() {
    gate_setup '{"mode":"github"}'
    gate_run config set mode local
    install_mutating_sleep "bash '$gate_bin' config unset mode >/dev/null 2>&1"
    watch_run
    assert_eq "rc" 2 "$rc"
    assert_contains "names the mode" 'gate.mode is "github"' "$err"
    assert_contains "names watch" "watch" "$err"
    assert_eq "one nap, then refused" 1 "$(sleep_calls)"
}

t_watch_stops_with_exit_2_when_the_repository_mode_changes() {
    gate_setup '{"mode":"local"}'
    install_mutating_sleep "jq '.gate.mode = \"github\"' .codeo/config.json >.codeo/config.json.new && mv .codeo/config.json.new .codeo/config.json"
    watch_run
    assert_eq "rc" 2 "$rc"
    assert_contains "names the mode" 'gate.mode is "github"' "$err"
    assert_contains "names watch" "watch" "$err"
    assert_eq "one nap, then refused" 1 "$(sleep_calls)"
}

t_watch_follows_a_changed_setting_without_stopping() {
    gate_setup '{"mode":"local"}'
    gate_stub_review
    gate_pr 7
    install_mutating_sleep "bash '$gate_bin' config set prReview advisory >/dev/null 2>&1 && printf '[{\"number\":7,\"createdAt\":\"2026-01-01T00:00:00Z\"}]\n' >'$GH_STATE/list.json'"
    watch_run
    assert_eq "rc after TERM" 0 "$rc"
    assert_eq "three naps" 3 "$(sleep_calls)"
    assert_contains "PR 7 merged" "pr merge 7 --squash" "$(gh_calls)"
    assert_eq "running watch adopted prReview=advisory" 1 "$(grep -c '^REVIEW ' "$GATE_LOG" || true)"
    assert_contains "proof has the review row" "| review | pass |" "$(gh_comments 7)"
}

t_watch_stops_with_exit_2_when_a_setting_becomes_invalid() {
    gate_setup '{"mode":"local"}'
    # (`config set` writes under this repository's key; the stub then makes the value invalid by hand)
    install_mutating_sleep "bash '$gate_bin' config set macMode off >/dev/null 2>&1 && jq '.\"o/r\".macMode = \"maybe\"' \"\$XDG_CONFIG_HOME/codeo/gate.json\" >\"\$XDG_CONFIG_HOME/codeo/gate.json.new\" && mv \"\$XDG_CONFIG_HOME/codeo/gate.json.new\" \"\$XDG_CONFIG_HOME/codeo/gate.json\""
    watch_run
    assert_eq "rc" 2 "$rc"
    assert_contains "names the user file" "$XDG_CONFIG_HOME/codeo/gate.json" "$err"
    assert_eq "one nap, then refused" 1 "$(sleep_calls)"
}

t_watch_rejects_a_bad_interval() {
    gate_setup '{"mode":"local"}'
    local v
    for v in 0 abc -3 1.5; do
        gate_run watch --interval "$v"
        assert_eq "interval [$v] rc" 2 "$rc"
        assert_contains "interval [$v] message" "--interval" "$err"
    done
    gate_run watch --interval
    assert_eq "missing value rc" 2 "$rc"
    assert_eq "no gh call" "" "$(gh_calls)"
}

t_watch_stops_with_exit_0_on_term_after_cleanup() {
    gate_setup '{"mode":"local"}'
    local fifo=$scratch/wterm.fifo ready=$scratch/wterm.ready pid
    mkfifo "$fifo"
    gate_pr 7 "tests/run.sh=: >$ready; read -r -t 60 _ <>$fifo"
    gh_queue "7:2026-01-01T00:00:00Z"
    (cd "$work" && PATH="$gate_path" exec bash "$plugin_root/scripts/gate.sh" watch >/dev/null 2>&1) &
    pid=$!
    for _ in $(seq 1 200); do
        [[ -e $ready ]] && break
        sleep 0.05
    done
    assert_eq "suite is running" yes "$([[ -e $ready ]] && echo yes || echo no)"
    kill -TERM "$pid"
    local wrc=0
    wait "$pid" || wrc=$?
    assert_eq "exit code" 0 "$wrc"
    assert_clean "after TERM in watch"
    lock_is_free
    assert_eq "label kept, nothing merged" "" "$(gh_writes)"
}

t_status_prints_settings_lock_and_queue() {
    gate_setup '{"mode":"local","macHost":"studio","macMode":"advisory","prReview":"advisory","queueLabel":"queue-me"}'
    gh_queue "9:2026-02-01T00:00:00Z" "7:2026-01-01T00:00:00Z"
    gate_run status
    assert_eq "rc" 0 "$rc"
    assert_contains "mode" "codeo gate: mode=local" "$out"
    assert_contains "label" "codeo gate: label=queue-me" "$out"
    assert_contains "mac host" "codeo gate: macHost=studio" "$out"
    assert_contains "mac mode" "codeo gate: macMode=advisory" "$out"
    assert_contains "review" "codeo gate: prReview=advisory" "$out"
    assert_contains "lock" "codeo gate: lock: free" "$out"
    assert_contains "queued 7" "codeo gate: queued: PR #7 (2026-01-01T00:00:00Z)" "$out"
    assert_contains "queued 9" "codeo gate: queued: PR #9 (2026-02-01T00:00:00Z)" "$out"
    assert_eq "oldest first" 7 "$(grep -o 'queued: PR #[0-9]*' <<<"$out" | head -n 1 | tr -dc 0-9)"
    assert_eq "every line prefixed" 0 "$(grep -vc '^codeo gate: ' <<<"$out" || true)"
    assert_contains "label queried" "--label queue-me" "$(gh_calls)"
    assert_eq "no gh write" "" "$(gh_writes)"
    gate_setup '{"mode":"local"}'
    gate_run status
    assert_contains "empty queue" "codeo gate: queued: none" "$out"
}

t_status_reports_a_busy_lock_and_ignores_a_stale_run_file() {
    gate_setup '{"mode":"local"}'
    start_holder
    gate_run status
    assert_eq "rc" 0 "$rc"
    assert_contains "busy" "codeo gate: lock: busy: PR #9, pid 4242, since 1970-01-01T00:00:01Z" "$out"
    stop_holder
    # a run killed with SIGKILL leaves gate.run behind but no lock holder
    gate_run status
    assert_contains "stale run file, lock free" "codeo gate: lock: free" "$out"
    assert_lacks "not busy" "busy" "$out"
}

t_gate_when_exports_utc_to_the_formatter() {
    gate_setup '{"mode":"local"}'
    local unset_tz ny_tz
    # shellcheck disable=SC2016  # the snippet is for the inner shell
    local snippet='
        source "$1/scripts/gate.sh"
        printf() { command env | grep "^TZ=" || true; }
        gate_when 1'
    unset_tz=$(env -u TZ bash -c "$snippet" _ "$plugin_root")
    ny_tz=$(TZ=America/New_York bash -c "$snippet" _ "$plugin_root")
    assert_eq "TZ unset" "TZ=UTC" "$unset_tz"
    assert_eq "TZ exported to New York" "TZ=UTC" "$ny_tz"
}

t_status_prints_the_criterions_timestamp_under_a_new_york_zone() {
    gate_setup '{"mode":"local"}'
    start_holder
    TZ=America/New_York gate_run status
    assert_contains "UTC since" "since 1970-01-01T00:00:01Z" "$out"
    stop_holder
}

t_status_when_gh_fails_exit_4() {
    gate_setup '{"mode":"local"}'
    : >"$GH_STATE/list-fail"
    gate_run status
    assert_eq "rc" 4 "$rc"
    assert_contains "settings still printed" "codeo gate: mode=local" "$out"
    assert_contains "message" "codeo gate: " "$err"
}

REVIEW_BLOCKING='{"summary":"one real problem","findings":[{"title":"unchecked rm","severity":"blocking","where":"scripts/x.sh:10","detail":"deletes\nthe wrong dir"},{"title":"naming nit","severity":"non-blocking","where":"scripts/y.sh:2","detail":"rename it"}]}'
REVIEW_NONBLOCKING='{"summary":"only nits","findings":[{"title":"naming nit","severity":"non-blocking","where":"scripts/y.sh:2","detail":"rename it"}]}'

review_log() { grep '^REVIEW ' "$GATE_LOG" || true; }

t_review_off_never_calls_review_sh() {
    gate_setup '{"mode":"local"}'
    gate_stub_review
    gate_pr 7
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "review.sh never called" "" "$(review_log)"
    assert_lacks "no review row" "| review |" "$(gh_comments 7)"
    gate_setup '{"mode":"local","prReview":"off"}'
    gate_stub_review
    gate_pr 7
    gate_run run 7
    assert_eq "explicit off: review.sh never called" "" "$(review_log)"
}

t_review_runs_last_with_the_documented_arguments() {
    gate_setup '{"mode":"local","prReview":"advisory","macHost":"studio"}'
    gate_stub_review
    gate_pr 7
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    local base lines
    base=$(origin_main)
    assert_eq "one call" 1 "$(review_log | wc -l)"
    assert_eq "script, cwd and arguments" "REVIEW $scratch/root/scripts/review.sh $(state_dir)/trial-7 run --boundary b --require-boundary pr --base $base" "$(review_log)"
    lines=$(cut -d' ' -f1 "$GATE_LOG" | tr '\n' ' ')
    assert_eq "order, Mac before the review" "QC_VERDICT CONTAINERS SHELLCHECK TESTS MAC REVIEW " "$lines"
    assert_contains "review row in the proof" "| review | pass |" "$(gh_comments 7)"
    assert_eq "merged after the review" 1 "$(gh_calls | grep -c '^pr merge')"
}

t_review_does_not_run_when_an_earlier_gate_failed() {
    gate_setup '{"mode":"local","prReview":"required"}'
    gate_stub_review
    gate_pr 7 "FAIL_TESTS=1"
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    assert_eq "review.sh not called" "" "$(review_log)"
    assert_lacks "no review row" "| review |" "$(gh_comments 7)"
}

t_advisory_blocking_finding_is_posted_and_merges() {
    gate_setup '{"mode":"local","prReview":"advisory"}'
    gate_stub_review "$REVIEW_BLOCKING"
    gate_pr 7
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "merged" 1 "$(gh_calls | grep -c '^pr merge')"
    local body
    body=$(gh_comments 7)
    assert_contains "summary" "one real problem" "$body"
    assert_contains "blocking finding" "unchecked rm" "$body"
    assert_contains "where" "scripts/x.sh:10" "$body"
    assert_contains "non-blocking finding" "naming nit" "$body"
    assert_contains "advisory row" "| review | advisory-fail |" "$body"
    assert_eq "label never removed" 0 "$(gh_calls | grep -c -- '--remove-label')"
}

t_required_blocking_finding_exit_1() {
    gate_setup '{"mode":"local","prReview":"required"}'
    gate_stub_review "$REVIEW_BLOCKING"
    gate_pr 7
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    assert_eq "no merge" 0 "$(gh_calls | grep -c '^pr merge')"
    assert_contains "label removed" "--remove-label ready-to-merge" "$(gh_calls)"
    local body
    body=$(gh_comments 7)
    assert_contains "failure comment names the gate" "\`review\` failed" "$body"
    assert_contains "summary" "one real problem" "$body"
    assert_contains "blocking finding" "unchecked rm" "$body"
    assert_contains "row" "| review | fail |" "$body"
    assert_contains "stderr" "codeo gate: review failed" "$err"
}

t_required_non_blocking_only_merges() {
    gate_setup '{"mode":"local","prReview":"required"}'
    gate_stub_review "$REVIEW_NONBLOCKING"
    gate_pr 7
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "merged" 1 "$(gh_calls | grep -c '^pr merge')"
    assert_contains "nit in the proof" "naming nit" "$(gh_comments 7)"
    assert_contains "row" "| review | pass |" "$(gh_comments 7)"
}

t_empty_findings_list_is_clear() {
    gate_setup '{"mode":"local","prReview":"required"}'
    gate_stub_review
    gate_pr 7
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "merged" 1 "$(gh_calls | grep -c '^pr merge')"
    assert_contains "row" "| review | pass |" "$(gh_comments 7)"
    assert_contains "summary" "nothing to report" "$(gh_comments 7)"
}

t_advisory_review_not_run_is_noted() {
    gate_setup '{"mode":"local","prReview":"advisory"}'
    gate_stub_review
    export REVIEW_EXIT=10
    gate_pr 7
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "merged" 1 "$(gh_calls | grep -c '^pr merge')"
    assert_contains "note on stderr" "codeo gate: review (advisory): agy did not run" "$err"
    assert_contains "cause shown" "agy not run: stub cause" "$err"
    assert_contains "row" "| review | advisory-not-run |" "$(gh_comments 7)"
}

t_required_review_not_run_exit_4_label_kept() {
    local code
    for code in 10 11 12 13 14 15; do
        gate_setup '{"mode":"local","prReview":"required"}'
        gate_stub_review
        export REVIEW_EXIT=$code
        gate_pr 7
        gate_run run 7
        assert_eq "rc for $code" 4 "$rc"
        assert_eq "no GitHub write for $code" "" "$(gh_writes)"
        assert_contains "message for $code" "codeo gate: review: agy did not run" "$err"
        assert_clean "after review exit $code"
    done
}

t_other_review_failures_follow_the_mode() {
    local code
    # 2 is the likely "this review.sh has no pr point yet"; 127 a missing interpreter; 143 a signal
    for code in 1 2 124 126 127 143; do
        gate_setup '{"mode":"local","prReview":"required"}'
        gate_stub_review
        export REVIEW_EXIT=$code
        gate_pr 7
        gate_run run 7
        assert_eq "required: rc for $code" 4 "$rc"
        assert_eq "required: no write for $code" "" "$(gh_writes)"
        assert_contains "required: message for $code" "codeo gate: review: review.sh exited $code" "$err"
        gate_setup '{"mode":"local","prReview":"advisory"}'
        gate_stub_review
        export REVIEW_EXIT=$code
        gate_pr 7
        gate_run run 7
        assert_eq "advisory: rc for $code" 0 "$rc"
        assert_eq "advisory: merged for $code" 1 "$(gh_calls | grep -c '^pr merge')"
        assert_contains "advisory: note for $code" "review (advisory): review.sh exited $code" "$err"
        assert_contains "advisory: row for $code" "| review | advisory-not-run |" "$(gh_comments 7)"
    done
}

# a findings document that cannot be counted is never read as "no findings"
t_unsound_findings_documents_are_never_a_pass() {
    local doc
    for doc in '{"summary":"s","findings":[{"severity":"blocking","title":"t"},"oops"]}' \
        '{"summary":"s","findings":[{"severity":"blocking","title":"t","where":5}]}' \
        '{"summary":"s","findings":[{"severity":["blocking"],"title":"t"}]}' \
        '{"summary":7,"findings":[]}' 'null'; do
        gate_setup '{"mode":"local","prReview":"required"}'
        gate_stub_review "$doc"
        gate_pr 7
        gate_run run 7
        assert_eq "required: rc for $doc" 4 "$rc"
        assert_eq "required: nothing merged or written for $doc" "" "$(gh_writes)"
        gate_setup '{"mode":"local","prReview":"advisory"}'
        gate_stub_review "$doc"
        gate_pr 7
        gate_run run 7
        assert_eq "advisory: rc for $doc" 0 "$rc"
        assert_contains "advisory: row for $doc" "| review | advisory-not-run |" "$(gh_comments 7)"
    done
}

t_blocking_severity_is_case_insensitive() {
    gate_setup '{"mode":"local","prReview":"required"}'
    gate_stub_review '{"summary":"s","findings":[{"severity":"Blocking","title":"loud","where":"a:1","detail":"d"}]}'
    gate_pr 7
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    assert_eq "no merge" 0 "$(gh_calls | grep -c '^pr merge')"
    assert_contains "finding shown" "loud" "$(gh_comments 7)"
}

t_finding_text_cannot_ping_mark_up_or_escape_the_fence() {
    local doc body
    doc=$(printf '%s' '{"summary":"see #12 and @summary","findings":[{"severity":"blocking","title":"hi @someone <!-- codeo-gate --> ```x","where":"w`w","detail":"line1\nline2 \u001b[31mred\u001b[0m #345 ````"}]}')
    gate_setup '{"mode":"local","prReview":"required"}'
    gate_stub_review "$doc"
    gate_pr 7
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    body=$(gh_comments 7)
    assert_lacks "no live mention" "@someone" "$body"
    assert_lacks "no live mention in the summary" "@summary" "$body"
    assert_contains "mention defanged" $'@\u200bsomeone' "$body"
    assert_eq "one codeo-gate marker (the gate's own)" 1 "$(grep -c -- '<!-- codeo-gate -->' <<<"$body")"
    assert_lacks "no raw comment opener from the text" "<!-- codeo-gate --> \`" "$body"
    assert_lacks "no issue cross-reference" "#12" "$body"
    assert_lacks "no issue cross-reference (detail)" "#345" "$body"
    assert_eq "no control character" 0 "$(grep -c $'\x1b' <<<"$body")"
    assert_lacks "no control character on stderr" $'\x1b' "$err"
    assert_contains "fence outgrows the 4-backtick run" '`````' "$body"
    assert_contains "text kept, whitespace collapsed" "line1 line2" "$body"
}

t_oversize_findings_keep_the_comment_under_60000_bytes() {
    local doc
    doc=$(jq -n '{summary:("S" * 5000), findings:[range(0; 300) | {severity:"blocking", title:("T" * 2000), where:"w", detail:("X" * 2000)}]}')
    gate_setup '{"mode":"local","prReview":"required"}'
    gate_stub_review "$doc"
    gate_pr 7
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    assert_eq "under the cap" yes "$([[ $(gh_comments 7 | LC_ALL=C wc -c) -lt 60000 ]] && echo yes || echo no)"
    assert_contains "marks the cut" "[truncated]" "$(gh_comments 7)"
}

t_malformed_findings_count_as_not_run() {
    local doc
    for doc in 'not json at all' '{"summary":"x"}' '{"summary":"x","findings":{"a":1}}' ''; do
        gate_setup '{"mode":"local","prReview":"required"}'
        gate_stub_review "$doc"
        gate_pr 7
        gate_run run 7
        assert_eq "required: rc for [$doc]" 4 "$rc"
        assert_eq "required: no write for [$doc]" "" "$(gh_writes)"
        assert_contains "required: message for [$doc]" "no usable findings document" "$err"
        gate_setup '{"mode":"local","prReview":"advisory"}'
        gate_stub_review "$doc"
        gate_pr 7
        gate_run run 7
        assert_eq "advisory: rc for [$doc]" 0 "$rc"
        assert_contains "advisory: row for [$doc]" "| review | advisory-not-run |" "$(gh_comments 7)"
    done
}

t_dry_run_runs_the_review_but_posts_nothing() {
    gate_setup '{"mode":"local","prReview":"required"}'
    gate_stub_review "$REVIEW_BLOCKING"
    gate_pr 7
    gate_run run 7 --dry-run
    assert_eq "rc" 1 "$rc"
    assert_eq "review ran" 1 "$(review_log | wc -l)"
    assert_eq "no gh write" "" "$(gh_writes)"
    assert_contains "finding on stderr" "unchecked rm" "$err"
    gate_setup '{"mode":"local","prReview":"advisory"}'
    gate_stub_review "$REVIEW_BLOCKING"
    gate_pr 7
    gate_run run 7 --dry-run
    assert_eq "advisory rc" 0 "$rc"
    assert_eq "advisory review ran" 1 "$(review_log | wc -l)"
    assert_eq "advisory no gh write" "" "$(gh_writes)"
}

t_review_runs_from_the_installed_copy_not_the_pr() {
    gate_setup '{"mode":"local","prReview":"required"}'
    gate_stub_review
    gate_pr 7 "scripts/review.sh=exit 1"
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "stub ran" "REVIEW $scratch/root/scripts/review.sh" "$(review_log | cut -d' ' -f1-2)"
}

t_term_mid_review_cleans_up() {
    gate_setup '{"mode":"local","prReview":"required"}'
    gate_stub_review
    local fifo=$scratch/rterm.fifo pid
    export REVIEW_FIFO=$fifo REVIEW_READY=$scratch/rterm.ready
    mkfifo "$fifo"
    gate_pr 7
    (cd "$work" && PATH="$gate_path" exec bash "$gate_bin" run 7 >/dev/null 2>&1) &
    pid=$!
    for _ in $(seq 1 200); do
        [[ -e $REVIEW_READY ]] && break
        sleep 0.05
    done
    assert_eq "review is running" yes "$([[ -e $REVIEW_READY ]] && echo yes || echo no)"
    kill -TERM "$pid"
    local wrc=0
    wait "$pid" || wrc=$?
    assert_eq "exit code" 143 "$wrc"
    assert_clean "after TERM in the review"
    lock_is_free
    assert_eq "label kept, nothing written" "" "$(gh_writes)"
    unset REVIEW_FIFO REVIEW_READY
}

t_conflict_file_names_cannot_ping_or_mark_up() {
    local body
    gate_setup '{"mode":"local"}'
    gate_pr 7 '@x=from-the-pr' 'a<!--b=from-the-pr' 'n#12=from-the-pr'
    printf 'main\n' >"$work/@x"
    printf 'main\n' >"$work/a<!--b"
    printf 'main\n' >"$work/n#12"
    git -C "$work" add -A
    git -C "$work" commit -q -m "main moves"
    git -C "$work" push -q origin main 2>/dev/null
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    body=$(gh_comments 7)
    assert_lacks "no live mention" "@x" "$body"
    assert_contains "mention defanged" $'@\u200bx' "$body"
    assert_lacks "no raw comment opener from a file name" "a<!--b" "$body"
    assert_contains "opener defanged" $'a\u2039!--b' "$body"
    assert_lacks "no issue cross-reference" "#12" "$body"
    assert_eq "one codeo-gate marker (the gate's own)" 1 "$(grep -c -- '<!-- codeo-gate -->' <<<"$body")"
    assert_contains "the list is fenced" $'conflicts in:\n\n```' "$body"
    assert_lacks "no live mention on stderr" "@x" "$err"
    assert_lacks "no jq noise on stderr" "jq:" "$err"
    assert_clean "conflict with odd file names"
}

t_conflict_list_is_capped() {
    local body i args=()
    gate_setup '{"mode":"local"}'
    for i in $(seq 1 25); do args+=("conflict-$i.txt=from-the-pr"); done
    gate_pr 7 "${args[@]}"
    for i in $(seq 1 25); do printf 'main\n' >"$work/conflict-$i.txt"; done
    git -C "$work" add -A
    git -C "$work" commit -q -m "main moves"
    git -C "$work" push -q origin main 2>/dev/null
    gate_run run 7
    assert_eq "rc" 1 "$rc"
    body=$(gh_comments 7)
    assert_contains "the rest is counted" "(5 more)" "$body"
    assert_eq "20 names listed" 20 "$(grep -c '^conflict-' <<<"$body")"
}

t_gate_kill_group_falls_back_to_the_pid() {
    local fn got
    fn=$(sed -n '/^gate_kill_group() {/,/^}/p' "$plugin_root/scripts/gate.sh")
    # a background job of a shell without job control is not a group leader: the group kill finds no group
    got=$(bash -c "$fn"'
        sleep 61.311 >/dev/null 2>&1 & p=$!
        gate_kill_group "$p"
        kill -0 "$p" 2>/dev/null && echo alive || echo dead
        kill -KILL "$p" 2>/dev/null; true' 2>/dev/null)
    assert_eq "a non-leader child is terminated" dead "$got"
    got=$(bash -c "$fn"'
        bash -c '"'"'trap "" TERM; while :; do sleep 0.1; done'"'"' >/dev/null 2>&1 & p=$!
        sleep 0.3
        gate_kill_group "$p"
        for _ in $(seq 1 50); do kill -0 "$p" 2>/dev/null || break; sleep 0.1; done
        kill -0 "$p" 2>/dev/null && echo alive || echo dead
        kill -KILL "$p" 2>/dev/null; true' 2>/dev/null)
    assert_eq "a child that ignores TERM is killed" dead "$got"
}

t_setsid_is_run_with_wait_and_probed() {
    local real
    gate_setup '{"mode":"local"}'
    real=$(PATH="$scratch/mirror" command -v setsid)
    cat >"$stubs/setsid" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"\$(dirname "\$0")/setsid.log"
exec "$real" "\$@"
STUB
    chmod +x "$stubs/setsid"
    gate_pr 7
    gate_run run 7 --dry-run
    assert_eq "rc" 0 "$rc"
    assert_eq "the probe and the four gates all use --wait" 5 "$(grep -c '^--wait ' "$stubs/setsid.log")"
    assert_eq "no setsid call without --wait" 0 "$(grep -vc '^--wait ' "$stubs/setsid.log" || true)"
}

t_setsid_without_wait_is_refused_exit_2() {
    gate_setup '{"mode":"local"}'
    cat >"$stubs/setsid" <<'STUB'
#!/usr/bin/env bash
[[ ${1:-} != --wait ]] || { echo "setsid: unrecognized option '--wait'" >&2; exit 1; }
exit 0
STUB
    chmod +x "$stubs/setsid"
    gate_run next
    assert_eq "rc" 2 "$rc"
    assert_contains "says what is needed" "codeo gate: setsid --wait is required" "$err"
}

t_blocking_severity_ignores_surrounding_whitespace() {
    local sev
    for sev in 'blocking ' '\nblocking' ' \t Blocking\n'; do
        gate_setup '{"mode":"local","prReview":"required"}'
        gate_stub_review '{"summary":"s","findings":[{"severity":"'"$sev"'","title":"loud","where":"a:1","detail":"d"}]}'
        gate_pr 7
        gate_run run 7
        assert_eq "rc for [$sev]" 1 "$rc"
        assert_eq "no merge for [$sev]" 0 "$(gh_calls | grep -c '^pr merge' || true)"
    done
}

t_failed_gate_log_on_stderr_has_no_control_characters() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 "tests/run.sh=printf 'bad \\033[31mred\\033[0m\\r\\a end\\n'; exit 1"
    gate_run run 7 --dry-run
    assert_eq "rc" 1 "$rc"
    assert_contains "the text is kept" "bad [31mred" "$err"
    assert_lacks "no escape" $'\x1b' "$err"
    assert_lacks "no carriage return" $'\r' "$err"
    assert_lacks "no bell" $'\a' "$err"
}

# Makes two programs on PATH that stand for the agy of a review: agy-block prints a blocking finding and
# agy-empty prints a document with no findings.
make_agy_programs() {
    mkdir -p "$scratch/agybin"
    printf '#!/usr/bin/env bash\ncat <<'"'"'DOC'"'"'\n%s\nDOC\n' "$REVIEW_BLOCKING" >"$scratch/agybin/agy-block"
    printf '#!/usr/bin/env bash\necho '"'"'{"summary":"","findings":[]}'"'"'\n' >"$scratch/agybin/agy-empty"
    chmod +x "$scratch/agybin/agy-block" "$scratch/agybin/agy-empty"
    case ":$gate_path:" in *":$scratch/agybin:"*) ;; *) gate_path="$scratch/agybin:$gate_path" ;; esac
}

# Sets review.agy.command in the trusted base branch (origin/main) config.
gatekeeper_agy_command() {
    jq --arg c "$1" '.review.agy.command = $c' "$work/.codeo/config.json" >"$scratch/cfg.tmp"
    mv "$scratch/cfg.tmp" "$work/.codeo/config.json"
    git -C "$work" add .codeo/config.json
    git -C "$work" commit -q -m "set review.agy.command"
    git -C "$work" push -q origin main 2>/dev/null
}

t_the_review_reads_the_gatekeepers_config_not_the_prs() {
    gate_setup '{"mode":"local","prReview":"required"}'
    gate_stub_review
    make_agy_programs
    gatekeeper_agy_command "agy-block"
    local pr_cfg
    pr_cfg=$(jq -c --arg c "agy-empty" '.review.agy.command = $c | .review.agy.model = "pr-model" | .plansDir = "src"' "$work/.codeo/config.json")
    gate_pr 7 ".codeo/config.json=$pr_cfg"
    gate_run run 7
    assert_eq "rc: the gatekeeper's blocking agy decided" 1 "$rc"
    assert_contains "label removed" "--remove-label ready-to-merge" "$(gh_calls)"
    assert_contains "the finding is reported" "unchecked rm" "$(gh_comments 7)"
    assert_eq "the review was started under the gatekeeper's command, and the committed copy agrees" \
        "agy-block plans=" "$(cat "$GATE_LOG-config")"
}

t_the_gatekeepers_config_reaches_a_tree_without_one_or_with_a_link() {
    local variant
    for variant in deleted symlink dirlink; do
        gate_setup '{"mode":"local","prReview":"required"}'
        gate_stub_review
        make_agy_programs
        gatekeeper_agy_command "agy-block"
        case $variant in
            deleted) gate_pr 7 "-.codeo/config.json" ;;
            symlink) gate_pr 7 ".codeo/config.json->$scratch/outside.json" ;;
            dirlink)
                mkdir -p "$scratch/outdir"
                gate_pr 7 "-.codeo/config.json" ".codeo->$scratch/outdir"
                ;;
        esac
        gate_run run 7
        assert_eq "[$variant] rc" 1 "$rc"
        assert_eq "[$variant] the gatekeeper's command" "agy-block plans=" "$(cat "$GATE_LOG-config")"
        assert_eq "[$variant] nothing written through a link" "no" "$([[ -e $scratch/outside.json || -e $scratch/outdir/config.json ]] && echo yes || echo no)"
    done
}

t_a_relative_agy_command_is_refused_before_the_review_runs() {
    local bad
    for bad in "./bin/agy" "/opt/agy"; do
        gate_setup '{"mode":"local","prReview":"required"}'
        gate_stub_review
        gate_pr 7
        gatekeeper_agy_command "$bad"
        gate_run run 7
        assert_eq "[$bad] rc" 4 "$rc"
        assert_contains "[$bad] message" "codeo gate: review: review.agy.command \"$bad\" must be a bare executable name on PATH" "$err"
        assert_contains "[$bad] keeps its label" "PR #7 keeps its label" "$err"
        assert_eq "[$bad] no gh write" "" "$(gh_writes)"
        assert_eq "[$bad] review.sh not started" "" "$(review_log)"
        assert_clean "path command $bad"
    done
    gate_setup '{"mode":"local","prReview":"advisory"}'
    gate_stub_review
    gate_pr 7
    gatekeeper_agy_command "bin/agy"
    gate_run run 7
    assert_eq "advisory: rc" 0 "$rc"
    assert_contains "advisory: noted" "codeo gate: review (advisory): review.agy.command \"bin/agy\" must be a bare executable name on PATH" "$err"
    assert_eq "advisory: review.sh not started" "" "$(review_log)"
}

t_a_bare_or_absolute_agy_command_is_accepted() {
    local c
    for c in agy "agy-empty"; do
        gate_setup '{"mode":"local","prReview":"required"}'
        gate_stub_review
        make_agy_programs
        gate_pr 7
        gatekeeper_agy_command "$c"
        gate_run run 7
        assert_eq "[$c] rc" 0 "$rc"
        assert_eq "[$c] review ran" 1 "$(review_log | wc -l)"
    done
}

# What each subcommand says in a directory that is no codeo project (exit 2, one "codeo gate: " line, never a
# silent exit 1).
t_no_usable_config_is_a_prerequisite_error_exit_2() {
    local what sub
    for what in no-codeo-dir invalid-json not-a-git-repo; do
        gate_setup '{"mode":"local"}'
        case $what in
            no-codeo-dir) rm -rf "$work/.codeo" ;;
            invalid-json) echo '{ not json' >"$work/.codeo/config.json" ;;
            not-a-git-repo)
                mkdir -p "$scratch/nogit"
                work=$scratch/nogit
                ;;
        esac
        for sub in settings status "run 7 --dry-run" next watch; do
            # shellcheck disable=SC2086  # the words of $sub are the arguments
            gate_run $sub
            assert_eq "[$what: $sub] rc" 2 "$rc"
            if [[ $what == not-a-git-repo ]]; then
                assert_eq "[$what: $sub] message" "codeo gate: not inside a git repository" "$err"
            else
                assert_eq "[$what: $sub] message" "codeo gate: no usable .codeo/config.json (is this a codeo project?)" "$err"
            fi
            assert_eq "[$what: $sub] nothing on stdout" "" "$out"
        done
    done
}

t_a_shellcheck_exit_2_the_pr_causes_is_an_ordinary_failure() {
    gate_setup '{"mode":"local"}'
    # the real tools/shellcheck.sh on a tree that tracks a dangling .sh link: shellcheck cannot open it and exits 2
    gate_pr 7 "tools/shellcheck.sh=$(cat "$plugin_root/tools/shellcheck.sh")" "scripts/dangling.sh->/nonexistent/target"
    gate_run run 7
    assert_eq "dangling link: rc" 1 "$rc"
    assert_contains "dangling link: label removed" "--remove-label ready-to-merge" "$(gh_calls)"
    assert_contains "dangling link: comment names the gate" "\`shellcheck\` failed" "$(gh_comments 7)"
    assert_eq "dangling link: the suite did not run" "QC_VERDICT CONTAINERS " "$(gate_log_names)"
    # a PR whose shellcheck gate exits 2 for an empty scope
    gate_setup '{"mode":"local"}'
    gate_pr 7 FAIL_SHELLCHECK=2
    gate_run run 7
    assert_eq "empty scope: rc" 1 "$rc"
    assert_contains "empty scope: label removed" "--remove-label ready-to-merge" "$(gh_calls)"
    assert_contains "empty scope: comment names the gate" "\`shellcheck\` failed" "$(gh_comments 7)"
    assert_contains "empty scope: stderr" "codeo gate: shellcheck failed" "$err"
}

t_a_missing_shellcheck_is_infra_exit_4_with_no_comment() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gate_path="$stubs:$(PATH=$gate_path path_without "$scratch/no-shellcheck" shellcheck)"
    gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_contains "message" "codeo gate: shellcheck is not installed" "$err"
    assert_eq "no gh write" "" "$(gh_writes)"
    assert_eq "the tools/shellcheck.sh of the PR never ran, nor the suite" "QC_VERDICT CONTAINERS " "$(gate_log_names)"
    assert_clean "no shellcheck"
}

# A stub shellcheck that reports the version in $SC_VERSION; the fixture's tools/shellcheck.sh --pin prints $GATE_PIN.
gate_stub_shellcheck() {
    mkdir -p "$stubs"
    cat >"$stubs/shellcheck" <<'STUB'
#!/usr/bin/env bash
printf 'ShellCheck - shell script analysis tool\nversion: %s\n' "$SC_VERSION"
STUB
    chmod +x "$stubs/shellcheck"
}

t_a_shellcheck_older_than_the_pin_is_infra_exit_4() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gate_stub_shellcheck
    SC_VERSION=0.10.0 GATE_PIN=0.11.0 gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_contains "installed version" "0.10.0" "$err"
    assert_contains "pinned version" "0.11.0" "$err"
    assert_eq "no gh write" "" "$(gh_writes)"
    assert_eq "neither shellcheck.sh nor the suite ran" "QC_VERDICT CONTAINERS " "$(gate_log_names)"
    assert_clean "older shellcheck"
}

t_a_shellcheck_newer_than_the_pin_is_infra_exit_4() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gate_stub_shellcheck
    SC_VERSION=0.12.0 GATE_PIN=0.11.0 gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_contains "installed version" "0.12.0" "$err"
    assert_contains "pinned version" "0.11.0" "$err"
    assert_eq "no gh write" "" "$(gh_writes)"
    assert_eq "neither shellcheck.sh nor the suite ran" "QC_VERDICT CONTAINERS " "$(gate_log_names)"
    assert_clean "newer shellcheck"
}

t_a_matching_shellcheck_runs_the_gate() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gate_stub_shellcheck
    SC_VERSION=0.11.0 GATE_PIN=0.11.0 gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_contains "shellcheck.sh ran" "SHELLCHECK" "$(gate_log_names)"
    assert_clean "matching shellcheck"
}

t_no_pin_means_the_version_is_not_checked() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gate_stub_shellcheck
    SC_VERSION=0.1.0 GATE_PIN= gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_contains "shellcheck.sh ran" "SHELLCHECK" "$(gate_log_names)"
    assert_clean "no pin"
}

t_a_pin_that_is_not_a_version_means_the_version_is_not_checked() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gate_stub_shellcheck
    SC_VERSION=0.10.0 GATE_PIN='ok: 12 files' gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_contains "shellcheck.sh ran" "SHELLCHECK" "$(gate_log_names)"
    assert_lacks "no mismatch message" "installed" "$err"
    assert_clean "pin is not a version"
}

t_a_failing_pin_probe_means_the_version_is_not_checked() {
    gate_setup '{"mode":"local"}'
    # A PR cannot weaken or replace the trusted base-branch preflight (runs from main_wt).
    gate_pr 7 "tools/shellcheck.sh=if [ \"\${1:-}\" = --check-host ]; then exit 0; fi; echo \"SHELLCHECK \$0 \$PWD\" >>\"\$GATE_LOG\""
    gate_stub_shellcheck
    SC_VERSION=0.1.0 GATE_PIN=0.11.0 gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_lacks "shellcheck.sh did not run" "SHELLCHECK" "$(gate_log_names)"
    assert_clean "base preflight cannot be bypassed by PR"
}

t_gate_exec_gives_the_tests_default_sigint() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 "tests/run.sh=bash -c 'trap \"exit 130\" INT; kill -INT \$\$; sleep 1; exit 0'; echo \$? > $scratch/int.rc"
    gate_run run 7 --dry-run
    assert_eq "the test saw its own SIGINT" 130 "$(<"$scratch/int.rc")"
}

t_a_failure_whose_label_cannot_be_removed_makes_watch_nap() {
    gate_setup '{"mode":"local"}'
    install_watch_sleep 2
    gate_pr 7 "FAIL_TESTS=1"
    gh_queue "7:2026-01-01T00:00:00Z"
    : >"$GH_STATE/edit-fail"
    # (bounded: without the nap the loop would comment on the same PR for ever)
    out=$(cd "$work" && PATH="$gate_path" timeout 20 bash "$gate_bin" watch --interval 5 2>"$scratch/err") && rc=0 || rc=$?
    err=$(<"$scratch/err")
    assert_eq "rc after TERM" 0 "$rc"
    assert_eq "two naps ended it" 2 "$(sleep_calls)"
    assert_eq "one run per nap, no storm" 2 "$(list_calls)"
    assert_eq "two failure comments, one per cycle" 2 "$(grep -c 'codeo-gate -->' "$GH_STATE/comments-7")"
    assert_contains "says what happened" "could not remove the label \"ready-to-merge\" from PR #7" "$err"
    gate_setup '{"mode":"local"}'
    gate_pr 7 "FAIL_TESTS=1"
    gh_queue "7:2026-01-01T00:00:00Z"
    : >"$GH_STATE/edit-fail"
    gate_run next
    assert_eq "next: the failure that left the label is infrastructure, exit 4" 4 "$rc"
}

t_label_removal_falls_back_to_rest_on_projectcards_deprecation() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 "FAIL_TESTS=1"
    gh_queue "7:2026-01-01T00:00:00Z"
    : >"$GH_STATE/edit-projectcards"
    gate_run next
    assert_eq "rc is gate failure (1), not stuck-label infra (4)" 1 "$rc"
    assert_lacks "no stuck-label error" "could not remove the label" "$err"
    assert_contains "REST DELETE called" "api -X DELETE repos/o/r/issues/7/labels/ready-to-merge" "$(gh_calls)"
    assert_eq "PR unqueued" "[]" "$(cat "$GH_STATE/list.json")"
}

t_tar_is_required_only_when_the_mac_gate_runs() {
    gate_setup '{"mode":"local"}'
    gate_path="$stubs:$(PATH=$gate_path path_without "$scratch/no-tar" tar)"
    gate_run next
    assert_eq "no Mac: rc" 0 "$rc"
    gate_setup '{"mode":"local","macHost":"studio","macMode":"advisory"}'
    gate_path="$stubs:$(PATH=$gate_path path_without "$scratch/no-tar" tar)"
    gate_run next
    assert_eq "Mac: rc" 2 "$rc"
    assert_eq "Mac: message" "codeo gate: tar is required for the mac gate (gate.macMode is \"advisory\") but not on PATH" "$err"
}

t_every_line_of_a_multi_line_failure_text_carries_the_prefix() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 README=from-the-pr
    echo changed-on-main >"$work/README"
    git -C "$work" commit -q -am "main moves"
    git -C "$work" push -q origin main 2>/dev/null
    gate_run run 7 --dry-run
    assert_eq "rc" 1 "$rc"
    assert_contains "the conflict is named" "README" "$err"
    assert_eq "every line is prefixed" "" "$(grep -v '^codeo gate: ' <<<"$err" || true)"
}

t_queue_adds_label_via_rest_and_is_idempotent() {
    gate_setup '{"mode":"github","queueLabel":"ready to merge"}'
    gate_pr 7
    gate_run queue 7
    assert_eq "rc" 0 "$rc"
    assert_contains "output" 'codeo gate: queued PR #7 (label "ready to merge")' "$out"
    assert_contains "REST POST called" "api -X POST repos/o/r/issues/7/labels --input -" "$(gh_calls)"
    assert_contains "POST body" '{"labels":["ready to merge"]}' "$(<"$stubs/gh-body.log")"
    assert_lacks "no pr edit" "pr edit" "$(gh_calls)"
    # Second call sees the label already present and makes no second POST.
    : >"$stubs/gh.log"
    gate_run queue 7
    assert_eq "second rc" 0 "$rc"
    assert_contains "already queued" 'codeo gate: PR #7 is already queued (label "ready to merge")' "$out"
    assert_eq "no writes on second call" "" "$(gh_writes)"
}

t_queue_refuses_ineligible_prs_before_labelling() {
    gate_setup '{"mode":"local"}'
    # Draft PR
    gate_pr 7
    gh_pr_edit 7 '.isDraft = true'
    gate_run queue 7
    assert_eq "draft rc" 2 "$rc"
    assert_contains "draft msg" "draft" "$err"
    assert_eq "draft no write" "" "$(gh_writes)"
    # Closed PR
    gh_pr_edit 7 '.isDraft = false | .state = "CLOSED"'
    gate_run queue 7
    assert_eq "closed rc" 2 "$rc"
    assert_contains "closed msg" "not open" "$err"
    # Wrong base branch
    gh_pr_edit 7 '.state = "OPEN" | .baseRefName = "develop"'
    gate_run queue 7
    assert_eq "base rc" 2 "$rc"
    assert_contains "base msg" "develop" "$err"
    # Fork PR
    gh_pr_edit 7 '.baseRefName = "main" | .isCrossRepository = true'
    gate_run queue 7
    assert_eq "fork rc" 2 "$rc"
    assert_contains "fork msg" "fork" "$err"
    # Non-writer author
    gh_pr_edit 7 '.isCrossRepository = false'
    gh_perm dev read
    gate_run queue 7
    assert_eq "perm rc" 2 "$rc"
    assert_contains "perm msg" "permission" "$err"
    # Permission read failure fails closed with exit 4
    gh_perm dev fail
    gate_run queue 7
    assert_eq "perm infra rc" 4 "$rc"
    assert_eq "no writes on any refusal" "" "$(gh_writes)"
}

t_unqueue_removes_label_via_rest_and_is_idempotent() {
    gate_setup '{"mode":"github","queueLabel":"ready to merge"}'
    gate_pr 7
    # Not queued yet: exits 0 without calling DELETE
    gate_run unqueue 7
    assert_eq "not queued rc" 0 "$rc"
    assert_contains "not queued msg" 'codeo gate: PR #7 is not queued (no label "ready to merge")' "$out"
    assert_eq "no DELETE when absent" "" "$(gh_writes)"
    # Present on a draft PR: unqueue still removes it via URL-encoded REST DELETE
    gh_pr_edit 7 '.isDraft = true | .labels = [{"name":"ready to merge"}]'
    gate_run unqueue 7
    assert_eq "unqueue rc" 0 "$rc"
    assert_contains "unqueue msg" 'codeo gate: unqueued PR #7 (removed label "ready to merge")' "$out"
    assert_contains "REST DELETE encoded" "api -X DELETE repos/o/r/issues/7/labels/ready%20to%20merge" "$(gh_calls)"
    # Race where label disappeared between pr_load and DELETE (HTTP 404): still exits 0 cleanly
    : >"$GH_STATE/delete-404"
    gate_run unqueue 7
    assert_eq "404 race rc" 0 "$rc"
    assert_contains "404 race msg" 'not queued' "$out"
    rm -f "$GH_STATE/delete-404"
    # Real API failure exits 4
    : >"$GH_STATE/edit-fail"
    gate_run unqueue 7
    assert_eq "api fail rc" 4 "$rc"
    assert_contains "api fail msg" 'could not remove the label' "$err"
}

t_queue_and_unqueue_work_without_flock_setsid_shellcheck_or_local_mode() {
    gate_setup '{"mode":"github"}'
    gate_pr 7
    local saved=$gate_path
    gate_path="$stubs:$(PATH="$saved" path_without "$scratch/noflock" flock setsid shellcheck tar)"
    gate_run queue 7
    assert_eq "queue rc" 0 "$rc"
    assert_contains "queued" "queued PR #7" "$out"
    gate_run unqueue 7
    assert_eq "unqueue rc" 0 "$rc"
    assert_contains "unqueued" "unqueued PR #7" "$out"
    gate_path=$saved
}

t_status_works_without_flock_setsid_or_tar_and_reports_unknown_lock() {
    gate_setup '{"mode":"local","macHost":"studio","macMode":"required"}'
    gh_queue "7:2026-01-01T00:00:00Z"
    local saved=$gate_path
    gate_path="$stubs:$(PATH="$saved" path_without "$scratch/noflock" flock setsid tar)"
    # No lock file yet: exits 0, reports settings, lock free, and queued PRs
    gate_run status
    assert_eq "status without lock file rc" 0 "$rc"
    assert_contains "status mode" "codeo gate: mode=local" "$out"
    assert_contains "status macMode" "codeo gate: macMode=required" "$out"
    assert_contains "status lock free" "codeo gate: lock: free" "$out"
    assert_contains "status queued" "codeo gate: queued: PR #7 (2026-01-01T00:00:00Z)" "$out"
    # Existing gate.lock without flock: exits 0, lock line is unknown (neither free nor busy)
    local common lock_line
    common=$(git -C "$work" rev-parse --git-common-dir)
    [[ $common == /* ]] || common="$work/$common"
    mkdir -p "$common/codeo/gate"
    : >"$common/codeo/gate/gate.lock"
    gate_run status
    assert_eq "status with lock file and no flock rc" 0 "$rc"
    lock_line=$(grep '^codeo gate: lock:' <<<"$out" || true)
    assert_contains "lock unknown" "lock: unknown" "$lock_line"
    assert_contains "mentions flock" "flock" "$lock_line"
    assert_lacks "not free" "free" "$lock_line"
    assert_lacks "not busy" "busy" "$lock_line"
    assert_contains "still prints queue" "codeo gate: queued: PR #7" "$out"
    # run (without --dry-run), next, and watch still exit 2 when setsid or flock is missing
    gate_run run 7
    assert_eq "run without flock/setsid rc" 2 "$rc"
    gate_run next
    assert_eq "next without flock/setsid rc" 2 "$rc"
    gate_run watch --once
    assert_eq "watch without flock/setsid rc" 2 "$rc"
    gate_path=$saved
}

t_queue_and_unqueue_resolve_current_branch_pr_or_fail_cleanly() {
    gate_setup '{"mode":"github"}'
    gate_pr 7
    # On base branch main with no arg: exit 2
    gate_run queue
    assert_eq "main no arg rc" 2 "$rc"
    assert_contains "main no arg msg" 'currently on "main"' "$err"
    # On feature branch with a mapped PR: resolves PR #7
    git -C "$work" checkout -q -b feat/test-branch
    printf '7\n' >"$GH_STATE/branch-feat_test-branch.num"
    gate_run queue
    assert_eq "branch queue rc" 0 "$rc"
    assert_contains "branch queued" "queued PR #7" "$out"
    gate_run unqueue
    assert_eq "branch unqueue rc" 0 "$rc"
    assert_contains "branch unqueued" "unqueued PR #7" "$out"
    # On feature branch with no PR: exit 2
    rm -f "$GH_STATE/branch-feat_test-branch.num"
    gate_run queue
    assert_eq "no pr rc" 2 "$rc"
    assert_contains "no pr msg" "no pull request found" "$err"
    # Bad argument shapes: exit 2
    for bad in 0 abc --bogus; do
        gate_run queue "$bad"
        assert_eq "queue $bad rc" 2 "$rc"
        gate_run unqueue "$bad"
        assert_eq "unqueue $bad rc" 2 "$rc"
    done
    gate_run queue 7 8
    assert_eq "extra arg rc" 2 "$rc"
}

t_run_emits_phase_progress_on_stderr_without_ansi() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gate_run run 7 --dry-run
    assert_eq "rc" 0 "$rc"
    assert_eq "stdout unchanged" "codeo gate: PR #7 validated (dry run); nothing merged or written" "$out"
    assert_contains "PR header" "codeo gate: PR #7" "$err"
    assert_contains "fetch phase" "fetch & worktree" "$err"
    assert_contains "trial merge phase" "trial merge" "$err"
    assert_contains "qc-verdict gate" "qc-verdict" "$err"
    assert_contains "tests gate" "tests" "$err"
    assert_lacks "no ANSI escape" $'\033' "$err"
    assert_lacks "no CR" $'\r' "$err"
    CODEO_PROGRESS=0 gate_run run 7 --dry-run
    assert_eq "quiet rc" 0 "$rc"
    assert_lacks "CODEO_PROGRESS=0 silences progress" "trial merge" "$err"
}

t_live_progress_tty_counts_and_first_failure() {
    command -v script >/dev/null 2>&1 || return 0
    gate_setup '{"mode":"local"}'
    gate_pr 7 'tests/run.sh=#!/usr/bin/env bash
echo "[1/3] alpha.test.sh ok (1s)"
read -r -t 1.2 _ <> <(:) || true
echo "[2/3] broken.test.sh FAIL (1s)"
read -r -t 1.2 _ <> <(:) || true
echo "[3/3] gamma.test.sh ok (1s)"
exit 1'
    local pty="$scratch/pty_run" tty="$scratch/gate-tty.log" runsh="$scratch/gate-pty-run.sh"
    make_pty_run "$pty" "$(command -v bash)"
    cat >"$runsh" <<RUN
#!/usr/bin/env bash
cd "$work"
export PATH="$gate_path" GH_STATE="$GH_STATE" GATE_LOG="$GATE_LOG"
unset CODEO_PROGRESS
exec bash "$plugin_root/scripts/gate.sh" run 7
RUN
    chmod +x "$runsh"
    "$pty" "$tty" "bash $runsh" </dev/null >/dev/null 2>&1 || true
    local body
    body=$(<"$tty")
    assert_contains "tty shows test counts" "1/3 (0 failed)" "$body"
    assert_contains "tty shows last file" "last: alpha.test.sh" "$body"
    assert_contains "tty shows early first failure notice" "first failure: broken.test.sh" "$body"
}

t_non_tty_heartbeat_plain_and_progress_off_silent() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 'tests/run.sh=#!/usr/bin/env bash
echo "[1/2] first.test.sh ok (1s)"
read -r -t 2.2 _ <> <(:) || true
echo "[2/2] second.test.sh ok (1s)"
exit 0'
    CODEO_GATE_HEARTBEAT=1 gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_contains "heartbeat prints counts and host" "1/2 (0 failed) · last: first.test.sh on local" "$err"
    assert_eq "no ANSI on non-tty" 0 "$(printf '%s' "$err" | grep -c $'\033' || true)"
    assert_eq "no CR on non-tty" 0 "$(printf '%s' "$err" | grep -c $'\r' || true)"

    gate_setup '{"mode":"local"}'
    gate_pr 7 'tests/run.sh=#!/usr/bin/env bash
echo "[1/2] first.test.sh ok (1s)"
read -r -t 2.2 _ <> <(:) || true
echo "[2/2] second.test.sh ok (1s)"
exit 0'
    CODEO_PROGRESS=0 CODEO_GATE_HEARTBEAT=1 gate_run run 7
    assert_eq "progress=0 rc" 0 "$rc"
    assert_eq "progress=0 prints no stderr progress" "" "$err"
}

t_older_run_sh_without_progress_passes_gate() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 'tests/run.sh=#!/usr/bin/env bash
# Older runner ignores CODEO_TEST_PROGRESS and emits no progress lines.
echo "all cases passed"
exit 0'
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_eq "merged" 1 "$(gh_calls | grep -c '^pr merge')"
}

t_status_shows_active_phase_and_handles_older_gate_run() {
    gate_setup '{"mode":"local"}'
    local st
    st=$(state_dir)
    mkdir -p "$st"
    # Older gate.run without phase= still works cleanly
    start_holder
    gate_run status
    assert_eq "legacy status rc" 0 "$rc"
    assert_contains "legacy busy line" "busy: PR #9, pid 4242," "$out"
    assert_lacks "legacy has no phase field" "phase:" "$out"
    echo x >"$holder_fifo" 2>/dev/null || true
    holder_fifo=
    sleep 0.2

    # Active run with CODEO_PROGRESS=0 still updates gate.run with phase and live counts
    local hold="$scratch/phase.hold" ready="$scratch/phase.ready"
    gate_pr 7 "tests/run.sh=#!/usr/bin/env bash
echo '[1/4] one.test.sh ok (1s)'
: >'$ready'
for _ in \$(seq 200); do [[ -e '$hold' ]] && break; read -r -t 0.1 _ <> <(:) || true; done
echo '[4/4] four.test.sh ok (1s)'
exit 0"
    (cd "$work" && PATH="$gate_path" CODEO_PROGRESS=0 bash "$plugin_root/scripts/gate.sh" run 7 >/dev/null 2>&1) &
    local rpid=$!
    for _ in $(seq 100); do
        [[ -e "$ready" ]] && grep -q '^phase=tests (1/4)' "$st/gate.run" 2>/dev/null && break
        sleep 0.1
    done
    gate_run status
    : >"$hold"
    wait "$rpid" || true
    assert_eq "active status rc" 0 "$rc"
    assert_contains "active status shows phase and counts" "busy: PR #7, phase: tests (1/4), pid " "$out"
    assert_contains "active status shows local linux host" "codeo gate: active linux host: local" "$out"
    assert_lacks "active local status has no fallback" "fallback:" "$out"
    assert_lacks "active local status has no mac host" "active mac host:" "$out"
    assert_contains "local proof names linux host local" '- linux host: `local`' "$(gh_comments 7)"
    assert_lacks "local proof has no fallback" "controller fallback:" "$(gh_comments 7)"
}

t_next_status_and_busy_report_picked_pr_across_phases() {
    gate_setup '{"mode":"local"}'
    local st hold="$scratch/next-phase.hold" ready="$scratch/next-phase.ready"
    local list_block="$scratch/next-list.block" list_ready="$scratch/next-list.ready" list_release="$scratch/next-list.release"
    st=$(state_dir)
    gate_pr 7 "tests/run.sh=#!/usr/bin/env bash
echo '[1/4] one.test.sh ok (1s)'
: >'$ready'
for _ in \$(seq 200); do [[ -e '$hold' ]] && break; read -r -t 0.1 _ <> <(:) || true; done
echo '[4/4] four.test.sh ok (1s)'
exit 0"
    gh_queue "7:2026-01-01T00:00:00Z"

    # Pause only the first `gh pr list` call (gate next's queue check) so `gate status`'s own `gh pr list` does not block.
    mv "$stubs/gh" "$stubs/gh.real"
    cat >"$stubs/gh" <<WRAP
#!/usr/bin/env bash
if [[ \${1:-} == pr && \${2:-} == list ]] && mv "$list_block" "$list_ready" 2>/dev/null; then
    for _ in \$(seq 200); do
        [[ -e "$list_release" ]] && break
        read -r -t 0.1 _ <> <(:) || true
    done
fi
exec "$stubs/gh.real" "\$@"
WRAP
    chmod +x "$stubs/gh"
    : >"$list_block"

    (cd "$work" && PATH="$gate_path" CODEO_PROGRESS=0 bash "$gate_bin" next >/dev/null 2>&1) &
    local rpid=$!
    for _ in $(seq 100); do
        [[ -e $list_ready ]] && break
        sleep 0.05
    done
    assert_eq "paused before picking PR" yes "$([[ -e $list_ready ]] && echo yes || echo no)"

    # Before a PR is picked: neither status nor a busy second command should look like a PR number.
    gate_run status
    assert_eq "before pick status rc" 0 "$rc"
    local lock_line
    lock_line=$(grep '^codeo gate: lock:' <<<"$out" || true)
    assert_contains "before pick status shows checking queue" "codeo gate: lock: busy: phase: checking queue, pid " "$lock_line"
    assert_lacks "before pick status lock line has no PR #" "PR #" "$lock_line"

    gate_run run 8 --dry-run
    assert_eq "before pick busy run rc" 75 "$rc"
    assert_contains "before pick busy run message" "codeo gate: busy: another run holds the lock (pid " "$out"
    assert_lacks "before pick busy run has no PR #" "PR #" "$out"

    gate_run next
    assert_eq "before pick busy next rc" 75 "$rc"
    assert_lacks "before pick busy next has no PR #" "PR #" "$out"

    # Release the queue read so `gate next` picks PR #7 and advances through phases into `tests (1/4)`.
    : >"$list_release"
    for _ in $(seq 200); do
        [[ -e $ready ]] && grep -q '^phase=tests (1/4)' "$st/gate.run" 2>/dev/null && break
        sleep 0.05
    done
    assert_eq "reached tests (1/4)" yes "$(grep -q '^phase=tests (1/4)' "$st/gate.run" 2>/dev/null && echo yes || echo no)"

    # After phase updates: status and busy commands must still name PR #7 (never PR #-).
    gate_run status
    assert_eq "after pick status rc" 0 "$rc"
    assert_contains "after pick status shows PR #7 and phase" "codeo gate: lock: busy: PR #7, phase: tests (1/4), pid " "$out"
    assert_lacks "after pick status has no PR #-" "PR #-" "$out"

    gate_run run 8 --dry-run
    assert_eq "after pick busy run rc" 75 "$rc"
    assert_contains "after pick busy run names PR #7" "codeo gate: busy: PR #7 by pid " "$out"
    assert_lacks "after pick busy run has no PR #-" "PR #-" "$out"

    gate_run next
    assert_eq "after pick busy next rc" 75 "$rc"
    assert_contains "after pick busy next names PR #7" "codeo gate: busy: PR #7 by pid " "$out"
    assert_lacks "after pick busy next has no PR #-" "PR #-" "$out"

    : >"$hold"
    local wrc=0
    wait "$rpid" || wrc=$?
    assert_eq "next completed cleanly" 0 "$wrc"
    assert_contains "PR #7 merged" "pr merge 7 --squash" "$(gh_calls)"
}

t_watch_once_status_and_busy_report_picked_pr_after_phase_update() {
    gate_setup '{"mode":"local"}'
    local st hold="$scratch/watch-phase.hold" ready="$scratch/watch-phase.ready"
    st=$(state_dir)
    gate_pr 7 "tests/run.sh=#!/usr/bin/env bash
echo '[1/4] one.test.sh ok (1s)'
: >'$ready'
for _ in \$(seq 200); do [[ -e '$hold' ]] && break; read -r -t 0.1 _ <> <(:) || true; done
echo '[4/4] four.test.sh ok (1s)'
exit 0"
    gh_queue "7:2026-01-01T00:00:00Z"

    (cd "$work" && PATH="$gate_path" CODEO_PROGRESS=0 bash "$gate_bin" watch --once >/dev/null 2>&1) &
    local rpid=$!
    for _ in $(seq 200); do
        [[ -e $ready ]] && grep -q '^phase=tests (1/4)' "$st/gate.run" 2>/dev/null && break
        sleep 0.05
    done
    assert_eq "watch reached tests (1/4)" yes "$(grep -q '^phase=tests (1/4)' "$st/gate.run" 2>/dev/null && echo yes || echo no)"

    gate_run status
    assert_eq "watch status rc" 0 "$rc"
    assert_contains "watch status shows PR #7 and phase" "codeo gate: lock: busy: PR #7, phase: tests (1/4), pid " "$out"
    assert_lacks "watch status has no PR #-" "PR #-" "$out"

    gate_run run 8 --dry-run
    assert_eq "watch busy run rc" 75 "$rc"
    assert_contains "watch busy run names PR #7" "codeo gate: busy: PR #7 by pid " "$out"
    assert_lacks "watch busy run has no PR #-" "PR #-" "$out"

    : >"$hold"
    local wrc=0
    wait "$rpid" || wrc=$?
    assert_eq "watch --once completed cleanly" 0 "$wrc"
    assert_contains "PR #7 merged" "pr merge 7 --squash" "$(gh_calls)"
}

t_legacy_dash_pr_in_gate_run_does_not_look_like_a_pr_number() {
    gate_setup '{"mode":"local"}'
    local st lock_line
    st=$(state_dir)
    start_holder
    printf 'pid=4242\npr=-\nstarted=1\n' >"$st/gate.run"
    gate_run status
    assert_eq "legacy dash status rc" 0 "$rc"
    lock_line=$(grep '^codeo gate: lock:' <<<"$out" || true)
    assert_contains "legacy dash status omits PR #" "codeo gate: lock: busy: pid 4242, since 1970-01-01T00:00:01Z" "$lock_line"
    assert_lacks "legacy dash status has no PR #" "PR #" "$lock_line"

    gate_run run 7 --dry-run
    assert_eq "legacy dash busy rc" 75 "$rc"
    assert_contains "legacy dash busy message" "codeo gate: busy: another run holds the lock (pid 4242)" "$out"
    assert_lacks "legacy dash busy has no PR #" "PR #" "$out"

    printf 'pid=4242\npr=-\nstarted=1\nphase=starting\n' >"$st/gate.run"
    gate_run status
    assert_eq "legacy dash with phase status rc" 0 "$rc"
    lock_line=$(grep '^codeo gate: lock:' <<<"$out" || true)
    assert_contains "legacy dash with phase status" "codeo gate: lock: busy: phase: starting, pid 4242, since 1970-01-01T00:00:01Z" "$lock_line"
    assert_lacks "legacy dash with phase has no PR #" "PR #" "$lock_line"
    stop_holder
}

t_pending_phase_descriptions_never_after_success_and_dry_run_quiet() {
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    local statuses
    statuses=$(gh_statuses)
    assert_contains "qc-verdict pending" "pending running qc-verdict" "$statuses"
    assert_contains "containers pending" "pending running containers" "$statuses"
    assert_contains "shellcheck pending" "pending running shellcheck" "$statuses"
    assert_contains "tests pending" "pending running tests" "$statuses"
    # No pending status after success
    local after_success
    after_success=$(awk 'seen { print } $2 == "success" { seen = 1 }' <<<"$statuses")
    assert_eq "nothing after success on green merge" "" "$after_success"

    # --dry-run writes no statuses at all
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gate_run run 7 --dry-run
    assert_eq "dry-run rc" 0 "$rc"
    assert_eq "dry-run zero statuses" "" "$(gh_statuses)"
}

t_pr_comments_redact_secrets_in_review_and_logs_preserving_shas() {
    local doc body head_sha
    doc='{"summary":"Found AKIAIOSFODNN7EXAMPLE and sk_live_1234567890abcdef","findings":[{"severity":"blocking","title":"leak","where":"a.sh:1","detail":"jwt eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c and PRIVATE_KEY=supersecretvalue123"}]}'
    gate_setup '{"mode":"local","prReview":"required"}'
    gate_stub_review "$doc"
    gate_pr 7
    head_sha=$(jq -r .headRefOid "$GH_STATE/pr-7.json")
    gate_run run 7
    assert_eq "review fail rc" 1 "$rc"
    body=$(gh_comments 7)
    assert_lacks "no AWS key" "AKIAIOSFODNN7EXAMPLE" "$body"
    assert_lacks "no Stripe key" "sk_live_1234567890abcdef" "$body"
    assert_lacks "no JWT" "SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c" "$body"
    assert_lacks "no PRIVATE_KEY value" "supersecretvalue123" "$body"
    assert_contains "PR head SHA preserved" "- PR head: \`$head_sha\`" "$body"

    # Also verify failure log tail redaction (e.g. a failing test log printing PEM + Slack + npm tokens)
    gate_setup '{"mode":"local"}'
    cat >"$work/tests/run.sh" <<'EOF'
#!/usr/bin/env bash
echo "-----BEGIN RSA PRIVATE KEY-----"
echo "MIIEowIBAAKCAQEASecretPemBodyLine"
echo "-----END RSA PRIVATE KEY-----"
echo "slack=xoxb-1234567890-abcdefghij npm=npm_1234567890abcdef"
exit 1
EOF
    git -C "$work" checkout -q main
    git -C "$work" add tests/run.sh && git -C "$work" commit -q -m "secret log test" && git -C "$work" push -q origin main 2>/dev/null
    gate_pr 9
    head_sha=$(jq -r .headRefOid "$GH_STATE/pr-9.json")
    gate_run run 9
    assert_eq "test fail rc" 1 "$rc"
    body=$(gh_comments 9)
    assert_lacks "no PEM body" "MIIEowIBAAKCAQEASecretPemBodyLine" "$body"
    assert_lacks "no Slack token" "xoxb-1234567890-abcdefghij" "$body"
    assert_lacks "no npm token" "npm_1234567890abcdef" "$body"
    assert_contains "PR head SHA preserved in test failure" "- PR head: \`$head_sha\`" "$body"
}

t_gate_report_moved_ignores_spoofed_non_writer_comment() {
    gate_setup '{"mode":"local"}'
    # Move main during the run so gate_report_moved fires
    cat >"$work/tests/run.sh" <<'EOF'
#!/usr/bin/env bash
c=$(GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com git commit-tree "HEAD^{tree}" -p refs/codeo-gate/base -m moved) && git push -q "$(git remote get-url origin)" "$c:refs/heads/main"
exit 0
EOF
    git -C "$work" checkout -q main
    git -C "$work" add tests/run.sh && git -C "$work" commit -q -m "move main" && git -C "$work" push -q origin main 2>/dev/null
    gate_pr 7
    # Non-writer posts a fake moved comment; gate_report_moved must ignore it and still post its own moved comment.
    gh_perm attacker read
    gh_pr_edit 7 '.comments = [{author: {login: "attacker"}, body: "<!-- codeo-gate -->\n<!-- codeo-gate:moved -->\nspoofed"}]'
    gate_run run 7
    assert_eq "moved rc" 3 "$rc"
    assert_eq "real moved comment posted despite spoof" 1 "$(grep -c 'will be re-validated' <<<"$(gh_comments 7)" || true)"
}

t_host_suite_env_i_strips_credentials() {
    gate_setup '{"mode":"local"}'
    gate_pr 7 "tests/run.sh=$(printf 'env | sort > "%s/host-env.seen"' "$scratch")"
    out=$(cd "$work" && GH_TOKEN=ghp_supersecret123456 GITHUB_TOKEN=ghp_othersecret123456 \
        SSH_AUTH_SOCK=/tmp/fake-ssh.sock AWS_SECRET_ACCESS_KEY=aws-secret \
        GOOGLE_APPLICATION_CREDENTIALS=/tmp/gcp.json CODEO_TEST_JOBS=4 CODEO_TEST_TIMES=1 \
        PATH="$gate_path" bash "$gate_bin" run 7 --dry-run 2>"$scratch/err") && rc=0 || rc=$?
    err=$(<"$scratch/err")
    assert_eq "rc" 0 "$rc"
    local seen
    seen=$(cat "$scratch/host-env.seen")
    assert_lacks "GH_TOKEN stripped" "GH_TOKEN=" "$seen"
    assert_lacks "GITHUB_TOKEN stripped" "GITHUB_TOKEN=" "$seen"
    assert_lacks "SSH_AUTH_SOCK stripped" "SSH_AUTH_SOCK=" "$seen"
    assert_lacks "AWS_SECRET_ACCESS_KEY stripped" "AWS_SECRET_ACCESS_KEY=" "$seen"
    assert_lacks "GOOGLE_APPLICATION_CREDENTIALS stripped" "GOOGLE_APPLICATION_CREDENTIALS=" "$seen"
    assert_contains "CODEO_TEST_JOBS preserved" "CODEO_TEST_JOBS=4" "$seen"
    assert_contains "CODEO_TEST_TIMES preserved" "CODEO_TEST_TIMES=1" "$seen"
    assert_contains "CODEO_TEST_PROGRESS set" "CODEO_TEST_PROGRESS=1" "$seen"
}

t_gate_reads_gate_and_review_strictly_from_main_wt() {
    gate_setup '{"mode":"local","prReview":"required","requireApproval":true,"allowHostRunner":true}'
    gate_stub_review
    make_agy_programs
    gatekeeper_agy_command "agy-block"
    gate_pr 7
    gh_pr_edit 7 '.reviewDecision="APPROVED"'
    # Tamper with the invoking working tree's .codeo/config.json (uncommitted): disable prReview,
    # swap review.agy.command to agy-empty, and disable requireApproval. $main_wt MUST win!
    jq --arg c "agy-empty" '.gate.prReview = "off" | .gate.requireApproval = false | .review.agy.command = $c' \
        "$work/.codeo/config.json" >"$scratch/cfg.tmp"
    mv "$scratch/cfg.tmp" "$work/.codeo/config.json"
    gate_run run 7 --dry-run
    assert_eq "rc: trusted main_wt blocking review won" 1 "$rc"
    assert_eq "review used main_wt command" "agy-block plans=" "$(cat "$GATE_LOG-config")"

    # Also verify dirty working tree disabling requireApproval cannot bypass main_wt requireApproval=true!
    gh_pr_edit 7 '.reviewDecision="REVIEW_REQUIRED"'
    gate_run run 7 --dry-run
    assert_eq "unapproved PR refused by main_wt requireApproval" 2 "$rc"
    assert_contains "refusal names approval" "not approved" "$err"
}

t_require_approval_enforced_when_configured_or_multidev_ruleset() {
    # 1. Explicit gate.requireApproval: true
    gate_setup '{"mode":"local","requireApproval":true,"allowHostRunner":true}'
    gate_pr 7
    gate_run run 7 --dry-run
    assert_eq "unapproved rc" 2 "$rc"
    assert_contains "unapproved msg" "reviewDecision" "$err"
    gh_pr_edit 7 '.reviewDecision="CHANGES_REQUESTED"'
    gate_run run 7 --dry-run
    assert_eq "changes requested rc" 2 "$rc"
    gh_pr_edit 7 '.reviewDecision="APPROVED"'
    gate_run run 7
    assert_eq "approved rc" 0 "$rc"
    assert_contains "approved merged" "pr merge 7" "$(gh_calls)"

    # 2. Approval dismissed mid-run is caught at recheck before merge
    gate_setup '{"mode":"local","requireApproval":true,"allowHostRunner":true}'
    gate_pr 7 "tests/run.sh=$(printf 'jq '\''.reviewDecision="REVIEW_REQUIRED"'\'' "%s/pr-7.json" >"%s/x" && mv "%s/x" "%s/pr-7.json"' "$GH_STATE" "$GH_STATE" "$GH_STATE" "$GH_STATE")"
    gh_pr_edit 7 '.reviewDecision="APPROVED"'
    gate_run run 7
    assert_eq "dismissed mid-run rc" 2 "$rc"
    assert_contains "dismissed mid-run msg" "no longer approved" "$err"
    assert_lacks "not merged after dismissal" "pr merge 7" "$(gh_calls)"

    # 3. Auto-enabled from multi-dev .github/rulesets/default-branch.json (bypass_actors: [])
    gate_setup '{"mode":"local","allowHostRunner":true}'
    mkdir -p "$work/.github/rulesets"
    cat >"$work/.github/rulesets/default-branch.json" <<'RS'
{"name":"default","target":"branch","enforcement":"active","rules":[{"type":"pull_request","parameters":{"required_approving_review_count":1,"require_code_owner_review":true}}],"bypass_actors":[]}
RS
    git -C "$work" add .github/rulesets/default-branch.json
    git -C "$work" commit -q -m "add multidev default-branch ruleset"
    git -C "$work" push -q origin main 2>/dev/null
    gate_pr 8
    gate_run run 8 --dry-run
    assert_eq "multidev auto-requireApproval refuses unapproved" 2 "$rc"
    gh_pr_edit 8 '.reviewDecision="APPROVED"'
    gate_run run 8 --dry-run
    assert_eq "multidev auto-requireApproval accepts approved" 0 "$rc"

    # 4. Solo .github/rulesets/default-branch.json (with admin bypass_actors) defaults requireApproval to false
    cat >"$work/.github/rulesets/default-branch.json" <<'RS'
{"name":"default","target":"branch","enforcement":"active","rules":[{"type":"pull_request","parameters":{"required_approving_review_count":1,"require_code_owner_review":true}}],"bypass_actors":[{"actor_id":5,"actor_type":"RepositoryRole","bypass_mode":"pull_request"}]}
RS
    git -C "$work" add .github/rulesets/default-branch.json
    git -C "$work" commit -q -m "solo default-branch ruleset"
    git -C "$work" push -q origin main 2>/dev/null
    gate_pr 9
    gate_run run 9 --dry-run
    assert_eq "solo ruleset defaults requireApproval=false" 0 "$rc"
}

t_labeler_permission_verified_rejects_triage_and_fails_closed_on_events_error() {
    gate_setup '{"mode":"local"}'
    gate_pr 6
    gate_pr 7
    gh_pr_edit 6 '.labels=[{"name":"ready-to-merge"}]'
    gh_pr_edit 7 '.labels=[{"name":"ready-to-merge"}]'
    gh_perm triager triage
    gh_labeler 6 triager
    gh_labeler 7 dev

    # Direct run refuses triage-applied queueLabel
    gate_run run 6 --dry-run
    assert_eq "triage labeler refused rc" 2 "$rc"
    assert_contains "triage labeler msg" 'applied by triager with "triage" permission' "$err"

    # next skips triage-labeled PR #6 and merges writer-labeled PR #7
    gh_queue "6:2026-01-01T00:00:00Z" "7:2026-01-02T00:00:00Z"
    gate_run next
    assert_eq "next rc" 0 "$rc"
    assert_contains "skipped PR 6" "skipping PR #6" "$err"
    assert_contains "merged PR 7" "pr merge 7" "$(gh_calls)"

    # Missing labeled event for the queue label is refused (exit 2)
    gate_pr 8
    gh_pr_edit 8 '.labels=[{"name":"ready-to-merge"}]'
    gh_events 8 '[]'
    gate_run run 8 --dry-run
    assert_eq "missing label event rc" 2 "$rc"
    assert_contains "missing label event msg" "no verifiable actor" "$err"

    # Events API failure fails closed (EX_INFRA = 4)
    gate_pr 9
    gh_pr_edit 9 '.labels=[{"name":"ready-to-merge"}]'
    : >"$GH_STATE/events-fail-9"
    gate_run run 9 --dry-run
    assert_eq "events API failure rc" 4 "$rc"
    assert_contains "events API failure msg" "could not read label events" "$err"
}

t_bot_pr_404_collaborator_skipped_without_stalling_queue() {
    gate_setup '{"mode":"local"}'
    gate_pr 6
    gate_pr 7
    gh_pr_edit 6 '.author.login="dependabot[bot]" | .labels=[{"name":"ready-to-merge"}]'
    gh_pr_edit 7 '.labels=[{"name":"ready-to-merge"}]'
    gh_perm 'dependabot[bot]' 404
    gh_queue "6:2026-01-01T00:00:00Z" "7:2026-01-02T00:00:00Z"
    gate_run next
    assert_eq "next skips bot 404 and merges PR 7" 0 "$rc"
    assert_contains "skipped bot PR 6" "skipping PR #6" "$err"
    assert_contains "not a collaborator reason" "not a collaborator" "$err"
    assert_contains "PR 7 merged" "pr merge 7" "$(gh_calls)"
    assert_lacks "PR 6 not merged" "pr merge 6" "$(gh_calls)"
}

t_multidev_host_runner_requires_allow_host_runner_opt_in() {
    gate_setup '{"mode":"local","requireApproval":true}'
    gate_pr 7
    gh_pr_edit 7 '.reviewDecision="APPROVED"'
    gate_run run 7 --dry-run
    assert_eq "multidev host runner refused without opt-in" 2 "$rc"
    assert_contains "names allowHostRunner" "gate.allowHostRunner" "$err"

    gate_setup '{"mode":"local","requireApproval":true,"allowHostRunner":true}'
    gate_pr 7
    gh_pr_edit 7 '.reviewDecision="APPROVED"'
    gate_run run 7 --dry-run
    assert_eq "multidev host runner allowed with opt-in" 0 "$rc"
    assert_contains "emits host runner warning" 'warning: running suite' "$err"
}

cases=(
    t_run_emits_phase_progress_on_stderr_without_ansi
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
    t_refused_prs_exit_2
    t_permission_levels_accepted
    t_permission_read_failure_fails_closed
    t_gh_pr_view_failure_is_infra_4
    t_head_differs_between_api_and_fetch_exit_3
    t_trial_merge_conflict_exit_1_and_main_untouched
    t_dry_run_builds_the_trial_merge_and_cleans_up
    t_term_mid_run_cleans_up
    t_stale_worktrees_of_a_crashed_run_are_swept
    t_non_conflict_merge_failure_is_infra_4
    t_dry_run_green_runs_the_gates_in_order
    t_qc_verdict_failure_stops_the_rest
    t_containers_check_failure
    t_suite_failure
    t_tests_gate_runs_without_host_codeo_variables
    t_a_pr_cannot_replace_the_qc_verdict_script
    t_dry_run_failure_makes_no_github_write
    t_conflict_now_removes_the_label_and_comments
    t_term_mid_gate_cleans_up
    t_term_kills_the_gates_grandchildren
    t_repository_path_with_a_space
    t_green_run_merges_with_match_head_commit
    t_no_merge_comments_but_never_merges
    t_no_merge_failure_removes_the_label_like_a_merging_run
    t_dry_run_never_merges_or_comments
    t_head_moved_during_validation_exit_3
    t_origin_main_moved_during_validation_exit_3
    t_github_reports_a_head_mismatch_exit_3
    t_a_merge_call_that_fails_after_merging_is_a_merge
    t_any_other_merge_failure_exit_4_label_kept
    t_comment_failure_after_a_merge_is_a_warning
    t_origin_main_is_never_pushed_by_the_gate
    t_comment_fence_outgrows_the_longest_backtick_run
    t_comment_body_is_capped_at_60000_bytes
    t_failure_comment_uses_the_shared_fence_and_cap
    t_run_pr_resets_the_previous_results
    t_head_differs_between_api_and_fetch_comments_once_and_keeps_the_label
    t_unknown_flag_merge_failure_is_exit_4_not_a_head_move
    t_compose_comment_leaves_lc_all_alone
    t_next_runs_the_oldest_labelled_pr
    t_next_skips_refused_prs_and_serves_the_oldest_acceptable_one
    t_next_with_only_refused_prs_exits_0_idle
    t_next_with_nothing_queued_exits_0
    t_next_is_refused_unless_local
    t_next_busy_75
    t_next_read_failure_exit_4
    t_next_does_not_skip_oldest_pr_on_permission_read_failure
    t_moved_comment_is_not_duplicated_across_consecutive_cycles
    t_watch_once_is_next
    t_watch_sleeps_the_interval_when_idle
    t_watch_sleeps_after_exits_3_4_75_but_not_after_0_or_1
    t_watch_stops_with_exit_2_when_the_user_unsets_the_mode
    t_watch_stops_with_exit_2_when_the_repository_mode_changes
    t_watch_follows_a_changed_setting_without_stopping
    t_watch_stops_with_exit_2_when_a_setting_becomes_invalid
    t_watch_rejects_a_bad_interval
    t_watch_stops_with_exit_0_on_term_after_cleanup
    t_status_prints_settings_lock_and_queue
    t_status_reports_a_busy_lock_and_ignores_a_stale_run_file
    t_gate_when_exports_utc_to_the_formatter
    t_status_prints_the_criterions_timestamp_under_a_new_york_zone
    t_status_when_gh_fails_exit_4
    t_review_off_never_calls_review_sh
    t_review_runs_last_with_the_documented_arguments
    t_review_does_not_run_when_an_earlier_gate_failed
    t_advisory_blocking_finding_is_posted_and_merges
    t_required_blocking_finding_exit_1
    t_required_non_blocking_only_merges
    t_empty_findings_list_is_clear
    t_advisory_review_not_run_is_noted
    t_required_review_not_run_exit_4_label_kept
    t_other_review_failures_follow_the_mode
    t_unsound_findings_documents_are_never_a_pass
    t_blocking_severity_is_case_insensitive
    t_finding_text_cannot_ping_mark_up_or_escape_the_fence
    t_oversize_findings_keep_the_comment_under_60000_bytes
    t_malformed_findings_count_as_not_run
    t_dry_run_runs_the_review_but_posts_nothing
    t_review_runs_from_the_installed_copy_not_the_pr
    t_term_mid_review_cleans_up
    t_conflict_file_names_cannot_ping_or_mark_up
    t_conflict_list_is_capped
    t_gate_kill_group_falls_back_to_the_pid
    t_setsid_is_run_with_wait_and_probed
    t_setsid_without_wait_is_refused_exit_2
    t_blocking_severity_ignores_surrounding_whitespace
    t_failed_gate_log_on_stderr_has_no_control_characters
    t_the_review_reads_the_gatekeepers_config_not_the_prs
    t_the_gatekeepers_config_reaches_a_tree_without_one_or_with_a_link
    t_a_relative_agy_command_is_refused_before_the_review_runs
    t_a_bare_or_absolute_agy_command_is_accepted
    t_no_usable_config_is_a_prerequisite_error_exit_2
    t_a_shellcheck_exit_2_the_pr_causes_is_an_ordinary_failure
    t_a_missing_shellcheck_is_infra_exit_4_with_no_comment
    t_a_failure_whose_label_cannot_be_removed_makes_watch_nap
    t_label_removal_falls_back_to_rest_on_projectcards_deprecation
    t_gate_exec_gives_the_tests_default_sigint
    t_a_shellcheck_older_than_the_pin_is_infra_exit_4
    t_a_pin_that_is_not_a_version_means_the_version_is_not_checked
    t_a_shellcheck_newer_than_the_pin_is_infra_exit_4
    t_a_matching_shellcheck_runs_the_gate
    t_no_pin_means_the_version_is_not_checked
    t_a_failing_pin_probe_means_the_version_is_not_checked
    t_tar_is_required_only_when_the_mac_gate_runs
    t_every_line_of_a_multi_line_failure_text_carries_the_prefix
    t_queue_adds_label_via_rest_and_is_idempotent
    t_queue_refuses_ineligible_prs_before_labelling
    t_unqueue_removes_label_via_rest_and_is_idempotent
    t_queue_and_unqueue_work_without_flock_setsid_shellcheck_or_local_mode
    t_status_works_without_flock_setsid_or_tar_and_reports_unknown_lock
    t_queue_and_unqueue_resolve_current_branch_pr_or_fail_cleanly
    t_green_run_posts_pending_then_success_before_the_merge
    t_gate_failure_posts_failure
    t_conflict_posts_failure
    t_no_merge_never_posts_success
    t_dry_run_posts_no_status
    t_moved_leaves_pending
    t_status_description_is_capped_at_140
    t_success_write_failure_exit_4_nothing_merged
    t_pending_write_failure_is_a_warning
    t_pending_permission_failure_exits_4_before_gates
    t_failure_write_failure_changes_nothing_else
    t_infrastructure_exit_posts_error
    t_merge_failure_overwrites_success
    t_merge_head_moved_overwrites_success
    t_merge_retries_while_github_has_not_counted_the_status
    t_merge_gives_up_after_three_retries
    t_signal_after_success_overwrites_it
    t_signal_during_merge_that_lands_keeps_success
    t_signal_during_the_success_write_overwrites_it
    t_hangup_after_success_overwrites_it
    t_hangup_under_ignored_sighup_passes
    t_main_moving_during_a_merge_retry_stops_the_merge
    t_live_progress_tty_counts_and_first_failure
    t_non_tty_heartbeat_plain_and_progress_off_silent
    t_older_run_sh_without_progress_passes_gate
    t_status_shows_active_phase_and_handles_older_gate_run
    t_next_status_and_busy_report_picked_pr_across_phases
    t_watch_once_status_and_busy_report_picked_pr_after_phase_update
    t_legacy_dash_pr_in_gate_run_does_not_look_like_a_pr_number
    t_pending_phase_descriptions_never_after_success_and_dry_run_quiet
    t_pr_comments_redact_secrets_in_review_and_logs_preserving_shas
    t_gate_report_moved_ignores_spoofed_non_writer_comment
    t_host_suite_env_i_strips_credentials
    t_gate_reads_gate_and_review_strictly_from_main_wt
    t_require_approval_enforced_when_configured_or_multidev_ruleset
    t_labeler_permission_verified_rejects_triage_and_fails_closed_on_events_error
    t_bot_pr_404_collaborator_skipped_without_stalling_queue
    t_multidev_host_runner_requires_allow_host_runner_opt_in
)
ran=0
for c in "${cases[@]}"; do
    case_desc=$c
    [[ -z ${GATE_ONLY:-} || $c == *"$GATE_ONLY"* ]] || continue
    ran=$((ran + 1))
    rm -rf "$scratch/work" "$scratch/origin.git" "$scratch/stubs" "$scratch/noflock" "$scratch/ghstate"
    [[ -z ${GATE_TRACE:-} ]] || echo "case $c" >&2
    "$c"
done

if ((ran == 0)); then
    echo "FAIL: GATE_ONLY=$GATE_ONLY matches no case"
    exit 1
fi
if ((failures > 0)); then
    echo "$failures failure(s)"
    exit 1
fi
echo "all cases passed"
