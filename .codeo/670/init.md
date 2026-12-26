# Issue #670 — init

| | |
|---|---|
| Issue | [#670](https://github.com/kbajpai/codeo/issues/670) — Add unprivileged bwrap boundary backend, Snap agy guard, and keyring token diagnostic to lib/agy-boundary.sh |
| Step | init |
| Branch | `feat/670-add-unprivileged-bwrap-boundary-backend` |
| Owner | `kbajpai` |
| Base | `main` at `d0eb061d2ec9166e1e073b952010741c08e23655` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `feat/670-add-unprivileged-bwrap-boundary-backend` off `main` at `d0eb061d2ec9166e1e073b952010741c08e23655`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** Running `/codeo:docs wiki` (or `/codeo:implement agy tests`) on a standard Linux host without `NOPASSWD: ALL` sudo fails closed with:  ```text codeo: agy not run: boundary required — sudo — passwordless sudo is not available
- **Acceptance Criteria:**
  - [ ] On a Linux host with unprivileged `bwrap` and without `NOPASSWD` sudo, `boundary_up a` and `boundary_up b` (and `scripts/agy-boundary.sh session|exec|reap` and `scripts/review.sh run --boundary b --require-boundary`) succeed using the `bwrap` backend with zero `sudo` calls.
  - [ ] Inside a `bwrap` boundary run: host `$HOME` and `/run/user/<uid>/bus` are inaccessible; `/opt/codeo-agy/agy` and system directories are read-only; `sudo -n true` is refused; profile `a` allows reading (not writing) `$checkout`; profile `b` hides `$checkout` completely; `$scratch` is writable; symlinked `/etc/resolv.conf` resolves for DNS; and `boundary_down` / `boundary_reap` clean up the throwaway home and state file cleanly.
  - [ ] `CODEO_BOUNDARY_BACKEND=auto|bwrap|os-user` selects the requested backend (rejecting invalid values with exit 2), and `auto` falls back to `os-user` when `bwrap` is unavailable.
  - [ ] Passing a Snap symlink (`agy -> /usr/bin/snap`) fails closed in `tools` with an actionable standalone-CLI message before creating any user or sandbox.
  - [ ] Missing flat token files under `~/.gemini/antigravity-cli/antigravity-oauth-token*` fail closed in `sign-in token` with the `DBUS_SESSION_BUS_ADDRESS=unix:path=/dev/null agy login` guidance.
  - [ ] Unit tests (shimmed `bwrap` + `os-user` + Snap guard + token hint), real unprivileged `bwrap` integration tests (auto-skipped when `bwrap` is unavailable, e.g. macOS), `tests/review-docs.test.sh`, `tests/env-docs.test.sh`, `tools/shellcheck.sh`, and full Linux + macOS `codeo gate` all pass.
- **Out of Scope:** - macOS native sandbox backend (`sandbox-exec` / container VM) — macOS remains unsupported for `--boundary` until a dedicated macOS sandbox backend is designed. - Installing `bwrap` inside dev container images or enabling `SYS_ADMIN` / unconfined user namespaces in Docker dev containers.
- **Unresolved Questions:** None.
- **Branch:** `feat/670-add-unprivileged-bwrap-boundary-backend` off `origin/main` (`d0eb061d2ec9166e1e073b952010741c08e23655`).
- **Adopted Intake Dossier:** `.codeo/670/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch feat/670-add-unprivileged-bwrap-boundary-backend off main at d0eb061d2ec9166e1e073b952010741c08e23655 · cost: unavailable · time: unavailable
