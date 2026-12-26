#!/usr/bin/env bash
# Exercises `intake.sh lease steal` against real scratch git repos, a seeded config and a stubbed `gh`, part 2 of 2
# (issue #421): a lease taken over from a holder that went quiet, its reasons, signals and record, the review fixes
# for it, the unreadable and hosted worlds, the lease races, and the cases under a BSD-style `date` and `sed`.
# Shares tests/fixtures/intake-lease-lib.sh with intake-lease.test.sh. Touches no real git config, secrets, network or
# CODEO_GITHUB_LOGIN.
#
#   intake-lease-steal.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

source "$(dirname "${BASH_SOURCE[0]}")/fixtures/intake-lease-lib.sh"

# --- lease steal -------------------------------------------------------------------------------

# A clone on a branch origin does not have, so the holder's branch counts for nothing.
steal_world() { # <resource> [holder issue]
    o=$(origin_with)
    c=$(clone_of "$o")
    HOOK_ORIGIN=$o
    git -C "$c" checkout -q -b feat/x
    LEASE_LOGIN=alice CHECKOUT=box-a run_full "$c" lease take "$1" "${2:-7}" deploy
}
# Rewrites a held lease's since: on origin, to age it.
age_lease() { # <origin> <lease file stem> <iso>
    local t
    t=$(mktemp -d "$scratch_root/al.XXXXXX")
    git clone -q -b codeo/intake "$1" "$t"
    edit_in_place "s/^since:.*/since:   $3/" "$t/.codeo/intake/leases/$2.md"
    git -C "$t" add -A
    git -C "$t" commit -q -m "age $2"
    git -C "$t" push -q origin codeo/intake
    rm -rf "$t"
}
# Plants a live signal on origin, as live.sh beat would publish it.
plant_signal() { # <origin> <issue> <login> <machine> [age seconds]
    local sha
    sha=$(git -C "$1" commit-tree "$(git -C "$1" hash-object -t tree /dev/null)" \
        -m "$(printf 'codeo live signal\n\nissue: %s\nuser: %s\nmachine: %s\nhost: local\nbeat: %s\n' "$2" "$3" "$4" "$(($(date +%s) - ${5:-0}))")")
    git -C "$1" update-ref "refs/codeo/live/$2/$3/$4" "$sha"
}
steal() { # <issue> <reason> [resource]  — as bob in box-b
    LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease steal "${3:-terraform}" "$1" "$2"
}
stolen_files() { git -C "$o" ls-tree -r --name-only codeo/intake -- .codeo/intake/leases/stolen; }
old=2000-01-01T00:00:00Z

case_desc="old_lease_with_email_by_can_be_stolen_by_age"
o=$(origin_with); c=$(clone_of "$o"); HOOK_ORIGIN=$o
git -C "$c" checkout -q -b feat/x
old_email_lease "$o"
steal 9 "the old holder is gone"
assert_eq "exit" 0 "$status"
assert_contains "holder now #9" "issue:   #9" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md)"

case_desc="old_lease_with_email_by_is_not_live"
o=$(origin_with); c=$(clone_of "$o"); HOOK_ORIGIN=$o
git -C "$c" checkout -q -b feat/x
old_email_lease "$o"
plant_signal "$o" 7 alice box-a 30
steal 9 "a signal does not make an email a holder"
assert_eq "exit" 0 "$status"
assert_contains "holder now #9" "issue:   #9" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md)"

case_desc="steal_not_held_refused"
o=$(origin_with); c=$(clone_of "$o")
steal 9 "it is idle"
assert_eq "exit" 1 "$status"
assert_contains "line" "terraform is not held" "$err"
assert_eq "nothing written" "" "$(leases_on "$o")"

case_desc="steal_own_refused"
steal_world terraform 7
LEASE_LOGIN=alice CHECKOUT=box-a run_full "$c" lease steal terraform 7 "mine already"
assert_eq "exit" 1 "$status"
assert_contains "line" "#7 already holds terraform" "$err"

case_desc="steal_needs_reason"
steal_world terraform 7
age_lease "$o" terraform "$old"
steal 9 ""
assert_eq "empty exit" 1 "$status"
assert_contains "empty line" "reason" "$err"
LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease steal terraform 9
assert_eq "missing exit" 1 "$status"
assert_eq "still held by 7" "issue:   #7" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md | head -n 1)"

case_desc="steal_refused_for_live_holder"
steal_world terraform 7
age_lease "$o" terraform "$old"
plant_signal "$o" 7 alice box-a 30
steal 9 "gone quiet"
assert_eq "exit" 1 "$status"
assert_contains "line" "#7 by alice in box-a is live" "$err"
assert_contains "who" "alice on box-a" "$err"
assert_eq "no record" "" "$(stolen_files)"
case_desc="steal_ignores_another_machines_signal"
plant_signal "$o" 7 alice box-z 30
git -C "$o" update-ref -d refs/codeo/live/7/alice/box-a
steal 9 "gone quiet"
assert_eq "other machine does not hold it up" 0 "$status"

case_desc="steal_refused_when_signals_unreadable"
steal_world terraform 7
age_lease "$o" terraform "$old"
intake=$stub_intake LIVE_FETCH_FAILS=1 steal 9 "gone quiet"
intake=$real_intake
assert_eq "exit" 1 "$status"
assert_contains "line" "cannot read the live signals" "$err"
assert_contains "reason" "origin said no" "$err"
assert_eq "no record" "" "$(stolen_files)"

case_desc="steal_refused_within_stale_bound"
steal_world terraform 7
steal 9 "impatient"
assert_eq "exit" 1 "$status"
assert_matches "line" "not stale until [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z" "$err"
assert_eq "no record" "" "$(stolen_files)"
case_desc="steal_branch_tip_counts_as_a_sign_of_life"
age_lease "$o" terraform "$old"
git -C "$c" push -q origin feat/x
steal 9 "impatient"
assert_eq "exit" 1 "$status"
assert_contains "evidence" "feat/x" "$err"
case_desc="steal_old_branch_tip_does_not"
git -C "$c" commit -q --allow-empty -m old --date="$old"
GIT_COMMITTER_DATE="$old" git -C "$c" commit -q --amend --allow-empty --no-edit --date="$old"
git -C "$c" push -q -f origin feat/x
steal 9 "impatient"
assert_eq "exit" 0 "$status"

case_desc="steal_reads_an_impossible_since_as_no_sign_of_life"
steal_world terraform 7
age_lease "$o" terraform 2099-02-30T00:00:00Z
steal 9 "the since: is not a time"
assert_eq "exit" 0 "$status"
assert_contains "holder now #9" "issue:   #9" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md)"

