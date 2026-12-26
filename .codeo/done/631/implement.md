# Issue #631 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/631 |
| Branch | `fix/631-engine-mode-leftovers-unreported-user` |
| Updated | 2026-12-25 |

## Where this stands

Implemented all five tasks of `docs/plans/2026-12-25-engine-mode-leftovers-631.md`; all targeted suites, `scripts/containers.sh --check`, and `tools/shellcheck.sh` pass. Next: `/codeo:qc`.

## Questions

None.

## Notes

## Outcome

Built all five tasks of `docs/plans/2026-12-25-engine-mode-leftovers-631.md`:

- **`codeo update` plugin engine scoping (F11):** `upd_sync_plugin` in `templates/containers/.devcontainer/codeo` now computes `eng` (`claude`, `agy`, or `both`) from whichever host plugin(s) are stale and passes `--engine "$eng"` to `install.sh --plugin-only --version "$tag"`, preventing an `agy`-only update from touching Claude Code or adding an unreported user-scope Claude install.
- **`codeo update -q` silence on `agy`-only hosts (F12):** `engine_resolve` in `templates/containers/.devcontainer/codeo` now accepts an optional `--quiet` flag passed by `cmd_update` under `-q`/`--quiet`, suppressing the informational `agy`-only `PATH` notice while keeping error reporting intact.
- **Host service engine resolution (F18):** `do_start` and `do_start_worktree` in `templates/containers/.devcontainer/codeo-serve.sh` now unset `CODEO_HOST_MODE` via `env -u CODEO_HOST_MODE`, and `sync_env_args` in `templates/containers/.devcontainer/codeo-container.sh` resolves the saved `engine` file across `CODEO_SERVE_HOME`, `$script_dir`, `CODEO_HOME`, and `$(default_home)` (Bash 3.2 portable).
- **Documentation (F14, F15, F17):** updated `docs/review-engine.md` (installed stand-in plugin `PreToolUse` hook observed in agy 1.6.3 print mode), `.devcontainer/README.md` (`[--engine claude|agy]` in the `codeo home` row), and `docs/troubleshooting.md` (`plugin-pin` behavior under `agy` and `plugins.sh` in `agy` containers).
- **Templates & changelog:** re-stamped and rendered container templates (`scripts/containers.sh --stamp && --force && --check`) and added `changelog.d/631.md`.
- **Tests:** added and updated coverage in `tests/codeo-command-update-2.test.sh`, `tests/serve.test.sh`, and `tests/cmd-mode.test.sh`.

Documentation changed: `docs/review-engine.md`, `.devcontainer/README.md`, `docs/troubleshooting.md`, `changelog.d/631.md`.

Build: `bash -c true` exits 0.

Verification run (with `ANTIGRAVITY_*`, `AGY_*`, `JETSKI_*` stripped):

- `bash scripts/containers.sh --check` — exit 0
- `bash tools/shellcheck.sh` — exit 0
- `bash tests/codeo-command.test.sh` — all cases passed
- `bash tests/codeo-command-update.test.sh` — all cases passed
- `bash tests/codeo-command-update-2.test.sh` — all cases passed
- `bash tests/serve.test.sh` — all cases passed
- `bash tests/serve-portable.test.sh` — all cases passed
- `bash tests/serve-multiproject.test.sh` — all cases passed
- `bash tests/cmd-mode.test.sh` — all cases passed
- `bash tests/agy-host-mode.test.sh` — all cases passed
- `bash tests/containers.test.sh` — all cases passed
- `bash tests/readme.test.sh` — all cases passed

Deviations from the plan: none.

## Log

- 2026-12-25 — implemented: all 5 tasks complete, templates stamped, targeted suites and shellcheck green · cost: unavailable · time: unavailable
