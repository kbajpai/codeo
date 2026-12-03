# Issue #271 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/271 |
| Branch | `feat/271-detect-when-dev-container-s` |
| Updated | 2026-12-03 |

## Where this stands

Round 1 stopped at step 2 (scope). The branch already contains `origin/main`. `overlap.sh 271` printed two overlaps with #201 that no dossier has raised yet: `tests/containers.test.sh` and `tests/readme.test.sh`. Implement edited both test files, which are outside the plan's footprint. Q1 and Q2 are open; no build, suite, criteria or review has run yet, and no verdict is written.

## Questions

### Q1 — #201 also changes `tests/readme.test.sh`, and the two branches conflict there: proceed, sequence or re-scope?

**Why it matters:** this branch adds `image` to `doctor_checks` and changes "fifteen" to "sixteen" (lines 26, 333, 338). #201 rewrites the same three lines: it adds its own checks and changes the word to "twenty". `git merge-tree` of the two heads reports a content conflict in `tests/readme.test.sh`. The same merge also conflicts in `docs/troubleshooting.md`, `scripts/doctor.sh` and `templates/containers.manifest`, which Q5/Q7 of `plan.md` already settled as *proceed and coordinate*. Whoever merges second must merge the two check lists and count them again, so the word is neither "twenty" nor "sixteen".
**The other workflow:** #201, branch `feat/201-add-server-side-backstop-issue`, assignee kbajpai, step qc (working).
**Options:** proceed and coordinate (recommended: the second to merge combines both check lists and recounts, as for the other three conflicting files) · sequence after #201 (rebase onto #201 once it merges, then raise the count) · re-scope (drop the troubleshooting `image` entry, which leaves the doctor check undocumented there).

**Answer:**
Proceed and coordinate (engineer, in conversation: "Proceed & Coordinate").

### Q2 — #201 also changes `tests/containers.test.sh`: proceed, sequence or re-scope?

**Why it matters:** this branch changes one line (598: the manifest has 15 files). #201 changes other hunks (around lines 265, 310 and 662). `git merge-tree` auto-merges the file. If #201 also adds a managed file, though, the count on line 598 is wrong after both merge. That decides whether proceeding needs any action beyond a rebase.
**The other workflow:** #201, branch `feat/201-add-server-side-backstop-issue`, assignee kbajpai, step qc (working).
**Options:** proceed and coordinate (recommended: the second to merge re-runs `containers.sh --stamp` and sets the count to the manifest's lines) · sequence after #201 · re-scope.

**Answer:**
Proceed and coordinate (engineer, in conversation: "Proceed & Coordinate").

## Notes

Commands run so far in round 1:

- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. Graded base (when graded): `1b72fd4b084c99f6b4b18f7c7474e10499c22386`.
- `overlap.sh 271`: `201	tests/containers.test.sh`, `201	tests/readme.test.sh`.
- `overlap.sh --outside 271`: `tests/containers.test.sh`, `tests/readme.test.sh`. Both are outside the footprint, which is a step-6 finding once the pass resumes. This is a first-round plan, so the finding is not blocking by rule. Implement's outcome names both as a plan gap.
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossiers, `changelog.d/271.md`, `templates/containers.manifest`, the launcher template).
- Overlays: `invariants-extra` and `wiki-rules` exit 3, so there are none. No invariants file, shared environment or `wiki` module is configured.
- `git merge-tree --write-tree origin/feat/201-add-server-side-backstop-issue HEAD`: conflicts in `docs/troubleshooting.md`, `scripts/doctor.sh`, `templates/containers.manifest`, `tests/readme.test.sh`.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-03 — round 1 stopped at step 2: Q1-Q2 raised (overlaps with #201 on tests/readme.test.sh and tests/containers.test.sh) · cost: codeo 1.0.14 · 1m · opus-5-5 272k in + 610k cached / 3k out