case_desc="steal_allowed_when_stale"
steal_world terraform 7
age_lease "$o" terraform "$old"
before=$(git -C "$o" rev-parse codeo/intake)
run_full "$c" lease wait terraform 9
before=$(git -C "$o" rev-parse codeo/intake)
CODEO_LEASE_STALE_SECONDS=100 steal 9 "the session died"
assert_eq "exit" 0 "$status"
assert_contains "line" "#9 stole terraform from #7" "$out"
assert_eq "one commit" 1 "$(git -C "$o" rev-list --count "$before..codeo/intake")"
text=$(lease_on terraform)
assert_contains "issue" "issue:   #9" "$text"
assert_contains "by" "by:      bob" "$text"
assert_contains "checkout" "checkout: box-b" "$text"
assert_contains "stolen-from" "stolen-from: #7 by alice in box-a" "$text"
assert_matches "record name" "^\.codeo/intake/leases/stolen/terraform-9-[0-9]{8}T[0-9]{6}Z\.md$" "$(stolen_files)"
rec=$(git -C "$o" show "codeo/intake:$(stolen_files)")
assert_contains "record reason" "the session died" "$rec"
assert_contains "record resource" "terraform" "$rec"
assert_contains "record holder" "#7 by alice in box-a" "$rec"
assert_contains "record since" "$old" "$rec"
assert_contains "record evidence" "since" "$rec"
assert_not_contains "own wait dropped" "waiting/terraform-9.md" "$(leases_on "$o")"
assert_eq "one change" 1 "$(changes)"
run_full "$c" lease list
assert_contains "list shows it" "stolen-from: #7 by alice in box-a" "$out"

case_desc="stolen_record_survives_release"
LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease release terraform 9
assert_eq "release exit" 0 "$status"
LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease release-all 9
assert_matches "record kept" "terraform-9-" "$(stolen_files)"
assert_not_contains "lease gone" "terraform.md" "$(leases_on "$o" | grep -v stolen)"

case_desc="steal_by_owner_skips_age_not_live"
steal_world terraform 7
printf 'issue: 7\nhost: local\n' > "$c/.codeo/active"
intake=$stub_intake LOCK_VERIFY_RC=0 LEASE_LOGIN=alice CHECKOUT=box-b run_full "$c" lease steal terraform 7 "my other box died"
intake=$real_intake
assert_eq "owner exit" 0 "$status"
assert_contains "stolen-from" "stolen-from: #7 by alice in box-a" "$(lease_on terraform)"
steal_world terraform 7
printf 'issue: 7\nhost: local\n' > "$c/.codeo/active"
plant_signal "$o" 7 alice box-a 30
intake=$stub_intake LOCK_VERIFY_RC=0 LEASE_LOGIN=alice CHECKOUT=box-b run_full "$c" lease steal terraform 7 "my other box died"
intake=$real_intake
assert_eq "live still refused" 1 "$status"
assert_contains "live line" "is live" "$err"
steal_world terraform 7
printf 'issue: 7\nhost: local\n' > "$c/.codeo/active"
intake=$stub_intake LOCK_VERIFY_RC=1 LEASE_LOGIN=alice CHECKOUT=box-b run_full "$c" lease steal terraform 7 "not verified"
intake=$real_intake
assert_eq "non-owner steal refused unconditionally" 1 "$status"
assert_contains "not yours line" "is not yours to change" "$err"

case_desc="steal_respects_queue"
steal_world terraform 7
age_lease "$o" terraform "$old"
LEASE_LOGIN=carol CHECKOUT=box-c run_full "$c" lease wait terraform 5
steal 9 "mine now"
assert_eq "exit" 1 "$status"
assert_contains "names the head" "#5's turn" "$err"
assert_eq "no record" "" "$(stolen_files)"

case_desc="steal_respects_queue_after_grace"
steal_world terraform 7
age_lease "$o" terraform "$old"
LEASE_LOGIN=carol CHECKOUT=box-c run_full "$c" lease wait terraform 5
sleep 3
CODEO_LEASE_GRACE_SECONDS=1 steal 9 "mine now"
assert_eq "exit" 1 "$status"
assert_contains "names the head" "#5's turn" "$err"
assert_eq "no record" "" "$(stolen_files)"
CODEO_LEASE_GRACE_SECONDS=1 steal 5 "my turn"
assert_eq "the head steals" 0 "$status"

case_desc="steal_by_owner_is_not_held_by_the_queue"
steal_world terraform 7
printf 'issue: 7\nhost: local\n' > "$c/.codeo/active"
LEASE_LOGIN=carol CHECKOUT=box-c run_full "$c" lease wait terraform 5
sleep 3
intake=$stub_intake LOCK_VERIFY_RC=0 CODEO_LEASE_GRACE_SECONDS=1 LEASE_LOGIN=alice CHECKOUT=box-b run_full "$c" lease steal terraform 7 "my other box died"
intake=$real_intake
assert_eq "owner exit" 0 "$status"
assert_contains "stolen-from" "stolen-from: #7 by alice in box-a" "$(lease_on terraform)"

case_desc="steal_by_same_issue_non_owner_is_refused"
steal_world terraform 7
printf 'issue: 7\nhost: local\n' > "$c/.codeo/active"
age_lease "$o" terraform "$old"
LEASE_LOGIN=carol CHECKOUT=box-c run_full "$c" lease wait terraform 5
sleep 3
intake=$stub_intake LOCK_VERIFY_RC=1 CODEO_LEASE_GRACE_SECONDS=1 LEASE_LOGIN=alice CHECKOUT=box-b run_full "$c" lease steal terraform 7 "not verified"
intake=$real_intake
assert_eq "non-owner exit" 1 "$status"
assert_contains "not yours line" "is not yours to change" "$err"

case_desc="steal_drops_callers_wait"
steal_world terraform 7
age_lease "$o" terraform "$old"
LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease wait terraform 9
assert_contains "waiting" "waiting/terraform-9.md" "$(leases_on "$o")"
steal 9 "my turn"
assert_eq "exit" 0 "$status"
assert_not_contains "wait gone" "waiting/terraform-9.md" "$(leases_on "$o")"

case_desc="steal_environment_runs_hooks_once"
steal_world dev 7
age_lease "$o" dev "$old"
steal 9 "env abandoned" dev
assert_eq "exit" 0 "$status"
assert_eq "hooks" "start preflight activate" "$(hooks_run)"
assert_contains "published first" "start #9 dev published" "$(cat "$HOOK_LOG")"
assert_eq "one change" 1 "$(changes)"
assert_contains "holds" "stolen-from: #7 by alice in box-a" "$(lease_on dev)"

