#!/usr/bin/env bash
# Exercises the solo admin bypass in `gate.sh` (issue #677): where a merging run checks it, what it refuses and
# the status it leaves, and the --admin merge. Uses scratch repositories and stubs; makes no network call.
#
#   gate-solo.test.sh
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

# solo_setup: a local-mode gate with solo PR 7
solo_setup() {
    case_desc=$1
    gate_setup '{"mode":"local"}'
    gate_pr 7
    gh_solo 7
}
second_pusher() {
    echo '[{"login":"dev","type":"User","permissions":{"push":true}},{"login":"bob","type":"User","permissions":{"push":true}}]' \
        >"$GH_STATE/bypass-collaborators"
}
states() { gh_statuses | awk '{print $2}' | uniq | tr '\n' ' '; }
last_status() { gh_statuses | tail -n 1 | cut -d' ' -f2-; }
merges() { gh_calls | grep '^pr merge' || true; }
suite_log() { cat "$GATE_LOG"; }

t_solo_run_merges_with_admin_and_records_it() {
    solo_setup "solo merge"
    gate_run run 7
    assert_eq "rc ($err)" 0 "$rc"
    assert_contains "admin" "--admin" "$(merges)"
    assert_contains "recorded" "review rule: bypassed with --admin (solo repository: dev is the only account with push access)" "$(gh_comments 7)"
    assert_eq "states" "pending success " "$(states)"
}

t_approved_merge_has_no_admin() {
    solo_setup "approved"
    gh_pr_edit 7 '.reviewDecision="APPROVED"'
    gate_run run 7
    assert_eq "rc ($err)" 0 "$rc"
    assert_lacks "no admin" "--admin" "$(merges)"
    assert_lacks "not recorded" "review rule" "$(gh_comments 7)"
}

t_blocked_run_refused_before_suites() {
    solo_setup "blocked"
    second_pusher
    gate_run run 7
    assert_eq "rc" 2 "$rc"
    assert_contains "why" "refused: PR #7 needs a review the gate cannot bypass:" "$err"
    assert_contains "not solo" "not solo" "$err"
    assert_eq "no statuses" "" "$(gh_statuses)"
    assert_eq "no writes" "" "$(gh_writes)"
    assert_eq "no suite" "" "$(suite_log)"
}

t_next_skips_blocked_and_runs_the_next() {
    solo_setup "next"
    second_pusher
    gate_pr 8
    gh_pr_edit 7 '.labels=[{name:"ready-to-merge"}]'
    gh_pr_edit 8 '.reviewDecision="APPROVED" | .labels=[{name:"ready-to-merge"}]'
    gh_queue 7:2026-01-01T00:00:00Z 8:2026-01-02T00:00:00Z
    gate_run next
    assert_eq "rc ($err)" 0 "$rc"
    assert_contains "skip" "skipping PR #7:" "$err"
    assert_contains "merged 8" "pr merge 8 " "$(merges)"
    assert_lacks "not 7" "pr merge 7 " "$(merges)"
    assert_eq "7 keeps its label" 7 "$(jq -r '.[].number' "$GH_STATE/list.json")"
    assert_lacks "7 untouched" " 7 " "$(gh_writes)"
}

t_no_merge_and_dry_run_validate_unapproved() {
    solo_setup "no merge"
    second_pusher
    gate_run run 7 --no-merge
    assert_eq "no-merge rc ($err)" 0 "$rc"
    gate_run run 7 --dry-run
    assert_eq "dry-run rc ($err)" 0 "$rc"
    assert_lacks "no check" "/collaborators?" "$(gh_calls)"
}

t_queue_accepts_blocked_pr() {
    solo_setup "queue"
    second_pusher
    gate_run queue 7
    assert_eq "rc ($err)" 0 "$rc"
    assert_lacks "no check" "/collaborators?" "$(gh_calls)"
}

t_no_review_decision_makes_no_new_call() {
    solo_setup "no required review"
    gh_pr_edit 7 '.reviewDecision=""'
    gate_run run 7
    assert_eq "rc ($err)" 0 "$rc"
    assert_lacks "no bypass read" "reviewDecision,headRefOid,baseRefName" "$(gh_calls)"
    assert_lacks "no admin" "--admin" "$(merges)"
}

t_thread_opened_during_suites_stops_merge() {
    case_desc="thread during suites"
    gate_setup '{"mode":"local"}'
    gate_pr 7 "tests/run.sh=$(printf 'sed -i s/true}]/false}]/ "%s/bypass-threads"' "$GH_STATE")"
    gh_solo 7
    gate_run run 7
    assert_eq "rc ($err)" 2 "$rc"
    assert_contains "why" "unresolved review thread" "$err"
    assert_contains "last status" "error not merged: PR #7 has an unresolved review thread" "$(last_status)"
    assert_eq "states" "pending error " "$(states)"
    assert_eq "no merge" "" "$(merges)"
    assert_eq "no comment" "" "$(gh_comments 7)"
}

t_trusted_base_config_with_team_stops_after_pending() {
    solo_setup "team on base"
    jq '.team={}' "$work/.codeo/config.json" >"$scratch/cfg.tmp"
    cp "$scratch/cfg.tmp" "$work/.codeo/config.json"
    git -C "$work" commit -qam team
    git -C "$work" push -q origin main 2>/dev/null
    gate_config '{"mode":"local"}'
    gate_run run 7
    assert_eq "rc ($err)" 2 "$rc"
    assert_contains "why" "team is configured" "$err"
    assert_eq "states" "pending error " "$(states)"
    assert_eq "no suite" "" "$(suite_log)"
    assert_eq "no merge" "" "$(merges)"
}

