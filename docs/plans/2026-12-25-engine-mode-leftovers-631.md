# Engine-mode leftovers: unreported user-scope install, `-q` notice, host service engine and docs (#631)

## Goal

Fix the four engine-mode leftovers recorded from #568 QC (F11, F12, F14, F15, F17, F18) and `implement.md`:

1. **`codeo update` plugin engine scoping (F11):** When syncing stale host plugins, pass `--engine` matching whichever engine(s) are stale (`claude`, `agy`, or `both`) to `install.sh` so updating a stale `agy` plugin never touches Claude Code or silently adds a user-scope Claude plugin alongside a project-scope one.
2. **`codeo update -q` silence on `agy`-only hosts (F12):** Suppress the informational `codeo: engine: agy, because agy is on PATH and claude is not...` notice when `codeo update` runs with `-q` / `--quiet`, while continuing to report errors (such as an invalid saved `engine` file).
3. **Host service engine resolution (F18 + #568 `implement.md`):**
   - Drop any stray `CODEO_HOST_MODE` in `codeo-serve.sh` (`do_start` and `do_start_worktree`) so a service host's sshd environment cannot override the saved engine.
   - Let `codeo-container.sh`'s `sync_env_args` locate the saved `engine` file across `CODEO_SERVE_HOME`, `$script_dir`, `CODEO_HOME`, and `default_home` (in that order) so a service installed from another codeo home or a repo checkout still honors the machine's saved engine.
4. **Documentation fixes (F14, F15, F17):**
   - `docs/review-engine.md`: update the `codeo's hooks under agy are a guard, not a boundary` bullet to reflect the agy 1.6.3 installed-plugin probe (matching `.devcontainer/README.md` and the findings doc) instead of saying installed-plugin hooks were not observed.
   - `.devcontainer/README.md`: add `[--engine claude\|agy]` to the `codeo home` row of the command table.
   - `docs/troubleshooting.md`: update `plugin-pin` to document `agy` lookup (`plugin.json` in `agy`'s plugins folder) and that in an `agy` container any mismatch in either direction names `CODEO_HOST_MODE=agy bash .devcontainer/scripts/plugins.sh` (and `--engine agy` on a host when older).

## Out of Scope

- Both-engine failure handling when updating both Claude and `agy` plugins (#626).
- Editing the released changelog entry for #568.

## Tasks

### Task 1: Pass `--engine` matching stale plugins in `upd_sync_plugin` (F11)
- Edit `templates/containers/.devcontainer/codeo`:
  - In `upd_sync_plugin()`, compute `eng` (`both`, `claude`, or `agy`) and progress label `what` (`plugins`, `Claude plugin`, or `agy plugin`) from `cur` and `agy`.
  - Pass `--engine "$eng"` to `install.sh --plugin-only --version "$tag" --engine "$eng"`.
- Tests in `tests/codeo-command-update-2.test.sh`:
  - Update existing `install.sh` call assertions to expect `--engine claude` and `--engine agy`.
  - Add cases proving:
    - Updating a stale `agy` plugin alongside a current project-scope Claude plugin passes `--engine agy` and adds no user-scope Claude install (including an end-to-end check against real `install.sh` or stub verifying Claude is never called / `installed_plugins.json` untouched).
    - Updating a stale Claude plugin alongside a current `agy` plugin passes `--engine claude`.
    - Updating when both Claude and `agy` plugins are stale passes `--engine both`.

### Task 2: Suppress the `agy`-only PATH notice under `codeo update -q` (F12)
- Edit `templates/containers/.devcontainer/codeo`:
  - Add an optional `--quiet` second parameter to `engine_resolve <flag-or-empty> [--quiet]` that suppresses only the informational PATH-fallback notice (preserving error messages and exit 2 on invalid values).
  - Pass `${upd_quiet:+--quiet}` from `cmd_update`.
- Tests in `tests/codeo-command-update-2.test.sh`:
  - Add a case running `codeo update -q` and `codeo update --quiet` on an `agy`-only host (with `agy` on `PATH`, no `claude`, no saved `engine` file, no `CODEO_HOST_MODE`) confirming stdout and stderr are both empty on exit 0, while an invalid saved `engine` file still prints an error and exits 2.

### Task 3: Drop stray `CODEO_HOST_MODE` in `codeo-serve.sh` and search saved `engine` across homes in `codeo-container.sh` (F18)
- Edit `templates/containers/.devcontainer/codeo-serve.sh`:
  - Add `-u CODEO_HOST_MODE` to `env` in `do_start` and `do_start_worktree`.
- Edit `templates/containers/.devcontainer/codeo-container.sh`:
  - In `sync_env_args()`, when `CODEO_HOST_MODE` is unset or empty, read the first readable non-empty `engine` file from `${CODEO_SERVE_HOME:-}`, `$script_dir`, `${CODEO_HOME:-}`, and `$(default_home)` (Bash 3.2 portable).
  - Update the `CODEO_HOST_MODE` help entry and `sync_env_args` comment to match.
- Tests:
  - In `tests/serve.test.sh`: log `CODEO_HOST_MODE` in the stub `codeo-container.sh` and verify `do_start` and `do_start_worktree` drop a stray `CODEO_HOST_MODE` from the service host's environment.
  - In `tests/cmd-mode.test.sh`: verify `codeo-container.sh` picks up a saved `engine` file from `CODEO_SERVE_HOME`, `CODEO_HOME`, or `default_home` when `$script_dir` has none (e.g., service installed from another home or checkout), while an explicit `CODEO_HOST_MODE=claude` or closer `engine` file takes precedence.

### Task 4: Fix the three documentation pages (F14, F15, F17)
- `docs/review-engine.md`: update the `codeo's hooks under agy are a guard, not a boundary` bullet to reflect the installed stand-in plugin `PreToolUse` hook observed in print mode (agy 1.6.3) while noting the real installed `codeo` plugin's hooks were not run end to end.
- `.devcontainer/README.md`: add `[--engine claude\|agy]` to the `codeo home` row in the command table.
- `docs/troubleshooting.md`: update `**plugin-pin.**` to document `agy`'s plugin version source and that inside an `agy` container any mismatch (older or newer) names `CODEO_HOST_MODE=agy bash .devcontainer/scripts/plugins.sh` (and `--engine agy` on a host when older).

### Task 5: Re-stamp templates, add changelog, verify
- Run `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
- Add `changelog.d/631.md`.
- Run targeted test suites (with `ANTIGRAVITY_*`, `AGY_*`, `JETSKI_*` stripped), `bash scripts/containers.sh --check`, and `bash tools/shellcheck.sh`.
