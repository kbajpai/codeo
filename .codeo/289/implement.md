# Issue #289 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/289 |
| Branch | `fix/289-harden-codeo-update-refuse-any` |
| Updated | 2026-12-07 |

## Where this stands

The plan `docs/plans/2026-12-07-harden-codeo-update-289.md` is committed (`fa45301`) and the branch already contains `origin/main`. Q1 (the overlap with #299) is answered: proceed and coordinate. Tasks are being dispatched.

## Questions

### Q1 — Overlap with #299: seven files shared, including `codeo`, `codeo.1` and `tests/codeo-command.test.sh`

**Why it matters:** #299 (`fix/299-codeo-serve-authorize-refuses-pool`, assignee kbajpai, at `init`, waiting on `/codeo:plan`, no changed files yet) pushed a footprint after this plan's Q6 and Q7 were answered. It lists seven files this plan also changes: `glob:.devcontainer/README.md`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1` and `glob:tests/codeo-command.test.sh`. Neither is an exclusive resource, so nothing locks. Q6 settled the same shape for #292 as *proceed and coordinate*, so the answer decides whether the same rule is applied to #299 and recorded in the footprint's `sequenced:` line, or whether this round waits.
**Options:**
- **A — proceed and coordinate (my pick).** As for #292: whichever branch merges second rebases, re-runs `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `--force`, and re-runs the suite. #299's edits concern `codeo serve authorize` and the pool, a different part of `codeo` from `cmd_update`.
- **B — sequence after #299.** Nothing of #299 is built yet and it waits on its own plan, so this would hold the round for an unknown time.
- **C — re-scope.** Drop the `.devcontainer/README.md` edits from Task 7; the code files still overlap, so it removes one of seven.

**Answer:**
Proceed & Coordinate (the engineer, in the session on 2026-12-07): option A, proceed and coordinate.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-07 — Q1 raised (overlap with #299) · cost: codeo 1.1.0 · 1m · sonnet-5-5 16k in + 1.4M cached / 3k out
