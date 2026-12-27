# Issue #681 — init

| | |
|---|---|
| Issue | [#681](https://github.com/kbajpai/codeo/issues/681) — fix(gate): tests fail on the remote Linux worker (SIGINT ignored, no origin/main) |
| Step | init |
| Branch | `fix/681-fix-gate-tests-fail-remote` |
| Owner | `kbajpai` |
| Base | `main` at `d0e489a6c1dd12495d37bdd580aa56610f2577dc` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/681-fix-gate-tests-fail-remote` off `main` at `d0e489a6c1dd12495d37bdd580aa56610f2577dc`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** On a remote Linux worker, `tests/run.sh` fails in `gate`, `gnu-free-intake-lease`, `home-sync-overlays`, `init-overlay`, `intake-lease` and `role-guard`, on `main` as well as on a pull request. All pass in a normal checkout. 
- **Acceptance Criteria:**
  - [ ] A suite run by `gate-linux.sh` receives SIGINT with its default disposition.
  - [ ] `overlay.sh` reads base-branch overlays in the worker's checkout.
  - [ ] The gate's table names the suite that failed.
- **Out of Scope:** None specified.
- **Unresolved Questions:** None.
- **Branch:** `fix/681-fix-gate-tests-fail-remote` off `origin/main` (`d0e489a6c1dd12495d37bdd580aa56610f2577dc`).
- **Adopted Intake Dossier:** `.codeo/681/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch fix/681-fix-gate-tests-fail-remote off main at d0e489a6c1dd12495d37bdd580aa56610f2577dc · cost: unavailable · time: unavailable
