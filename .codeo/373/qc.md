# Issue #373 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/373 |
| Branch | `feat/373-review-sh-surface-cause-exit` |
| Updated | 2026-12-14 |

## Where this stands

Round 1 started: the sync merged `origin/main` (#366, shellcheck in CI) and the overlap check found a new overlap with #379. Q1 is open, and no build, suite, criterion or review has run yet in this round.

## Questions

### Q1 — Overlap with #379 on `glob:docs/troubleshooting.md`: proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh 373` printed `379 docs/troubleshooting.md` and `379 glob:docs/troubleshooting.md`. #379 (`feat/379-make-codeo-open-attach-vs`, assignee kbajpai, step `close`, its latest qc verdict "round 4 — clear — forward to /codeo:close") also changes `docs/troubleshooting.md`. Its change is in the `codeo list` / `home` / `open` … **Symptom** line of a container entry. This branch changes only the `agy did not run: unusable output.` entry. The two hunks are in different entries, so a textual conflict is unlikely, and neither branch changes the `(N entries)` count line on its own account. #379's own footprint already records `beside #373 — docs/troubleshooting.md (Q8)`. #379 is about to merge, and whichever lands second merges the other through its sync.
**Options:** proceed and coordinate (recommended: the edits are in different entries; if #379 merges first, this branch's next sync picks it up, and the qc-verdict and close steps re-check) · sequence after #379 · re-scope.

**Answer:**
Proceed and coordinate.

## Notes

- 2026-12-14 — `sync-main.sh --abort-on-conflict`: `sync-main: merged origin/main (1 commit(s))` (`35e07b3 feat: run shellcheck in CI and add a macOS portability job (#366) (#423)`); no `also changed on main:` lines. Graded base will be `35e07b36b8c336d0e6afafef50d3f5fb11105c9d` if the round goes on from this tree.
- 2026-12-14 — `scope.sh origin/main HEAD`: `suite.shell=true` (also: `scope: suite shell needed for unclassified paths: .codeo/373/{implement,init,issue,plan}.md, changelog.d/373.md`). No `deploy=` line; no shared environment is configured.
- 2026-12-14 — `overlap.sh --outside 373` printed `tests/agy-roles.test.sh`, `tests/fixtures/wiki-lib.sh`, `tests/review-wiki.test.sh`. These are files the branch changed outside its footprint; the finding is classified when the round is written.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-14 — Q1 raised (overlap with #379) · cost: codeo 1.1.1 · 1m · opus-5-5 333k in + 1.1M cached / 3k out · time: model 0m26s · tools 0m15s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m41s · on linux-x86_64
