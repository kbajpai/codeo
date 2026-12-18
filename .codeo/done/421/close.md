# Issue #421 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/421 |
| Branch | `feat/421-speed-up-split-tests-doctor` |
| Updated | 2026-12-18 |

## Where this stands

Pull request #474 is open and waiting for the engineer's review and merge. Nothing is open here. The dossier is archived under `.codeo/done/421/`.

## Questions

### Q1 — Overlap with #473 on `tests/doctor.test.sh` and `glob:tests/doctor.test.sh`

**Why it matters:** #473 (`fix/473-fix-real-hardware-defects-codeo`, assignee kbajpai, at `plan`, working) lists `tests/doctor.test.sh` (and `scripts/doctor.sh`) in its footprint. `overlap.sh 421` printed `473	glob:tests/doctor.test.sh` and `473	tests/doctor.test.sh`. #473 appeared after QC's round 1, which printed nothing. This branch cuts `tests/doctor.test.sh` into three parts (`tests/doctor.test.sh`, `tests/doctor-2.test.sh`, `tests/doctor-3.test.sh`) plus the library `tests/fixtures/doctor-lib.sh`, so a case #473 adds to the old single file will conflict with this branch's rewrite when the second of the two merges. #473's plan already records `beside #421 — tests/doctor.test.sh, its gate cases move to tests/doctor-3.test.sh if it merges first (Q5, Q9)`, so it expects this split. This is the same shape as #410, which `plan.md` Q4 answered *proceed and coordinate*.
**Options:** proceed and coordinate · sequence after #473 · re-scope. *Recommended: proceed and coordinate: this branch has cleared QC, #473 is still at `plan` and has already named where its cases go, and re-splitting after #473 would redo the timings.*

**Answer:**
Proceed and coordinate. (The engineer, in the conversation, 2026-12-18: "proceed and coordinate."; recorded here by the skill.)

## Notes

## Outcome

### Round 1 — pull request opened

2026-12-18

#474 https://github.com/kbajpai/codeo/pull/474

Went out on `qc.md` round 1, **verdict clear** (quoted: "clear — forward to /codeo:close"), no override. Q1 (overlap with #473) answered *proceed and coordinate*. Dossier archived and pushed before the pull request opened (`6c2439e`).

## Log

- 2026-12-18 — Q1 raised (overlap with #473 on tests/doctor.test.sh); no pull request opened · board: not moved · cost: codeo 1.3.0 · 1m · sonnet-5-5 195k in + 1.3M cached / 4k out · time: model 0m38s · tools 0m13s · network 0m12s · engineer 0m00s · idle 0m00s · wall 1m03s · on linux-x86_64
- 2026-12-18 — answered Q1, archived the dossier, opened pull request #474 · board: board.sh: #421 In progress → In review on #3 Codeo · cost: codeo 1.3.0 · 3m · sonnet-5-5 204k in + 2.8M cached / 9k out · time: model 1m09s · tools 0m22s · network 0m36s · engineer 1m00s · idle 0m00s · wall 3m07s · on linux-x86_64
