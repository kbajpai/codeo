# Issue #309 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/309 |
| Branch | `docs/309-tighten-wording-notes-left-over` |
| Owner | kbajpai |
| Updated | 2026-12-08 |

## Where this stands

Round 1 stopped at step 2: merging `origin/main` into the branch conflicts in five managed files, so the merge was aborted and the tree is as it was. Sent back to `/codeo:implement` to merge the base and resolve the conflicts. Nothing is open here.

## Questions

None.

## Notes

- `origin/main` gained #314 (`16e5836`, removes the empty `.PP` in the man page's ENVIRONMENT section and stamps the managed files to 28) and #310 (`6207949`, rulesets) since this branch was cut. This branch stamps the same files 28 then 29, hence the conflict.

## Outcome

### Round 1 — 2026-12-08

**Commands.**

`bash .../scripts/sync-main.sh --abort-on-conflict` — exit 2:

    sync-main: conflict: .devcontainer/codeo
    sync-main: conflict: .devcontainer/codeo.1
    sync-main: conflict: templates/containers.manifest
    sync-main: conflict: templates/containers/.devcontainer/codeo
    sync-main: conflict: templates/containers/.devcontainer/codeo.1

`git log --oneline HEAD..origin/main`:

    16e5836 fix: remove the empty .PP in the codeo man page's ENVIRONMENT section and check for it without a renderer (#314) (#320)
    6207949 fix: apply the checked-in rulesets so doctor's ruleset-review, ruleset-bypass and ruleset-branches pass (#319)

`origin/main`'s `templates/containers/.devcontainer/codeo.1` stamp: `codeo-template: 28`; this branch's: `29`. `origin/main` also changed `tests/manpage.test.sh` (+37/-1), which merged without a conflict but must be re-checked beside this branch's three new assertions.

`overlap.sh 309` printed nothing (exit 0). `scope.sh origin/main HEAD`: `suite.shell=true`. No build, suite, criterion or review ran: the pass stopped at step 2.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Each sentence named above reads correctly against the code it describes, with the code location checked. | not yet checkable — pass stopped at step 2 | — |
| No behaviour changes; only docs, the man page template if it carries the sentence, and any test that pins a changed sentence. | not yet checkable — pass stopped at step 2 | — |
| `bash tests/run.sh` passes apart from failures that exist on the base commit. | not yet checkable — pass stopped at step 2 | — |

**Documentation check.** Not reached.

**Findings.**

- F1 — blocking, `/codeo:implement`'s: the branch does not merge with `origin/main`. The five generated or managed files above conflict because #314 restamped them (to 28) after this branch's Task 5 and fix commit restamped them (28, then 29). Resolve by merging `origin/main` (`sync-main.sh`), taking `origin/main`'s side of the conflicted managed files, re-applying this branch's one-line edit to `templates/containers/.devcontainer/codeo.1` (the `CODEO_OWNER` entry) on top of #314's version, then running `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force` for the next stamp (29), and checking `tests/manpage.test.sh` holds both #314's new case and this branch's three assertions. Never hand-edit the generated files. The plan's Global Constraints foresaw this ("whichever pull request merges second rebases, re-runs the three commands above and takes the higher stamp").

No issue filed.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-08 — round 1: stopped at step 2 (conflict with origin/main in 5 managed files), sent back to /codeo:implement · cost: codeo 1.1.0 · 0m · opus-5-5 253k in + 564k cached / 3k out
