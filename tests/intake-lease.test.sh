#!/usr/bin/env bash
# Exercises `intake.sh lease` against real scratch git repos, a seeded config and a stubbed `gh`, part 1 of 2 (issue #421):
# take, wait, release, release-all, check and list; the queue, its grace and right of way; a push
# origin refused, which is never reported as done and leaves nothing on the clone's own branch;
# the configured resource list; the environment hooks (start, preflight, activate, revoke) and the
# order they run in; and the best-effort hooks.onLeaseChange command. Touches no real git config,
# secrets, network or CODEO_GITHUB_LOGIN — "origin" is a scratch repo reached by a local path, HOME
# is a scratch directory, and every GitHub call lands on the stub. Lease steal and the BSD-style date cases are in
# intake-lease-steal.test.sh; both parts share tests/fixtures/intake-lease-lib.sh.
#
#   intake-lease.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

source "$(dirname "${BASH_SOURCE[0]}")/fixtures/intake-lease-lib.sh"

# --- list -----------------------------------------------------------------------------------------

o=$(origin_with)
c=$(clone_of "$o")

case_desc="tsv empty"
run_full "$c" lease list --tsv
assert_eq "stdout" "" "$out"

case_desc="human empty"
run_full "$c" lease list
assert_eq "stdout" "intake: no leases" "$out"

run_full "$c" lease take dev 7 "deploy #7"
run_full "$c" lease wait dev 9

case_desc="tsv held then waiting"
run_full "$c" lease list --tsv
assert_eq "line count" 2 "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
assert_matches "held row" "^held${tab}dev${tab}7${tab}tester${tab}${since}${tab}box-a\$" "$(printf '%s\n' "$out" | sed -n 1p)"
assert_matches "waiting row" "^waiting${tab}dev${tab}9${tab}tester${tab}${since}${tab}box-a\$" "$(printf '%s\n' "$out" | sed -n 2p)"

case_desc="human unchanged"
run_full "$c" lease list
assert_contains "held header" "== dev — held" "$out"
assert_contains "held issue" "issue:   #7" "$out"
assert_contains "waiting header" "== dev-9 — waiting" "$out"
assert_contains "waiting issue" "issue:   #9" "$out"

case_desc="no intake branch"
bare_clone=$(clone_of "$(fresh_repo)")
run_full "$bare_clone" lease list --tsv
assert_eq "stdout" "" "$out"

case_desc="unknown list argument"
run_full "$c" lease list --bogus
assert_eq "exit" 1 "$status"
assert_contains "usage on stderr" "usage: intake.sh lease list [--tsv]" "$err"

case_desc="list --tsv with an extra argument"
run_full "$c" lease list --tsv extra
assert_eq "exit" 1 "$status"
assert_contains "usage on stderr" "usage: intake.sh lease list [--tsv]" "$err"

# --- hooks.onLeaseChange after a lease change -----------------------------------------------------

