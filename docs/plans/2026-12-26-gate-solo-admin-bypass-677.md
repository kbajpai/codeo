# Solo Admin-Bypass Merge Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `codeo gate` and `codeo release` can merge on a solo repository whose base branch requires a review, using the admin bypass only when every condition holds, and refusing early otherwise (#677).

**Architecture:** A new `lib/gate-bypass.sh` holds one fail-closed decision function that reads GitHub live. `scripts/gate.sh` calls it at three points of a merging run and adds `--admin` to its merge; `scripts/release.sh` calls it twice (GitHub applies the bypass to its REST merge by itself, so the guard is the only thing that limits it there).

**Tech Stack:** Bash (the library stays Bash 3.2 compatible, as `release.sh` is), `gh` REST and GraphQL, `jq`, the repository's `tests/*.test.sh` with `gh` stubs.

**Spec:** https://github.com/kbajpai/codeo/issues/677 and the answers to Q1-Q4 in `.codeo/677/plan.md`.

## Decision

| Option | Trade-off | Verdict |
|---|---|---|
| Turn the review rule off | No code; the rule protects nothing | Rejected |
| Always pass `--admin` | Small; bypasses threads and checks on any repository | Rejected |
| Guarded solo bypass, shared by gate and release | More GitHub reads; refuses whenever a read fails | Chosen |

```mermaid
flowchart TD
  A[merging run] --> B{reviewDecision}
  B -- APPROVED or none --> M[merge as today]
  B -- CHANGES_REQUESTED or unreadable --> R[refuse, exit 2]
  B -- REVIEW_REQUIRED --> C{solo, no team, requireApproval off,<br/>admin bypass, codeo/gate not bypassable,<br/>no open thread, required checks green}
  C -- no --> R
  C -- yes --> S[merge with admin bypass, record it]
```

## Global Constraints

