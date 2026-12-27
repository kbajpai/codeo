# Solo Admin-Bypass Merge, Round 2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Close the gaps QC round 1 found in the solo admin bypass (#677): a classic-protection check pinned to an app must be reported by that app (F1, blocking), and the smaller findings F2 to F9.

**Architecture:** The decision stays in `lib/gate-bypass.sh`. Its ruleset and required-check rules get stricter about parameters; `scripts/gate.sh` and `scripts/release.sh` change one line of behaviour each; `docs/gate.md` is corrected to match.

**Tech Stack:** Bash (the library stays Bash 3.2 compatible), `gh` REST and GraphQL, `jq`, `tests/*.test.sh` with `gh` stubs.

**Spec:** `.codeo/677/qc.md` round 1 (findings F1 to F9), on top of `docs/plans/2026-12-26-gate-solo-admin-bypass-677.md`, whose Global Constraints still bind.

## Decision

| Finding | Options | Chosen |
|---|---|---|
| F1 classic check's app pin ignored | read `.checks[]` with `app_id` · drop classic protection and refuse when it has checks | Read `.checks[]`: the first plan already counts classic checks |
| F2 a pull request rule with no review demand counts as a review rule | count only rules that demand a review · leave it and document | Count only demanding rules: the project's own `main-checks` ruleset has such a rule |
| F3 parameters of bypassable rules unchecked | refuse on the two parameters an admin merge would skip · verify them (compare head with base) · list them as limits | Refuse: one rule, no new API call, same fail-closed line as the rest |
| F4 withdrawn approval under `requireApproval` leaves `pending` | change `recheck_moved` · correct the sentence | Correct the sentence: the behaviour predates #677 and the first plan left it alone |
| F7 `github`-mode release | remove the relaxation · keep it, test it (F6), say when it applies | Keep, test and document: release already posts no status in that mode |
| F8 proof wording | "only user with push access" | That wording |
| F9 gate mode read before the gate run | read it again after approval | Read again, as before #677 |

## Global Constraints

- Everything in the first plan's Global Constraints.
- An unknown shape still refuses: a pull request rule without readable parameters, or classic protection without a `checks` array, is "could not read".
- The shapes this repository has live must still pass: a bypassable pull request rule with `allowed_merge_methods` `["merge","squash","rebase"]`, classic protection `{"checks":[],"contexts":[]}`.
- Documentation: only `docs/gate.md` moves. No configuration key, command, man page or wiki page changes.

## Review Focus

- A classic check with `app_id` `null` or `-1`: any app or commit status may satisfy it (Task 1).
- A classic context listed in `contexts` but not in `checks`: still required, any source (Task 1).
- A repository whose only pull request rule demands no review: "no admin bypass", since no review ruleset exists (Task 1).
- A demanding review ruleset that can be bypassed beside a second one that cannot: refused (Task 1).
- A gate mode that changes to `github` while the release waits for approval: no `codeo/gate` status is posted (Task 3).

---

### Task 1: The library's rules (F1, F2, F3, F5)

**Files:**
- Modify: `lib/gate-bypass.sh`, `tests/gate-bypass.test.sh`

**Interfaces:**
- Produces: `gate_bypass_eval` with the same seven arguments and results. Only the rules below change.

**Rules** (the quoted text is what `GATE_BYPASS_REASON` must contain):

1. **Review rule (step 4).** A `pull_request` rule's `parameters` must be an object with a numeric `required_approving_review_count`, else `"could not read"`. The rule demands a review when that count is above 0, or `require_code_owner_review` is `true`, or `require_last_push_approval` is `true`, or `required_reviewers` is a non-empty array. A review ruleset is one with a demanding rule. As before, there is at least one and each has `current_user_can_bypass` `always` or `pull_requests_only`, else `"no admin bypass"`.
2. **Bypassable parameters (step 4).** In a ruleset whose `current_user_can_bypass` is not `never`: a `required_status_checks` rule whose `strict_required_status_checks_policy` is not `false` refuses with `"strict_required_status_checks_policy"`; a `pull_request` rule that has `allowed_merge_methods` without `"squash"` refuses with `"allowed_merge_methods"`. Both come after the rule-type refusal and before the `codeo/gate` one.
3. **Classic protection (step 6).** `.protection.required_status_checks` must hold `contexts` (strings) and `checks` (objects with a string `context` and an `app_id` that is a number or `null`), else `"could not read"`. Required classic entries: every `checks[]` entry, pinned to `app_id` when it is above 0 and unpinned otherwise, plus every `contexts[]` name absent from `checks[]`, unpinned. They are matched like ruleset entries: a pinned one needs a check run of that app, and a commit status does not count.