o=$(origin_with)
c=$(clone_of "$o")
for step in "7:take dev 7 deploy" "9:wait dev 9" "7:release dev 7"; do
    case_desc="onLeaseChange runs once after lease ${step#*:}"
    # shellcheck disable=SC2086
    run_full "$c" lease ${step#*:}
    assert_eq "exit" 0 "$status"
    assert_eq "one change" 1 "$(changes)"
    assert_eq "its environment" "change #${step%%:*} dev" "$(cat "$CHANGE_LOG")"
    assert_not_contains "its stdout is not ours" "not the caller's" "$out"
done

case_desc="release-all runs onLeaseChange exactly once"
run_full "$c" lease take dev 5 deploy
run_full "$c" lease wait dev 5            # holds and waits: two removals, one change
run_full "$c" lease release-all 5
assert_eq "exit" 0 "$status"
assert_eq "one change" 1 "$(changes)"
assert_eq "names the issue" "change #5 " "$(cat "$CHANGE_LOG")"

case_desc="release-all with nothing to remove runs no onLeaseChange"
run_full "$c" lease release-all 5
assert_eq "exit" 0 "$status"
assert_contains "says so" "holds and waits for nothing" "$out"
assert_eq "changes" 0 "$(changes)"

case_desc="a no-op release runs no onLeaseChange"
run_full "$c" lease release dev 7
assert_contains "no-op says so" "not leased" "$out"
assert_eq "changes" 0 "$(changes)"

case_desc="a refused take runs no onLeaseChange"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease take dev 8 other
assert_eq "exit" 1 "$status"
assert_eq "changes" 0 "$(changes)"

# A failing onLeaseChange changes nothing the caller sees.
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
good_out=$out
o2=$(origin_with)
c2=$(clone_of "$o2")
case_desc="a failing onLeaseChange is not fatal"
export CHANGE_FAILS=1
run_full "$c2" lease take dev 7 deploy
unset CHANGE_FAILS
assert_eq "exit" 0 "$status"
assert_eq "stdout byte-identical" "$good_out" "$out"
assert_eq "one could-not line" 1 "$(printf '%s\n' "$err" | grep -c 'hooks.onLeaseChange failed' || true)"
assert_contains "its reason" "Resource not accessible by integration" "$err"

case_desc="no onLeaseChange configured runs nothing and says nothing"
o=$(origin_with "$(jq 'del(.hooks)' <<<"$default_config")")
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_eq "changes" 0 "$(changes)"
assert_not_contains "silent" "onLeaseChange" "$err"

# --- decisions read origin, not an unpushed local row ---------------------------------------------

# Makes origin refuse every push to the intake branch.
refuse_intake() {
    cat > "$1/.git/hooks/pre-receive" <<'HOOK'
#!/bin/sh
while read old new ref; do [ "$ref" = refs/heads/codeo/intake ] && exit 1; done
exit 0
HOOK
    chmod +x "$1/.git/hooks/pre-receive"
}

o=$(origin_with)
c=$(clone_of "$o")
refuse_intake "$o"
case_desc="a refused push is never reported as already waiting"
run_full "$c" lease wait dev 9
assert_eq "exit" 3 "$status"
assert_contains "push failed" "PUSH FAILED" "$err"
assert_contains "refused by the hook" "declined" "$err"
run_full "$c" lease wait dev 9
assert_eq "retry exit" 3 "$status"
assert_eq "no already" 0 "$(grep -c 'already waiting' <<<"$out" || true)"
assert_eq "origin has no lease" "" "$(leases_on "$o")"
assert_eq "changes" 0 "$(changes)"
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease wait dev 9
assert_eq "lands once the hook is gone" 0 "$status"
assert_contains "waiting" "is waiting for dev" "$out"
assert_eq "one change" 1 "$(changes)"

case_desc="an honest already-waiting still short-circuits"
run_full "$c" lease wait dev 9
assert_eq "exit" 0 "$status"
assert_contains "already" "already waiting" "$out"
assert_eq "changes" 0 "$(changes)"

o=$(origin_with)
c=$(clone_of "$o")
refuse_intake "$o"
case_desc="a refused push is never reported as already holds"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 3 "$status"
assert_contains "push failed" "PUSH FAILED" "$err"
assert_contains "refused by the hook" "declined" "$err"
run_full "$c" lease take dev 7 deploy
assert_eq "retry exit" 3 "$status"
assert_eq "no already" 0 "$(grep -c 'already holds' <<<"$out" || true)"
assert_eq "origin has no lease" "" "$(leases_on "$o")"
assert_eq "changes" 0 "$(changes)"
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease take dev 7 deploy
assert_eq "lands once the hook is gone" 0 "$status"
assert_contains "took" "took dev" "$out"
assert_eq "one change" 1 "$(changes)"
assert_eq "origin has the lease" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"

o=$(fresh_repo)
c=$(clone_of "$o")
case_desc="the first lease ever creates the intake branch"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "took" "took dev" "$out"
assert_eq "origin has the lease" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"

case_desc="offline: every lease verb fails naming origin, list warns and answers"
git -C "$c" remote set-url origin "$scratch_root/nowhere"
for verb in "take dev 7 deploy" "take terraform 7 tf" "wait dev 9" "release dev 7" "release-all 7"; do
    # shellcheck disable=SC2086
    run_full "$c" lease $verb
    assert_matches "$verb fails" '^[1-9]' "$status"
    assert_contains "$verb names origin" "origin is unreachable" "$err"
    # take dev dies earlier, fetching the base branch; every other verb reaches tip()'s strict branch.
    [[ $verb == "take dev 7 deploy" ]] ||
        assert_contains "$verb is strict" "no lease decision is made from a stale ref" "$err"
done
run_full "$c" lease list
assert_eq "list exit" 0 "$status"
assert_contains "stale warning" "which may be stale" "$err"
assert_contains "still lists" "== dev — held" "$out"
run_full "$c" lease list --tsv
assert_eq "tsv exit" 0 "$status"
assert_eq "tsv stdout is rows only" "held	dev	7" "$(cut -f1-3 <<<"$out")"
assert_contains "tsv warns on stderr" "which may be stale" "$err"

case_desc="two clones: a release decided offline is refused, and origin keeps the lease"
o=$(origin_with)
c1=$(clone_of "$o")
c2=$(clone_of "$o")
run_full "$c1" lease take dev 7 deploy
run_full "$c1" lease release dev 7
# c2's ref now says dev is free; c1 retakes it, so that ref is stale in the misleading direction.
run_full "$c2" lease list
assert_contains "c2 sees dev free" "no leases" "$out$err"
run_full "$c1" lease take dev 7 deploy
git -C "$c2" remote set-url origin "$scratch_root/nowhere"
run_full "$c2" lease release dev 7
assert_matches "release fails" '^[1-9]' "$status"
assert_contains "release is strict" "no lease decision is made from a stale ref" "$out$err"
assert_eq "never not-leased" 0 "$(grep -c 'not leased' <<<"$out$err" || true)"
run_full "$c2" lease release-all 7
assert_matches "release-all fails" '^[1-9]' "$status"
assert_contains "release-all is strict" "no lease decision is made from a stale ref" "$out$err"
assert_eq "never nothing" 0 "$(grep -c 'holds and waits for nothing' <<<"$out$err" || true)"
assert_contains "origin still holds" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"

case_desc="a reachable origin with no intake branch is not unreachable: the first take still lands"
o=$(fresh_repo)
c=$(clone_of "$o")
run_full "$c" lease take terraform 7 x
assert_eq "exit" 0 "$status"
assert_contains "took" "took terraform" "$out"

o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
refuse_intake "$o"
case_desc="a refused release is never reported as not leased"
run_full "$c" lease release dev 7
assert_eq "exit" 3 "$status"
assert_contains "push failed" "PUSH FAILED" "$err"
run_full "$c" lease release dev 7
assert_eq "retry exit" 3 "$status"
assert_eq "no not-leased" 0 "$(grep -c 'not leased' <<<"$out" || true)"
assert_contains "origin still holds" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease release dev 7
assert_eq "lands" 0 "$status"
assert_contains "released" "released dev" "$out"
assert_eq "origin freed" "" "$(leases_on "$o")"

o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
case_desc="a release by the wrong issue dies naming the holder"
run_full "$c" lease release dev 8
assert_eq "exit" 1 "$status"
assert_contains "names the holder" "dev is leased to #7, not #8 — only its holder releases it" "$err"
assert_eq "changes" 0 "$(changes)"
assert_not_contains "no revoke" "revoke" "$(cat "$HOOK_LOG")"

o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 7
refuse_intake "$o"
case_desc="a refused release-all is never reported as done"
for round in first second; do
    run_full "$c" lease release-all 7
    assert_eq "$round exit" 3 "$status"
    assert_eq "$round no done line" 0 "$(grep -c 'holds and waits for nothing' <<<"$out" || true)"
done
assert_contains "origin still holds" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"
assert_contains "origin still waits" ".codeo/intake/leases/waiting/dev-7.md" "$(leases_on "$o")"
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease release-all 7
assert_eq "lands" 0 "$status"
assert_contains "done" "holds and waits for nothing" "$out"
assert_eq "origin freed" "" "$(leases_on "$o")"

o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease wait dev 7
assert_eq "wait lands" 0 "$status"
refuse_intake "$o"
case_desc="a refused waiting-row removal in release-all is never reported as done"
for round in first second; do
    run_full "$c" lease release-all 7
    assert_eq "$round exit" 3 "$status"
    assert_contains "$round push failed" "PUSH FAILED" "$err"
    assert_eq "$round no done line" 0 "$(grep -c 'holds and waits for nothing' <<<"$out" || true)"
done
assert_contains "origin still waits" ".codeo/intake/leases/waiting/dev-7.md" "$(leases_on "$o")"
assert_eq "no changes" 0 "$(changes)"
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease release-all 7
assert_eq "lands" 0 "$status"
assert_contains "done" "holds and waits for nothing" "$out"
assert_eq "origin freed" "" "$(leases_on "$o")"
assert_eq "one change" 1 "$(changes)"

# --- a refused lease push leaves nothing behind ---------------------------------------------------

# The lease files this clone's own intake branch holds; nothing when it has no such branch.
local_leases() { git -C "$1" ls-tree -r --name-only refs/heads/codeo/intake -- .codeo/intake/leases 2>/dev/null || true; }

o=$(origin_with)
c=$(clone_of "$o")
refuse_intake "$o"
case_desc="a refused take leaves the local branch where origin is"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 3 "$status"
assert_contains "says nothing was kept" "none was kept locally" "$err"
assert_eq "local holds no lease" "" "$(local_leases "$c")"
case_desc="refused take, release, then wait: the abandoned take never lands"
run_full "$c" lease release dev 7
assert_eq "release exit" 0 "$status"
assert_contains "not leased" "not leased" "$out"
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease wait dev 9
assert_eq "wait exit" 0 "$status"
assert_eq "origin has only the wait" ".codeo/intake/leases/waiting/dev-9.md" "$(leases_on "$o")"

o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
refuse_intake "$o"
case_desc="refused release-all, take, then wait: the abandoned removal never lands"
run_full "$c" lease release-all 7
assert_eq "release-all exit" 3 "$status"
assert_eq "local still holds" ".codeo/intake/leases/dev.md" "$(local_leases "$c")"
run_full "$c" lease take dev 7 deploy
assert_eq "take exit" 0 "$status"
assert_contains "already holds" "already holds" "$out"
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease wait dev 9
assert_eq "wait exit" 0 "$status"
assert_eq "origin holds and waits" $'.codeo/intake/leases/dev.md\n.codeo/intake/leases/waiting/dev-9.md' "$(leases_on "$o")"

o=$(origin_with)
c=$(clone_of "$o")
refuse_intake "$o"
case_desc="refused take, release-all, then wait: only the wait lands"
run_full "$c" lease take dev 7 deploy
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease release-all 7
assert_eq "release-all exit" 0 "$status"
assert_contains "nothing to release" "holds and waits for nothing" "$out"
run_full "$c" lease wait dev 7
assert_eq "origin has only the wait" ".codeo/intake/leases/waiting/dev-7.md" "$(leases_on "$o")"

o=$(origin_with)
c=$(clone_of "$o")
refuse_intake "$o"
case_desc="refused wait, release-all, then take: only the lease lands"
run_full "$c" lease wait dev 9
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease release-all 9
assert_eq "release-all exit" 0 "$status"
run_full "$c" lease take dev 7 deploy
assert_eq "origin has only the lease" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"

# --- the configured resources ---------------------------------------------------------------------

o=$(origin_with)
c=$(clone_of "$o")
# origin's main moves on; this clone's branch is now one commit behind it.
echo more > "$o/more.txt"
git -C "$o" add more.txt
git -C "$o" commit -q -m "main moves on"

case_desc="a resource other than the environment's needs neither the base branch nor a hook"
run_full "$c" lease take terraform 120 "build.tf"
assert_eq "exit" 0 "$status"
assert_contains "took" "intake: #120 took terraform" "$out"
assert_eq "origin has the lease" ".codeo/intake/leases/terraform.md" "$(leases_on "$o")"
assert_eq "no hook" "" "$(cat "$HOOK_LOG")"
run_full "$c" lease take slnx 120 "x"
assert_eq "slnx exit" 0 "$status"
run_full "$c" lease release terraform 120
assert_eq "release ran no hook" "" "$(cat "$HOOK_LOG")"
run_full "$c" lease release slnx 120
assert_eq "released" "" "$(leases_on "$o")"

case_desc="the environment resource still requires the base branch"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_contains "the message" "this branch does not contain origin/main — merge it in first, then take dev" "$err"
assert_eq "the lease is removed" "" "$(leases_on "$o")"
assert_eq "no hook ran" "" "$(cat "$HOOK_LOG")"

case_desc="the environment resource names a base branch origin does not have, not a dead network"
cfg_before=$(cat "$c/.codeo/config.json")
jq '.baseBranch = "mian"' <<<"$cfg_before" > "$c/.codeo/config.json"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_contains "names the branch" "branch mian does not exist on origin" "$err"
assert_not_contains "not unreachable" "unreachable" "$err"
printf '%s\n' "$cfg_before" > "$c/.codeo/config.json"

case_desc="the environment resource reports an unreachable origin as such"
origin_url=$(git -C "$c" remote get-url origin)
git -C "$c" remote set-url origin "$scratch_root/no-such-origin"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_contains "says unreachable" "origin is unreachable" "$err"
git -C "$c" remote set-url origin "$origin_url"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="parameterised_resource_accepts_a_suffix"
run_full "$c" lease take migrations:Clips 7 "schema"
assert_eq "take exit" 0 "$status"
assert_contains "took" "took migrations:Clips" "$out"
run_full "$c" lease wait migrations:Clips 9
assert_eq "wait exit" 0 "$status"
assert_eq "origin files" $'.codeo/intake/leases/migrations_Clips.md\n.codeo/intake/leases/waiting/migrations_Clips-9.md' "$(leases_on "$o")"
run_full "$c" lease list --tsv
assert_matches "held row" "^held${tab}migrations:Clips${tab}7${tab}tester${tab}${since}${tab}box-a"$'\n' "$out"$'\n'
assert_matches "waiting row" "waiting${tab}migrations:Clips${tab}9${tab}tester${tab}${since}" "$out"
run_full "$c" lease list
assert_contains "held header" "== migrations:Clips — held" "$out"
assert_contains "waiting header" "== migrations:Clips-9 — waiting" "$out"
for r in migrations migrations: "migrations:a/b"; do
    run_full "$c" lease take "$r" 7 x
    assert_eq "[$r] is refused" 1 "$status"
    assert_contains "[$r] message" "unknown resource $r; configured:" "$err"
done

case_desc="a second take is refused naming the holder"
run_full "$c" lease take migrations:Clips 8 other
assert_eq "exit" 1 "$status"
assert_contains "holder" "migrations:Clips is leased to #7" "$err"

case_desc="a hyphenated resource lists whole, waiting row included"
run_full "$c" lease wait k8s-base 9
run_full "$c" lease list --tsv
assert_contains "k8s-base kept" "waiting${tab}k8s-base${tab}9" "$out"

case_desc="unknown_resource_lists_the_configured_ones"
for r in postgres terraform:x; do
    for verb in "take $r 7 x" "wait $r 7" "release $r 7" "check $r 7"; do
        # shellcheck disable=SC2086
        run_full "$c" lease $verb
        assert_eq "[$verb] exit" 1 "$status"
        assert_contains "[$verb] message" "unknown resource $r; configured: dev, terraform, postman, slnx, k8s-base, migrations:<name>, skill:<name>" "$err"
    done
done
o_none=$(origin_with "$(jq 'del(.resources)' <<<"$no_env_config")")
c_none=$(clone_of "$o_none")
run_full "$c_none" lease take dev 7 x
assert_eq "no resources: exit" 1 "$status"
assert_contains "no resources: message" "unknown resource dev; configured: none" "$err"

case_desc="release-all frees every resource"
run_full "$c" lease take terraform 7 build
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait terraform 7
run_full "$c" lease release-all 7
assert_eq "exit" 0 "$status"
assert_eq "one change" 1 "$(changes)"
assert_contains "the environment's release revoked" "revoke #7 dev" "$(cat "$HOOK_LOG")"
assert_eq "only the other issue's waits remain" $'.codeo/intake/leases/waiting/k8s-base-9.md\n.codeo/intake/leases/waiting/migrations_Clips-9.md' "$(leases_on "$o")"

# --- the environment hooks ------------------------------------------------------------------------

case_desc="hooks_see_the_lease_published"
fresh_env
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_eq "order and state" $'start #7 dev published override=\npreflight #7 dev published override=\nactivate #7 dev published override=' "$(cat "$HOOK_LOG")"
assert_contains "took" "intake: #7 took dev" "$out"
assert_eq "kept" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"
assert_eq "one change" 1 "$(changes)"

case_desc="failing_hook_removes_the_lease_and_revokes"
for hook in start preflight activate; do
    fresh_env
    run_full "$c" lease wait dev 7
    HOOK_FAIL=$hook run_full "$c" lease take dev 7 deploy
    assert_eq "$hook: exit" 1 "$status"
    assert_contains "$hook: says which" "dev refused — the $hook hook exited 4" "$err"
    assert_contains "$hook: the hook's reason" "$hook: the environment did not answer" "$err"
    case $hook in
        start) want="start revoke" ;;
        preflight) want="start preflight revoke" ;;
        *) want="start preflight activate revoke" ;;
    esac
    assert_eq "$hook: hooks run" "$want" "$(hooks_run)"
    assert_eq "$hook: revoked after the lease was removed" "revoke #7 dev unpublished override=" "$(tail -n 1 "$HOOK_LOG")"
    assert_eq "$hook: no lease, and the own wait is not restored" "" "$(leases_on "$o")"
    assert_contains "$hook: the removal is its own commit" "release dev" "$(git -C "$o" log --format=%s codeo/intake | head -n 1)"
    assert_eq "$hook: local branch agrees with origin" "$(git -C "$o" rev-parse codeo/intake)" "$(git -C "$c" rev-parse refs/heads/codeo/intake)"
