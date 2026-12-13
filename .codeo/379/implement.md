# Issue #379 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/379 |
| Branch | `feat/379-make-codeo-open-attach-vs` |
| Updated | 2026-12-13 |

## Where this stands

Round 1, before any task. The plan (`docs/plans/2026-12-13-codeo-open-attach-vscode-379.md`) is committed and the branch already contains `origin/main`. Two new overlaps appeared since planning, because #381 and #387 have since written their footprints; Q1 and Q2 are answered (proceed and coordinate with both); the first task is next.

## Questions

### Q1 — #381 (`fix/381-preserve-docker-desktop-cli-plugins`, kbajpai, at `init`, waiting on its own plan questions) also changes `glob:.devcontainer/README.md` and `glob:templates/containers.manifest`. How do we proceed?

**Why it matters:** this plan edits `.devcontainer/README.md` in Task 5 (the command table, the cmd-mode paragraph, the environment table and a new section) and re-stamps `templates/containers.manifest` in Task 6. #381 changes `codeo-serve.sh` and documents it in the same README, so the README hunks differ; the manifest lines it re-stamps are `codeo-serve.sh`'s, not the ones this plan re-stamps (`codeo`, `codeo-container.sh`, `codeo.1`).
**Options:** *proceed and coordinate* (recommended: different hunks, and the stamp lines are resolved mechanically with `bash scripts/containers.sh --stamp` and `--force`) · *sequence after #381* · *re-scope*.

**Answer:**
Proceed and coordinate with #381 (matching #381's Q10): different sections of `.devcontainer/README.md` and different rows in `templates/containers.manifest`.

### Q2 — #387 (`fix/387-close-remaining-gaps-codeo-track`, kbajpai, at `init`, waiting on its own plan questions) also changes `glob:.devcontainer/README.md` and `glob:templates/containers.manifest`. How do we proceed?

**Why it matters:** the same two files as Q1, from #387's `codeo-track.sh` work. Its README hunk and its manifest line (`codeo-track.sh`) differ from this plan's.
**Options:** *proceed and coordinate* (recommended) · *sequence after #387* · *re-scope*.

**Answer:**
Proceed and coordinate with #387 (matching #387's Q7): different sections of `.devcontainer/README.md` and different rows in `templates/containers.manifest`.

## Notes

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-13 — Q1-Q2 raised · cost: codeo 1.1.1 · 1m · sonnet-5-5 18k in + 879k cached / 3k out · time: model 0m06s · tools 0m25s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m31s · on linux-x86_64
