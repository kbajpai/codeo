# Issue #308 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/308 |
| Branch | `feat/308-keep-host-tools-out-path` |
| Updated | 2026-12-08 |

## Where this stands

Round 1 resumed after Q1 was answered (proceed and coordinate); it had stopped at step 2 on an overlap question. The sync merged one commit from `origin/main` (#302's merge, `47cb998`), and `overlap.sh 308` then reported #290 on five test files this branch changes. Q1 must be answered before the build, the suites and the review run. Nothing has been graded yet.

## Questions

### Q1 — #290 changes five of this branch's test files: proceed beside it, wait for it, or re-scope?

**Why it matters:** both branches edit the same files, so whichever merges second will have to resolve the conflict. `bash scripts/overlap.sh 308` printed, for #290 (`fix/290-close-authorization-audit-gaps-left`, assignee kbajpai, step `plan (working)`, waiting on `/codeo:implement`):

```
290	glob:tests/codeo-command.test.sh
290	glob:tests/codeo-help.test.sh
290	glob:tests/host-launch.test.sh
290	glob:tests/sandbox.test.sh
290	glob:tests/serve.test.sh
290	tests/codeo-command.test.sh
290	tests/codeo-help.test.sh
290	tests/host-launch.test.sh
290	tests/sandbox.test.sh
290	tests/serve.test.sh
```

#290's own dossier has already answered this pair as `beside #308` (its Q8 and Q10). Its branch has already changed `tests/codeo-command.test.sh` and `tests/serve.test.sh`. In those files this branch only touches a few PATH lines and the lines that source the fixture. None of these files is an exclusive resource.
**Options:**
- **Proceed and coordinate (my pick):** this branch goes to `/codeo:close` as it is. If #290 merges first, `/codeo:close` or `/codeo:implement` merges `main` back in and resolves the few PATH lines. If this branch merges first, #290 picks up the fixture and switches any new PATH line of its own to `$mirror`; `tests/system-path.test.sh` will tell it which lines.
- **Sequence after #290:** this branch waits until #290 merges, then merges `main` and is graded again.
- **Re-scope:** drop the five files from this change. This would leave criterion 1 unmet for four of the eight files.

**Answer:**
Proceed and coordinate (the engineer, in the session on 2026-12-08).

## Notes

- Step 2: `sync-main.sh --abort-on-conflict` printed `sync-main: merged origin/main (1 commit(s))` and exited 0. It merged `47cb998` (#302), which changes no file this branch changes.
- Graded base, once grading runs: `47cb99866015852da008f6de30b8a6372bf188d5`.
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the four dossier files, `CONTRIBUTING.md`, `changelog.d/308.md`).
- `overlap.sh --outside 308` printed nothing and exited 0.
- No invariants file, no environment, no wiki module. The `invariants-extra` and `wiki-rules` overlays both exited 3: none.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-08 — round 1 stopped at step 2: Q1 raised (#290 overlap) · cost: codeo 1.1.0 · 1m · opus-5-5 240k in + 534k cached / 3k out