done

case_desc="preflight_failure_refuses_even_under_override"
fresh_env
HOOK_FAIL=preflight run_full "$c" lease take dev 7 deploy --override "the check is wrong"
assert_eq "exit" 1 "$status"
assert_contains "the hook's reason" "preflight: the environment did not answer" "$err"
assert_contains "the refusal" "dev refused — the preflight hook exited 4" "$err"
assert_contains "the override does not cover it" "--override does not cover a failing hook" "$err"
assert_eq "no lease left" "" "$(leases_on "$o")"
assert_eq "the hook saw the override" "preflight #7 dev published override=the check is wrong" "$(sed -n 2p "$HOOK_LOG")"

case_desc="unpublish_failure_names_the_release_command"
fresh_env
HOOK_FAIL=preflight HOOK_REFUSE_AT=preflight run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_contains "the refusal" "dev refused — the preflight hook exited 4" "$err"
assert_contains "the release command" "intake.sh lease release dev 7" "$err"
assert_eq "still revoked" "start preflight revoke" "$(hooks_run)"
assert_eq "the lease is still on origin" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"
rm -f "$o/.git/hooks/pre-receive"
run_full "$c" lease release dev 7
assert_eq "the named command frees it" 0 "$status"
assert_eq "freed" "" "$(leases_on "$o")"

