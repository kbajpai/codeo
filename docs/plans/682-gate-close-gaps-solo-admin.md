# Issue #682 — Close the gaps in the solo admin-bypass check

## Problem

QC of #677 (`.codeo/done/677/qc.md`, findings F10–F14) identified four concrete gaps in the solo admin-bypass guard (`lib/gate-bypass.sh`, `scripts/gate.sh`, `scripts/release.sh`, `docs/gate.md`):

1. **Base and head not re-read after the bypass check (F10, F14):**
   - `scripts/gate.sh` (`run_pr` and `merge_pr`'s retry loop) and `scripts/release.sh` (post-approval merge and `merge_release_pr`'s retry loop) re-read `origin/<base>` and the PR head *before* running the bypass check, not *after*. Because the bypass check performs multiple GitHub API calls (~3–4s), a commit landing on `origin/<base>` during that window is merged over unvalidated.
   - A PR head that moves between `recheck_moved` and the bypass check (or while the bypass check reads checks) returns a review refusal (exit 2 + `codeo/gate` `error`) in `gate.sh` instead of exit 3 + `codeo/gate` `pending` + re-validation comment, and exit 1 + `error` in `release.sh` instead of exit 3.
2. **Required checks judge all historical runs instead of newest per `(name, app)`, and reject `skipped`/`neutral` (F11):**
   - Step 6 (`repos/$repo/commits/$head/check-runs`) and Step 7 (GraphQL `statusCheckRollup.contexts`) require every check run matching a required name to have `conclusion == "success"` / `"SUCCESS"`. Because GitHub returns one entry per check suite, an older `cancelled`/`failure` run beside a newer `success` run refuses, and `skipped` / `neutral` conclusions also refuse.
3. **Classic branch protection with `enforce_admins: true` and required reviews is not detected (F12):**
   - `lib/gate-bypass.sh` inspects only `.protection.required_status_checks` from `GET repos/$repo/branches/$enc_base` and ignores `.protection.enabled` and `GET repos/$repo/branches/$enc_base/protection` (`enforce_admins.enabled` + `required_pull_request_reviews`). When classic protection enforces admins and requires a review alongside a bypassable ruleset, the guard passes, all suites run, and the merge is only refused at the end.
4. **Unreadable/failed GitHub API reads are treated as review refusals (F13):**
   - `gate_bypass_eval` returns `1` for both genuine policy refusals and failed/unreadable GitHub API calls. On an `APPROVED` PR, a transient `gh pr view` failure gives exit 2 and `needs a review the gate cannot bypass`, and in `queued_pr` (`codeo gate next`) causes the PR to be skipped so `next` can exit 0 or pick a newer PR out of order.

## Design

### 1. Distinct return codes in `lib/gate-bypass.sh`

`gate_bypass_eval` keeps `GATE_BYPASS`, `GATE_BYPASS_USER`, and `GATE_BYPASS_REASON`, and returns four distinct status codes (Bash 3.2 + BSD portable):

- `0`: Merge may proceed (`GATE_BYPASS=0` when no bypass is needed, or `GATE_BYPASS=1` with `GATE_BYPASS_USER=<login>`).
- `1`: Genuine refusal — a review, policy, thread, classic-protection, or required-check condition does not hold.
- `3`: PR head moved — `headRefOid` in Step 1 or `commit.oid` in Step 7 differs from `<head_sha>` (checked before `case $decision` in Step 1 so a moved head always returns `3`).
- `4`: Infrastructure failure — any GitHub API call failed, returned an unexpected/empty/malformed JSON shape, had truncated pagination (`hasNextPage != false`), or returned GraphQL `errors`. (Local config file `$cfg` unreadable or containing `team` stays a refusal `1`, preserving existing local-config semantics.)

