# Issue #373 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/373 |
| Branch | `feat/373-review-sh-surface-cause-exit` |
| Updated | 2026-12-14 |

## Where this stands

Plan `docs/plans/2026-12-13-review-exit14-diagnostics-373.md` is committed; the branch contains `origin/main` at `b830b4c` (#387 merged). Q1 (overlap with #381 on `docs/troubleshooting.md`) answered: proceed and coordinate. Tasks 1-3 are being dispatched.

## Questions

### Q1 — Overlap with #381 on `glob:docs/troubleshooting.md`: proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh` prints `381 docs/troubleshooting.md` and `381 glob:docs/troubleshooting.md`. #381 (`fix/381-preserve-docker-desktop-cli-plugins`, assignee kbajpai, step `qc`, sent back to `/codeo:plan`) changes the same file: it edits the `serve` owner entry, adds one entry (`serve check says docker, docker buildx or gh token failed`) and raises the `<summary>During a workflow (43 entries)</summary>` count to 44, which `tests/review-docs.test.sh` checks. Task 3 of this plan edits only the existing `agy did not run: unusable output.` entry and adds no entry, so the count is not ours to change; the two edits are in different entries and should merge without a textual conflict. #381's own dossier already records `beside #373 — docs/troubleshooting.md, entry count (Q9)`: whoever merges second recounts. #381 is not on `main` yet.
**Options:** proceed and coordinate (recommended: this plan leaves the count alone; if #381 merges first this branch picks its count up through step 2a, and if this one merges first #381 recounts) · sequence after #381 · re-scope.

**Answer:**
Proceed and coordinate. This plan leaves the `(N entries)` count alone; whoever merges second recounts and checks `tests/review-docs.test.sh`.

## Notes

- 2026-12-14 — step 2a: `sync-main.sh` reported the branch already contains `origin/main`; no `also changed on` lines.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-14 — Q1 raised · cost: codeo 1.1.1 · 1m · sonnet-5-5 22k in + 972k cached / 3k out · time: model 0m22s · tools 0m29s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m51s · on linux-x86_64
