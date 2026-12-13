# Issue #377 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/377 |
| Branch | `feat/377-reduce-token-consumption-accumulated-codeo` |
| Updated | 2026-12-13 |

## Where this stands

Round 1 stopped at step 2: merging `origin/main` conflicts with #372's merge (`e472b6a`). The merge was aborted and the tree is as before. Sent back to `/codeo:implement` to merge `origin/main` and resolve the two files.

## Questions

None.

## Notes

- No engine cue: the review would be Claude's alone. It was not reached.
- No shared environment, no invariants file, no `qc/invariants-extra` or `qc/wiki-rules` overlay (exit 3).

## Outcome

### Round 1 — 2026-12-13

`bash scripts/sync-main.sh --abort-on-conflict` exited 2:

```
sync-main: conflict: docs/review-engine.md
sync-main: conflict: tests/review.test.sh
```

`origin/main` gained `e472b6a fix: tell agy the staged file paths and forbid shell commands in review prompts (#372) (#395)`, which changes both files (`docs/review-engine.md` +8/-5 lines in all, `tests/review.test.sh` +155). These are the overlap Q7 of `plan.md` answered *proceed and coordinate … rebase on whichever merges first*.

Ran before the stop, for the record:
- `overlap.sh 377`: nothing printed, exit 0.
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths `.codeo/377/*.md`, `.rgignore`, `changelog.d/377.md`).
- `overlap.sh --outside 377`: `tests/doctor.test.sh`, `tests/readme.test.sh`.

| # | Acceptance criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Repeat triage reads no dossier scanned before; one new merge scans only the new one | not yet checkable — pass stopped at step 2 | — |
| 2 | Triage's lookups no longer load all closed issue bodies | not yet checkable — pass stopped at step 2 | — |
| 3 | Broad ripgrep and glob searches skip `.codeo/done/` and `docs/plans/`; reads and scripts unchanged | not yet checkable — pass stopped at step 2 | — |
| 4 | `review.sh manifest` and `run` leave `plansDir` out; an input plan is still sent | not yet checkable — pass stopped at step 2 | — |
| 5 | Documented, tested pruning without a `qc-verdict.sh` failure or a lost issue | not yet checkable — pass stopped at step 2 | — |
| 6 | `bash tests/run.sh` passes and `shellcheck` is clean | not yet checkable — pass stopped at step 2 | — |

Findings:
- **F1 — blocking — `/codeo:implement`'s.** The branch conflicts with `origin/main` in `docs/review-engine.md` and `tests/review.test.sh` (#372 merged first). Merge `origin/main`, keep both changes in each file (this branch's `plansDir` sentence and test block, #372's staged-paths text and tests), commit the merge, and re-run `review.test`.
- **F2 — non-blocking — `/codeo:implement`'s.** The branch changes `tests/doctor.test.sh` and `tests/readme.test.sh`, which the footprint does not list (`overlap.sh --outside`). Both are recorded deviations in `implement.md`. The plan has one round, so this does not block, but the next footprint written for this branch must list them.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-13 — round 1: stopped at step 2 (conflict with #372 on main), back to /codeo:implement · cost: codeo 1.1.1 · 1m · opus-5-5 341k in + 739k cached / 3k out · time: model 0m27s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m34s · on linux-x86_64
