# Issue #366 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/366 |
| Branch | `feat/366-run-shellcheck-ci-add-macos` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

Round 1. The plan (`docs/plans/2026-12-13-shellcheck-ci-macos-366.md`) is committed, the branch already contains `origin/main`, and no task is started. Q1 (overlap with #379) is answered: proceed and coordinate. Tasks run through `superpowers:subagent-driven-development` on the `sonnet` subagent model.

## Questions

### Q1 — #379 (`feat/379-make-codeo-open-attach-vs`, kbajpai, at `init`) changes three of the same paths: proceed beside it, wait for it, or re-scope?

The overlap check printed three lines against #379, and this one question covers all three: `glob:.devcontainer/codeo`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`. #379's footprint also lists the `codeo-container.sh`, `codeo.1` and `devcontainer.json` templates, which this plan does not touch. #379's own plan.md is still waiting on its Q5 and Q6.

**Why it matters:** Task 3 edits the `codeo` template at lines 103, 910, 1002, 1279, 1899 and 2990, and #367 (already answered beside, plan Q8) edits it too. The manifest and the stamp line conflict whichever merges second, fixed by re-running `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force`; #379 also changes `codeo.1`, so the man-page copy embedded in `codeo` moves too, and `man-embed.sh` regenerates it. Waiting would hold Task 3, and the green `tests` check that needs it, behind a workflow that has not finished planning.
**Options:** proceed and coordinate: implement as planned and the second to merge re-runs the three commands above (recommended) · sequence after #379: implement Task 3 once it has merged · re-scope: drop the `codeo` template fixes from this issue.

**Answer:**
Proceed and coordinate with #379 (as recommended, matching #379's Q5) — edits don't collide, and whoever merges second resolves the embedded man page and manifest stamps mechanically via `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, and `bash scripts/containers.sh --force`.

## Notes

- Role check passed; lock verified; `sync-main.sh`: the branch already contains `origin/main`.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-13 — Q1 raised (overlap with #379) · cost: codeo 1.1.1 · 1m · sonnet-5-5 18k in + 932k cached / 3k out · time: model 0m07s · tools 0m25s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m32s · on linux-x86_64
