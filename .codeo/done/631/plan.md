# Issue #631 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/631 |
| Branch | `fix/631-engine-mode-leftovers-unreported-user` |
| Updated | 2026-12-25 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/2026-12-25-engine-mode-leftovers-631.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-engine-mode-leftovers-631.md`.

Decisions:

- Pass `--engine` (`claude`, `agy`, or `both`) matching whichever host plugin(s) are stale in `upd_sync_plugin` inside `templates/containers/.devcontainer/codeo`, so updating a stale `agy` plugin never touches Claude Code or silently adds a user-scope Claude install.
- Add an optional `--quiet` flag to `engine_resolve` in `templates/containers/.devcontainer/codeo` and pass it from `cmd_update` when `-q` / `--quiet` is active, suppressing the informational `agy`-only `PATH` notice while preserving errors.
- Unset `CODEO_HOST_MODE` in `do_start` and `do_start_worktree` in `templates/containers/.devcontainer/codeo-serve.sh` so a stray session variable cannot override the saved engine, and search `CODEO_SERVE_HOME`, `$script_dir`, `CODEO_HOME`, and `$(default_home)` for the saved `engine` file in `sync_env_args` inside `templates/containers/.devcontainer/codeo-container.sh` so a service installed from another codeo home sees the machine's saved engine.
- Correct the three documentation inaccuracies in `docs/review-engine.md`, `.devcontainer/README.md`, and `docs/troubleshooting.md`.
- Re-stamp and render container templates via `scripts/containers.sh --stamp && --force && --check`, add `changelog.d/631.md`, and add tests in `tests/codeo-command-update-2.test.sh`, `tests/serve.test.sh`, and `tests/cmd-mode.test.sh`.

Documentation pages changed under `docs/`: `docs/review-engine.md`, `docs/troubleshooting.md` (plus `.devcontainer/README.md`).

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo-serve.sh, .devcontainer/codeo, .devcontainer/codeo-container.sh, .devcontainer/codeo-serve.sh, templates/containers.manifest, docs/review-engine.md, .devcontainer/README.md, docs/troubleshooting.md, tests/codeo-command-update-2.test.sh, tests/serve.test.sh, tests/cmd-mode.test.sh, changelog.d/631.md, docs/plans/2026-12-25-engine-mode-leftovers-631.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-25 — planned: docs/plans/2026-12-25-engine-mode-leftovers-631.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable
