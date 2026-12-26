# Issue #629 — init

| | |
|---|---|
| Issue | [#629](https://github.com/kbajpai/codeo/issues/629) — The `codeo rm` sandbox hint says unpushed commits are kept when some are lost |
| Step | init |
| Branch | `fix/629-codeo-rm-sandbox-hint-says` |
| Owner | `kbajpai` |
| Base | `main` at `709aac8a0cca71d6714dfaa625a4c9531639f1b1` |
| Started | 2026-12-25 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/629-codeo-rm-sandbox-hint-says` off `main` at `709aac8a0cca71d6714dfaa625a4c9531639f1b1`.

## Questions

None.

## Notes

- 2026-12-25 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** When `codeo rm <N>` refuses a sandbox over unsaved work, it says `--force` removes it and "its unpushed commits are kept". Only commits on branches are kept. Stashes and commits on a detached HEAD are not.
- **Acceptance Criteria:**
  - [ ] The hint names stashes and detached-HEAD commits as not kept.
  - [ ] A test pins the wording.
- **Out of Scope:** - Changing what `--force` keeps.
- **Unresolved Questions:** None.
- **Branch:** `fix/629-codeo-rm-sandbox-hint-says` off `origin/main` (`709aac8a0cca71d6714dfaa625a4c9531639f1b1`).
- **Adopted Intake Dossier:** `.codeo/629/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-25 — initialized: branch fix/629-codeo-rm-sandbox-hint-says off main at 709aac8a0cca71d6714dfaa625a4c9531639f1b1 · cost: unavailable · time: unavailable
