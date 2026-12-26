# Issue #631 — init

| | |
|---|---|
| Issue | [#631](https://github.com/kbajpai/codeo/issues/631) — Engine-mode leftovers: unreported user-scope install, `-q` notice, host service engine and docs |
| Step | init |
| Branch | `fix/631-engine-mode-leftovers-unreported-user` |
| Owner | `kbajpai` |
| Base | `main` at `ab7bce75d05d8d399a977f8b24f4619df068a2cd` |
| Started | 2026-12-25 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/631-engine-mode-leftovers-unreported-user` off `main` at `ab7bce75d05d8d399a977f8b24f4619df068a2cd`.

## Questions

None.

## Notes

- 2026-12-25 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** - `codeo update` with only the `agy` plugin stale runs the installer with no `--engine`, which can also add a project-scope Claude plugin at user scope without saying so. - On an `agy`-only host with no saved engine, `codeo update -q` still prints the engine notice. - A `CODEO_HOST_MODE` in the service host's session beats the saved engine; a service installed from another codeo home does not see it. - Docs: `docs/review-engine.md` says installed-plugin hooks under `agy` were not observed; the `codeo home` row in `.devcontainer/README.md` omits `--engine`; `docs/troubleshooting.md` `plugin-pin` does not mention `plugins.sh` for `agy` containers.
- **Acceptance Criteria:**
  - [ ] Updating a stale `agy` plugin adds no Claude plugin at a new scope unreported.
  - [ ] `codeo update -q` prints nothing on success.
  - [ ] A service start ignores a stray `CODEO_HOST_MODE`, or the docs say it wins.
  - [ ] The three pages are accurate.
- **Out of Scope:** - Both-engine failure handling (its own issue from triage Q4). - The released changelog entry.
- **Unresolved Questions:** None.
- **Branch:** `fix/631-engine-mode-leftovers-unreported-user` off `origin/main` (`ab7bce75d05d8d399a977f8b24f4619df068a2cd`).
- **Adopted Intake Dossier:** `.codeo/631/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-25 — initialized: branch fix/631-engine-mode-leftovers-unreported-user off main at ab7bce75d05d8d399a977f8b24f4619df068a2cd · cost: unavailable · time: unavailable