case_desc="steal_hook_failure_releases_and_keeps_record"
steal_world dev 7
age_lease "$o" dev "$old"
HOOK_FAIL=activate steal 9 "env abandoned" dev
assert_eq "exit" 1 "$status"
assert_eq "hooks then revoke" "start preflight activate revoke" "$(hooks_run)"
assert_not_contains "lease released" "dev.md" "$(leases_on "$o" | grep -v stolen)"
assert_matches "record stays" "dev-9-" "$(stolen_files)"

case_desc="steal_environment_is_not_run_by_a_loser"
steal_world dev 7
steal 9 "too early" dev
assert_eq "exit" 1 "$status"
assert_eq "no hooks" "" "$(cat "$HOOK_LOG")"

case_desc="two_simultaneous_steals_one_wins"
for round in 1 2 3 4 5; do
    o=$(origin_with)
    c1=$(clone_of "$o"); c2=$(clone_of "$o")
    for cc in "$c1" "$c2"; do git -C "$cc" checkout -q -b feat/x; done
    LEASE_LOGIN=alice CHECKOUT=box-a run_full "$c1" lease take terraform 7 deploy
    age_lease "$o" terraform "$old"
    rm -f "$scratch_root"/sim.*
    mkdir -p "$c1/.codeo" "$c2/.codeo"
    printf 'issue: 8\n' > "$c1/.codeo/active"
    printf 'issue: 9\n' > "$c2/.codeo/active"
    (cd "$c1" && LEASE_LOGIN=bob LOCK_VERIFY_RC=0 CODEO_INTAKE_BACKOFF=0 CODEO_MACHINE=box-b PATH="$stub_bin:$PATH" bash "$stub_intake" lease steal terraform 8 "first" >"$scratch_root/sim.o1" 2>"$scratch_root/sim.e1" || rc=$?; echo ${rc:-0} >"$scratch_root/sim.r1") &
    (cd "$c2" && LEASE_LOGIN=carol LOCK_VERIFY_RC=0 CODEO_INTAKE_BACKOFF=0 CODEO_MACHINE=box-c PATH="$stub_bin:$PATH" bash "$stub_intake" lease steal terraform 9 "second" >"$scratch_root/sim.o2" 2>"$scratch_root/sim.e2" || rc=$?; echo ${rc:-0} >"$scratch_root/sim.r2") &
    wait
    r1=$(cat "$scratch_root/sim.r1"); r2=$(cat "$scratch_root/sim.r2")
    assert_eq "round $round exactly one wins" "0 1" "$( (( r1 < r2 )) && echo "$r1 $r2" || echo "$r2 $r1")"
    winner=$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md | sed -n 's/^issue: *#//p')
    [[ $r1 == 0 ]] && want=8 || want=9
    assert_eq "round $round the winner holds it" "$want" "$winner"
    assert_eq "round $round one record" 1 "$(git -C "$o" ls-tree -r --name-only codeo/intake -- .codeo/intake/leases/stolen | wc -l | tr -d ' ')"
done


# --- lease steal: review fixes ------------------------------------------------------------------

case_desc="unknown_verb_prints_usage_and_creates_nothing"
o=$(origin_with); c=$(clone_of "$o")
run_full "$c" lease bogus
assert_eq "exit" 1 "$status"
assert_contains "usage names steal" 'steal <resource> <N> "<reason>"' "$err"
assert_eq "no stray file" "" "$(ls "$c" | grep -x reason || true)"

# A git that fails the fetch and the ls-remote of one branch, whatever else happens.
gitfail_bin="$scratch_root/gitfail-bin"
mkdir -p "$gitfail_bin"
cat > "$gitfail_bin/git" <<STUB
#!/usr/bin/env bash
if [[ -n \${GIT_FAIL_BRANCH:-} && "\$*" == *"refs/heads/\$GIT_FAIL_BRANCH"* && ( "\$1" == fetch || "\$1" == ls-remote ) ]]; then
    echo "fatal: unable to access origin" >&2; exit 128
fi
exec $real_git "\$@"
STUB
chmod +x "$gitfail_bin/git"

case_desc="steal_refused_when_the_branch_cannot_be_read"
steal_world terraform 7
age_lease "$o" terraform "$old"
git -C "$c" push -q origin feat/x
saved_path=$PATH
PATH="$gitfail_bin:$PATH"
GIT_FAIL_BRANCH=feat/x steal 9 "looks idle"
PATH=$saved_path
assert_eq "exit" 1 "$status"
assert_contains "line" "could not read feat/x on origin" "$err"
assert_eq "no record" "" "$(stolen_files)"

case_desc="steal_absent_branch_counts_for_nothing"
steal_world terraform 7
age_lease "$o" terraform "$old"
PATH="$gitfail_bin:$PATH"
GIT_FAIL_BRANCH=some-other-branch steal 9 "looks idle"
PATH=$saved_path
assert_eq "exit" 0 "$status"

case_desc="stolen_record_names_are_unique_within_one_second"
fixed_bin="$scratch_root/fixed-bin"
mkdir -p "$fixed_bin"
cat > "$fixed_bin/date" <<STUB
#!/usr/bin/env bash
if [[ "\$*" == "-u +%Y%m%dT%H%M%SZ" ]]; then echo 20300101T000000Z; else exec $real_date "\$@"; fi
STUB
chmod +x "$fixed_bin/date"
steal_world terraform 7
PATH="$fixed_bin:$PATH"
age_lease "$o" terraform "$old"
LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease steal terraform 9 "first"
assert_eq "first exit" 0 "$status"
age_lease "$o" terraform "$old"
LEASE_LOGIN=carol CHECKOUT=box-c run_full "$c" lease steal terraform 5 "second"
assert_eq "second exit" 0 "$status"
age_lease "$o" terraform "$old"
LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease steal terraform 9 "third"
assert_eq "third exit" 0 "$status"
PATH=$saved_path
assert_eq "three distinct records" 3 "$(stolen_files | wc -l | tr -d ' ')"
assert_eq "both of #9's kept" 2 "$(stolen_files | grep -c 'terraform-9-20300101T000000Z')"


# --- final review: labels agree in a hosted web session; abort_take survives a failed build ----------

case_desc="steal_refused_for_a_live_holder_in_a_web_session_with_a_local_lock"
o=$(origin_with); c=$(clone_of "$o"); HOOK_ORIGIN=$o
git -C "$c" checkout -q -b feat/x
printf 'issue: 7\nbranch: feat/x\nhost: local\n' > "$c/.codeo/active"
web_env=(env -u CODEO_MACHINE LEASE_LOGIN=alice CLAUDE_CODE_REMOTE=true CLAUDE_CODE_REMOTE_SESSION_ID=cse_abcdef0123456789 PATH="$stub_bin:$PATH")
(cd "$c" && "${web_env[@]}" LOCK_VERIFY_RC=0 CODEO_INTAKE_BACKOFF=0 bash "$stub_intake" lease take terraform 7 deploy >/dev/null 2>&1)
assert_matches "lease recorded the web label" "checkout: web-abcdef01" "$(lease_on terraform)"
(cd "$c" && "${web_env[@]}" bash "$plugin_root/scripts/live.sh" beat --force >/dev/null 2>&1) || true
age_lease "$o" terraform "$old"
steal 9 "gone quiet"
assert_eq "exit" 1 "$status"
assert_contains "refused as live" "is live" "$err"
assert_eq "no record" "" "$(stolen_files)"