```mermaid
flowchart TD
  E["gate_bypass_eval"] --> S1["1. gh pr view (decision, headRefOid, baseRefName)"]
  S1 -- "API/shape fail" --> R4["return 4 (infra)"]
  S1 -- "head != head_sha" --> R3["return 3 (moved)"]
  S1 -- "base != base" --> R1["return 1 (refusal)"]
  S1 -- "empty or APPROVED" --> R0["return 0 (GATE_BYPASS=0)"]
  S1 -- "other decision" --> R1
  S1 -- "REVIEW_REQUIRED" --> S2["2. local config (no team, requireApproval=false)"]
  S2 -- "fail" --> R1
  S2 --> S3["3. collaborators (solo User pusher)"]
  S3 -- "API/shape fail" --> R4
  S3 -- "!= 1 user" --> R1
  S3 --> S4["4. rulesets on base"]
  S4 -- "API/shape fail" --> R4
  S4 -- "policy fail" --> R1
  S4 --> S5["5. branch + classic protection (if enabled: /protection enforce_admins + required_pull_request_reviews)"]
  S5 -- "API/shape fail" --> R4
  S5 -- "enforce_admins + review" --> R1
  S5 --> S6["6. reviewThreads (GraphQL)"]
  S6 -- "API/errors/shape fail" --> R4
  S6 -- "unresolved" --> R1
  S6 --> S7["7. check-runs (newest by id per name+app) + statuses"]
  S7 -- "API/shape fail" --> R4
  S7 -- "missing or not success/skipped/neutral" --> R1
  S7 --> S8["8. statusCheckRollup (GraphQL, newest by databaseId per name+app)"]
  S8 -- "API/errors/shape fail" --> R4
  S8 -- "oid != head_sha" --> R3
  S8 -- "required not passing" --> R1
  S8 --> OK["return 0 (GATE_BYPASS=1)"]
```

### 2. Re-read base and head AFTER the bypass check (`scripts/gate.sh` & `scripts/release.sh`)

- **`scripts/gate.sh`:**
  - `pr_bypass_check <pr>` propagates `gate_bypass_eval`'s return code: `0` (ok), `1` (refusal, prints `refused: PR #<n> needs a review the gate cannot bypass: ...`), `3` (`EX_MOVED`, prints moved line), `4` (`EX_INFRA`, prints `could not check review bypass for PR #<n>: ...`).
  - `queued_pr`: only skips on `rc == 1` (maps to `EX_USAGE`). `rc == 3` (`EX_MOVED`) and `rc == 4` (`EX_INFRA`) abort `queued_pr` and propagate exit `3`/`4` from `next`, keeping `ready-to-merge` on the PR and never skipping an approved PR on a transient API error.
  - `run_pr` Check #1 (before `pending` status): `1` -> exit 2 (no status, label kept); `3` -> `gate_report_moved` + exit 3; `4` -> exit 4 (no status, label kept).
  - `gate_reload_trusted_settings` Check #2 (after `pending` status, before `trial_merge`): `1` -> `pr_bypass_stop` (`error` + exit 2); `3` -> `gate_report_moved` (`pending` + exit 3); `4` -> exit 4 (`gate_cleanup` posts `error`, label kept).
  - `run_pr` Check #3 (after `run_gates` and initial `recheck_moved`, before `gate_status success`): when `PR_REVIEW_DECISION` is non-empty, run `pr_bypass_check "$pr"` (handling `1` -> `pr_bypass_stop`, `3` -> `gate_report_moved` + exit 3, `4` -> exit 4), and **immediately after `pr_bypass_check` succeeds, call `recheck_moved` again** before posting `success` and calling `merge_pr`.
  - `merge_pr` retry loop: after `recheck_moved` and `pr_bypass_check` (handling `1` -> `pr_bypass_stop`, `3` -> return `EX_MOVED`, `4` -> return `EX_INFRA`), **call `recheck_moved` again** before retrying `gh pr merge`.
- **`scripts/release.sh`:**
  - Add `recheck_release_refs <root> <base> <branch> <base_sha> <pr_head> <when> <tag>` to re-fetch `origin/<base>` and `origin/<branch>` and `die_moved` (exit 3) if either moved.
  - Pre-gate check: handle `check_bypass` exit `3` (`die_moved`) and `4` (`die "could not check the review bypass for PR #$pr_num: ..."`).
  - Post-approval merge (Step 6) and `merge_release_pr` retry loop: handle `recheck_bypass` exit `3` (`die_moved`, resetting `codeo/gate` to `pending` on retry in `local` mode when `success` was already posted) and `4` (infrastructure error message, not a review refusal), and **call `recheck_release_refs` again immediately after `recheck_bypass` succeeds** before posting `success` / retrying the merge.

### 3. Newest check run per `(name, app)` and passing rule for `skipped` / `neutral`