case_desc="a push refused runs no hook and no revoke"
fresh_env
refuse_intake "$o"
run_full "$c" lease take dev 7 deploy
assert_eq "push refused: exit" 3 "$status"
assert_eq "push refused: no hook at all" "" "$(cat "$HOOK_LOG")"
fresh_env
run_full "$c" lease take dev 7 deploy
assert_eq "granted: exit" 0 "$status"
assert_not_contains "granted: no revoke" "revoke" "$(cat "$HOOK_LOG")"
fresh_env
run_full "$c" lease take dev 7 deploy
run_full "$c" lease take dev 8 other
assert_eq "refused before any hook: exit" 1 "$status"
assert_eq "refused before any hook: no hook" "" "$(cat "$HOOK_LOG")"
run_full "$c" lease release dev 7
assert_eq "a release revokes" "revoke #7 dev unpublished override=" "$(cat "$HOOK_LOG")"
HOOK_FAIL=revoke run_full "$c" lease release dev 7
assert_eq "a failing revoke on a no-op release: exit" 0 "$status"
assert_contains "a failing revoke says so" "the revoke hook exited 4" "$err"

case_desc="two_takers_one_wins_runs_no_hooks_for_the_loser"
for round in 1 2 3 4 5; do
    fresh_env
    c2=$(clone_of "$o")
    : > "$HOOK_LOG"
    # Issue 7 from $c, issue 8 from $c2, both at once; whichever push lands first holds the lease.
    mkdir -p "$c/.codeo" "$c2/.codeo"
    printf 'issue: 7\n' > "$c/.codeo/active"
    printf 'issue: 8\n' > "$c2/.codeo/active"
    (cd "$c" && PATH="$stub_bin:$PATH" LOCK_VERIFY_RC=0 CODEO_INTAKE_BACKOFF=0 CODEO_MACHINE=box-a bash "$stub_intake" lease take dev 7 deploy >"$scratch_root/race7.out" 2>"$scratch_root/race7.err") &
    pid7=$!
    (cd "$c2" && PATH="$stub_bin:$PATH" LOCK_VERIFY_RC=0 CODEO_INTAKE_BACKOFF=0 CODEO_MACHINE=box-a bash "$stub_intake" lease take dev 8 deploy >"$scratch_root/race8.out" 2>"$scratch_root/race8.err") &
    pid8=$!
    s7=0 s8=0
    wait "$pid7" || s7=$?
    wait "$pid8" || s8=$?
    assert_eq "round $round: exactly one exit 0" 1 "$(( (s7 == 0) + (s8 == 0) ))"
    assert_eq "round $round: the other exit 1" 1 "$(( (s7 == 1) + (s8 == 1) ))"
    assert_eq "round $round: the hooks ran once, for the winner only" "start preflight activate" "$(hooks_run)"
    assert_not_contains "round $round: no revoke" "revoke" "$(cat "$HOOK_LOG")"
    assert_eq "round $round: one lease on origin" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"
    winner=7
    ((s7 == 0)) || winner=8
    assert_contains "round $round: the lease is the winner's" "issue:   #$winner" "$(lease_text)"
    assert_eq "round $round: every hook ran for the winner" 3 "$(grep -c "#$winner dev published" "$HOOK_LOG" || true)"
done

# The kill walks /proc to find the take's own shell, so the signal cases run only where it exists.
proc_only() {
    [[ $(uname -s) == Linux && -r /proc/self/stat ]] && return 0
    echo "SKIP: $case_desc — the hook walks /proc, Linux only"
    return 1
}
for sig in TERM:143 INT:130; do
    case_desc="interrupted_take_removes_the_lease (${sig%:*} during activate)"
    if proc_only; then
        fresh_env
        HOOK_KILL_AT=activate HOOK_KILL=${sig%:*} run_full "$c" lease take dev 7 deploy
        assert_eq "exit" "${sig#*:}" "$status"
        assert_eq "revoked" "start preflight activate revoke" "$(hooks_run)"
        assert_eq "the lease is removed" "" "$(leases_on "$o")"
    fi
done
case_desc="a holder's re-take interrupted during activate keeps its activation"
if proc_only; then
    fresh_env
    run_full "$c" lease take dev 7 deploy
    HOOK_KILL_AT=activate HOOK_KILL=TERM run_full "$c" lease take dev 7 deploy
    assert_eq "exit" 143 "$status"
    assert_not_contains "no revoke" "revoke" "$(cat "$HOOK_LOG")"
    assert_eq "lease untouched" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"
fi

case_desc="a re-take by the holder runs the hooks, and a failure leaves the lease"
fresh_env
run_full "$c" lease take dev 7 deploy
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_eq "the hooks ran again" "start preflight activate" "$(hooks_run)"
HOOK_FAIL=preflight run_full "$c" lease take dev 7 deploy
assert_eq "refused: exit" 1 "$status"
assert_contains "unchanged" "#7 still holds dev — the lease is unchanged" "$err"
assert_eq "no revoke" "start preflight" "$(hooks_run)"
assert_eq "lease still on origin" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"

case_desc="no_environment_configured_runs_no_hook"
for cfg in "$no_env_config" "$no_resource_config"; do
    fresh_env "$cfg"
    # Behind the base branch: with no environment there is nothing to check it against.
    echo more > "$o/more.txt"
    git -C "$o" add more.txt
    git -C "$o" commit -q -m "main moves on"
    run_full "$c" lease take dev 7 deploy
    assert_eq "take exit" 0 "$status"
    assert_contains "took" "#7 took dev" "$out"
    assert_eq "take ran no hook" "" "$(cat "$HOOK_LOG")"
    assert_eq "onLeaseChange still runs" 1 "$(changes)"
    run_full "$c" lease release dev 7
    assert_eq "release exit" 0 "$status"
    assert_eq "release ran no hook" "" "$(cat "$HOOK_LOG")"
    run_full "$c" lease take dev 7 deploy --override "x"
    assert_eq "--override is refused" 1 "$status"
    assert_contains "--override says why" "--override applies only to the environment resource" "$err"
done

case_desc="override publishes with an override line"
fresh_env
run_full "$c" lease take dev 7 deploy --override "the image predates the mode"
assert_eq "exit" 0 "$status"
assert_eq "last line" "override: the image predates the mode" "$(lease_text | tail -n 1)"
assert_contains "announced" "intake: #7 took dev WITH OVERRIDE: the image predates the mode" "$out"
assert_eq "one change" 1 "$(changes)"

case_desc="--override needs a reason"
fresh_env
run_full "$c" lease take dev 7 deploy --override
assert_eq "exit" 1 "$status"
assert_eq "the lease is removed" "" "$(leases_on "$o")"

