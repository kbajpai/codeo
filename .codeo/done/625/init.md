# Issue #625 — init

| | |
|---|---|
| Issue | [#625](https://github.com/kbajpai/codeo/issues/625) — Starting on a pool host silently drops `--engine`, `--rebuild`, `--allow-privileged` and `--verbose` |
| Step | init |
| Branch | `fix/625-starting-pool-host-silently-drops` |
| Owner | `kbajpai` |
| Base | `main` at `15bfaf46b3db630ca5f303ac5ed2984eebf39db8` |
| Started | 2026-12-25 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/625-starting-pool-host-silently-drops` off `main` at `15bfaf46b3db630ca5f303ac5ed2984eebf39db8`.

## Questions

None.

## Notes

- 2026-12-25 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** A start sent to a pool host passes only the issue, branch, project and kind. `codeo-pool.sh` `start` accepts no other flag, and `codeo` sends none. Read from the code on `main` (08abfd8); not run against a real pool.
- **Acceptance Criteria:**
  - [ ] `codeo issue <N> --engine agy` placed on a pool host starts an `agy` container there, or fails saying why.
  - [ ] The same holds for `--rebuild`, `--allow-privileged` and `--verbose`.
  - [ ] Tests cover each flag on the pool path.
- **Out of Scope:** - Loosening the privileged opt-in on any host (see #610). - Pool scheduling (#622).
- **Unresolved Questions:** None.
- **Branch:** `fix/625-starting-pool-host-silently-drops` off `origin/main` (`15bfaf46b3db630ca5f303ac5ed2984eebf39db8`).
- **Adopted Intake Dossier:** `.codeo/625/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-25 — initialized: branch fix/625-starting-pool-host-silently-drops off main at 15bfaf46b3db630ca5f303ac5ed2984eebf39db8 · cost: unavailable · time: unavailable