case_desc="abort_take_revokes_even_when_its_removal_cannot_be_built"
fail_commit_bin="$scratch_root/failcommit-bin"
mkdir -p "$fail_commit_bin"
cat > "$fail_commit_bin/git" <<STUB
#!/usr/bin/env bash
if [[ "\$1" == commit-tree && "\$*" == *"a hook refused it"* ]]; then echo "fatal: cannot commit" >&2; exit 128; fi
exec $real_git "\$@"
STUB
chmod +x "$fail_commit_bin/git"
o=$(origin_with); c=$(clone_of "$o"); HOOK_ORIGIN=$o
saved_path=$PATH
PATH="$fail_commit_bin:$PATH"
HOOK_FAIL=activate run_full "$c" lease take dev 7 deploy
PATH=$saved_path
assert_eq "exit" 1 "$status"
assert_eq "revoke still ran" "start preflight activate revoke" "$(hooks_run)"
assert_contains "release line" "release it with: intake.sh lease release dev 7" "$err"

# --- fix round A (#196): same-identity racers, check's identity failure, abort_take ---------------

for variant in ok fail same_second; do
    fresh_env
    c2=$(clone_of "$o")
    race_dir=$scratch_root/race-$variant
    rm -rf "$race_dir"; mkdir -p "$race_dir/bin"
    sleep_pre="sleep 1.1  # a later second, so the two commits are not byte-identical"
    extra_path=
    if [[ $variant == same_second ]]; then
        # Both takers build in the very same second: same parent, tree, author, committer and
        # date, so only what each process adds of its own keeps the two commits apart.
        sleep_pre=:
        mkdir -p "$race_dir/fake"
        printf "#!/usr/bin/env bash\nif [[ \"\$*\" == \"-u +%%Y-%%m-%%dT%%H:%%M:%%SZ\" ]]; then echo 2030-01-01T00:00:00Z; else exec %s \"\$@\"; fi\n" "$real_date" > "$race_dir/fake/date"
        chmod +x "$race_dir/fake/date"
        extra_path=$race_dir/fake:
        export GIT_AUTHOR_DATE="2030-01-01T00:00:00Z" GIT_COMMITTER_DATE="2030-01-01T00:00:00Z"
    fi
    # The loser's first push is preceded by a winner with the very same login and checkout, taking
    # the same issue with a slow activate: it publishes, then is still inside its hooks when the
    # loser's push is refused and the loser reads the holder again.
    mkdir -p "$c/.codeo" "$c2/.codeo"
    printf 'issue: 7\n' > "$c/.codeo/active"
    printf 'issue: 7\n' > "$c2/.codeo/active"
    cat > "$race_dir/bin/git" <<STUB
#!/usr/bin/env bash
if [[ "\$1" == push && ! -e "$race_dir/raced" ]]; then
    touch "$race_dir/raced"; $sleep_pre
    ( cd "$c" && PATH="$extra_path$stub_bin:$PATH" LOCK_VERIFY_RC=0 CODEO_INTAKE_BACKOFF=0 HOOK_SLEEP_AT=activate HOOK_SLEEP=2 CODEO_MACHINE=box-a bash "$stub_intake" lease take dev 7 deploy >"$race_dir/w.out" 2>"$race_dir/w.err"; echo \$? > "$race_dir/w.rc" ) &
    for _ in \$(seq 100); do
        $real_git -C "$o" cat-file -e codeo/intake:.codeo/intake/leases/dev.md 2>/dev/null && break
        sleep 0.1
    done
fi
exec $real_git "\$@"
STUB
    chmod +x "$race_dir/bin/git"
    : > "$HOOK_LOG"
    status=0
    if [[ $variant == fail ]]; then export HOOK_FAIL=activate; fi
    (cd "$c2" && PATH="$race_dir/bin:$extra_path$stub_bin:$PATH" LOCK_VERIFY_RC=0 CODEO_INTAKE_BACKOFF=0 CODEO_MACHINE=box-a bash "$stub_intake" lease take dev 7 deploy >"$race_dir/l.out" 2>"$race_dir/l.err") || status=$?
    for _ in $(seq 100); do [[ -e $race_dir/w.rc ]] && break; sleep 0.1; done
    unset HOOK_FAIL GIT_AUTHOR_DATE GIT_COMMITTER_DATE
    winner_rc=$(cat "$race_dir/w.rc" 2>/dev/null || echo none)
    case_desc="same_identity_racer ($variant)"
    assert_eq "loser exit" 1 "$status"
    assert_contains "loser says why" "a concurrent take by the same login and checkout won dev" "$(cat "$race_dir/l.err")"
    assert_not_contains "loser reports no success" "already holds" "$(cat "$race_dir/l.out")"
    if [[ $variant != fail ]]; then
        assert_eq "winner exit" 0 "$winner_rc"
        assert_eq "hooks ran once" "start preflight activate" "$(hooks_run)"
        assert_eq "lease held" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"
    else
        assert_eq "winner exit" 1 "$winner_rc"
        assert_eq "one revoke, from the winner" "start preflight activate revoke" "$(hooks_run)"
        assert_eq "no lease on origin" "" "$(leases_on "$o")"
    fi
done

case_desc="check_exits_2_when_identity_cannot_be_resolved"
fresh_env
run_full "$c" lease take dev 7 deploy
LEASE_NO_LOGIN=1 run_full "$c" lease check dev 7
assert_eq "exit" 2 "$status"
assert_contains "codeo line" "codeo: cannot tell who you are" "$err"
assert_contains "intake line" "intake: cannot tell who is asking" "$err"

case_desc="a_failed_steal_fires_onLeaseChange_for_the_removal"
steal_world dev 7
age_lease "$o" dev "$old"
HOOK_FAIL=activate steal 9 "env abandoned" dev
assert_eq "exit" 1 "$status"
assert_eq "one change, for the removal" "change #9 dev" "$(cat "$CHANGE_LOG")"

case_desc="a_failed_take_that_dropped_a_wait_fires_onLeaseChange"
fresh_env
run_full "$c" lease wait dev 7
HOOK_FAIL=activate run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_eq "one change" "change #7 dev" "$(cat "$CHANGE_LOG")"