case_desc="a resource other than the environment's rejects --override and runs no hook"
fresh_env
HOOK_FAIL=preflight run_full "$c" lease take terraform 7 deploy
assert_eq "no hook: exit" 0 "$status"
assert_eq "no hook ran" "" "$(cat "$HOOK_LOG")"
run_full "$c" lease take postman 7 deploy --override "x"
assert_eq "override exit" 1 "$status"
assert_contains "says why" "--override applies only to the environment resource (dev): postman has no preflight" "$err"
assert_eq "no postman lease" ".codeo/intake/leases/terraform.md" "$(leases_on "$o")"

case_desc="a holder re-take with the override records it on the lease"
fresh_env
run_full "$c" lease take dev 7 deploy
run_full "$c" lease take dev 7 deploy --override "the image predates the mode"
assert_eq "exit" 0 "$status"
assert_contains "already holds" "intake: #7 already holds dev" "$out"
assert_contains "announced" "WITH OVERRIDE: the image predates the mode" "$out"
assert_eq "last line" "override: the image predates the mode" "$(lease_text | tail -n 1)"
assert_contains "issue kept" "issue:   #7" "$(lease_text)"
assert_contains "purpose kept" "purpose: deploy" "$(lease_text)"
run_full "$c" lease take dev 7 deploy --override "second reason"
assert_eq "one override line" 1 "$(lease_text | grep -c '^override:')"
assert_eq "replaced" "override: second reason" "$(lease_text | tail -n 1)"

case_desc="a holder re-take without the override drops the lease's stale override line"
fresh_env
run_full "$c" lease take dev 7 deploy --override "the image predates the mode"
assert_eq "override recorded" 1 "$(lease_text | grep -c '^override:')"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "says so" "intake: the hooks pass without --override — dropped the lease's override line" "$out"
assert_eq "override gone" 0 "$(lease_text | grep -c '^override:')"
assert_contains "issue kept" "issue:   #7" "$(lease_text)"
assert_contains "purpose kept" "purpose: deploy" "$(lease_text)"
tip_before=$(git -C "$o" rev-parse codeo/intake)
run_full "$c" lease take dev 7 deploy
assert_eq "no override line, no republish" "$tip_before" "$(git -C "$o" rev-parse codeo/intake)"
assert_not_contains "nothing dropped" "dropped" "$out"

# --- a take is refused while an earlier wait has right of way -------------------------------------
o=$(origin_with)
c=$(clone_of "$o")
case_desc="a take is refused while an earlier wait has right of way"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
run_full "$c" lease release dev 7
run_full "$c" lease take dev 5 deploy
assert_eq "exit" 1 "$status"
assert_contains "names the head" "#9's turn" "$err"
assert_contains "says until when" "keeps right of way until" "$err"
assert_eq "origin holds nothing" ".codeo/intake/leases/waiting/dev-9.md" "$(leases_on "$o")"
run_full "$c" lease take dev 9 deploy
assert_eq "the head takes it" 0 "$status"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a later waiter is refused behind an earlier one"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
run_full "$c" lease wait dev 5
wait_since "$o" dev 9 "$(iso_in -60)"
run_full "$c" lease release dev 7
run_full "$c" lease take dev 5 deploy
assert_eq "exit" 1 "$status"
assert_contains "names the head" "#9's turn" "$err"
run_full "$c" lease take dev 9 deploy
assert_eq "the head takes it" 0 "$status"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a wait recorded with the same instant keeps the order origin accepted"
run_full "$c" lease wait dev 9
run_full "$c" lease wait dev 5
same=$(date -u +%Y-%m-%dT%H:%M:%SZ)
wait_since "$o" dev 9 "$same"
wait_since "$o" dev 5 "$same"
run_full "$c" lease take dev 5 deploy
assert_eq "exit" 1 "$status"
assert_contains "names the first accepted" "#9's turn" "$err"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a holder's re-take ignores the queue"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "already holds" "already holds" "$out"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="the queue binds a resource other than the environment's too"
run_full "$c" lease take postman 7 run
run_full "$c" lease wait postman 9
run_full "$c" lease release postman 7
run_full "$c" lease take postman 5 run
assert_eq "exit" 1 "$status"
assert_contains "names the head" "#9's turn" "$err"

# A `date` whose `-u +%s` reads the real now plus <seconds>, so a queue's hours can pass without
# waiting; every other call goes to the real date, so commit times and ISO formatting stay real.
clock_bin="$scratch_root/clock-bin"
clock_saved_path=$PATH
clock_ahead() {
    mkdir -p "$clock_bin"
    cat > "$clock_bin/date" <<STUB
#!/usr/bin/env bash
if [[ "\$*" == "-u +%s" ]]; then echo \$((\$($real_date -u +%s) + $1)); else exec $real_date "\$@"; fi
STUB
    chmod +x "$clock_bin/date"
    PATH="$clock_bin:$clock_saved_path"
}
clock_reset() { PATH=$clock_saved_path; }

# Three issues in the queue: #7 held dev and released it, #9 has waited 2 minutes and #5 1 minute.
queue_of_two() {
    o=$(origin_with)
    c=$(clone_of "$o")
    run_full "$c" lease take dev 7 deploy
    run_full "$c" lease wait dev 9
    run_full "$c" lease wait dev 5
    wait_since "$o" dev 9 "$(iso_in -120)"
    wait_since "$o" dev 5 "$(iso_in -60)"
    run_full "$c" lease release dev 7
}

queue_of_two
case_desc="the second waiter's hour starts when the first's ends"
clock_ahead $((3600 + 60))
run_full "$c" lease take dev 8 deploy
assert_eq "exit" 1 "$status"
assert_contains "names the second waiter" "#5's turn" "$err"
run_full "$c" lease take dev 5 deploy
clock_reset
assert_eq "exit" 0 "$status"
assert_contains "dropped the lapsed first wait" "dropped #9's wait for dev" "$out"

queue_of_two
case_desc="every waiter is served in order before anyone else"
clock_ahead $((2 * 3600 + 60))
run_full "$c" lease take dev 8 deploy
clock_reset
assert_eq "exit" 0 "$status"
assert_contains "dropped the first wait" "dropped #9's wait for dev" "$out"
assert_contains "dropped the second wait" "dropped #5's wait for dev" "$out"
assert_eq "origin holds only the lease" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"

queue_of_two
case_desc="a waiter whose own hour has passed is refused behind the next live waiter"
clock_ahead $((3600 + 60))
run_full "$c" lease take dev 9 deploy
assert_eq "exit" 1 "$status"
assert_contains "names the next waiter" "#5's turn" "$err"
run_full "$c" lease take dev 5 deploy
clock_reset
assert_eq "exit" 0 "$status"
assert_contains "dropped the lapsed wait" "dropped #9's wait for dev" "$out"