- Solo means the paginated `GET repos/{o}/{r}/collaborators` lists exactly one entry with `permissions.push == true` and `type == "User"`.
- Anything unreadable (an API error, a 403, a missing field) counts as the condition not holding.
- Never bypass when `team` is configured (`has("team") and .team != null`, as `scripts/authz.sh` reads it) or `gate.requireApproval` is active.
- `codeo/gate` stays required: the bypass never covers it.
- `--no-merge`, `--dry-run`, `--prepare-only` and `codeo gate queue` run none of the new checks.
- A refusal is exit 2 in `gate.sh`, keeps the queue label and posts no comment. Before the first status write it writes no status; after it, it writes `codeo/gate` `error` and never leaves `pending` or `success`.
- A repository with no required review (`reviewDecision` empty) behaves exactly as before and makes no new API call.
- No test calls the network. No `scripts/doctor.sh` or `docs/troubleshooting.md` change (#676 owns them); no live ruleset change.
- No man page or wiki page changes: no command or option is added.

## Review Focus

- A required check that has never reported on the head: refused, not treated as passed (Task 1).
- A second page of collaborators, rules, threads or checks holding the disqualifying entry: seen (Task 1).
- A ruleset read without `bypass_actors` (token lacks admin): refused (Task 1).
- A review thread opened while suites run: nothing merged, status `error` (Task 2).
- A release run on a solo repository that fails the guard: stops before the 20-minute gate run (Task 3).

---

### Task 1: The decision library

**Files:**
- Create: `lib/gate-bypass.sh`, `tests/gate-bypass.test.sh`
- Modify: `.github/CODEOWNERS`, `tools/rulesets.sh` (`required_paths`), `tests/rulesets.test.sh` (its copy of that list): add `/lib/gate-bypass.sh` beside `/lib/gate-user.sh`

**Interfaces:**
- Produces: `gate_bypass_eval <owner/repo> <base> <pr> <head_sha> <cfg_file> <require_approval:true|false> <require_gate:true|false>`. Returns 0 when the merge may proceed, setting `GATE_BYPASS=0` (no bypass needed) or `GATE_BYPASS=1` with `GATE_BYPASS_USER=<login>`. Returns 1 with `GATE_BYPASS_REASON` set to one line. It never exits and never writes to GitHub. `GATE_BYPASS=0` on every failure.

**Rules, in order** (first failure wins; the quoted text is what the reason must contain):

1. `gh pr view <pr> --repo <r> --json reviewDecision,headRefOid`. Unreadable: `"could not read"`. `""` or `APPROVED`: return 0, `GATE_BYPASS=0`, no further call. `CHANGES_REQUESTED` or any other value but `REVIEW_REQUIRED`: the value itself. `headRefOid` differing from `<head_sha>`: `"head moved"`.
2. `<cfg_file>` unreadable, or `team` present: `"team"`. `<require_approval>` true: `"requireApproval"`.
3. Collaborators (`--paginate`, `per_page=100`): not exactly one push-capable `User`: `"not solo"`.
4. `GET repos/{r}/rules/branches/{base}` (paginated; `{base}` URL-encoded), then `GET repos/{r}/rulesets/{ruleset_id}` for each distinct id. Every ruleset needs `rules`, `bypass_actors` and a non-null `current_user_can_bypass`, else `"could not read"`.
   - A review ruleset is one with a `pull_request` rule. There is at least one, and each has `current_user_can_bypass` `always` or `pull_requests_only`: else `"no admin bypass"`.
   - A ruleset the user can bypass holds only `pull_request`, `required_status_checks`, `non_fast_forward`, `deletion` rules: else the rule type (the admin merge would skip it unchecked).
   - With `<require_gate>` true, at least one ruleset requires context `codeo/gate`; every ruleset requiring it has `bypass_actors == []` and `current_user_can_bypass == "never"`: else `"codeo/gate"`.
5. Review threads (GraphQL, `--paginate`, `reviewThreads(first:100, after:$endCursor){pageInfo{hasNextPage endCursor} nodes{isResolved}}`): any unresolved: `"unresolved review thread"`.
6. Required contexts = those of every `required_status_checks` rule from step 4 (keeping `integration_id`), plus `.protection.required_status_checks.contexts` from `GET repos/{r}/branches/{base}` (classic protection), minus `codeo/gate`. Each must have at least one result on `<head_sha>`, all `success`: check-runs (`commits/{sha}/check-runs`, paginated; `conclusion`; only the pinned `app.id` when `integration_id` is set) and commit statuses (`commits/{sha}/status`, paginated; `state`). Else the context name.
7. GraphQL `statusCheckRollup.contexts(first:100, after:$endCursor)` of the PR's last commit, paginated, with `isRequired(pullRequestNumber:$pr)` on `CheckRun{name conclusion}` and `StatusContext{context state}`: a required entry other than `codeo/gate` that is not `SUCCESS`: its name.

- [ ] **Step 1: Write the failing test** `tests/gate-bypass.test.sh`: source the library with a `gh` stub in a temp `PATH` that serves JSON fixtures by endpoint and logs calls; the default fixtures describe a passing solo repository. One case each, asserting return code, `GATE_BYPASS`, and the quoted reason text:
  `t_approved_needs_no_bypass_and_no_further_call`, `t_no_review_rule_needs_no_bypass`, `t_solo_passes_with_user`, `t_changes_requested`, `t_review_decision_unreadable`, `t_head_moved`, `t_team_configured` (`{"team":{}}` refused, `{"team":null}` passes), `t_require_approval`, `t_second_pusher_on_page_two`, `t_collaborators_403`, `t_bot_pusher_is_not_counted`, `t_no_review_ruleset`, `t_cannot_bypass_review_ruleset`, `t_ruleset_without_bypass_actors`, `t_unknown_rule_type_in_bypassed_ruleset` (`required_signatures`), `t_gate_ruleset_has_bypass_actor`, `t_no_gate_ruleset` (passes with `<require_gate>` false), `t_unresolved_thread_on_page_two`, `t_required_check_never_reported`, `t_required_check_pending`, `t_required_check_failing`, `t_required_check_from_wrong_app`, `t_classic_protection_check_missing`, `t_is_required_entry_not_success`, `t_codeo_gate_itself_ignored`.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh gate-bypass` — FAIL (`lib/gate-bypass.sh` missing).
- [ ] **Step 3: Implement** `lib/gate-bypass.sh` and the three owner-list edits.
- [ ] **Step 4: Verify.** `bash tests/run.sh gate-bypass rulesets` — `all cases passed`; `bash tools/shellcheck.sh` — exit 0.
- [ ] **Step 5: Commit** `feat(gate): fail-closed solo admin-bypass check (#677)`

---

### Task 2: `gate.sh` uses it

**Files:**
- Modify: `scripts/gate.sh` (source the library; `gate_reload_trusted_settings`, `queued_pr`, `run_pr`, `recheck_moved` callers, `merge_pr`, `proof_comment`, header comment)
- Modify: `tests/fixtures/gate-lib.sh` (stub the new endpoints and queries from files under `$GH_STATE`; a helper `gh_solo <n>` that sets `reviewDecision="REVIEW_REQUIRED"` and passing fixtures)
- Create: `tests/gate-solo.test.sh`

**Interfaces:**
- Consumes: `gate_bypass_eval` (Task 1). `gate.sh` passes `require_gate=true`.
- Produces: `pr_bypass_check <pr>` (calls the library with `$gate_cfg_file` and `$g_require_approval`; on failure prints `codeo gate: refused: PR #<n> needs a review the gate cannot bypass: <reason>` and returns 1).

**Where it is called** (never from `pr_trust`, so `queue` stays untouched):

| Point | Where | On failure |
|---|---|---|
| 1 | `run_pr` after `pr_trust` unless mode is `dry-run`/`no-merge`; `queued_pr`'s subshell after `pr_trust` | `exit 2`, no status, no comment |
| 2 | `gate_reload_trusted_settings`, merging mode, after `gate_settings_load` and **before** its `pr_trust` (so a newly active `requireApproval` is caught here) | status `error`, clear `gate_status_sha`, `exit 2` |
| 3 | `run_pr` after the recheck, before the `success` write; and in `merge_pr`'s retry after `recheck_moved` | the same |

Set `gate_run_mode=$mode` before `pr_trust` in `run_pr`. The status description is `not merged: <reason>`. `merge_pr` adds `--admin` only when `GATE_BYPASS=1`. The merged proof comment then has the line `- review rule: bypassed with --admin (solo repository: <login> is the only account with push access)`.

- [ ] **Step 1: Write the failing test** `tests/gate-solo.test.sh` (same header and fixtures as `tests/gate-user.test.sh`):
  - `t_solo_run_merges_with_admin_and_records_it`: rc 0; the `pr merge` call has `--admin`; the comment contains `review rule: bypassed`.
  - `t_approved_merge_has_no_admin`: rc 0; no `--admin`.
  - `t_blocked_run_refused_before_suites` (second pusher): rc 2; no statuses, no writes, no suite log; stderr names `not solo`.
  - `t_next_skips_blocked_and_runs_the_next` : PR 7 blocked, PR 8 approved: `skipping PR #7:`; PR 8 merged; PR 7 keeps its label.
  - `t_no_merge_and_dry_run_validate_unapproved` (second pusher): both rc 0.
  - `t_queue_accepts_blocked_pr`: rc 0.
  - `t_thread_opened_during_suites_stops_merge` (the PR's test script adds the thread fixture): rc 2; last status `error`; no `pr merge`; no comment.
  - `t_trusted_base_config_with_team_stops_after_pending` (checkout config without `team`, base branch with it): rc 2; statuses end `error`; no suite ran.
  - `t_condition_lost_on_merge_retry` (`merge-fail-once` = `base branch policy prohibits`, thread added by the sleep stub): rc 2; one `pr merge` call; status `error`.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh gate-solo` — FAIL.
- [ ] **Step 3: Implement** the stub additions and the `gate.sh` changes.
- [ ] **Step 4: Verify.** `bash tests/run.sh gate` — `all cases passed` (existing gate tests unchanged); `bash tools/shellcheck.sh` — exit 0.
- [ ] **Step 5: Commit** `fix(gate): merge on a solo repository that requires a review (#677)`

---

### Task 3: `release.sh` uses it

**Files:**
- Modify: `scripts/release.sh`, `tests/release-runner.test.sh`

**Interfaces:**
- Consumes: `gate_bypass_eval`. `require_gate` is true when the effective gate mode is `local`, else false (in `github` mode `codeo-gate` is disabled, and the other required checks still apply).
- `cfg_file` is `origin/<base>:.codeo/config.json` written under `$rel_tmp`. `require_approval` follows `gate_settings_load`'s rule on the base branch's files: `gate.requireApproval` if set, else true when `.github/rulesets/default-branch.json` requires >= 1 approval with no `bypass_actors`.

**Behaviour:** only when neither `--dry-run` nor `--prepare-only`. First call after step 4 and before the step 5 gate run. Second call after approval and the ref re-check, before the `codeo/gate` `success` write. Either failure is `die "PR #<n> needs a review the release cannot bypass: <reason>"` (exit 1; nothing written). The summary shows `Review:   required; will be bypassed (solo repository: <login>)` when `GATE_BYPASS=1`.

- [ ] **Step 1: Write the failing tests** in `tests/release-runner.test.sh`; extend its `gh` stub to serve `pr view` and the endpoints of Task 1, with `reviewDecision` empty by default so existing cases are unchanged:
  - `solo_bypass_merges_and_summary_records_it`: rc 0; summary contains `will be bypassed`; `PUT .../pulls/777/merge` in `gh.log`.
  - `blocked_refused_before_gate` (second pusher): rc 1; `gate.log` has no `run 777`; no `statuses/`, no `/merge`.
  - `blocked_after_approval` (the stub gate adds an unresolved thread): rc 1; no `statuses/`, no `/merge`.
  - `prepare_only_skips_guard` (second pusher): rc 0.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh release-runner` — FAIL.
- [ ] **Step 3: Implement** in `release.sh`.
- [ ] **Step 4: Verify.** `bash tests/run.sh release` — `all cases passed`; `bash tools/shellcheck.sh` — exit 0.
- [ ] **Step 5: Commit** `fix(release): guard the solo review bypass (#677)`

---

### Task 4: Documentation

**Files:**
- Modify: `docs/gate.md`, `docs/configuration.md`
- Create: `changelog.d/677.md`

- [ ] **Step 1: `docs/gate.md`** — add `### A solo repository that requires a review` after "Several people on one repository" (and to Contents): the conditions above, the flowchart from this plan's Decision section, the three check points, what a refusal leaves behind, that `--no-merge`/`--dry-run` skip it, and that `codeo release` applies the same guard. State two limits: an already `APPROVED` release PR is merged by REST without these checks, as before; and the gate that runs is the installed codeo. Update the `merge` node of the "What it is and why" diagram (`gh pr merge --squash`, with `--admin` for the solo bypass), the refused-pull-request paragraph under Exit codes, and the `error` row of the status table.
- [ ] **Step 2: `docs/configuration.md`** — in the `gate.requireApproval` row add that when it is active the solo review bypass is never used; link the new section.
- [ ] **Step 3: `changelog.d/677.md`** — `Config schema: 1 (unchanged)` header line, a blank line, one bullet describing the fix and the release guard (#677).
- [ ] **Step 4: Verify.** `bash tests/run.sh` — `all cases passed`; `bash scripts/containers.sh --check` — exit 0; `bash tests/mac-check.sh` runs under the gate's `mac` suite.
- [ ] **Step 5: Commit** `docs(gate): solo review bypass (#677)`

---

## After QC: live proof, at `/codeo:close` (not an implement task)

Once QC passes and the pull request is open, the engineer merges it with this branch's gate, from the repository checkout on the gatekeeper host (the installed 1.12.0 cannot). `<PR#>` is the pull request's number:

```
git fetch origin fix/677-gate-cannot-merge-solo-repository
git worktree add --detach ../codeo-677-gate FETCH_HEAD
bash ../codeo-677-gate/scripts/gate.sh run <PR#>
git worktree remove ../codeo-677-gate
```

Runs on: the engineer's host. Expected: `codeo gate: merged PR #<PR#>`, and a proof comment with the `review rule: bypassed` line. This is the live proof of the first acceptance criterion.
