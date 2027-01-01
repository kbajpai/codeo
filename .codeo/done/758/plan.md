# Issue #758 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/758 |
| Branch | `fix/758-fix-update-check-can-refresh` |
| Owner | kbajpai |
| Updated | 2027-01-01 |

## Where this stands

Round 3 approved and added to `docs/plans/2026-12-31-update-check-index-interrupt-stderr-758.md` (Task 4), unstaged for the engineer to commit. No new overlap and no lock. Next: `/codeo:implement`.

## Questions

None. The issue's requirements and the code settle the choices; they are listed under `## Notes` to correct if one is wrong.

## Notes

My calls, made without a question:

- Shape: one implementation plan under `docs/plans/`, two tasks, one pull request. No reference doc. `engineering:system-design` and `engineering:architecture` were not needed: no new component and no technology choice.
- "Home checkout" covers both checkouts `--check` reads: the host's `CODEO_HOME_CLONE` (`upd_clone_behind`) and the running home container's (`upd_sync_homes`, through `docker exec`). The issue's requirement says "any checkout it reads", and the sentence in `docs/updating.md` that excuses the container's index goes.
- The fix for the index is `git --no-optional-locks status`, the form `codeo list` already uses. Reproduced here with git 2.53: a plain `git status` rewrites a stat-dirty index, the flagged one does not.
- The fix for the lost errors keeps the run's stderr on a descriptor and restores it in `upd_cleanup`. F36 named only the poll loop's `2>/dev/null` group in `upd_remote`, but each of its four call sites also redirects stderr (`2>/dev/null` or `2>"$errf"`), and those lose the same output; fixing the group alone would meet the criterion for no real call. Reproduced in a plain script of the same shape (bash 5.3): nothing printed without the restore, the line with it.
- Found and left out of scope: when a cleanup command itself fails, `set -e` ends the EXIT trap there, so the run exits with that command's status (not 130 or 143) and the second removal is skipped. It predates this issue and no criterion covers it. A later issue should make `upd_cleanup` finish and keep the signal's exit status when a removal fails.
- #757 (`fix/757-fix-update-pool-update-can`, kbajpai) is at `init`, waiting on its Q1-Q3, and has no footprint and no changed file yet, so there is nothing for the footprint check to compare. It will almost certainly edit `.devcontainer/codeo` (its Q3 changes the command line inside `upd_remote`), `tests/codeo-command-update-3.test.sh` and `docs/updating.md`. This plan keeps its edits to named lines for that reason, and #757's own hand-off check will see this footprint.
- No invariants document, no shared environment, no `wiki` module, no overlay for `plan-shape`, `proof-of-done` or `wiki-rules`. The `tests` suite has no `filter`, so each task's proof is the suite's whole `test` command.
- No agy review: no cue was typed and `CODEO_REVIEW_DEFAULT` is unset.

Round 2, after `qc.md` round 1. My calls, made without a question:

- F1 holds and is the plan's: round 1 said every child is stopped before the run exits, which is true only of the worker call's own jobs. The descriptor is now opened in `upd_workers` and around the hint's probe loop, closed after, and closed in the worker call's job before `ssh` starts. Tried in a scratch script of that shape (bash 5.3): a piped stderr ends in 107 ms with a lingering child, 3007 ms when the job keeps its copy; an interrupted call still prints its cleanup error and exits 143.
- F2 holds: the sentence in `docs/updating.md` is limited to the machine the check runs on, and says what a worker on v1.15.0 or older may still do.
- Two small test repairs ride along in the same file: the interrupt case leaves `TMPDIR` set for later cases, and its pipe iteration can see its own unreaped subshell.
- The round is appended to the same plan file as `## Round 2 (after QC round 1)`, Task 3, as #745's plan did.
- `tests/run.sh` fails on `origin/main` too (`agy-spike-fixtures.test.sh`, F29), so Task 3's proof is "no other file fails".

Round 3, after `qc.md` round 2. My calls, made without a question:

- F3 holds and is the plan's: rounds 1-2 limited the goal to worker calls, and the criterion is not limited. I chose to meet the criterion as written, not to narrow it; the engineer can reverse that at the draft. The fix is one helper, `upd_hush`, on the three calls in the update run that put a stderr redirect on a shell function (`upd_fetch`, `upd_find_running_home`, and `upd_resolve`, where nothing can be lost today). A search of the whole script found no other such call in the run.
- Tried in a scratch copy with the planned test (bash 5.3): TERM and INT during the download and during the login lookup give exit 143 and 130 with the cleanup error on stderr; today's code gives the same exits and no error.
- F4 and F5 ride along: `upd_clone_behind` treats a failed `git status` as not clean, and the `pipe` iteration redirects with an `exec` of its own.
- The new test's `rm` prints its error and still removes, so the exit status stays 130 or 143. A cleanup command that fails outright is still the later work named above.
- The round is appended to the same plan file as `## Round 3 (after QC round 2)`, Task 4. The footprint's files do not change.
- `tests/run.sh` passed whole in QC round 2, so the proof is exit 0 again.
- No agy review: no cue was typed and `CODEO_REVIEW_DEFAULT` is unset. `engineering:system-design` and `engineering:architecture` were not needed.

## Outcome

Plan: `docs/plans/2026-12-31-update-check-index-interrupt-stderr-758.md`, approved by the engineer 2026-12-31 as drafted. Shape: an implementation plan, two tasks, one pull request; no reference doc.

