# Issue #298 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/298 |
| Branch | `docs/298-correct-stale-doc-statements-left` |
| Updated | 2026-12-07 |

## Where this stands

Round 1 stopped at step 2: the base branch moved. #301 merged to `main` (`3299d5a`) and the merge of `origin/main` into this branch conflicts. This is the case Q1 and Q5 of `plan.md` anticipated. Sent back to `/codeo:implement`.

## Questions

None.

## Notes

None.

## Outcome

### Round 1 — 2026-12-07

**Scope.** `sync-main.sh --abort-on-conflict` exited 2; the merge was aborted and the tree is as before:

```
sync-main: conflict: templates/containers.manifest
sync-main: conflict: tests/manpage.test.sh
```

`origin/main` gained `3299d5a docs: document every CODEO_* variable the code reads, and test for it (#301) (#304)`, which changes `templates/containers/.devcontainer/codeo.1` (stamp 18 to 19), `templates/containers/.devcontainer/codeo` (42 to 43), `templates/containers.manifest`, `tests/manpage.test.sh`, `docs/setting-up.md` and `.devcontainer/README.md`. This branch gave the same two templates the same stamps, so the manifest conflicts on both lines. `tests/manpage.test.sh` conflicts on the `cases=( … )` array, where both branches add a case. `overlap.sh 298` printed nothing (exit 0); `overlap.sh --outside 298` printed nothing (exit 0). No `Graded base:` line: nothing was graded.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Every item above is either corrected or reported as already correct. | not yet checkable — pass stopped at step 2 | — |
| 2 | `grep -rn CODEO_OWNER .codeo/overlays templates/overlays` finds no statement that the scripts read it. | not yet checkable — pass stopped at step 2 | — |
| 3 | `.devcontainer/README.md` shows no `codeo-dev:codeo-home` sample output. | not yet checkable — pass stopped at step 2 | — |
| 4 | The man page's list of commands that print `cannot tell who you are` matches what the code does. | not yet checkable — pass stopped at step 2 | — |
| 5 | The test suite passes, including any test that pins a corrected sentence. | not yet checkable — pass stopped at step 2 | — |

**Findings.**

- F1 — blocking, `/codeo:implement`'s: the branch conflicts with `origin/main` in `templates/containers.manifest` and `tests/manpage.test.sh`. Cause: #301 merged first with the same template stamps and a new case in the same `cases=( … )` array. The fix is the one Q1/Q5 recorded: merge `origin/main` (no rebase: history is only added to), keep both `cases=( … )` entries, re-apply this branch's man page sentence on top of #301's page, then `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` (the templates move to 20 and 44) and `bash scripts/containers.sh --force`. `docs/setting-up.md` and `.devcontainer/README.md` merged without conflict, but the merge result must be re-checked for the sentences Tasks 4, 5, 6 and 7 changed.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-07 — round 1: stopped at step 2, conflict with origin/main (#301 merged), back to implement · cost: codeo 1.1.0 · 0m · opus-5-5 217k in + 491k cached / 2k out
