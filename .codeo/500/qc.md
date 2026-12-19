# Issue #500 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/500 |
| Branch | `fix/500-codeo-go-aborts-before-starting` |
| Updated | 2026-12-19 |

## Where this stands

Round 1 stopped at step 2 on an overlap with #499 (Q1). The branch was synced with `origin/main` first (one commit merged; it also changed `docs/troubleshooting.md`). Nothing was built, run or reviewed yet. Re-invoke `/codeo:qc` once Q1 is answered.

## Questions

### Q1 — Overlap with #499 on the `codeo` template, its rendered copy and the manifest

**Why it matters:** `overlap.sh 500` printed these overlaps with #499 (branch `feat/499-enhance-codeo-list-codeo-ls`, assignee kbajpai, step `plan`, waiting for `/codeo:implement`): `.devcontainer/codeo`, `glob:.devcontainer/codeo`, `templates/containers.manifest`, `glob:templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo`. #500 already bumps the template's `codeo-template:` stamp from 135 to 136 and rewrites that line of `templates/containers.manifest`. #499 will do the same to the same two lines, so whichever branch merges second conflicts on the stamp and the manifest hash, and must re-run `containers.sh --stamp` and `--force` after merging. Their `cmd_go` and `codeo ls` edits are in different functions. #499's own footprint already records `beside #500` for these files (its Q7, Q8). The answer decides whether this round goes on to a verdict now, or waits.
**Options:** proceed and coordinate (#500 goes on; the second to merge re-stamps) · sequence after #499 (#500 waits for #499 to merge, then re-stamps on top of it) · re-scope (not practical: the fix lives in the template).

**Answer:**
Proceed and coordinate. (Given by the engineer in the conversation, 2026-12-19.)

## Notes

- Sync: `sync-main: merged origin/main (1 commit(s))`, `sync-main: also changed on main: docs/troubleshooting.md`. Merge base after the sync: `6a97f68e6ac4c8fb85fae70905be96bc7b7aae5e`.
- `inflight.sh` could not read origin for the #499 branch at the time of the check (`Could not resolve host: github.com`); the #499 details above come from its footprint as `inflight.sh` printed it.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-19 — Q1 raised (overlap with #499) · cost: codeo 1.4.0 · 1m · opus-5-5 200k in + 238k cached / 1k out · time: model 0m24s · tools 0m07s · network 0m32s · engineer 0m00s · idle 0m00s · wall 1m03s · on linux-x86_64
