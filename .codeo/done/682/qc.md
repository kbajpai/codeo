# Issue #682 — qc

| | |
|---|---|
| Issue | [#682](https://github.com/kbajpai/codeo/issues/682) — gate: close the gaps in the solo admin-bypass check |
| Branch | `fix/682-gate-close-gaps-solo-admin` |
| Updated | 2026-12-27 |

## Where this stands

Round 1 clear. Forward to `/codeo:close`.

## Questions

None.

## Notes

- All 178 test files in `tests/run.sh` and all 31 test files in `tests/mac-check.sh` passed in a clean detached environment (`setsid --wait env -i ...`).
- `scripts/containers.sh --check` (22/22 ok), `tools/shellcheck.sh` (0 warnings), `scripts/dossier-check.sh .codeo/682` (0 FAIL), and `scripts/overlap.sh --outside 682 --base origin/main` (empty) all passed.

## Outcome

### Round 1

2026-12-27

#### Checks

- `bash scripts/containers.sh --check` — pass (all 22 files ok)
- `bash tools/shellcheck.sh` — pass (0 warnings)
- `bash scripts/dossier-check.sh .codeo/682` — pass (0 FAIL findings)
- `bash scripts/overlap.sh --outside 682 --base origin/main` — pass (empty; all changed paths inside footprint)
- `bash tests/mac-check.sh` — pass (31/31 test files, all syntax checks ok, 152s)
- `CODEO_TEST_PROGRESS=1 bash tests/run.sh` — pass (178/178 test files, all cases passed)
- Targeted regression suites: `tests/gate-bypass.test.sh`, `tests/gate-solo.test.sh`, `tests/release-runner.test.sh` — pass

#### Acceptance Criteria

| Criterion | Verdict | Evidence |
|---|---|---|
| A commit landing on the base during the bypass check is not merged over, and a moved head gives exit 3. | met | `scripts/gate.sh` (`run_pr` and `merge_pr` retry) and `scripts/release.sh` (post-approval Step 6 and `merge_release_pr` retry) re-read `origin/<base>` and the PR head immediately after the bypass check; `lib/gate-bypass.sh` returns `3` on moved head (Step 1 and Step 8), routed to `gate_report_moved` (`pending` + exit 3) in `gate.sh` and `die_moved` (exit 3) in `release.sh`. Verified by `t_head_moved`, `t_head_moved_while_checks_were_read`, `t_base_commit_during_bypass_check_is_not_merged_over`, `t_base_commit_during_retry_bypass_check_is_not_merged_over`, `t_head_moved_during_bypass_check_exits_3_with_pending`, and release cases `base_commit_during_post_approval_bypass_exits_3_and_does_not_merge`, `base_commit_during_retry_bypass_exits_3_and_resets_pending`, `head_moved_during_post_approval_bypass_exits_3`. |
| A superseded failed run beside a newer success does not refuse; `skipped` and `neutral` behave as `docs/gate.md` states. | met | `lib/gate-bypass.sh` Steps 7 and 8 group check runs by `(name, app)` and select the newest by `id` / `databaseId`, accepting `success`, `skipped`, and `neutral` (`SUCCESS`, `SKIPPED`, `NEUTRAL`) for check runs and `success` (`SUCCESS`) for commit statuses, matching `docs/gate.md`. Verified by `t_superseded_failed_run_beside_newer_success` and `t_skipped_and_neutral_check_runs_pass` in `tests/gate-bypass.test.sh`. |
| Classic protection with administrators included and a required review is refused before any suite. | met | `lib/gate-bypass.sh` Step 5 checks `.protection.enabled` on `repos/$repo/branches/$enc_base` and, when `true`, inspects `repos/$repo/branches/$enc_base/protection` and refuses (`rc=1`) when `enforce_admins.enabled == true` with `required_pull_request_reviews` demanding a review. Checked before suites in `gate.sh` and before gate in `release.sh`. Verified by `t_classic_protection_enforce_admins_with_review`, `t_classic_protection_enforce_admins_refused_before_suites`, and `classic_protection_enforce_admins_refused_before_gate`. |
| An unreadable GitHub answer exits 4 and leaves the queue label. | met | `lib/gate-bypass.sh` returns `4` on any failed, truncated, or malformed GitHub response (or GraphQL `errors`); `scripts/gate.sh` routes `4` to `EX_INFRA` (exit 4, keeping the queue label, stopping `queued_pr`/`next` instead of skipping an approved PR); `scripts/release.sh` reports an infrastructure error rather than a review refusal. Verified by `tests/gate-bypass.test.sh` (`infra` assertions), `t_unreadable_github_answer_exits_4_and_keeps_label`, `unreadable_bypass_read_reports_infra_error_not_review_refusal`, and `unreadable_bypass_read_after_approval_reports_infra_and_sets_error`. |
| Tests cover these cases. | met | All four gaps and edge cases are covered in `tests/gate-bypass.test.sh`, `tests/gate-solo.test.sh`, `tests/fixtures/gate-lib.sh`, and `tests/release-runner.test.sh`, verified in TDD red and green runs and across the full 178-file suite and 31-file `mac-check.sh`. |

#### Findings

- Blocking findings: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-27 — qc round 1 clear: all suites (178/178), mac-check (31/31), shellcheck, containers, dossier-check, and overlap checks passed · cost: unavailable