t_condition_lost_on_merge_retry() {
    solo_setup "lost on retry"
    echo 'the base branch policy prohibits the merge' >"$GH_STATE/merge-fail-once"
    printf '#!/usr/bin/env bash\nsed -i "s/true}]/false}]/" "%s/bypass-threads"\n' "$GH_STATE" >"$stubs/sleep"
    gate_run run 7
    assert_eq "rc ($err)" 2 "$rc"
    assert_eq "one merge call" 1 "$(gh_calls | grep -c '^pr merge')"
    assert_eq "states" "pending success error " "$(states)"
    assert_eq "no comment" "" "$(gh_comments 7)"
}

# stale_next <jq filter for the base config> [ruleset]: PR 7 (review required) and PR 8 (approved) are queued;
# then the base branch alone gets the filtered config (and, with "ruleset", a ruleset requiring one approval),
# the invoking checkout keeping the old one; runs next
stale_next() {
    local filter=$1 sha7
    gate_pr 8
    gh_pr_edit 7 '.labels=[{name:"ready-to-merge"}]'
    gh_pr_edit 8 '.reviewDecision="APPROVED" | .labels=[{name:"ready-to-merge"}]'
    gh_queue 7:2026-01-01T00:00:00Z 8:2026-01-02T00:00:00Z
    sha7=$(jq -r .headRefOid "$GH_STATE/pr-7.json")
    jq "$filter" "$work/.codeo/config.json" >"$scratch/cfg.tmp"
    cp "$scratch/cfg.tmp" "$work/.codeo/config.json"
    if [[ ${2:-} == ruleset ]]; then
        mkdir -p "$work/.github/rulesets"
        echo '{"rules":[{"type":"pull_request","parameters":{"required_approving_review_count":1}}]}' \
            >"$work/.github/rulesets/default-branch.json"
    fi
    git -C "$work" add -A
    git -C "$work" commit -qm base-change
    git -C "$work" push -q origin main 2>/dev/null
    gate_config '{"mode":"local"}'
    rm -rf "$work/.github"
    gate_run next
    assert_eq "rc ($err)" 0 "$rc"
    assert_contains "skip" "skipping PR #7:" "$err"
    assert_lacks "no status on 7" "$sha7" "$(gh_statuses)"
    assert_lacks "7 untouched" " 7 " "$(gh_writes)"
    assert_contains "merged 8" "pr merge 8 " "$(merges)"
    assert_lacks "not 7" "pr merge 7 " "$(merges)"
}

t_next_skips_on_a_team_only_the_base_has() {
    solo_setup "stale checkout: team"
    stale_next '.team={}'
    assert_contains "why" "team is configured" "$err"
}

t_next_skips_on_require_approval_only_the_base_has() {
    solo_setup "stale checkout: requireApproval"
    stale_next '.gate.requireApproval=true | .gate.allowHostRunner=true'
    assert_contains "why" "gate.requireApproval is active" "$err"
}

t_next_skips_on_a_ruleset_only_the_base_has() {
    solo_setup "stale checkout: ruleset"
    stale_next '.gate.allowHostRunner=true' ruleset
    assert_contains "why" "gate.requireApproval is active" "$err"
}

t_next_skips_when_the_base_config_is_unreadable() {
    solo_setup "base config unreadable"
    gh_pr_edit 7 '.labels=[{name:"ready-to-merge"}]'
    gh_queue 7:2026-01-01T00:00:00Z
    git -C "$work" rm -q --cached .codeo/config.json
    git -C "$work" commit -qm no-config
    git -C "$work" push -q origin main 2>/dev/null
    gate_run next
    assert_eq "rc ($err)" 0 "$rc"
    assert_contains "why" "skipping PR #7:" "$err"
    assert_contains "which" ".codeo/config.json" "$err"
    assert_eq "no statuses" "" "$(gh_statuses)"
}

t_failed_error_write_is_retried_at_exit() {
    case_desc="error write fails"
    gate_setup '{"mode":"local"}'
    gate_pr 7 "tests/run.sh=$(printf 'sed -i s/true}]/false}]/ "%s/bypass-threads"' "$GH_STATE")"
    gh_solo 7
    : >"$GH_STATE/status-fail-error"
    gate_run run 7
    assert_eq "rc ($err)" 2 "$rc"
    assert_eq "error writes" 2 "$(gh_statuses | grep -c ' error not merged: PR #7 has an unresolved review thread')"
}

cases=(
    t_solo_run_merges_with_admin_and_records_it t_approved_merge_has_no_admin t_blocked_run_refused_before_suites
    t_next_skips_blocked_and_runs_the_next t_no_merge_and_dry_run_validate_unapproved t_queue_accepts_blocked_pr
    t_no_review_decision_makes_no_new_call t_thread_opened_during_suites_stops_merge
    t_trusted_base_config_with_team_stops_after_pending t_condition_lost_on_merge_retry
    t_next_skips_on_a_team_only_the_base_has t_next_skips_on_require_approval_only_the_base_has
    t_next_skips_on_a_ruleset_only_the_base_has t_next_skips_when_the_base_config_is_unreadable
    t_failed_error_write_is_retried_at_exit
)
for c in "${cases[@]}"; do "$c"; done

if ((failures > 0)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
