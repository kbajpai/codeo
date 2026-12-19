# Issue #495 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/495 |
| Branch | `fix/495-stop-doctor-skipping-base-branch` |
| Updated | 2026-12-19 |

## Where this stands

The pull request is open and waiting on the engineer's review and merge. Running `/codeo:close` again after the merge cleans up. Nothing is open.

## Questions

None.

## Notes

- 2026-12-19 — `base-moved.sh 495` printed `docs/release-checklist.md` (exit 3) before the pull request opened: #501 (#392) merged after QC graded this branch and changed lines 103-105 of that file, while this branch changed lines 70-84. `git merge-tree` is clean and no workflow overlaps. The skill checks the moved base in Phase 2, so the next run of `/codeo:close` reads it again and, if it still prints the path, sends the branch back to `/codeo:implement` as a `— base moved` round.

## Outcome

### Round 1 — pull request opened

2026-12-19

#502 https://github.com/kbajpai/codeo/pull/502

Opened on `qc.md` round 1, verdict clear (`**Verdict: clear — forward to /codeo:close.**`). No override. The dossier was archived to `.codeo/done/495/` and pushed before the pull request opened.

## Log

- 2026-12-19 — archived the dossier, opened #502; board: In review on #495 · cost: codeo 1.4.0 · 1m · sonnet-5-5 42k in + 2.3M cached / 7k out · time: model 0m56s · tools 0m07s · network 0m11s · engineer 0m00s · idle 0m00s · wall 1m14s · on linux-x86_64