case_desc="a_failed_take_with_an_identical_net_state_fires_nothing"
fresh_env
HOOK_FAIL=activate run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_eq "no change" 0 "$(changes)"

case_desc="abort_take_leaves_a_lease_another_checkout_now_holds"
fresh_env
HOOK_REWRITE_AT=activate HOOK_FAIL=activate run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_contains "the new holder's lease stays" "checkout: box-z" "$(lease_text)"
assert_not_contains "no removal claimed" "was removed" "$err"
assert_eq "no change fired" 0 "$(changes)"

# --- fix round A2 (#196): the take refusal of an old lease, and a lost steal by the issue's owner ---

case_desc="take_refusal_of_an_old_lease_names_no_empty_checkout"
fresh_env
LEASE_LOGIN=carol run_full "$c" lease take dev 7 deploy
t=$(mktemp -d "$scratch_root/old.XXXXXX")
git clone -q -b codeo/intake "$o" "$t"
edit_in_place '/^checkout:/d' "$t/.codeo/intake/leases/dev.md"
git -C "$t" commit -qam "old lease: no checkout"
git -C "$t" push -q origin codeo/intake
rm -rf "$t"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_matches "line" "taken by carol since ${since}; this is tester in box-a" "$err"
assert_not_contains "no empty checkout" " in  since" "$err"
assert_eq "no hooks" "" "$(cat "$HOOK_LOG")"
# A lease that does record a checkout still names it.
fresh_env
LEASE_LOGIN=carol CHECKOUT=box-z run_full "$c" lease take dev 7 deploy
run_full "$c" lease take dev 7 deploy
assert_contains "checkout named" "taken by carol in box-z since" "$err"

for variant in distinct same_second; do
    case_desc="steal_owner_racer ($variant)"
    steal_world dev 7
    c2=$(clone_of "$o")
    git -C "$c2" checkout -q -b feat/x
    printf 'issue: 7\nhost: local\n' > "$c/.codeo/active"
    printf 'issue: 7\nhost: local\n' > "$c2/.codeo/active"
    race_dir=$scratch_root/steal-race-$variant
    rm -rf "$race_dir"; mkdir -p "$race_dir/bin"
    sleep_pre="sleep 1.1"
    extra_path=
    if [[ $variant == same_second ]]; then
        sleep_pre=:
        mkdir -p "$race_dir/fake"
        printf "#!/usr/bin/env bash\nif [[ \"\$*\" == \"-u +%%Y-%%m-%%dT%%H:%%M:%%SZ\" ]]; then echo 2030-01-01T00:00:00Z; else exec %s \"\$@\"; fi\n" "$real_date" > "$race_dir/fake/date"
        chmod +x "$race_dir/fake/date"
        extra_path=$race_dir/fake:
        export GIT_AUTHOR_DATE="2030-01-01T00:00:00Z" GIT_COMMITTER_DATE="2030-01-01T00:00:00Z"
    fi
    # Before the loser's first push, the issue's other checkout steals the lease and sits in its slow activate.
    cat > "$race_dir/bin/git" <<STUB
#!/usr/bin/env bash
if [[ "\$1" == push && ! -e "$race_dir/raced" ]]; then
    touch "$race_dir/raced"; $sleep_pre
    ( cd "$c" && PATH="$extra_path$stub_bin:$PATH" HOOK_SLEEP_AT=activate HOOK_SLEEP=2 CODEO_MACHINE=box-b LEASE_LOGIN=alice LOCK_VERIFY_RC=0 bash "$stub_intake" lease steal dev 7 "box died" >"$race_dir/w.out" 2>"$race_dir/w.err"; echo \$? > "$race_dir/w.rc" ) &
    for _ in \$(seq 100); do
        grep -q 'checkout: box-b' <($real_git -C "$o" show codeo/intake:.codeo/intake/leases/dev.md 2>/dev/null) && break
        sleep 0.1
    done
fi
exec $real_git "\$@"
STUB
    chmod +x "$race_dir/bin/git"
    : > "$HOOK_LOG"
    status=0
    (cd "$c2" && PATH="$race_dir/bin:$extra_path$stub_bin:$PATH" CODEO_MACHINE=box-c LEASE_LOGIN=alice LOCK_VERIFY_RC=0 bash "$stub_intake" lease steal dev 7 "box died" >"$race_dir/l.out" 2>"$race_dir/l.err") || status=$?
    for _ in $(seq 100); do [[ -e $race_dir/w.rc ]] && break; sleep 0.1; done
    unset GIT_AUTHOR_DATE GIT_COMMITTER_DATE
    assert_eq "loser exit" 1 "$status"
    assert_eq "winner exit" 0 "$(cat "$race_dir/w.rc" 2>/dev/null || echo none)"
    assert_eq "loser line" "intake: a concurrent steal or take by #7 won dev — it runs its own hooks; look at who holds it with: intake.sh lease list" "$(tail -n 1 "$race_dir/l.err")"
    assert_eq "hooks ran once" "start preflight activate" "$(hooks_run)"
    assert_eq "one stolen record" 1 "$(stolen_files | grep -c . || true)"
    assert_contains "winner holds" "checkout: box-b" "$(lease_on dev)"
done

case_desc="steal_owner_survives_an_unrelated_commit_on_the_intake_branch"
steal_world dev 7
c3=$(clone_of "$o")
printf 'issue: 7\nhost: local\n' > "$c/.codeo/active"
race_dir=$scratch_root/steal-unrelated
rm -rf "$race_dir"; mkdir -p "$race_dir/bin"
# Before the steal's first push, another issue records a wait for another resource: the push is refused, the lease unchanged.
mkdir -p "$c3/.codeo"
printf 'issue: 9\n' > "$c3/.codeo/active"
cat > "$race_dir/bin/git" <<STUB
#!/usr/bin/env bash
if [[ "\$1" == push && ! -e "$race_dir/raced" ]]; then
    touch "$race_dir/raced"
    ( cd "$c3" && PATH="$stub_bin:\${PATH#$race_dir/bin:}" LOCK_VERIFY_RC=0 CODEO_INTAKE_BACKOFF=0 LEASE_LOGIN=carol CODEO_MACHINE=box-d bash "$stub_intake" lease wait terraform 9 >/dev/null 2>&1 )
