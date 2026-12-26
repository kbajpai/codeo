# Issue #677 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/677 |
| Branch | `fix/677-gate-cannot-merge-solo-repository` |
| Updated | 2026-12-26 |

## Where this stands

Round 2 is built: all four tasks of the round 2 plan are committed. Next is `/codeo:qc`.

## Questions

### Q1 — Overlap with #676 on `glob:docs/configuration.md`

#676 (`fix/676-doctor-do-not-fail-ruleset`, assignee kbajpai, step qc) now lists `docs/configuration.md`,
and it has recorded `beside #677`. This plan adds one sentence to the `gate.requireApproval` row there.

**Why it matters:** decides whether this step builds now, waits for #676, or leaves that file alone.
**Options:** proceed and coordinate · sequence after #676 · re-scope.

**Answer:**
Proceed and coordinate (asked in the conversation on 2026-12-26).

## Notes

## Outcome

**Built** (plan `docs/plans/2026-12-26-gate-solo-admin-bypass-677.md`, all four tasks):
- `lib/gate-bypass.sh`: the fail-closed decision; added to `CODEOWNERS` and `tools/rulesets.sh`.
- `scripts/gate.sh`: three check points, `--admin` only when the bypass is needed, the proof comment records it.
- `scripts/release.sh`: the same guard before the gate run, after approval and before each retried merge.
- Tests: `tests/gate-bypass.test.sh`, `tests/gate-solo.test.sh`, new cases in `tests/release-runner.test.sh`.

**Documentation pages changed:** `docs/gate.md`, `docs/configuration.md`, `changelog.d/677.md`.

**Build:** the four suites' `build` commands are `true`; they pass.

**Test runs seen during implementation (not a grade):** `authz`, `manpage` and `worktree-pool` fail here, and fail the same way on an untouched `main`. `serve-multiproject` failed once in one full run and passed 4 of 4 alone; not checked on `main`. `tests/mac-check.sh` was not run.

**Deviations from the plan:**
- The library also refuses a pull request whose base differs from the configured one, and empty API responses.
- `next`/`watch` judge a blocked candidate by the base branch's config, so a stale checkout cannot stall the queue.
- A failed `error` status write is retried at exit rather than the status ownership being cleared.
- Release also re-checks before each retried merge, refuses a bypass its summary did not show, treats an unparsable base ruleset as requiring approval, keeps the `codeo/gate` condition when the gate mode cannot be read, and posts `codeo/gate` `error` on a refusal after approval.

**Known limits, not fixed:**
- Classic branch protection contributes only its required check contexts; an admin merge would skip its other rules.
- If release retries run out, or a ref moves during a retry, `codeo/gate` stays `success` on the head.
- A pull request with no review decision, where only the base turns `requireApproval` on, can still be left `pending` (as before this change).

**After QC:** this pull request is merged at `/codeo:close` with this branch's `scripts/gate.sh` from a detached worktree on the host (plan, last section). Run the three failing test files on the host first.

### Round 2

2026-12-26
(after plan.md round 2)

**Built** (plan `docs/plans/2026-12-26-gate-solo-admin-bypass-677-round-2.md`, all four tasks):
- `lib/gate-bypass.sh`: classic-protection checks are read with `app_id`; only a pull request rule that demands a review makes a review ruleset; a bypassable ruleset that requires an up-to-date branch or disallows squash is refused (`65fe4e6f`).
- `scripts/gate.sh`: the proof comment says "only user with push access" (`6377ca5c`).
- `scripts/release.sh`: the gate mode is read again after approval, and a failed `settings` call yields no mode (`d777e35f`, `0566f10f`).

**Documentation pages changed:** `docs/gate.md` (`0e525800`, `38dc5fb9`).

**Build:** the four suites' `build` commands are `true`; they pass.

**Test runs seen during implementation (not a grade):** one full `tests/run.sh` in Task 4 failed only `authz`, `manpage` and `worktree-pool`, the three that fail on `main`. `tests/mac-check.sh` was not run.

**Deviations from the plan:**
- Task 1 also added the new response fields to the stubs in `tests/fixtures/gate-lib.sh` and `tests/release-runner.test.sh`; no assertion changed.
- Task 3 fixed a review finding the plan did not cover: a failing `settings` call that had printed `mode=github` would have dropped the `codeo/gate` requirement.
- `docs/gate.md` calls the gate override "the release's gate command" without naming the variable, which `env-docs.test.sh` treats as an undocumented test seam.

**Review:** each task passed its task review; one whole-round review found no Critical or Important issue.

**Known limits, not fixed:**
- If the mode read after approval fails, release writes no status: a refusal leaves `pending`, and a merge that needs `codeo/gate` ends with "could not merge PR" without naming the mode. Where `codeo/gate` is not required, it merges with the status still `pending`.
- The review-demand fields of a pull request rule are not type-checked, and any non-empty `required_reviewers` counts as a demand.
- No test covers a bypassable status-check rule without the strict flag, or a non-array `allowed_merge_methods`; the code refuses both.

## Log

- 2026-12-26 — implemented all four tasks · cost: codeo 1.12.0 · 60m · sonnet-5-6 1.3M in + 23.6M cached / 189k out · time: model 58m14s · tools 0m37s · network 0m08s · engineer 1m29s · idle 0m00s · wall 60m28s · on linux-aarch64
- 2026-12-26 — round 2: implemented all four tasks · cost: codeo 1.12.0 · 30m · sonnet-5-6 790k in + 15.5M cached / 80k out · time: model 30m14s · tools 0m04s · network 0m03s · engineer 0m00s · idle 0m00s · wall 30m21s · on linux-aarch64
