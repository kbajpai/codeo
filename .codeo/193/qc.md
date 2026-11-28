# Issue #193 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/193 |
| Branch | `docs/193-close-179-182-qc-leftovers` |
| Updated | 2026-11-28 |

## Where this stands

Round 1 stopped at step 2, before the build. `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`. `overlap.sh 193` printed an overlap with #220 that this issue's dossiers have not raised yet. Q1 is open, and the pass resumes from step 2 once it is answered.

## Questions

### Q1 — #220 overlaps on `glob:tests/install.test.sh` (and `tests/install.test.sh`): how to proceed?

**Why it matters:** `overlap.sh 193` printed `220	glob:tests/install.test.sh` and `220	tests/install.test.sh`. #220 (branch `fix/220-make-shell-tests-deterministic-under`, assignee kbajpai, step `init (working)` per `inflight.sh`, its plan dossier waiting for `/codeo:implement`) now has a footprint that lists `tests/install.test.sh`. This branch edits that file's `t_latest_installed_without_version` (lines 518-523, `5e772e4`). #220's own dossier says it changes one pipeline at line 1686, about 1,100 lines away, and it has already recorded `beside #193 — tests/install.test.sh (Q6)` on its side. Overlaps are settled per dossier, so this one has to be raised here too.

There is one related point that does not change the answer. #220 will add `tests/pipefail-safe.test.sh`, which checks every `tests/*.sh`. This branch adds `tests/fixtures/pipefail-safe/flagged.sh`, a file that exists to hold the bad forms. If #220's check globbed recursively it would flag that fixture, but `tests/*.sh` does not reach `tests/fixtures/`. Whichever branch merges second runs the whole suite, and that run shows it.

*Proceed and coordinate* grades this branch as it stands; the second branch to merge picks up the other's lines in a file they share. *Sequence after #220* holds this verdict until #220 merges. *Re-scope* would drop Task 7 (F2) from this pull request.

**Options:** proceed and coordinate (recommended: the edits are about 1,100 lines apart, and #220 already chose the same on its side) · sequence after #220 · re-scope.

**Answer:**

## Notes

- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths `.codeo/193/*.md`, `README.md`, `changelog.d/193.md`).
- `overlap.sh --outside 193`: no output, exit 0.
- `overlay.sh qc invariants-extra` and `qc wiki-rules`: exit 3 (none).
- No invariants file and no shared environment are configured.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-11-28 — Q1 raised (overlap with #220), stopped at step 2 · cost: 1m · opus-5-5 293k in + 657k cached / 1k out