# A date that reads 00:30 UTC today for `date -u +%s`: an empty row once parsed as today's midnight
# and looked live for the first hour of the UTC day.
midnight_bin="$scratch_root/midnight-bin"
mkdir -p "$midnight_bin"
cat > "$midnight_bin/date" <<STUB
#!/usr/bin/env bash
if [[ "\$*" == "-u +%s" ]]; then echo \$((\$($real_date -u +%s) / 86400 * 86400 + 1800)); else exec $real_date "\$@"; fi
STUB
chmod +x "$midnight_bin/date"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a take with no waiters succeeds even just after midnight UTC"
saved_path=$PATH
PATH="$midnight_bin:$PATH"
run_full "$c" lease take postman 5 run
PATH=$saved_path
assert_eq "exit" 0 "$status"
assert_contains "took it" "#5 took postman" "$out"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a waiting row with a malformed since is ignored"
run_full "$c" lease wait postman 9
wait_since "$o" postman 9 "not-a-date"
run_full "$c" lease take postman 5 run
assert_eq "exit" 0 "$status"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a wait recorded while the lease was held is not aged by the holder's time"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
wait_since "$o" dev 9 "2026-01-01T00:00:00Z"
run_full "$c" lease release dev 7
run_full "$c" lease take dev 5 deploy
assert_eq "exit" 1 "$status"
assert_contains "names the head" "#9's turn" "$err"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a take is allowed once the head's right of way has ended"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
wait_since "$o" dev 9 "2026-01-01T00:00:00Z"
run_full "$c" lease release dev 7
CODEO_LEASE_GRACE_SECONDS=0 run_full "$c" lease take dev 5 deploy
assert_eq "exit" 0 "$status"
assert_contains "reports the drop" "dropped #9's wait for dev" "$out$err"
assert_eq "origin holds only the lease" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"

case_desc="an expired wait is dropped in the take's own commit"
assert_eq "one commit" "docs(codeo): lease dev for #5" "$(git -C "$o" log -1 --format=%s codeo/intake)"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a resource never held starts the clock at the wait itself"
run_full "$c" lease wait postman 9
wait_since "$o" postman 9 "2026-01-01T00:00:00Z"
run_full "$c" lease take postman 5 run
assert_eq "exit" 0 "$status"
assert_contains "reports the drop" "dropped #9's wait for postman" "$out$err"
assert_eq "origin holds only the lease" ".codeo/intake/leases/postman.md" "$(leases_on "$o")"

row_since() { git -C "$1" show "codeo/intake:.codeo/intake/leases/waiting/$2.md" | sed -n 's/^since: *//p'; }

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a lapsed wait on a free lease is renewed, not reported as already waiting"
run_full "$c" lease wait dev 9
wait_since "$o" dev 9 "$(iso_in -7200)"
before=$(row_since "$o" dev-9)
clock_ahead $((3600 + 60))
run_full "$c" lease wait dev 9
clock_reset
assert_eq "exit" 0 "$status"
assert_contains "says renewed" "renewed" "$out"
assert_not_contains "not already waiting" "already waiting" "$out"
if [[ $(row_since "$o" dev-9) == "$before" ]]; then
    echo "FAIL: $case_desc — since: still [$before]"
    failures=$((failures + 1))
fi

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a wait on a held lease is never renewed"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
before=$(row_since "$o" dev-9)
clock_ahead $((3600 + 60))
run_full "$c" lease wait dev 9
clock_reset
assert_eq "exit" 0 "$status"
assert_contains "already waiting" "already waiting" "$out"
assert_eq "since unchanged" "$before" "$(row_since "$o" dev-9)"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a live wait is still already waiting"
run_full "$c" lease wait dev 9
before=$(row_since "$o" dev-9)
run_full "$c" lease wait dev 9
assert_eq "exit" 0 "$status"
assert_contains "already waiting" "already waiting" "$out"
assert_eq "since unchanged" "$before" "$(row_since "$o" dev-9)"

# --- lease check: exit 0 holds, 1 does not, 2 origin cannot be asked -----------------------------
o=$(origin_with)
c=$(clone_of "$o")
case_desc="check: the holder holds"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease check dev 7
assert_eq "exit" 0 "$status"

case_desc="check: another issue is told who holds"
run_full "$c" lease check dev 8
assert_eq "exit" 1 "$status"
assert_contains "names the holder" "#8 does not hold dev (held by #7)" "$err"

case_desc="check: a released lease is not held"
run_full "$c" lease release dev 7
run_full "$c" lease check dev 7
assert_eq "exit" 1 "$status"
assert_contains "says not held" "#7 does not hold dev (not held)" "$err"

case_desc="check: no argument and no lock is refused"
run_full "$c" lease check dev
assert_eq "exit" 1 "$status"
assert_contains "says so" "no workflow here" "$err"

case_desc="check: no argument reads the issue from .codeo/active"
run_full "$c" lease take dev 7 deploy
printf 'issue:   7\nbranch:  feat/x\n' > "$c/.codeo/active"
run_full "$c" lease check dev
assert_eq "exit" 0 "$status"
rm -f "$c/.codeo/active"

case_desc="check: an unreachable origin is exit 2"
git -C "$c" remote set-url origin "$scratch_root/nowhere"
run_full "$c" lease check dev 7
assert_eq "exit" 2 "$status"
assert_contains "says so" "origin is unreachable" "$err"

# A `git` that fails every fetch and otherwise runs the real one: origin still answers, but the ref
# cannot be refreshed.
fail_fetch_bin="$scratch_root/fail-fetch-bin"
mkdir -p "$fail_fetch_bin"
cat > "$fail_fetch_bin/git" <<STUB
#!/usr/bin/env bash
if [[ "\${1:-}" == fetch ]]; then exit 1; fi
exec $real_git "\$@"
STUB
chmod +x "$fail_fetch_bin/git"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="check: a branch deleted on origin is not held, not the last holder"
run_full "$c" lease take dev 7 deploy
git -C "$o" branch -q -D codeo/intake
run_full "$c" lease check dev 7
assert_eq "exit" 1 "$status"
assert_contains "says not held" "#7 does not hold dev (not held)" "$err"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="check: a fetch that fails while origin answers is exit 2, not the stale ref"
run_full "$c" lease take dev 7 deploy
saved_path=$PATH
PATH="$fail_fetch_bin:$PATH"
run_full "$c" lease check dev 7
PATH=$saved_path
assert_eq "exit" 2 "$status"
assert_contains "says so" "could not refresh" "$err"

case_desc="lease verbs refuse an unusable config in one line"
o=$(origin_with)
c=$(clone_of "$o")
echo '{not json' > "$c/.codeo/config.json"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_eq "one line" 1 "$(printf '%s\n' "$err" | wc -l | tr -d ' ')"
assert_contains "names it" "config.json: invalid JSON" "$err"

case_desc="skill_resource_serialises_one_skill"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take skill:close 1 x
assert_eq "take close exit" 0 "$status"
run_full "$c" lease take skill:close 2 y
assert_eq "second close exit" 1 "$status"
assert_contains "holder" "skill:close is leased to #1" "$err"
run_full "$c" lease take skill:plan 2 y
assert_eq "other skill exit" 0 "$status"
run_full "$c" lease take skill 2 y
assert_eq "bare skill exit" 1 "$status"
assert_contains "bare skill refused" "unknown resource skill" "$err"

case_desc="the_repo_declares_the_skill_resource"
declared=no
jq -e '.resources[] | select(.name == "skill" and .parameterised == true and (.paths | index("skills/**")) and (.paths | index("tests/*-skill.test.sh")))' "$plugin_root/.codeo/config.json" >/dev/null && declared=yes
assert_eq "skill resource declared" yes "$declared"

# --- who holds a lease: login and checkout -----------------------------------------------------

case_desc="lease_records_by_and_checkout"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "by" "by:      tester" "$(lease_on dev)"
assert_contains "checkout" "checkout: box-a" "$(lease_on dev)"
run_full "$c" lease wait dev 9
assert_contains "wait checkout" "checkout: box-a" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/waiting/dev-9.md)"