fi
exec $real_git "\$@"
STUB
chmod +x "$race_dir/bin/git"
: > "$HOOK_LOG"
status=0
(cd "$c" && PATH="$race_dir/bin:$stub_bin:$PATH" CODEO_MACHINE=box-b LEASE_LOGIN=alice LOCK_VERIFY_RC=0 bash "$stub_intake" lease steal dev 7 "box died" >"$race_dir/o" 2>"$race_dir/e") || status=$?
assert_eq "exit" 0 "$status"
assert_not_contains "no false race line" "concurrent steal" "$(cat "$race_dir/e")"
assert_eq "hooks ran once" "start preflight activate" "$(hooks_run)"
assert_eq "one stolen record" 1 "$(stolen_files | grep -c . || true)"
assert_contains "caller holds" "checkout: box-b" "$(lease_on dev)"

# --- F2 (#194): a lease record with no readable issue line is unreadable, not free -------------------

# Publishes a dev lease with by: and checkout: but no issue: line, as another engineer's checkout.
unreadable_world() {
    fresh_env
    t=$(mktemp -d "$scratch_root/unreadable.XXXXXX")
    git clone -q -b codeo/intake "$o" "$t"
    mkdir -p "$t/.codeo/intake/leases"
    printf 'by:      carol\ncheckout: box-z\nsince:   2030-01-01T00:00:00Z\n' > "$t/.codeo/intake/leases/dev.md"
    git -C "$t" add -f .codeo/intake/leases/dev.md
    git -C "$t" commit -qm "a lease with no issue line"
    git -C "$t" push -q origin codeo/intake
    rm -rf "$t"
    before=$(git -C "$o" rev-parse codeo/intake)
}

for verb in take check release; do
    case_desc="a_lease_without_an_issue_line_is_not_free ($verb)"
    unreadable_world
    case $verb in
        take) run_full "$c" lease take dev 9 x ;;
        check) run_full "$c" lease check dev 9 ;;
        release) run_full "$c" lease release dev 9 ;;
    esac
    assert_eq "exit" 2 "$status"
    assert_contains "says unreadable" "dev's lease record is unreadable — nothing was changed" "$err"
    assert_eq "origin unchanged" "$before" "$(git -C "$o" rev-parse codeo/intake)"
    assert_eq "no hooks" "" "$(cat "$HOOK_LOG")"
    assert_eq "no change hook" 0 "$(changes)"
done

# unreadable_world's record is also unreadable to the other callers of holder: steal, release-all,
# wait and the lease list. Each refuses (or shows the record as unreadable) and changes nothing.
for verb in steal wait release-all; do
    case_desc="an_unreadable_lease_is_refused_not_skipped ($verb)"
    unreadable_world
    case $verb in
        steal) LEASE_LOGIN=alice run_full "$c" lease steal dev 9 "box died" ;;
        wait) run_full "$c" lease wait dev 9 ;;
        release-all) run_full "$c" lease release-all 9 ;;
    esac
    assert_eq "exit" 2 "$status"
    assert_contains "says unreadable" "dev's lease record is unreadable — nothing was changed" "$err"
    assert_eq "origin unchanged" "$before" "$(git -C "$o" rev-parse codeo/intake)"
    assert_eq "no hooks" "" "$(cat "$HOOK_LOG")"
    assert_eq "no change hook" 0 "$(changes)"
done

case_desc="release_all_changes_nothing_when_a_later_lease_is_unreadable"
unreadable_world
run_full "$c" lease take terraform 9 x
before=$(git -C "$o" rev-parse codeo/intake)
run_full "$c" lease release-all 9
assert_eq "exit" 2 "$status"
assert_contains "names the resource" "dev's lease record is unreadable" "$err"
assert_eq "the readable lease stays too" "$before" "$(git -C "$o" rev-parse codeo/intake)"

case_desc="list_shows_an_unreadable_record_rather_than_skipping_it"
unreadable_world
run_full "$c" lease list --tsv
assert_eq "exit" 0 "$status"
assert_eq "tsv row" "held${tab}dev${tab}unreadable" "$(cut -f1-3 <<<"$out")"
run_full "$c" lease list
assert_eq "exit" 0 "$status"
assert_contains "human header" "== dev — held (lease record unreadable)" "$out"

# --- G7 (#194): release-all and wait need the issue's verified owner ------------------------------

case_desc="release_all_refused_for_another_engineers_issue"
o=$(origin_with)
c=$(clone_of "$o")
LEASE_LOGIN=alice run_full "$c" lease take terraform 7 x
LEASE_LOGIN=alice run_full "$c" lease wait dev 7
before=$(git -C "$o" rev-parse codeo/intake)
LEASE_LOGIN=bob LOCK_VERIFY_RC=1 run_full "$c" lease release-all 7
assert_eq "exit" 1 "$status"
assert_contains "line" "intake: #7 is not yours to change — lock: the verified login is not this issue's owner" "$err"
assert_eq "origin unchanged" "$before" "$(git -C "$o" rev-parse codeo/intake)"
assert_contains "wait file stays" "waiting/dev-7.md" "$(leases_on "$o")"
assert_contains "lease stays" "terraform.md" "$(leases_on "$o")"
case_desc="release_all_refused_when_the_lock_names_another_issue"
printf 'issue: 8\n' > "$c/.codeo/active"
NO_LOCK=1 LOCK_VERIFY_RC=0 run_full "$c" lease release-all 7
assert_eq "exit" 1 "$status"
assert_contains "line" "intake: #7 is not yours to change" "$err"
rm -f "$c/.codeo/active"
NO_LOCK=1 LOCK_VERIFY_RC=0 run_full "$c" lease release-all 7
assert_eq "no lock exit" 1 "$status"
assert_contains "no lock line" "intake: #7 is not yours to change" "$err"
assert_eq "origin unchanged" "$before" "$(git -C "$o" rev-parse codeo/intake)"

case_desc="wait_refused_for_another_engineers_issue"
o=$(origin_with)
c=$(clone_of "$o")
LEASE_LOGIN=alice run_full "$c" lease wait dev 9
before=$(git -C "$o" rev-parse codeo/intake)
LEASE_LOGIN=bob LOCK_VERIFY_RC=1 run_full "$c" lease wait dev 9
assert_eq "exit" 1 "$status"
assert_contains "line" "intake: #9 is not yours to change — " "$err"
assert_eq "origin unchanged" "$before" "$(git -C "$o" rev-parse codeo/intake)"
assert_contains "wait stays" "waiting/dev-9.md" "$(leases_on "$o")"
assert_eq "no change hook" 0 "$(changes)"

