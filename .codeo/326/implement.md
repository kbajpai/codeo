# Issue #326 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/326 |
| Branch | `feat/326-widen-agy-beyond-review-context` |
| Updated | 2026-12-09 |

## Where this stands

Round 1, stopped on purpose after Task 3 (Q1). **Task 3 is done:** `scripts/spec-tests.sh` (`stage`, `land`) and `tests/spec-tests.test.sh` (24 cases), commits `d54c810`, `b74c6bd`, `be0d344`, `63560bc`; it went through a task review and three fix rounds; `spec-tests`, `pipefail-safe` and `modes` pass and shellcheck is clean. **Not started:** Tasks 1, 2 and 4-8, which wait for #322 to merge (plan Q7), so that Task 1 can reuse its per-point schema and prompt mechanism. `## Outcome` stays pending because the plan is not finished; the next step is `/codeo:implement` again after #322 merges and this branch has been merged with `origin/main`.

Deferred minors from the Task 3 reviews, for the final review and `/codeo:qc`: a signal between removing the temp file and recording the destination after a successful link can orphan that one file; the mode test covers umask 022 and 077 but not 002; a nested `.gitattributes` or `.gitignore` is allowed when a suite glob matches it; bash `[[ == ]]` lets `*` match `/`, so a suite glob such as `tests/**/*.sh` refuses `tests/a.sh` (this repository writes its suite paths as `tests/**`; Task 7 documents it).

## Questions

### Q1 — Start now, or wait for #322 to merge, as the plan's Q7 decided?

**Why it matters:** `plan.md` Q7 (answered 2026-12-09) sequenced this plan after #322, and the plan's Global Constraints say Task 1 reuses #322's `pages` mechanism in `scripts/review.sh` (a per-point schema and prompt, a stub reply mode) instead of adding a second one. #322 (`docs/322-add-user-facing-github-wiki`, kbajpai) is still at `plan`: it has pushed only `docs/plans/2026-12-09-user-facing-wiki-322.md` and `docs/wiki.md`, no `scripts/review.sh` change and no pull request, so there is nothing yet to reuse. You said to run `/codeo:implement` after the plan was committed; I read that as possibly not meaning "override Q7", because the message came before I had told you #322 was unmerged. The three ways forward change what Task 1 builds and the footprint's `sequenced:` line:

- **Wait for #322.** Nothing is built now; `plan.md`'s Q7 stands. Re-run `/codeo:implement` after #322 merges.
- **Start with what does not touch `review.sh`'s points, then wait.** Task 3 (`scripts/spec-tests.sh`) and its tests depend on neither #322 nor Task 1's code, only on the answer shape. I build Task 3 now, record it done, and stop before Task 1.
- **Start everything now and make #322 rebase over it.** Task 1 builds its own per-point schema and prompt selection as written in the plan. This reverses Q7, so it needs a send-back to `/codeo:plan` to change the footprint's `sequenced:` to `before #322` and re-raise the overlap on `scripts/review.sh` with #322's owner (the same person), and I would not start until that is done.

**Options:** wait for #322 · build Task 3 now, then wait (recommended: it uses the waiting time and breaks nothing) · reverse Q7 (send-back to `/codeo:plan`).

**Answer:**
Go with your picks (engineer, 2026-12-09, in the session): build Task 3 now, then wait for #322.

## Notes

- 2026-12-09 — checks: role check exit 0, `lock.sh verify` exit 0, `sync-main.sh` "already contains origin/main", `overlap.sh` empty. No lease on a shared environment is configured.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-09 — Q1 raised · cost: codeo 1.1.0
- 2026-12-09 — Q1 answered; Task 3 built and reviewed (3 fix rounds); Tasks 1, 2, 4-8 wait for #322 · cost: codeo 1.1.0 · 35m · sonnet-5-5 269k in + 9.5M cached / 70k out
