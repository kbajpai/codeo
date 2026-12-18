# Issue #421 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/421 |
| Branch | `feat/421-speed-up-split-tests-doctor` |
| Updated | 2026-12-18 |

## Where this stands

Q1 (overlap with #473) is answered: proceed and coordinate. QC round 1 is clear and the tree is clean, pushed and merges cleanly with `origin/main`. The pull request is about to be opened.

## Questions

### Q1 — Overlap with #473 on `tests/doctor.test.sh` and `glob:tests/doctor.test.sh`

**Why it matters:** #473 (`fix/473-fix-real-hardware-defects-codeo`, assignee kbajpai, at `plan`, working) lists `tests/doctor.test.sh` (and `scripts/doctor.sh`) in its footprint. `overlap.sh 421` printed `473	glob:tests/doctor.test.sh` and `473	tests/doctor.test.sh`. #473 appeared after QC's round 1, which printed nothing. This branch cuts `tests/doctor.test.sh` into three parts (`tests/doctor.test.sh`, `tests/doctor-2.test.sh`, `tests/doctor-3.test.sh`) plus the library `tests/fixtures/doctor-lib.sh`, so a case #473 adds to the old single file will conflict with this branch's rewrite when the second of the two merges. #473's plan already records `beside #421 — tests/doctor.test.sh, its gate cases move to tests/doctor-3.test.sh if it merges first (Q5, Q9)`, so it expects this split. This is the same shape as #410, which `plan.md` Q4 answered *proceed and coordinate*.
**Options:** proceed and coordinate · sequence after #473 · re-scope. *Recommended: proceed and coordinate: this branch has cleared QC, #473 is still at `plan` and has already named where its cases go, and re-splitting after #473 would redo the timings.*

**Answer:**
Proceed and coordinate. (The engineer, in the conversation, 2026-12-18: "proceed and coordinate."; recorded here by the skill.)

## Notes

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-18 — Q1 raised (overlap with #473 on tests/doctor.test.sh); no pull request opened · board: not moved · cost: codeo 1.3.0 · 1m · sonnet-5-5 195k in + 1.3M cached / 4k out · time: model 0m38s · tools 0m13s · network 0m12s · engineer 0m00s · idle 0m00s · wall 1m03s · on linux-x86_64
