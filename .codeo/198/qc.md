# Issue #198 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/198 |
| Branch | `feat/198-stop-run-files-intake-drafts` |
| Updated | 2026-11-29 |

## Where this stands

Round 1 stopped at step 2: `overlap.sh 198` found a new overlap with #233 on `README.md`, raised as Q1. The sync was clean (`sync-main: the branch already contains origin/main`). Nothing has been built, run or graded yet; once Q1 is answered, `/codeo:qc` resumes from this file.

## Questions

### Q1 — Overlap with #233 on `README.md`: how do the two branches coexist?

**Why it matters:** `overlap.sh 198` printed `233	README.md`. #233 (branch `docs/233-make-codeo-command-s-help`, assignee kbajpai, step `qc (working)`, its QC round 1 sent back to `/codeo:implement`, waiting on the engineer for its `implement.md` Q1) changes `README.md` in nine hunks (lines 27-313, 659 and 736 of the base). This branch changes one line, 333 (`/codeo:issue`'s draft path, `new-<slug>/` to `new-<slug>.<login>/`). The nearest #233 hunk ends about 20 lines above it, so git should merge the two without a conflict. `README.md` is also not in this plan's footprint, so #233 was never told this branch would touch it. That gap is checked at step 6.

- *Proceed and coordinate*: grade this branch as it is. Whichever merges second picks up the other's `README.md` through its sync with `main`. Recommended: the edits are one line and about 20 lines apart, and #233 is not ready to merge.
- *Sequence after #233*: hold this QC pass until #233 merges, then grade on top of it.
- *Re-scope*: drop the `README.md` line from this branch and leave the stale draft path for a follow-up. The README would then name a draft path the code no longer writes.

**Options:** proceed and coordinate (recommended) · sequence after #233 · re-scope.

**Answer:**

## Notes

None.

## Outcome

_Pending_

## Log

- 2026-11-29 — Q1 raised (overlap with #233 on README.md) · cost: 0m · opus-5-5 85k in + 430k cached / 2k out
