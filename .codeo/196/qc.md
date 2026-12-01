# Issue #196 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/196 |
| Branch | `feat/196-own-expire-shared-environment-leases` |
| Updated | 2026-12-01 |

## Where this stands

Round 1 stopped at step 2 on an overlap with #256 (Q1). No build, suite, criterion or review has run yet. Answer Q1, then run `/codeo:qc` again.

## Questions

### Q1 — #256 also changes `tests/live-signal.test.sh`: proceed, sequence, or re-scope?

**Why it matters:** `overlap.sh 196` printed

```
256	tests/live-signal.test.sh
```

#256 is on `fix/256-close-239-243-code-test` (assignee kbajpai, step `qc`: round 2 clear, waiting on `/codeo:close`). Its footprint lists `tests/live-signal.test.sh`. This branch also changes that file, in `4ae1f67`: the signal ref moves to `refs/codeo/live/104/alice/testbox`, and the web-branch checks move to the per-login path, with a new `web_ref_carol`. #256's change adds `rc=$(cat "$scratch_root/rc")` after each `run_settings` call, and `run_settings` writes the status to a file. `git merge-tree HEAD origin/fix/256-close-239-243-code-test` merges cleanly (exit 0). The two edits touch different lines of the same cases. Whichever branch merges second takes the other's lines with `/codeo:close`'s base sync, and its tests need to run again on the merged file.

This file is also outside the plan's footprint. Step 6 will record that separately.

**Options:**
- **A. Proceed and coordinate (my pick).** Grade this branch as it stands now. If #256 merges first, the next sync brings its lines in, and `/codeo:close` sees the moved base.
- **B. Sequence after #256.** Wait for #256 to merge, then run qc again on the merged tree.
- **C. Re-scope.** Take the change to `tests/live-signal.test.sh` out of this branch. That would break its cases, because the signal ref path has changed.

**Answer:**
A, proceed and coordinate (the engineer: "Go with your pick", 2026-12-01).

## Notes

- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `git merge-base HEAD origin/main` = f8d43bca4877d6a247bd33301b6171c367d140ac.

## Outcome

_Pending_

## Log

- 2026-12-01 — round 1 stopped at step 2: Q1 raised (overlap with #256 on `tests/live-signal.test.sh`) · cost: codeo 1.0.14 · 0m · opus-5-5 90k in + 574k cached / 2k out
