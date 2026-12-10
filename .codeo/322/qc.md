# Issue #322 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/322 |
| Branch | `docs/322-add-user-facing-github-wiki` |
| Updated | 2026-12-10 |

## Where this stands

Stopped at step 2: the overlap check printed five overlaps with #326 that no question names yet (Q1). Nothing was built, run or reviewed in this pass; no verdict.

## Questions

### Q1 — #326 now lists five files this branch also changes: how do they go together?

**Why it matters:** `overlap.sh 322` printed:

```
326	tests/fixtures/agy/README.md
326	tests/fixtures/agy/pages-sample.json
326	tests/fixtures/agy/pages-spike.txt
326	tests/fixtures/agy/stub-agy.sh
326	tests/review.test.sh
```

#326 is `feat/326-widen-agy-beyond-review-context` (assignee kbajpai; it has changed only its plan, `scripts/spec-tests.sh` and `tests/spec-tests.test.sh` so far). Its footprint lists `tests/fixtures/agy/**` and `tests/review.test.sh`. Plan Q12 already covered `tests/fixtures/agy/**` as a glob, so the first four are the same overlap named file by file. `tests/review.test.sh` is new: this branch changes one line there, the usage line, which gains the `wiki` point. Here is what this branch does to each file:
- `tests/fixtures/agy/README.md`: adds 2 lines, one row per new fixture.
- `pages-sample.json` and `pages-spike.txt`: new files.
- `stub-agy.sh`: adds the `pages` and `pages-write` modes (15 lines, one replaced).
- `tests/review.test.sh`: one line changed.

**Options:**

- **Proceed and coordinate (recommended).** The fixture changes are new files and added lines, and the `review.test.sh` change is one line. Whichever of #322 and #326 merges second resolves at most that one line.
- **Sequence after #326.** Wait for #326 to merge, then merge main into this branch and re-run QC. #326 has only started, so this could take a long time.
- **Re-scope.** Drop the usage-line change from `tests/review.test.sh`. Not recommended: the test pins the usage text `review.sh` prints, and that text now names `wiki`.

**Answer:**
_Pending_

## Notes

- Graded base: not recorded. The pass stopped before grading. The sync printed `sync-main: the branch already contains origin/main` (base 2ca53ba).
- `scope.sh origin/main HEAD`: `suite.shell=true`.

## Outcome

_Pending_

## Log

- 2026-12-10 — stopped at step 2: overlap with #326 raised as Q1 · cost: codeo 1.1.0 · 1m · opus-5-5 191k in + 1.1M cached / 3k out