- **Rule (documented in `docs/gate.md` and enforced identically in Steps 7 and 8 of `lib/gate-bypass.sh`):**
  - Check runs are deduplicated to the **newest run per `(name, app)`** (`max_by(.id)` in REST `check-runs`, `max_by(.databaseId)` per `[.name, (.checkSuite.app.databaseId // null)]` in GraphQL `statusCheckRollup`).
  - A check run passes when its conclusion is `success`, `skipped`, or `neutral` (GraphQL: `SUCCESS`, `SKIPPED`, `NEUTRAL`), matching GitHub's required status check semantics. Any other conclusion (`failure`, `cancelled`, `timed_out`, `action_required`, `stale`, `startup_failure`, or `null`/pending) refuses.
  - Commit statuses (`commits/$head/status` and GraphQL `StatusContext`) pass only when `state` is `success` / `SUCCESS`.
  - Pinned required checks (`app != null`) inspect only check runs from that app; unpinned required checks (`app == null`) inspect all newest check runs per app of that name plus any commit status of that context (requiring at least one result and all matching newest results to pass).
  - Pagination order does not matter because all pages are slurped before grouping and selecting `max_by`.

### 4. Classic branch protection with `enforce_admins: true`

- In `lib/gate-bypass.sh` (right after Step 4 rulesets):
  - Read `GET repos/$repo/branches/$enc_base`, validate `(.protection.enabled | type) == "boolean"` alongside `.protection.required_status_checks`, and extract the classic required status checks for Step 7.
  - When `.protection.enabled == true`, read `GET repos/$repo/branches/$enc_base/protection`.
    - If unreadable or malformed (missing `.enforce_admins.enabled` boolean or invalid `.required_pull_request_reviews` shape), return `4` (infra).
    - If `.enforce_admins.enabled == true` and `.required_pull_request_reviews` is an object demanding a review (`required_approving_review_count > 0`, `require_code_owner_reviews == true`, or `require_last_push_approval == true`), return `1` (refusal): `"classic branch protection on $base requires a review and enforces administrators"`.
  - Because `gate.sh` and `release.sh` run the bypass check before any suite runs (Check #1 in `gate.sh`, pre-gate check in `release.sh`), classic protection with `enforce_admins: true` and a required review refuses before any suite runs.

### 5. Documentation & Changelog

- Update `docs/gate.md`:
  - Solo admin bypass table: state classic protection with `enforce_admins` + required review refusal; state newest-run-per-(name, app) check evaluation and that `success`, `skipped`, and `neutral` pass for check runs (`success` only for commit statuses); clarify that unreadable GitHub responses fail as infrastructure (exit 4, queue label kept, `next` stops instead of skipping), and moved heads during the bypass check exit 3 with `pending`.
  - Re-check timing: note that `origin/<base>` and the PR head are re-read after the bypass check in both `codeo gate` and `codeo release`.
  - Update the classic branch protection bullet under Limits to accurately describe `enforce_admins`.
- Add `changelog.d/682.md`.

### 6. Verification & Tests

- `tests/gate-bypass.test.sh`:
  - Update fixtures with check-run `id`, GraphQL `databaseId` + `checkSuite.app.databaseId`, and `protection.enabled`.
  - Verify return code `4` for every unreadable/failed GitHub read, `3` for moved head (Step 1 and Step 8), `1` for genuine refusals.
  - Add tests for: superseded `cancelled`/`failure` check run beside newer `success` (both REST and GraphQL, both page orders); newer `failure`/`null` superseding older `success` refuses; two apps disagreeing on unpinned check refuses; pinned check ignores unrelated app/status; `skipped` and `neutral` pass (REST and GraphQL); `timed_out`/`action_required` refuse; classic protection with `enforce_admins: true` + required review refuses (count > 0, code owners, last push), `enforce_admins: false` passes, `enforce_admins: true` without required review passes, unreadable `/protection` returns `4`.
- `tests/gate-solo.test.sh` & `tests/fixtures/gate-lib.sh`:
  - Base commit landing during bypass check (both before merge and on merge retry) is NOT merged over (exits 3, `pending`, label kept).
  - Head moving during bypass check gives exit 3 and `pending` (not exit 2 and `error`).
  - Classic protection with `enforce_admins: true` and required review refuses (exit 2) before any suite runs, with no status written and label kept.
  - Unreadable GitHub answer during bypass check (both on `REVIEW_REQUIRED` and on `APPROVED` PR, in `run` and in `next`) exits 4, keeps label, and `next` does NOT skip the PR to pick a newer one.
- `tests/release-runner.test.sh`:
  - Base commit landing during post-approval bypass check (and during merge retry bypass check) exits 3 and does NOT merge.
  - Head moving during bypass check exits 3.
  - Classic protection with `enforce_admins: true` and required review refuses before gate runs.
  - Unreadable GitHub answer during bypass check reports an infrastructure error (not "needs a review the release cannot bypass").
