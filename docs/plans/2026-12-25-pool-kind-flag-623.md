# Implementation Plan: Respect `--container` on Pool Hosts (`#623`)

## Problem

When a pool host holds an issue's worktree (`codeo-pool.sh holder` prints `<host> worktree`, setting `holder_kind=worktree`), `codeo` overrides an explicit `--container` / `--runtime container` flag (`kind_flag=container`):

1. `pool_run()` (`templates/containers/.devcontainer/codeo`) checks `[[ "$kind_flag" == worktree || "$holder_kind" == worktree ]]` and appends `--runtime worktree` even when `kind_flag == container`, causing `codeo rm <N> --container` (and `--force`), `codeo shell <N> --container`, and `codeo done <N> --container` to send `--worktree` to the pool host and delete or enter the worktree.
2. `cmd_open()` checks `[[ "$holder_kind" == worktree || "$kind_flag" == worktree ]]` and enters the remote `open-path` worktree branch even when `kind_flag == container`.
3. Help texts (`shell`, `open`, `rm`, `done`) and `codeo.1` still document the broken override behavior.

## Changes

1. **Code (`templates/containers/.devcontainer/codeo`):**
   - In `pool_run()`, change the worktree runtime condition to:
     ```bash
     if [[ "$kind_flag" == worktree || ( -z "$kind_flag" && "$holder_kind" == worktree ) ]]; then
         pargs+=(--runtime worktree)
     fi
     ```
     so an explicit `--container` / `--runtime container` (`kind_flag=container`) never adds `--runtime worktree`, letting `codeo-pool.sh run` pass `--container` to the remote host. Unflagged (`kind_flag=""`) and `--worktree` (`kind_flag=worktree`) remain unchanged.
   - In `cmd_open()`, change the remote pool worktree condition to:
     ```bash
     if [[ "$kind_flag" == worktree || ( -z "$kind_flag" && "$holder_kind" == worktree ) ]]; then
     ```
     so `codeo open <N> --container` skips remote worktree `open-path` and exits 1 with `open does not support pool hosts`.
2. **Help & Man Page (`templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`):**
   - Update `shell`, `open`, `rm`, and `done` help descriptions in `codeo` and the matching `codeo.1` paragraph to state that explicit `--container` / `--worktree` / `--runtime` is passed to the pool host as given (failing when the host holds only the other kind, with `--force` too for `rm`, and exiting 1 with `open does not support pool hosts` for `open --container`).
   - Run `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` to keep `.devcontainer/codeo`, `.devcontainer/codeo.1`, and `templates/containers.manifest` in sync.
3. **Tests (`tests/worktree-pool.test.sh` & `tests/codeo-command.test.sh` / `tests/manpage.test.sh`):**
   - Add end-to-end tests with real `codeo` + `codeo-pool.sh` + stubbed `ssh` executing real `codeo` on the simulated pool host proving:
     - `rm <N> --container`, `rm <N> --runtime container`, and `rm <N> --container --force` with only a worktree on the pool host never send `--worktree`, exit non-zero, and leave the worktree intact.
     - With both a container and a worktree on the pool host, `rm <N> --container` removes the container and leaves the worktree intact.
     - `shell <N> --container` sends `--container` (never `--worktree`).
     - `open <N> --container` never calls `open-path` / VS Code for the worktree and exits 1 reporting `open does not support pool hosts`.
     - Unflagged and `--worktree` invocations of `rm`, `shell`, and `open` continue acting on the worktree as before, and `done <N> --container` forwards `--container`.
   - Assert updated help and man-page text no longer claim `--container` acts on a pool host's worktree.
4. **Changelog (`changelog.d/623.md`):**
   - Add a `Fixed` fragment for `#623`.

## Verification

- `bash scripts/containers.sh --check`
- `bash tools/shellcheck.sh`
- `bash tests/run.sh` (full Linux suite)
- `tests/mac-check.sh` on `studio.lan` (macOS Bash 3.2)
- Independent QC review + `scripts/dossier-check.sh` + `scripts/qc-verdict.sh`
