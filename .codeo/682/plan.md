# Issue #682 — plan

| | |
|---|---|
| Issue | [#682](https://github.com/kbajpai/codeo/issues/682) — gate: close the gaps in the solo admin-bypass check |
| Branch | `fix/682-gate-close-gaps-solo-admin` |
| Updated | 2026-12-27 |

## Where this stands

Plan complete and ready for `/codeo:implement`.

## Questions

None.

## Notes

- Root cause and evidence come directly from `.codeo/done/677/qc.md` findings `F10`–`F14` and `.codeo/682/issue.md`.
- Out of scope per `.codeo/682/issue.md`: the temporary directory, release status, and test-coverage leftovers dismissed in triage (`F15` etc.).

## Outcome

Plan: `docs/plans/682-gate-close-gaps-solo-admin.md`.

**Decisions.**
- Give `gate_bypass_eval` in `lib/gate-bypass.sh` four distinct return codes: `0` (allowed), `1` (policy/review/check refusal), `3` (PR head moved), and `4` (GitHub API read / shape / GraphQL error infrastructure failure).
- Re-read `origin/<base>` and the PR head *after* the bypass check in both `scripts/gate.sh` (`run_pr` and `merge_pr` retry loop) and `scripts/release.sh` (post-approval Step 6 and `merge_release_pr` retry loop), and route bypass-detected head moves (`rc=3`) through `gate_report_moved` / `die_moved` (exit `3`, `pending` in `gate.sh`) rather than review refusals (`exit 2` + `error`).
- Judge required check runs by their newest run per `(name, app)` (`max_by(.id)` in REST `check-runs`, `max_by(.databaseId)` per `[.name, (.checkSuite.app.databaseId // null)]` in GraphQL `statusCheckRollup`), accepting `success`, `skipped`, and `neutral` (`SUCCESS`, `SKIPPED`, `NEUTRAL`) for check runs and `success` (`SUCCESS`) for commit statuses, matching GitHub's required status check semantics and documented explicitly in `docs/gate.md`.
- Inspect `.protection.enabled` on `GET repos/$repo/branches/$enc_base`, and when `true`, fetch `GET repos/$repo/branches/$enc_base/protection`; refuse (`rc=1`) before any suite runs when `enforce_admins.enabled == true` and `required_pull_request_reviews` demands a review (`required_approving_review_count > 0`, `require_code_owner_reviews == true`, or `require_last_push_approval == true`), and fail as infra (`rc=4`) when unreadable.
- Route `rc=4` in `scripts/gate.sh` (`run_pr`, `gate_reload_trusted_settings`, `merge_pr`, `queued_pr`) to `EX_INFRA` (exit `4`, queue label kept, `next` stops rather than skipping an approved PR), and in `scripts/release.sh` to an explicit infrastructure error message rather than a review refusal.

**Rejected.** Keeping a single non-zero return code with out-of-band flags only (distinct `0/1/3/4` return codes map directly onto `EX_MOVED=3` and `EX_INFRA=4` and cannot be silently conflated by callers); relying on `completed_at`/`started_at` instead of check-run `id`/`databaseId` (a newly queued re-run has `completed_at: null` and would sort behind an older completed `success`).

**Documentation.** `docs/gate.md`, `changelog.d/682.md`, and `docs/plans/682-gate-close-gaps-solo-admin.md`.

### Footprint

```
files:      lib/gate-bypass.sh, scripts/gate.sh, scripts/release.sh, docs/gate.md, tests/gate-bypass.test.sh, tests/gate-solo.test.sh, tests/fixtures/gate-lib.sh, tests/release-runner.test.sh, docs/plans/682-gate-close-gaps-solo-admin.md, changelog.d/682.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-27 — planned: docs/plans/682-gate-close-gaps-solo-admin.md · cost: unavailable