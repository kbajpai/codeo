# Issue #680 — init

| | |
|---|---|
| Issue | [#680](https://github.com/kbajpai/codeo/issues/680) — fix(tests): authz, manpage and worktree-pool test files fail in the dev container |
| Step | init |
| Branch | `fix/680-fix-tests-authz-manpage-worktree` |
| Owner | `kbajpai` |
| Base | `main` at `d0e489a6c1dd12495d37bdd580aa56610f2577dc` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/680-fix-tests-authz-manpage-worktree` off `main` at `d0e489a6c1dd12495d37bdd580aa56610f2577dc`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** In the dev container on `main` at `2dcacd5b`, `bash tests/run.sh authz manpage worktree-pool` fails in all three files.  - `authz.test.sh`: `release_approvers_gate` expects `tools/release.sh --dry-run` as an `sde` to be denied; it exits 0. Cause not established. - `manpage.test.sh`: `mandoc -T lint` reports STYLE lines longer than 80 bytes in both `codeo.1` files.
- **Acceptance Criteria:**
  - [ ] `bash tests/run.sh` exits 0 in the dev container.
  - [ ] `bash tests/mac-check.sh` exits 0 in the dev container.
  - [ ] The issue or its pull request says what made the `authz` case fail.
- **Out of Scope:** - Failures on a remote Linux gate worker.
- **Unresolved Questions:** None.
- **Branch:** `fix/680-fix-tests-authz-manpage-worktree` off `origin/main` (`d0e489a6c1dd12495d37bdd580aa56610f2577dc`).
- **Adopted Intake Dossier:** `.codeo/680/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch fix/680-fix-tests-authz-manpage-worktree off main at d0e489a6c1dd12495d37bdd580aa56610f2577dc · cost: unavailable · time: unavailable