for verb in release-all wait; do
    case_desc="hosted_${verb//-/_}_after_override_passes"
    o=$(origin_with); c=$(clone_of "$o")
    mkdir -p "$c/.codeo/7"
    printf '# Init\n\n## Notes\n\n- 2026-12-05 — override: alice over unverified: "x"\n' > "$c/.codeo/7/init.md"
    if [[ $verb == wait ]]; then args=(lease wait dev 7); else args=(lease release-all 7); fi
    LOCK_VERIFY_HOSTED=1 run_full "$c" "${args[@]}"
    assert_eq "exit" 0 "$status"

    case_desc="hosted_${verb//-/_}_without_override_refuses"
    o=$(origin_with); c=$(clone_of "$o")
    mkdir -p "$c/.codeo/7"
    printf '# Init\n\n## Notes\n\n' > "$c/.codeo/7/init.md"
    LOCK_VERIFY_HOSTED=1 run_full "$c" "${args[@]}"
    assert_eq "exit" 1 "$status"
    assert_contains "line" "is not yours to change" "$err"
done

# A hosted web session: GET /user is refused and the login is the unverified CODEO_GITHUB_LOGIN. take,
# release and steal then need a recorded override naming it, as release-all and wait do.
hosted() { LEASE_NO_LOGIN=1 CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=${HOSTED_LOGIN:-alice} LOCK_VERIFY_HOSTED=1 "$@"; }
hosted_world() {
    o=$(origin_with); c=$(clone_of "$o")
    mkdir -p "$c/.codeo/7"
    printf '# Init\n\n## Notes\n\n' > "$c/.codeo/7/init.md"
    if [[ ${1:-} == override ]]; then
        printf '# Init\n\n## Notes\n\n- 2026-12-05 — override: %s over unverified: "x"\n' "${2:-alice}" > "$c/.codeo/7/init.md"
    fi
}
hosted_args() {
    case $1 in
        take) args=(lease take dev 7 x) ;;
        release) args=(lease release dev 7) ;;
        steal) args=(lease steal dev 7 "holder gone") ;;
    esac
}
hosted_setup() {
    # release and steal act on a lease already held: by #7 for release, by #8 (long quiet) for steal.
    case $1 in
        release) LEASE_LOGIN=alice run_full "$c" lease take dev 7 x ;;
        steal)
            LEASE_LOGIN=alice run_full "$c" lease take dev 8 x
            ;;
    esac
}

for verb in take release steal; do
    case_desc="hosted_${verb}_without_override_refuses"
    hosted_world; hosted_args "$verb"; hosted_setup "$verb"
    before=$(git -C "$o" rev-parse codeo/intake)
    CODEO_LEASE_STALE_SECONDS=0 hosted run_full "$c" "${args[@]}"
    assert_eq "exit" 1 "$status"
    assert_contains "line" "is not yours to change" "$err"
    assert_eq "origin unchanged" "$before" "$(git -C "$o" rev-parse codeo/intake)"

    case_desc="hosted_${verb}_after_override_passes"
    hosted_world override alice; hosted_args "$verb"; hosted_setup "$verb"
    before=$(git -C "$o" rev-parse codeo/intake)
    CODEO_LEASE_STALE_SECONDS=0 hosted run_full "$c" "${args[@]}"
    assert_eq "exit" 0 "$status"
    [[ $before != "$(git -C "$o" rev-parse codeo/intake)" ]] || assert_eq "origin moved" moved unchanged
    # A steal's positive outcome: the lease it took over is archived under stolen/.
    [[ $verb != steal ]] || assert_contains "stolen record" "stolen/dev-" "$(leases_on "$o")"
done

case_desc="hosted_take_with_another_logins_override_refuses"
hosted_world override bob; hosted_args take
before=$(git -C "$o" rev-parse codeo/intake)
hosted run_full "$c" "${args[@]}"
assert_eq "exit" 1 "$status"
assert_contains "line" "is not yours to change" "$err"
assert_eq "origin unchanged" "$before" "$(git -C "$o" rev-parse codeo/intake)"

case_desc="release_all_by_the_owner_still_works"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take terraform 7 x
run_full "$c" lease wait dev 7
assert_eq "wait exit" 0 "$status"
LOCK_VERIFY_RC=0 run_full "$c" lease release-all 7
assert_eq "exit" 0 "$status"
assert_eq "all gone" "" "$(leases_on "$o")"

# --- a take reports what happened to its lease, whatever its push said ----------------------------

case_desc="take_whose_push_reported_failure_but_landed_runs_the_hooks_once"
fresh_env
landed=$scratch_root/landed; : > "$landed"
PATH="$lands_bin:$PATH" LEASE_PUSH_LANDS=$landed run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "took" "#7 took dev" "$out"
assert_eq "the hooks ran once, in order" "start preflight activate" "$(hooks_run)"
assert_contains "the lease is held" "issue:   #7" "$(lease_text)"
assert_matches "the lease carries its nonce" "(^|"$'\n'")take: +[0-9]+-[0-9]+-[0-9]+("$'\n'"|$)" "$(lease_text)"
assert_eq "one change" 1 "$(changes)"

case_desc="take_of_another_resource_whose_push_landed_prints_took_without_hooks"
fresh_env
landed=$scratch_root/landed; : > "$landed"
PATH="$lands_bin:$PATH" LEASE_PUSH_LANDS=$landed run_full "$c" lease take terraform 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "took" "#7 took terraform" "$out"
assert_eq "no hook" "" "$(cat "$HOOK_LOG")"

case_desc="take_that_loses_the_lease_while_its_hooks_run_fails"
fresh_env
HOOK_REWRITE_AT=activate run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_contains "the line" "lost the lease while its hooks ran" "$err"
assert_not_contains "no took" "took" "$out"
assert_contains "the new holder's lease stays" "checkout: box-z" "$(lease_text)"
assert_eq "revoked" "revoke #7 dev" "$(tail -n 1 "$HOOK_LOG" | cut -d' ' -f1-3)"
assert_eq "no change fired" 0 "$(changes)"

case_desc="take_of_a_lease_without_a_take_field_is_unchanged"
fresh_env
run_full "$c" lease take dev 7 deploy
t=$(mktemp -d "$scratch_root/old.XXXXXX")
git clone -q -b codeo/intake "$o" "$t"
edit_in_place '/^take:/d' "$t/.codeo/intake/leases/dev.md"
git -C "$t" commit -qam "old lease: no take"
git -C "$t" push -q origin codeo/intake
rm -rf "$t"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "already holds" "#7 already holds dev" "$out"
assert_not_contains "no took" "took" "$out"
run_full "$c" lease check dev 7
assert_eq "check exit" 0 "$status"
run_full "$c" lease list
assert_contains "list shows it" "dev" "$out"

case_desc="steal_refusal_while_held_names_no_moving_time"
steal_world terraform 7
age_lease "$o" terraform "$old"
LEASE_LOGIN=carol CHECKOUT=box-c run_full "$c" lease wait terraform 5
steal 9 "mine now"
assert_eq "exit" 1 "$status"
assert_contains "names the head" "#5's turn" "$err"
assert_contains "says what holds" "keeps right of way while the lease is held" "$err"
assert_not_contains "no until-time" "right of way until" "$err"
assert_not_contains "no ended-time" "T" "${err#*keeps right of way}"

