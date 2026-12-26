# Issue #677 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/677 |
| Branch | `fix/677-gate-cannot-merge-solo-repository` |
| Updated | 2026-12-26 |

## Where this stands

Round 1 is built: all four tasks of the plan are committed. Next is `/codeo:qc`.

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

## Log

- 2026-12-26 — implemented all four tasks · cost: codeo 1.12.0 · 60m · sonnet-5-6 1.3M in + 23.6M cached / 189k out · time: model 58m14s · tools 0m37s · network 0m08s · engineer 1m29s · idle 0m00s · wall 60m28s · on linux-aarch64