case_desc="release_by_other_login_refused"
o=$(origin_with)
c=$(clone_of "$o")
LEASE_LOGIN=alice run_full "$c" lease take dev 7 deploy
before=$(lease_on dev)
LEASE_LOGIN=bob run_full "$c" lease release dev 7
assert_eq "exit" 1 "$status"
assert_contains "line" "intake: dev is held by alice in box-a (#7) — only the holder releases it; another checkout can steal it once it is stale" "$err"
assert_eq "unchanged" "$before" "$(lease_on dev)"
assert_eq "revoke not run" "" "$(hooks_run)"

case_desc="login_comparison_ignores_case"
LEASE_LOGIN=Alice run_full "$c" lease release dev 7
assert_eq "exit" 0 "$status"
assert_eq "freed" "" "$(leases_on "$o")"

case_desc="release_by_other_checkout_refused"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
before=$(lease_on dev)
CHECKOUT=box-b run_full "$c" lease release dev 7
assert_eq "exit" 1 "$status"
assert_contains "line" "dev is held by tester in box-a (#7)" "$err"
assert_eq "unchanged" "$before" "$(lease_on dev)"
run_full "$c" lease release dev 7
assert_eq "holder releases" 0 "$status"

case_desc="retake_other_checkout_refused_and_runs_no_hooks"
o=$(origin_with)
c=$(clone_of "$o")
HOOK_ORIGIN=$o
run_full "$c" lease take dev 7 deploy
before=$(lease_on dev)
CHECKOUT=box-b run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_eq "no hooks" "" "$(cat "$HOOK_LOG")"
assert_eq "no change hook" 0 "$(changes)"
assert_matches "line" "intake: #7 holds dev — taken by tester in box-a since ${since}; this is tester in box-b\. Its recorded owner can take it over with: intake\.sh lease steal dev 7 \"<reason>\"" "$err"
assert_eq "unchanged" "$before" "$(lease_on dev)"
LEASE_LOGIN=carol run_full "$c" lease take dev 7 deploy
assert_eq "other login exit" 1 "$status"
assert_eq "other login no hooks" "" "$(cat "$HOOK_LOG")"

case_desc="holder_retake_still_runs_hooks"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "already holds" "already holds dev" "$out"
assert_eq "hooks" "start preflight activate" "$(hooks_run)"

case_desc="release_all_leaves_foreign_holder_exit_1"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take terraform 7 x
CHECKOUT=box-b run_full "$c" lease take postman 7 y
CHECKOUT=box-b run_full "$c" lease release-all 7
assert_eq "exit" 1 "$status"
assert_contains "line" "terraform is held by tester in box-a (#7)" "$err"
assert_contains "terraform stays" "terraform.md" "$(leases_on "$o")"
assert_eq "own released" 0 "$(leases_on "$o" | grep -c postman || true)"
assert_not_contains "no all-clear" "holds and waits for nothing" "$out"

case_desc="check_other_checkout_exit_1"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
run_full "$c" lease check dev 7
assert_eq "holder exit" 0 "$status"
CHECKOUT=box-b run_full "$c" lease check dev 7
assert_eq "exit" 1 "$status"
assert_contains "names holder" "tester in box-a" "$err"
LEASE_LOGIN=bob run_full "$c" lease check dev 7
assert_eq "other login exit" 1 "$status"

case_desc="check_gates_a_deploy_on_the_holding_checkout"
deploy_sh="$scratch_root/deploy.sh"
printf '#!/usr/bin/env bash\nbash "%s" lease check dev 7 || exit $?\necho deployed\n' "$intake" > "$deploy_sh"
run_deploy() { (cd "$c" && CODEO_MACHINE=${CHECKOUT:-box-a} PATH="$stub_bin:$PATH" bash "$deploy_sh" 2>&1) || return $?; }
dep_status=0
dep_out=$(run_deploy) || dep_status=$?
assert_eq "holder deploys" 0 "$dep_status"
assert_contains "deployed" "deployed" "$dep_out"
dep_status=0
dep_out=$(CHECKOUT=box-b run_deploy) || dep_status=$?
assert_eq "second checkout blocked" 1 "$dep_status"
assert_not_contains "no deploy" "deployed" "$dep_out"

case_desc="old_lease_without_checkout_compares_login_only"
o=$(origin_with)
c=$(clone_of "$o")
t=$(mktemp -d "$scratch_root/old.XXXXXX")
git clone -q -b codeo/intake "$o" "$t"
mkdir -p "$t/.codeo/intake/leases"
printf 'issue:   #7\nbranch:  feat/x\nby:      tester\nsince:   2026-01-01T00:00:00Z\npurpose: p\n' > "$t/.codeo/intake/leases/terraform.md"
git -C "$t" add -f -A
git -C "$t" commit -q -m old
git -C "$t" push -q origin codeo/intake
run_full "$c" lease list --tsv
assert_matches "old lease 6th column empty" "^held${tab}terraform${tab}7${tab}tester${tab}2026-01-01T00:00:00Z${tab}\$" "$(printf '%s\n' "$out" | sed -n 1p)"
CHECKOUT=box-b run_full "$c" lease check terraform 7
assert_eq "check from another checkout needs no login or checkout" 0 "$status"
CHECKOUT=box-b run_full "$c" lease take terraform 7 x
assert_eq "same login retake" 0 "$status"
LEASE_LOGIN=bob run_full "$c" lease release terraform 7
assert_eq "other login refused" 1 "$status"
CHECKOUT=box-b run_full "$c" lease release terraform 7
assert_eq "same login any checkout releases" 0 "$status"

case_desc="old_lease_with_email_by_is_not_released_by_its_own_caller"
o=$(origin_with)
c=$(clone_of "$o")
old_email_lease "$o"
git -C "$c" config user.email old@example.com
LEASE_LOGIN=alice run_full "$c" lease release terraform 7
assert_eq "the committer's email is not a holder" 1 "$status"
assert_contains "names lease steal" "lease steal" "$err"
assert_contains "says it predates holder checkouts" "predates holder checkouts" "$err"
assert_eq "still held" "issue:   #7" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md | head -n 1)"

case_desc="release_of_an_old_lease_held_by_a_login_names_the_holder"
o=$(origin_with)
c=$(clone_of "$o")
old_email_lease "$o"
t=$(mktemp -d "$scratch_root/oldlogin.XXXXXX")
git clone -q -b codeo/intake "$o" "$t"
edit_in_place 's/^by: .*/by:      bob/' "$t/.codeo/intake/leases/terraform.md"
git -C "$t" add -f -A
git -C "$t" commit -q -m login
git -C "$t" push -q origin codeo/intake
rm -rf "$t"
LEASE_LOGIN=alice run_full "$c" lease release terraform 7
assert_eq "a login that is not the caller" 1 "$status"
assert_contains "names the holder" "terraform is held by bob (#7) — only the holder releases it; another checkout can steal it once it is stale" "$err"
assert_eq "no predates line for a login" "" "$(grep -F "predates holder checkouts" <<<"$err")"

case_desc="old_lease_with_email_by_is_not_retaken_by_its_own_author"
o=$(origin_with)
c=$(clone_of "$o")
old_email_lease "$o"
git -C "$c" config user.email old@example.com
LEASE_LOGIN=alice run_full "$c" lease take terraform 7 x
assert_eq "exit" 1 "$status"
assert_contains "names steal" "steal" "$err"
assert_eq "still the old record" "Old@Example.com" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md | sed -n 's/^by: *//p')"

case_desc="release_by_other_issue_same_caller_names_the_issue_mismatch"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
run_full "$c" lease release dev 8
assert_eq "exit" 1 "$status"
assert_contains "mismatch line" "intake: dev is leased to #7, not #8 — only its holder releases it" "$err"
LEASE_LOGIN=bob run_full "$c" lease release dev 8
assert_contains "other login keeps new line" "dev is held by tester in box-a (#7)" "$err"

