# Issue #628 — init

| | |
|---|---|
| Issue | [#628](https://github.com/kbajpai/codeo/issues/628) — `codeo list` silently drops worktree rows when the worktree script fails |
| Step | init |
| Branch | `fix/628-codeo-list-silently-drops-worktree` |
| Owner | `kbajpai` |
| Base | `main` at `15bfaf46b3db630ca5f303ac5ed2984eebf39db8` |
| Started | 2026-12-25 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/628-codeo-list-silently-drops-worktree` off `main` at `15bfaf46b3db630ca5f303ac5ed2984eebf39db8`.

## Questions

None.

## Notes

- 2026-12-25 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** `codeo list` runs `codeo-worktree.sh` with its errors discarded and treats a failure as an empty list. Read from the code on `main` (08abfd8).
- **Acceptance Criteria:**
  - [ ] When the worktree listing fails, `codeo list` prints a warning and exits non-zero.
  - [ ] Container and sandbox rows still appear.
  - [ ] A test covers it.
- **Out of Scope:** - Changing the output when the listing succeeds.
- **Unresolved Questions:** None.
- **Branch:** `fix/628-codeo-list-silently-drops-worktree` off `origin/main` (`15bfaf46b3db630ca5f303ac5ed2984eebf39db8`).
- **Adopted Intake Dossier:** `.codeo/628/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-25 — initialized: branch fix/628-codeo-list-silently-drops-worktree off main at 15bfaf46b3db630ca5f303ac5ed2984eebf39db8 · cost: unavailable · time: unavailable
