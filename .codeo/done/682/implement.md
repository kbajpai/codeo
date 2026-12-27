# Issue #682 — implement

| | |
|---|---|
| Issue | [#682](https://github.com/kbajpai/codeo/issues/682) — gate: close the gaps in the solo admin-bypass check |
| Branch | `fix/682-gate-close-gaps-solo-admin` |
| Updated | 2026-12-27 |

## Where this stands

Implementation complete and targeted tests + shellcheck pass. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- All changes stay within the declared `### Footprint` in `.codeo/682/plan.md`.
- Verified TDD red phase reproduced all four gaps across `tests/gate-bypass.test.sh`, `tests/gate-solo.test.sh`, and `tests/release-runner.test.sh` before modifying production code.

## Outcome

Implemented all four fixes from `docs/plans/682-gate-close-gaps-solo-admin.md`:

1. **Distinct return codes in `lib/gate-bypass.sh`:** Separated `gate_bypass_eval` outcomes into `0` (allowed), `1` (policy/review/check refusal), `3` (PR head moved, checked before `case $decision` in Step 1 and on `oid` mismatch in Step 8), and `4` (unreadable/failed GitHub API response, unexpected JSON shape, truncated pagination, or GraphQL `errors`).
2. **Re-read base and head AFTER the bypass check (`scripts/gate.sh`, `scripts/release.sh`):**
   - `scripts/gate.sh`: updated `pr_bypass_check` to propagate `0`/`1`/`3`/`4`; routed `3` (`EX_MOVED`) to `gate_report_moved` (`pending` + exit `3`) across Check #1, `gate_reload_trusted_settings` (Check #2), `run_pr` (Check #3), and `merge_pr` retry loop; added a post-bypass `recheck_moved` immediately after Check #3 and after retry `pr_bypass_check` before posting `success` or retrying `gh pr merge`.
   - `scripts/release.sh`: added `recheck_release_refs` and called it again immediately after post-approval `recheck_bypass` (Step 6) and retry `recheck_bypass` (`merge_release_pr`), routing `3` to `die_moved` (exit `3`, resetting `codeo/gate` to `pending` on retry in `local` mode).
3. **Newest check run per `(name, app)` and `skipped`/`neutral` rules (`lib/gate-bypass.sh`, `docs/gate.md`):**
   - Step 7 (REST `check-runs`) validates `.id`, groups by `[.name, .app]`, selects `max_by(.id)`, and accepts `success`, `skipped`, and `neutral` (`success` only for commit statuses).
   - Step 8 (GraphQL `statusCheckRollup.contexts`) queries `databaseId` and `checkSuite{app{databaseId}}` on `CheckRun`, groups required check runs by `[.name, (.checkSuite.app.databaseId // null)]`, selects `max_by(.databaseId)`, and accepts `SUCCESS`, `SKIPPED`, and `NEUTRAL` (`SUCCESS` only for `StatusContext`).
4. **Classic branch protection with `enforce_admins: true` (`lib/gate-bypass.sh`, `docs/gate.md`):**
   - Validates `.protection.enabled` on `GET repos/$repo/branches/$enc_base`; when `true`, fetches `GET repos/$repo/branches/$enc_base/protection` and refuses (`rc=1`) before any suite runs when `enforce_admins.enabled == true` and `required_pull_request_reviews` demands a review (`required_approving_review_count > 0`, `require_code_owner_reviews == true`, or `require_last_push_approval == true`), returning `4` if unreadable.
5. **Infrastructure failure handling (`scripts/gate.sh`, `scripts/release.sh`, `docs/gate.md`):**
   - `scripts/gate.sh` routes `rc=4` to `EX_INFRA` (exit `4`, queue label kept), and `queued_pr` stops with exit `4` instead of skipping an approved PR to pick a newer one.
   - `scripts/release.sh` reports unreadable GitHub reads as `"could not check the review bypass for PR #<n>: ..."` rather than a review refusal.
6. **Tests, docs & changelog:** Updated `docs/gate.md`, added `changelog.d/682.md`, and added comprehensive coverage in `tests/gate-bypass.test.sh`, `tests/gate-solo.test.sh`, `tests/fixtures/gate-lib.sh`, and `tests/release-runner.test.sh`.

## Log

- 2026-12-27 — implemented fixes, docs, and regression tests for #682 · cost: unavailable
