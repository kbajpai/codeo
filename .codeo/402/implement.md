# Issue #402 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/402 |
| Branch | `feat/402-install-codeo-host-command-man` |
| Updated | 2026-12-15 |

## Where this stands

Round 1. The lock, the plan (`docs/plans/2026-12-15-install-host-command-402.md`, committed in `2727f97`) and the base (`origin/main` already merged) are checked. No task is started: `overlap.sh 402` found two overlaps with #416, a workflow that pushed its footprint after this plan was approved. Q1-Q2 were answered *proceed and coordinate*: go on beside it.

## Questions

### Q1 — `glob:.devcontainer/README.md`: proceed beside #416, sequence after it, or re-scope?

**Why it matters:** #416 (branch `feat/416-improve-codeo-meta-pool-role`, assignee kbajpai, step `init`, waiting on its plan questions Q4-Q5) lists `.devcontainer/README.md` in its footprint, and so does this plan (Task 6). This plan rewrites only the install one-liner under *Installing the `codeo` command* (line ~252); #416 is about `codeo meta` and the pool role, so its edits are most likely in other sections. The answer decides whether Task 6 touches that file or leaves it, and whether this branch waits.
**Options:** proceed and coordinate (recommended: the two edits are in different sections and git merges them) · sequence after #416 · re-scope (drop `.devcontainer/README.md` from this plan and leave its one-liner for later).

**Answer:** Proceed & Coordinate for both

### Q2 — `glob:tests/script-help.test.sh`: proceed beside #416, sequence after it, or re-scope?

**Why it matters:** #416 also lists `tests/script-help.test.sh`. This plan changes two lines in it (Task 1: the `install.sh` environment list at line 80 and its reader at line 86); #416 most likely edits the `codeo-host.sh` entries. The answer decides whether Task 1 edits the file now.
**Options:** proceed and coordinate (recommended: different lines, a clean merge) · sequence after #416 · re-scope (leave `CODEO_HOME` out of the `install.sh` environment list, which the help text would then contradict).

**Answer:** Proceed & Coordinate for both

## Notes

- `exclusive:` is `none` in this plan, so no lease is involved. #359 and #420 share no path with this plan.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-15 — Q1-Q2 raised · cost: codeo 1.1.1 · 1m · sonnet-5-5 18k in + 773k cached / 3k out · time: model 0m06s · tools 0m24s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m30s · on linux-x86_64
