# Issue #405 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/405 |
| Branch | `feat/405-make-codeo-home-single-home` |
| Updated | 2026-12-14 |

## Where this stands

Round 1, before any task. The plan (`docs/plans/2026-12-14-home-container-single-home-405.md`) is committed and the branch already contains `origin/main`. `overlap.sh` found one overlap that neither plan raised, Q1 below, and the first task (which edits that file) waits for the answer.

## Questions

### Q1 — Overlap with #427 on `tests/cmd-mode.test.sh`

**Why it matters:** #427 (`fix/427-fix-red-macos-ci-job`, assignee kbajpai, at init, waiting on its own Q6) lists `tests/cmd-mode.test.sh` in its footprint, and this plan's Task 1 adds seven `exec_*` cases to it and registers them in its `cases=( … )` array. #427 is fixing that file for macOS (BSD tools), so both branches edit the same file and the `cases` array is the likeliest conflict. Neither branch has changed a file yet, so nothing can be diffed. `overlap.sh` printed `427<TAB>tests/cmd-mode.test.sh`. #427's own footprint already says `beside #405 — tests/cmd-mode.test.sh (Q5, Q6)`.
**Options:** proceed and coordinate · sequence after #427 · re-scope.
My pick: proceed and coordinate. The new cases are appended functions plus array entries, #427's edits are portability fixes inside existing cases, and #427 has already chosen to go beside this branch; whoever merges second rebases.

**Answer:**

## Notes

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-14 — Q1 raised (overlap with #427) · cost: codeo 1.1.1 · 1m · sonnet-5-5 18k in + 754k cached / 1k out · time: model 0m20s · tools 0m13s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m33s · on linux-x86_64
