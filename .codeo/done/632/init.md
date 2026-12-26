# Issue #632 — init

| | |
|---|---|
| Issue | [#632](https://github.com/kbajpai/codeo/issues/632) — Man page, help and tab completion gaps left after the #606 overhaul |
| Step | init |
| Branch | `docs/632-man-page-help-tab-completion` |
| Owner | `kbajpai` |
| Base | `main` at `709aac8a0cca71d6714dfaa625a4c9531639f1b1` |
| Started | 2026-12-25 |
| Board | In progress |

## Where this stands

Initialized on branch `docs/632-man-page-help-tab-completion` off `main` at `709aac8a0cca71d6714dfaa625a4c9531639f1b1`.

## Questions

None.

## Notes

- 2026-12-25 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** - `codeo gate <Tab>` offers neither `run` nor `config`. - `codeo(1)` has no `DOCKER_HOST` entry, does not explain the `serve hosts` `STATUS` values, and has small `EXIT STATUS` 4 and `CODEO_HOME` default gaps. - Two help texts omit "otherwise" in the `CODEO_CONTEXT` sentence. - `.devcontainer/README.md` and `docs/troubleshooting.md` leave `sync` out of the controller-only verbs.
- **Acceptance Criteria:**
  - [ ] Tab completion offers `run` and `config` after `codeo gate`.
  - [ ] The listed page, help and docs gaps are fixed and `mandoc -T lint` stays silent.
  - [ ] CI fails on a lint warning rather than skipping.
- **Out of Scope:** - Behaviour changes to any command.
- **Unresolved Questions:** None.
- **Branch:** `docs/632-man-page-help-tab-completion` off `origin/main` (`709aac8a0cca71d6714dfaa625a4c9531639f1b1`).
- **Adopted Intake Dossier:** `.codeo/632/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-25 — initialized: branch docs/632-man-page-help-tab-completion off main at 709aac8a0cca71d6714dfaa625a4c9531639f1b1 · cost: unavailable · time: unavailable
