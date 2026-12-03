# Issue #272 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/272 |
| Branch | `feat/272-check-tools-project-declares-present` |
| Updated | 2026-12-03 |

## Where this stands

Round 1, stopped at step 2 before grading. The sync merged `origin/main` cleanly (1 commit, #262's update dry-run, `0d9a668`), and `overlap.sh` found one overlap not yet raised: `tests/readme.test.sh`, which `/codeo:implement` changed outside the plan's footprint and which #201 and #271 also change. Q1-Q2 are open; nothing is graded until they are answered.

## Questions

### Q1 — #201 overlaps on `tests/readme.test.sh`. Proceed, sequence, or re-scope?

**Why it matters:** #201 is on `feat/201-add-server-side-backstop-issue`, assignee kbajpai, step qc (working). This branch edits the hand-kept `known_keys` and `doctor_checks` lists in `tests/readme.test.sh` and the "fifteen" count; #201 adds a config key and a doctor check too, so it edits the same lines. The second to merge gets a textual conflict on those lines (both sides add one word to the same list, and both move the count). The answer is recorded in this round and tells `/codeo:close` how to handle the merge.
**Options:** *proceed and coordinate* (recommended: whichever merges second resolves by keeping both additions and taking the higher count, "sixteen" or "seventeen") · *sequence after #201* · *re-scope* (no part of the change can be dropped: the plan's own Task 5 proof, `bash tests/run.sh readme`, fails without the edit).

**Answer:**
Proceed and coordinate (engineer, in conversation: "Proceed & coordinate both").

### Q2 — #271 overlaps on `tests/readme.test.sh`. Proceed, sequence, or re-scope?

**Why it matters:** #271 is on `feat/271-detect-when-dev-container-s`, assignee kbajpai, step qc (working). It adds an `image` doctor check and so edits `doctor_checks` and the count in `tests/readme.test.sh` as well. Same conflict shape as Q1.
**Options:** *proceed and coordinate* (recommended, same rule as Q1) · *sequence after #271* · *re-scope* (as Q1, nothing can be dropped).

**Answer:**
Proceed and coordinate (engineer, in conversation: "Proceed & coordinate both").

## Notes

- Step 2: `sync-main.sh --abort-on-conflict` exit 0 — `sync-main: merged origin/main (1 commit(s))`; also changed on main: `.devcontainer/README.md`, `docs/container-templates.md`, `templates/containers.manifest` (to re-check against this branch at grading). Base after the sync: `0d9a668`.
- Step 2: `overlap.sh 272` printed `201	tests/readme.test.sh` and `271	tests/readme.test.sh`, exit 0.
- Step 2: `scope.sh origin/main HEAD` printed `suite.shell=true` (exit 0).

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-03 — Q1-Q2 raised (overlap on tests/readme.test.sh) · cost: codeo 1.0.14 · 1m · opus-5-5 230k in + 526k cached / 3k out