Decisions:

- `--check` uses `git --no-optional-locks status` in the host home checkout and in the home container's. Rejected: exporting `GIT_OPTIONAL_LOCKS=0`, which `docker exec` does not pass on.
- The run's stderr is kept on a spare descriptor and restored in `upd_cleanup`. Rejected: removing the group redirect in `upd_remote` (leaves the four call-site redirects), and restoring in `upd_remote_stop` only (a later exit path could lose errors again).
- Left out of scope: the exit status and the skipped second removal when a cleanup command itself fails (see Notes).

Documentation: `docs/updating.md` (one sentence replaced) and `changelog.d/758.md`. `codeo help update` and `codeo.1` do not change. Intake left nothing open.

### Round 2

2026-12-31
(send-back from qc.md round 1)

Plan: `docs/plans/2026-12-31-update-check-index-interrupt-stderr-758.md`, section "Round 2 (after QC round 1)", Task 3, approved by the engineer 2026-12-31 as drafted.

Decisions:

- The kept stderr descriptor exists only around the worker calls (`upd_workers` and the hint's probe loop), and the call's job closes its copy before `ssh` starts. Rejected: keeping the run-wide descriptor and closing it on named calls (every later child that can linger would need the same), and opening it inside `upd_remote` (the caller's redirect is already in effect there).
- The `docs/updating.md` sentence is limited to the machine the check runs on, and names what a worker on v1.15.0 or older may still do.

Documentation: `docs/updating.md` (the same paragraph); `changelog.d/758.md` needs no new bullet.

### Round 3

2027-01-01
(send-back from qc.md round 2)

Plan: `docs/plans/2026-12-31-update-check-index-interrupt-stderr-758.md`, section "Round 3 (after QC round 2)", Task 4, approved by the engineer 2027-01-01. One sentence of the draft that miscounted the redirected calls was reworded when it was added; the task is as drafted.

Decisions:

- The second criterion is met as written, not narrowed: a new `upd_hush` runs a shell function with stderr dropped while the run's stderr is kept, on the three calls outside the worker calls (`upd_fetch`, `upd_find_running_home`, `upd_resolve`). Rejected: narrowing the criterion to worker calls with a follow-up issue, running the function in a subshell (the caller reads variables it sets), and keeping the descriptor for the whole run (QC round 1 F1).
- `upd_clone_behind` treats a failed `git status` as not clean (F4); the `pipe` iteration of the interrupt test redirects with an `exec` of its own (F5).

Documentation: `changelog.d/758.md` (second bullet). `docs/updating.md`, `codeo help update` and `codeo.1` do not change.

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers.manifest, .devcontainer/codeo, tests/codeo-command-update-2.test.sh, tests/codeo-command-update-3.test.sh, docs/updating.md, changelog.d/758.md, docs/plans/2026-12-31-update-check-index-interrupt-stderr-758.md
wiki:       none
exclusive:  none
sequenced:  beside #757 — .devcontainer/codeo, templates/containers/.devcontainer/codeo, templates/containers.manifest, tests/codeo-command-update-3.test.sh, docs/updating.md (implement.md Q1); beside #759 — changelog.d/759.md (qc.md Q1); beside #757 — tests/codeo-command-update-2.test.sh (qc.md Q2)
```

## Log

- 2026-12-31 — draft presented for review: .codeo/758/plan-draft.md · cost: codeo 1.15.0 · 4m · fable-5-2 130k in + 1.6M cached / 22k out · time: model 3m41s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m49s · on linux-x86_64
- 2026-12-31 — planned: docs/plans/2026-12-31-update-check-index-interrupt-stderr-758.md; engineering skills not needed · cost: codeo 1.15.0 · 9m · fable-5-2 134k in + 2.2M cached / 25k out · sonnet-5-6 128k in + 167k cached / 2k out · time: model 4m24s · tools 0m08s · network 0m10s · engineer 4m47s · idle 0m00s · wall 9m29s · on linux-x86_64
- 2026-12-31 — round 2 draft presented for review: .codeo/758/plan-draft.md · cost: codeo 1.15.0 · 2m · fable-5-2 300k in + 955k cached / 11k out · time: model 1m56s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m03s · on linux-x86_64
- 2026-12-31 — planned: docs/plans/2026-12-31-update-check-index-interrupt-stderr-758.md (round 2); engineering skills not needed · cost: codeo 1.15.0 · 3m · fable-5-2 302k in + 1.3M cached / 12k out · sonnet-5-6 31k in + 607k cached / 3k out · time: model 2m18s · tools 0m07s · network 0m14s · engineer 0m44s · idle 0m00s · wall 3m23s · on linux-x86_64
- 2027-01-01 — round 3 draft presented for review: .codeo/758/plan-draft.md · cost: codeo 1.15.0 · 4m · fable-5-2 176k in + 2.2M cached / 21k out · time: model 3m32s · tools 0m24s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m56s · on wsl2-x86_64
- 2027-01-01 — planned: docs/plans/2026-12-31-update-check-index-interrupt-stderr-758.md (round 3); engineering skills not needed · cost: codeo 1.15.0 · 7m · fable-5-2 180k in + 2.6M cached / 22k out · sonnet-5-6 174k in + 212k cached / 3k out · time: model 4m05s · tools 0m28s · network 0m06s · engineer 2m21s · idle 0m00s · wall 7m00s · on wsl2-x86_64