case_desc="a_release_stamped_in_the_future_gives_no_more_than_the_grace"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
GIT_COMMITTER_DATE="$(iso_in 86400)" run_full "$c" lease release dev 7
assert_eq "release exit" 0 "$status"
run_full "$c" lease take dev 5 deploy
assert_eq "exit" 1 "$status"
until_iso=$(sed -n "s/.*keeps right of way until \\([0-9T:Z-]*\\);.*/\\1/p" <<<"$err")
assert_matches "names a time" '^[0-9]{4}-' "$until_iso"
limit=$(( $(date -u +%s) + 3600 + 5 ))
if (( $(iso_epoch "${until_iso:-1970-01-01T00:00:00Z}") > limit )); then
    assert_eq "right of way ends within the grace" "<= $limit" "$until_iso"
fi

# --- no GNU-only date flag: the same exits and times with a BSD-like date first on PATH --------------------

# A `date` that refuses -d, a `sed` that refuses -i and the I flag, and no sha256sum (tests/portable-helpers.sh).
bsd_dir="$scratch_root/bsd-stubs"
make_bsd_stubs "$bsd_dir"
bsd_on() { PATH=$(bsd_path "$bsd_dir"); }
bsd_off() { PATH=$saved_path; }
saved_path=$PATH

case_desc="no_gnu_date_take_and_wait"
o=$(origin_with)
c=$(clone_of "$o")
bsd_on
run_full "$c" lease take dev 7 deploy
bsd_off
assert_eq "take exit" 0 "$status"
assert_contains "took it" "#7 took dev" "$out"
bsd_on
run_full "$c" lease wait dev 9
bsd_off
assert_eq "wait exit" 0 "$status"

case_desc="no_gnu_date_queue_refusal_names_an_end_time"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
wait_since "$o" dev 9 "$(iso_in -60)"
run_full "$c" lease release dev 7
run_full "$c" lease take dev 5 deploy
plain_status=$status plain_err=$err
assert_eq "plain exit" 1 "$plain_status"
assert_matches "plain names an end time" "keeps right of way until [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z" "$plain_err"
bsd_on
run_full "$c" lease take dev 5 deploy
bsd_off
assert_eq "stubbed exit" "$plain_status" "$status"
assert_eq "stubbed refusal text" "$plain_err" "$err"

case_desc="no_gnu_date_steal_refusal_names_the_sign_of_life"
steal_world terraform 7
age_lease "$o" terraform "$(iso_in -60)"
steal 9 "impatient"
plain_status=$status plain_err=$err
assert_eq "plain exit" 1 "$plain_status"
assert_matches "plain line" "last showed a sign of life at [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z .* not stale until [0-9]{4}-" "$plain_err"
bsd_on
steal 9 "impatient"
bsd_off
assert_eq "stubbed exit" "$plain_status" "$status"
assert_eq "stubbed text" "$plain_err" "$err"

case_desc="no_gnu_date_stale_steal_succeeds"
steal_world terraform 7
age_lease "$o" terraform "$old"
bsd_on
steal 9 "the old holder is gone"
bsd_off
assert_eq "exit" 0 "$status"
assert_contains "holder now #9" "issue:   #9" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md)"

case_desc="steal_that_loses_lease_during_hooks_fails_and_revokes"
steal_world dev 7
age_lease "$o" dev "$old"
LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease wait dev 9
HOOK_REWRITE_AT=activate LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease steal dev 9 "gone quiet"
assert_eq "exit" 1 "$status"
assert_contains "lost during hooks" "lost the lease while its hooks ran" "$err"
assert_not_contains "no stole stdout" "stole" "$out"
assert_contains "new holder stays" "checkout: box-z" "$(lease_text)"
assert_eq "revoked" "revoke #9 dev" "$(tail -n 1 "$HOOK_LOG" | cut -d' ' -f1-3)"

case_desc="steal_cleans_up_local_wait_and_writes_take_nonce_and_recovers_lost_push"
steal_world dev 7
age_lease "$o" dev "$old"
LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease wait dev 9
assert_eq "local wait exists before steal" yes "$([[ -f $c/.codeo/intake/leases/waiting/dev-9.md ]] && echo yes || echo no)"
landed=$scratch_root/steal-landed; : > "$landed"
PATH="$lands_bin:$PATH" LEASE_PUSH_LANDS=$landed LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease steal dev 9 "gone quiet"
assert_eq "exit" 0 "$status"
assert_contains "stole output" "#9 stole dev" "$out"
assert_eq "hooks ran once" "start preflight activate" "$(hooks_run)"
assert_matches "stolen lease carries take nonce" "(^|"$'\n'")take: +[0-9]+-[0-9]+-[0-9]+("$'\n'"|$)" "$(lease_text)"
assert_eq "local wait cleaned up" no "$([[ -f $c/.codeo/intake/leases/waiting/dev-9.md ]] && echo yes || echo no)"

case_desc="sign_of_life_uses_private_ref_and_ignores_clobbered_fetch_head"
steal_world terraform 7
git -C "$c" push -q origin feat/x
age_lease "$o" terraform "$old"
life_bin="$scratch_root/life-bin"
life_log="$scratch_root/life-fetch.log"
rm -rf "$life_bin"; mkdir -p "$life_bin"; : > "$life_log"
cat > "$life_bin/git" <<STUB
#!/usr/bin/env bash
if [[ \${1:-} == fetch && \$* == *"refs/heads/feat/x"* ]]; then
    printf '%s\n' "\$*" >> "$life_log"
    "$real_git" "\$@" || exit \$?
    # Clobber FETCH_HEAD right after the fetch: sign_of_life must read its private ref, not FETCH_HEAD.
    printf '0000000000000000000000000000000000000000\tnot-for-merge\tclobbered\n' > "\$("$real_git" rev-parse --git-path FETCH_HEAD)"
    exit 0
fi
exec "$real_git" "\$@"
STUB
chmod +x "$life_bin/git"
saved_path=$PATH
PATH="$life_bin:$PATH"
steal 9 "check sign of life"
PATH=$saved_path
assert_eq "refused because origin/feat/x is fresh despite clobbered FETCH_HEAD" 1 "$status"
assert_contains "branch evidence" "the tip of feat/x on origin" "$err"
assert_contains "fetched into private ref" "+refs/heads/feat/x:refs/codeo/intake-life/" "$(cat "$life_log")"
assert_contains "used --no-write-fetch-head" "--no-write-fetch-head" "$(cat "$life_log")"
assert_eq "no leftover private intake-life refs" "" "$(git -C "$c" for-each-ref refs/codeo/intake-life/)"

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
