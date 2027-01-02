# Issue #785 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/785 |
| Branch | `fix/785-fix-pool-callers-worker-s` |
| Updated | 2027-01-02 |

## Where this stands

Planned in `docs/plans/2027-01-02-785-pool-worker-codeo-lookup.md`, footprint checked (`overlap.sh 785` clean), ready for `/codeo:implement`.

## Questions

None.

## Notes

- Reuses the exact `serve_home` lookup logic (`CODEO_SERVE_HOME`, `CODEO_HOME`, `~/@CODENAME@` when non-git, `${XDG_DATA_HOME:-$HOME/.local/share}/@CODENAME@`) and `valid_conf_path` rules across `codeo`, `codeo-pool.sh`, and `codeo-serve.sh`.
- Preserves the out-of-scope behavior that a shell function or alias named `codeo` in a worker's login profile still wins for `codeo-pool.sh`.

## Outcome

Plan file: `docs/plans/2027-01-02-785-pool-worker-codeo-lookup.md`.

**Decisions:**
- Extend `upd_worker_env` with optional `<limit>` and `<read-only>` arguments so `upd_drift_summary` reads each worker's `serve.conf` `path=` read-only under `UPD_PROBE_LIMIT` (20 s), failing fast on unreachable workers, then calls `upd_remote` with `${upd_env}"$c" --version`.
- Harden `upd_conf_read` with `[ ! -r "$h/serve.conf" ]` so an unreadable `serve.conf` does not fail the probe.
- Add Bash 3.2-safe `worker_conf_path_snippet`, `parse_worker_env`, and `worker_cmd` helpers in `codeo-pool.sh` (and matching `worker_serve_cmd` in `codeo-serve.sh`) so every SSH caller resolves `codeo` in `path=` → login `PATH` → `$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin` order, preserves profile functions/aliases, and runs resolved files with `path=` and install dirs ahead of login `PATH` for macOS Bash 4.3+ safety.
- Update `docs/updating.md`, `templates/containers/.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo` (`help update` and `upd_remote` comment), and `.devcontainer/README.md` to remove the old limitation and document the unified order.

**Documentation changed:** `docs/updating.md`, `templates/containers/.devcontainer/codeo.1` (and `.devcontainer/codeo.1`), `templates/containers/.devcontainer/codeo` (and `.devcontainer/codeo`), `.devcontainer/README.md`, `changelog.d/785.md`.

### Footprint

files: templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-pool.sh, templates/containers/.devcontainer/codeo-serve.sh, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo-pool.sh, .devcontainer/codeo-serve.sh, .devcontainer/codeo.1, .devcontainer/README.md, docs/updating.md, tests/codeo-command.test.sh, tests/codeo-command-update-3.test.sh, tests/codeo-pool.test.sh, tests/serve-multiproject.test.sh, tests/worktree-pool.test.sh, docs/plans/2027-01-02-785-pool-worker-codeo-lookup.md, changelog.d/785.md
wiki: none
exclusive: none
sequenced: none

## Log

- 2027-01-02 — planned: docs/plans/2027-01-02-785-pool-worker-codeo-lookup.md · cost: codeo 1.16.0 · 6m · subagent · time: model 3m00s · tools 3m00s · network 0m00s · engineer 0m00s · idle 0m00s · wall 6m00s · on linux-x86_64