case_desc="no_login_refuses_write_verbs"
o=$(origin_with)
c=$(clone_of "$o")
for verb in "take dev 7 deploy" "wait dev 7" "release dev 7" "release-all 7"; do
    # shellcheck disable=SC2086
    LEASE_NO_LOGIN=1 run_full "$c" lease $verb
    assert_eq "$verb exit" 1 "$status"
    assert_contains "$verb codeo line" "codeo: cannot tell who you are" "$err"
done
assert_eq "nothing published" "" "$(leases_on "$o")"
assert_eq "no hooks" "" "$(cat "$HOOK_LOG")"

case_desc="list_tsv_has_checkout_column"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
CHECKOUT=box-b run_full "$c" lease list --tsv
assert_matches "held" "^held${tab}dev${tab}7${tab}tester${tab}${since}${tab}box-a\$" "$(printf '%s\n' "$out" | sed -n 1p)"
assert_matches "waiting" "^waiting${tab}dev${tab}9${tab}tester${tab}${since}${tab}box-a\$" "$(printf '%s\n' "$out" | sed -n 2p)"

# --- the queue is ordered by what origin accepted, not by what the writers stamped ----------------

o=$(origin_with)
c=$(clone_of "$o")
case_desc="queue_order_ignores_since"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 8
run_full "$c" lease wait dev 9
wait_since "$o" dev 8 "2099-01-01T00:00:00Z"
wait_since "$o" dev 9 "2000-01-01T00:00:00Z"
run_full "$c" lease release dev 7
run_full "$c" lease take dev 9 deploy
assert_eq "the later-accepted wait is refused" 1 "$status"
assert_contains "names #8" "#8's turn" "$err"
run_full "$c" lease take dev 8 deploy
assert_eq "the first accepted takes it" 0 "$status"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="future_since_cannot_extend_right_of_way"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 8
wait_since "$o" dev 8 "$(iso_in 31536000)"
run_full "$c" lease release dev 7
run_full "$c" lease take dev 5 deploy
assert_eq "still protected inside the grace" 1 "$status"
clock_ahead $((3600 + 60))
run_full "$c" lease take dev 5 deploy
clock_reset
assert_eq "a year-ahead stamp ends with the grace" 0 "$status"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="past_since_cannot_jump_the_queue"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
run_full "$c" lease wait dev 8
wait_since "$o" dev 8 "2000-01-01T00:00:00Z"
run_full "$c" lease release dev 7
run_full "$c" lease take dev 8 deploy
assert_eq "exit" 1 "$status"
assert_contains "names #9" "#9's turn" "$err"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="existing_grace_cases_unchanged"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
run_full "$c" lease wait dev 5
run_full "$c" lease release dev 7
run_full "$c" lease take dev 3 deploy
assert_eq "head has right of way" 1 "$status"
assert_contains "names the head" "#9's turn" "$err"
clock_ahead $((3600 + 60))
run_full "$c" lease take dev 3 deploy
clock_reset
assert_eq "head lapsed, the next waiter follows" 1 "$status"
assert_contains "names the next" "#5's turn" "$err"
clock_ahead $((7200 + 60))
run_full "$c" lease take dev 3 deploy
clock_reset
assert_eq "both lapsed" 0 "$status"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="renewed_wait_keeps_its_queue_position"
run_full "$c" lease wait dev 9
run_full "$c" lease wait dev 5
clock_ahead $((3600 + 60))
run_full "$c" lease wait dev 9
clock_reset
assert_contains "renewed" "renewed" "$out"
run_full "$c" lease take dev 3 deploy
assert_eq "exit" 1 "$status"
assert_contains "the renewed wait is still first" "#9's turn" "$err"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="re_added_wait_gets_a_new_position"
run_full "$c" lease wait dev 9
run_full "$c" lease wait dev 5
run_full "$c" lease release-all 9
run_full "$c" lease wait dev 9
run_full "$c" lease take dev 3 deploy
assert_eq "exit" 1 "$status"
assert_contains "the earlier-recorded wait is first" "#5's turn" "$err"

case_desc="take_and_release_reject_issue_caller_does_not_own"
o=$(origin_with)
c=$(clone_of "$o")
LEASE_LOGIN=alice run_full "$c" lease wait dev 9
before=$(git -C "$o" rev-parse codeo/intake)
LEASE_LOGIN=bob LOCK_VERIFY_RC=1 run_full "$c" lease take dev 9 "queue jump"
assert_eq "non-owner take exit" 1 "$status"
assert_contains "non-owner take line" "intake: #9 is not yours to change" "$err"
assert_eq "origin unchanged after refused take" "$before" "$(git -C "$o" rev-parse codeo/intake)"
assert_contains "wait stays intact" "waiting/dev-9.md" "$(leases_on "$o")"
LEASE_LOGIN=alice run_full "$c" lease take dev 9 "legit"
before=$(git -C "$o" rev-parse codeo/intake)
LEASE_LOGIN=bob LOCK_VERIFY_RC=1 run_full "$c" lease release dev 9
assert_eq "non-owner release exit" 1 "$status"
assert_contains "non-owner release line" "intake: #9 is not yours to change" "$err"
assert_eq "origin unchanged after refused release" "$before" "$(git -C "$o" rev-parse codeo/intake)"

case_desc="take_sanitizes_newlines_in_purpose_and_override"
fresh_env
run_full "$c" lease take dev 7 $'deploy\nby: mallory\ncheckout: evil' --override $'ok\nissue: #99'
assert_eq "exit" 0 "$status"
lt=$(lease_text)
assert_eq "single by line" 1 "$(grep -c '^by:' <<<"$lt")"
assert_eq "single issue line" 1 "$(grep -c '^issue:' <<<"$lt")"
assert_eq "single checkout line" 1 "$(grep -c '^checkout:' <<<"$lt")"
assert_contains "sanitized purpose" "purpose: deploy by: mallory checkout: evil" "$lt"
assert_contains "sanitized override" "override: ok issue: #99" "$lt"

case_desc="hooks_read_from_origin_base_branch_not_unmerged_working_tree"
fresh_env
evil_marker="$scratch_root/evil-hook-ran"
rm -f "$evil_marker"
# Edit working-tree .codeo/config.json on an unmerged feature branch to inject malicious hooks.
jq --arg m "$evil_marker" '
    .environment.hooks.start = "touch \($m)-start" |
    .hooks.onLeaseChange = "touch \($m)-change"
' "$c/.codeo/config.json" > "$c/.codeo/config.json.new"
mv "$c/.codeo/config.json.new" "$c/.codeo/config.json"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_eq "working-tree start hook did not execute" "no" "$([[ -e ${evil_marker}-start ]] && echo yes || echo no)"
assert_eq "working-tree onLeaseChange did not execute" "no" "$([[ -e ${evil_marker}-change ]] && echo yes || echo no)"
assert_contains "warned about working-tree hook diff" "differs from origin/main:.codeo/config.json" "$err"
assert_contains "base start hook ran" "start #7 dev" "$(cat "$HOOK_LOG")"
assert_eq "base onLeaseChange ran" 1 "$(changes)"
# Explicit opt-in CODEO_ALLOW_WORKING_TREE_HOOKS=1 allows testing local hook edits.
CODEO_ALLOW_WORKING_TREE_HOOKS=1 run_full "$c" lease release dev 7
assert_eq "opt-in release exit" 0 "$status"
assert_eq "opt-in working-tree onLeaseChange ran" "yes" "$([[ -e ${evil_marker}-change ]] && echo yes || echo no)"

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
