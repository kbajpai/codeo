# Issue #642 — init

| | |
|---|---|
| Issue | [#642](https://github.com/kbajpai/codeo/issues/642) — init.test.sh fails when the caller environment selects the agy engine |
| Step | init |
| Branch | `fix/642-init-test-sh-fails-when` |
| Owner | `kbajpai` |
| Base | `main` at `3e4d94822555b43e83d0fa2d0ac9e4c8e9acde47` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/642-init-test-sh-fails-when` off `main` at `3e4d94822555b43e83d0fa2d0ac9e4c8e9acde47`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** `tests/init.test.sh` fails whenever the caller's environment selects the `agy` engine. `an_unattended_run_adopts_another_project` expects `doctor` to fail exactly `plugin-pin`, `plugin-allow` and five `ruleset` rows. In agy mode there is also `fail superpowers`, because the test's scratch `HOME` holds no agy plugin.  **Steps to reproduce** (main at ab7bce75): 
- **Acceptance Criteria:**
  - [ ] `tests/init.test.sh` passes with `CODEO_HOST_MODE=agy` set by the caller.
  - [ ] `tests/init.test.sh` passes with `ANTIGRAVITY_AGENT=1` set by the caller.
- **Out of Scope:** - The same kind of leak through git configuration variables, covered by #624.
- **Unresolved Questions:** None.
- **Branch:** `fix/642-init-test-sh-fails-when` off `origin/main` (`3e4d94822555b43e83d0fa2d0ac9e4c8e9acde47`).
- **Adopted Intake Dossier:** `.codeo/642/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch fix/642-init-test-sh-fails-when off main at 3e4d94822555b43e83d0fa2d0ac9e4c8e9acde47 · cost: unavailable · time: unavailable
