# Issue #420 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/420 |
| Branch | `fix/420-fix-flaky-8-second-timing` |
| Updated | 2026-12-15 |

## Where this stands

The plan (`docs/plans/2026-12-15-deterministic-fingerprint-walk-bound-420.md`) is committed and the branch already contains `origin/main`. `overlap.sh` found one overlap with #359 on `tests/wiki-fingerprint.test.sh`; Q1 is answered (proceed and coordinate). Tasks are being built.

## Questions

### Q1 — #359 also edits `tests/wiki-fingerprint.test.sh`: proceed, sequence or re-scope?

**Why it matters:** `overlap.sh` prints `359	glob:tests/wiki-fingerprint.test.sh`. #359 (`feat/359-record-agy-tokens-duration-review`, assignee kbajpai, at `init`, waiting on its plan.md Q4) lists `tests/wiki-fingerprint.test.sh` in its plan's footprint, among `scripts/review.sh`, `scripts/usage.sh`, `scripts/clock.sh` and its tests, with `exclusive: skill:init`. It has no changed paths on its branch yet. Our change rewrites two cases of that file (the helpers after `touch_list` and the two `fast` assertions), so a later edit of the same file by #359 conflicts if it touches the same lines, and git merges it cleanly if it touches other cases. Nothing here is an `exclusive` resource: `skill:init` is not ours.

**Options:**

- **(a) Proceed and coordinate** (recommended): our change is three small hunks in one file and is finished first (it starts now, #359 is still waiting on its plan); whichever merges second rebases, and the pull request body says so. Cost: a possible conflict for #359.
- **(b) Sequence after #359:** wait until #359 merges, then implement. Cost: this issue blocks for as long as #359 takes, with no gain unless #359 rewrites the same cases.
- **(c) Re-scope:** drop the sibling case's conversion (Task 2), halving the edit. Cost: criterion 3 then depends on the 15-second bound.

**Answer:**
(a) Proceed and coordinate. (The engineer's words, "Proceed & Coordinate"; recorded here by the skill.) Whichever of #359 and #420 merges second rebases; the pull request body says so.

## Notes

- 2026-12-15 — `sync-main.sh`: the branch already contains `origin/main`.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-15 — Q1 raised · cost: codeo 1.1.1 · 1m · sonnet-5-5 19k in + 610k cached / 3k out · time: model 0m06s · tools 0m24s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m30s · on linux-x86_64
