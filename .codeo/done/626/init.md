# Issue #626 — init

| | |
|---|---|
| Issue | [#626](https://github.com/kbajpai/codeo/issues/626) — With both engines installed, a Claude failure stops the `agy` install or update |
| Step | init |
| Branch | `fix/626-both-engines-installed-claude-failure` |
| Owner | `kbajpai` |
| Base | `main` at `ab7bce75d05d8d399a977f8b24f4619df068a2cd` |
| Started | 2026-12-25 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/626-both-engines-installed-claude-failure` off `main` at `ab7bce75d05d8d399a977f8b24f4619df068a2cd`.

## Questions

None.

## Notes

- 2026-12-25 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** In `install.sh` and `codeo update`, a failure in the Claude half exits before `agy` is tried. If `agy` fails after Claude updated, `codeo update` does not say Claude was updated. From #568's review, by reading; not reproduced.
- **Acceptance Criteria:**
  - [ ] With a failing Claude half, the `agy` plugin is still installed or updated.
  - [ ] With a failing `agy` half, the output says Claude was updated.
  - [ ] Both cases are tested with stubs.
- **Out of Scope:** - Single-engine hosts, which behave as before.
- **Unresolved Questions:** None.
- **Branch:** `fix/626-both-engines-installed-claude-failure` off `origin/main` (`ab7bce75d05d8d399a977f8b24f4619df068a2cd`).
- **Adopted Intake Dossier:** `.codeo/626/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-25 — initialized: branch fix/626-both-engines-installed-claude-failure off main at ab7bce75d05d8d399a977f8b24f4619df068a2cd · cost: unavailable · time: unavailable
