# Issue #409 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/409 |
| Branch | `feat/409-speed-up-split-slowest-monolithic` |
| Updated | 2026-12-13 |

## Where this stands

Round 1 stopped at step 2: `overlap.sh 409` printed an overlap with #408 not yet raised in this issue's dossiers (Q1). No verdict is written while it is open. The sync found the branch already contains `origin/main` (merge base `56f0b673af3f541a1d3e60d1024fdaaf9c140e5f`).

## Questions

### Q1 — #408 also edits `CONTRIBUTING.md`: proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh 409` printed

```
408	CONTRIBUTING.md
408	glob:CONTRIBUTING.md
```

#408 (branch `feat/408-shard-ci-test-runs-schedule`, assignee kbajpai, step `implement`, waiting on `/codeo:qc`) adds a paragraph about `--shard`, `--list` and `tests/weights.tsv` to the tests section of `CONTRIBUTING.md` (its hunk at old line 30). This branch adds two paragraphs at old line 44 and one sentence at old line 60. The hunks do not touch the same lines, so git should merge them without a conflict. #408's own footprint already reads `beside #409 — both edit the Tests section of CONTRIBUTING.md, ours as a new paragraph (Q5)`.

A related point that is not an overlap `overlap.sh` reports: #408's new `tests/weights.tsv` names `codeo-command.test.sh 377`, `wiki.test.sh 197` and `release.test.sh 337`. After both merge, those weights describe the old monoliths, and the six `codeo-command*` files and `wiki-fingerprint.test.sh` fall back to the file-size weight. #408's `CONTRIBUTING.md` text calls a stale or missing entry harmless. Whichever branch merges second can refresh the table.

**Options:**

- **(a) Proceed and coordinate** (recommended): this branch goes on as it is. The `CONTRIBUTING.md` hunks are disjoint, and the `tests/weights.tsv` refresh is left to whichever of #408 and #409 merges second.
- **(b) Sequence after #408**: wait for #408 to merge, then sync and re-grade.
- **(c) Re-scope**: drop or move this branch's `CONTRIBUTING.md` text.

**Answer:**

## Notes

Step 2 output, this pass:

- `bash scripts/sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0)
- `git merge-base HEAD origin/main` → `56f0b673af3f541a1d3e60d1024fdaaf9c140e5f`
- `bash scripts/overlap.sh 409` → `408	CONTRIBUTING.md` and `408	glob:CONTRIBUTING.md` (exit 0)

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-13 — Q1 raised · cost: codeo 1.1.1 · 1m · opus-5-5 305k in + 989k cached / 3k out · time: model 0m28s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m36s · on linux-x86_64