- [ ] **Step 1: Write the failing tests** in `tests/gate-bypass.test.sh`. Give the default `branch` fixture `"checks":[]`, and the default pull request rule fixture parameters with `required_approving_review_count` 1. New cases:
  - `t_classic_check_pinned_to_app`: classic `checks` `[{"context":"sec","app_id":15368}]` with only a commit status `sec` `success`: refuses `sec`. With a check run `sec` from app 15368: passes, `GATE_BYPASS=1`. With `app_id` `-1` and only the commit status: passes.
  - `t_classic_context_outside_checks`: `contexts` `["legacy/ci"]`, `checks` `[]`, nothing reported: refuses `legacy/ci`.
  - `t_classic_protection_without_checks`: no `checks` key: refuses `could not read`.
  - `t_pull_request_rule_without_review_is_not_a_review_rule`: a never-bypassable ruleset gains a `pull_request` rule with count 0 and both booleans `false`: passes, `GATE_BYPASS=1`.
  - `t_only_reviewless_pull_request_rule`: the only `pull_request` rule has count 0: refuses `no admin bypass`.
  - `t_pull_request_rule_without_parameters`: `parameters` `null`: refuses `could not read`.
  - `t_code_owner_review_alone_is_a_review_rule`: count 0, `require_code_owner_review` `true`, in a never-bypassable ruleset: refuses `no admin bypass`.
  - `t_strict_policy_in_bypassable_ruleset`: refuses `strict_required_status_checks_policy`; the same rule in a never-bypassable ruleset passes.
  - `t_merge_methods_without_squash`: `["merge"]` in the bypassable review ruleset refuses `allowed_merge_methods`; `["merge","squash","rebase"]` passes.
  - `t_second_review_ruleset_cannot_be_bypassed`: two demanding review rulesets, one `never`: refuses `no admin bypass`.
  - `t_second_gate_ruleset_has_bypass_actor`: two rulesets require `codeo/gate`, one with a bypass actor: refuses `codeo/gate`.
  - `t_review_ruleset_exempt`: `current_user_can_bypass` `exempt`: refuses `no admin bypass`.
  - `t_head_moved_while_checks_were_read`: the rollup's `oid` differs from the head: refuses `head moved`.
  - `t_thread_query_errors`: the threads response has `errors`: refuses `could not read`.
- [ ] **Step 2: Run to verify they fail.** `bash tests/run.sh gate-bypass` — the cases for rules 1 to 3 FAIL; the last five already pass (they pin existing behaviour).
- [ ] **Step 3: Implement** the three rules in `lib/gate-bypass.sh`, and update its header comment.
- [ ] **Step 4: Verify.** `bash tests/run.sh gate-bypass gate-solo release-runner` — `all cases passed` for each; `bash tools/shellcheck.sh` — exit 0.
- [ ] **Step 5: Commit** `fix(gate): honour app pins and rule parameters in the solo bypass (#677)`

---

### Task 2: The proof comment's wording (F8)

**Files:**
- Modify: `scripts/gate.sh` (`proof_comment`), `tests/gate-solo.test.sh`

- [ ] **Step 1: Change the assertion** in `t_solo_run_merges_with_admin_and_records_it` to `review rule: bypassed with --admin (solo repository: dev is the only user with push access)`.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh gate-solo` — FAIL on `recorded`.
- [ ] **Step 3: Implement** the wording in `proof_comment`.
- [ ] **Step 4: Verify.** `bash tests/run.sh gate-solo` — `all cases passed`.
- [ ] **Step 5: Commit** `fix(gate): say "only user" in the bypass proof line (#677)`

---

### Task 3: Release reads the gate mode again (F9, F6)

**Files:**
- Modify: `scripts/release.sh`, `tests/release-runner.test.sh`

**Behaviour:** after the engineer approves and the refs are re-checked, `main` reads the effective gate mode again, the same way as before the gate run, and uses that value for `recheck_bypass`, the `codeo/gate` status writes and `merge_release_pr`. The value read before the gate run serves only the first `check_bypass`.

- [ ] **Step 1: Write the failing tests** in `tests/release-runner.test.sh`:
  - `mode_read_again_after_approval`: the stub gate answers `mode=local` to its first `settings` call and `mode=github` to later ones: rc 0, merged, and `gh.log` has no `statuses/` call.
  - `github_mode_does_not_ask_for_the_gate_ruleset`: solo fixtures with no ruleset requiring `codeo/gate`; with `mode=github` rc 0 and merged; with `mode=local` rc 1 and stderr contains `codeo/gate`.
- [ ] **Step 2: Run to verify.** `bash tests/run.sh release-runner` — the first case FAILS (a `statuses/` call is logged); the second passes already and pins the relaxation.
- [ ] **Step 3: Implement** the second read in `scripts/release.sh`.
- [ ] **Step 4: Verify.** `bash tests/run.sh release` — `all cases passed`; `bash tools/shellcheck.sh` — exit 0.
- [ ] **Step 5: Commit** `fix(release): read the gate mode again after approval (#677)`

---

### Task 4: `docs/gate.md` says what the code does (F1 to F4, F7)

**Files:**
- Modify: `docs/gate.md`, section "A solo repository that requires a review"

- [ ] **Step 1: Edit the section.** Present tense, no issue numbers.
  - Row "The review rules can be bypassed": a review ruleset is one whose pull request rule demands a review (an approval count above 0, code-owner review, last-push approval or required reviewers). A rule that only requires a pull request is not one.
  - Row "The bypass skips nothing unchecked": add that a bypassable ruleset is also refused when its status-check rule requires an up-to-date branch, or its pull request rule does not allow squash merges.
  - Row "Required checks passed": a classic-protection check pinned to an app follows the same rule as a ruleset check.
  - Refusal paragraph: the `error` status follows a refusal by these checks. An approval withdrawn during a run under `gate.requireApproval` is refused by the older check and leaves `pending`.
  - Release paragraphs: the shipped gate validates a release only in `local` mode, so the `github` cases apply only with a `CODEO_RELEASE_GATE_CMD` override. The mode is read before the gate run and again after approval.
- [ ] **Step 2: Verify.** `bash scripts/containers.sh --check` — exit 0. `bash tests/run.sh` — its `failed:` line names only `authz.test.sh manpage.test.sh worktree-pool.test.sh`, which fail the same way on `main` at `a624fb84`.
- [ ] **Step 3: Commit** `docs(gate): solo bypass rules as built (#677)`

---

## After QC

Unchanged: the last section of `docs/plans/2026-12-26-gate-solo-admin-bypass-677.md` (the engineer's host merge run at `/codeo:close`).
