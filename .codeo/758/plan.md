# Issue #758 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/758 |
| Branch | `fix/758-fix-update-check-can-refresh` |
| Owner | kbajpai |
| Updated | 2026-12-31 |

## Where this stands

The draft plan is written to `.codeo/758/plan-draft.md` (uncommitted, by rule) and waits for the engineer's approval, a change request or a rejection. No question is open. After approval it becomes `docs/plans/2026-12-31-update-check-index-interrupt-stderr-758.md`, and the footprint check and the outcome follow.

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

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers.manifest, .devcontainer/codeo, tests/codeo-command-update-2.test.sh, tests/codeo-command-update-3.test.sh, docs/updating.md, changelog.d/**, docs/plans/2026-12-31-update-check-index-interrupt-stderr-758.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-31 — draft presented for review: .codeo/758/plan-draft.md · cost: codeo 1.15.0 · 4m · fable-5-2 130k in + 1.6M cached / 22k out · time: model 3m41s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m49s · on linux-x86_64
