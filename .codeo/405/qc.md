# Issue #405 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/405 |
| Branch | `feat/405-make-codeo-home-single-home` |
| Updated | 2026-12-14 |

## Where this stands

Round 1, stopped at step 2 before any build or test: `overlap.sh 405` printed one overlap not raised in this issue's dossiers, Q1 below. Graded base so far: 421fced6884f05610757a413ff5620ee15bf8a5c (the branch already contains `origin/main`). Re-invoking `/codeo:qc` once Q1 is answered resumes from step 2.

## Questions

### Q1 — Overlap with #427 on `glob:tests/cmd-mode.test.sh`

**Why it matters:** `overlap.sh 405` printed `427<TAB>glob:tests/cmd-mode.test.sh`. #427 (`fix/427-fix-red-macos-ci-job`, assignee kbajpai, step plan (working), waits on `/codeo:implement`) has now changed `tests/cmd-mode.test.sh` on its branch (+19 −6: sources `tests/portable-helpers.sh`, replaces the `mktemp` link in the fixture with a TMPDIR-less wrapper, and widens `cm_calls`'s sed). This branch appends seven `exec_*` cases to the same file and registers them in `cases=( … )`. `/codeo:implement`'s Q1 raised the same file as a path and was answered *proceed and coordinate*; this is the same pair with a `glob:` token, so `overlap.sh` does not count it as raised. Evidence: `git merge-tree --write-tree --name-only HEAD origin/fix/427-fix-red-macos-ci-job` exits 0 with no conflicted file, so the two branches merge cleanly today; #427's footprint already says `sequenced: beside #405 — tests/cmd-mode.test.sh (Q5, Q6)`. One thing to watch: this branch's new `exec_*` cases call `cm_calls`, whose output #427 rewrites, so whichever merges second should re-run `bash tests/run.sh cmd-mode` after the merge.
**Options:** proceed and coordinate · sequence after #427 · re-scope.
My pick: proceed and coordinate, as at `/codeo:implement`'s Q1. The merge is clean, and the only coupling is that the second to merge re-runs `cmd-mode`.

**Answer:**
Proceed and coordinate.

## Notes

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-14 — Q1 raised (overlap with #427) · cost: codeo 1.1.1 · 1m · opus-5-5 223k in + 1.2M cached / 4k out · time: model 0m37s · tools 0m12s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m49s · on linux-x86_64
