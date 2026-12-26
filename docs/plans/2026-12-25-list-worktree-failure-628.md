# Report worktree listing failures in `codeo list` (#628)

## Problem

In `templates/containers/.devcontainer/codeo` (`cmd_list()`), `codeo-worktree.sh list --pool-rows` is currently invoked with stderr discarded (`2>/dev/null`) and any non-zero exit status ignored (`|| wt_out=""`). When worktree listing fails (for example, `gh` auth fails while reading the worktree owner or `CODEO_WORKTREE_ROOT` is invalid), `codeo list` silently drops worktree rows and exits 0, making workspaces holding unsaved work look as if they do not exist.

Both `templates/containers/.devcontainer/codeo` (`help_text list`) and `templates/containers/.devcontainer/codeo.1` also explicitly document the old silent behavior (`a failure to list worktrees is silent`) and omit worktrees from the `EXIT STATUS` failure list.

## Design

1. **Capture worktree listing errors without polluting stdout** in `cmd_list()` (`templates/containers/.devcontainer/codeo`):
   - Track `wt_failed=0`, `wt_err=""`, and a temporary error file `wt_errf` created via `mktemp "${TMPDIR:-/tmp}/@CODENAME@-wt-err.XXXXXX" 2>/dev/null` (guarded by `EXIT`/`INT`/`TERM` traps that preserve `prog_spin_stop`, restored with `prog_trap_default` immediately after `rm -f "$wt_errf"`).
   - If `mktemp` succeeds, run `codeo-worktree.sh` with `2>"$wt_errf" </dev/null`. On non-zero exit, read `wt_err` from `"$wt_errf"` (falling back to `"$wt_out"` if stderr was empty), clear `wt_out=""`, and set `wt_failed=1`. On success, stdout (`wt_out`) remains completely clean and stderr is discarded, leaving successful output unchanged.
   - If `mktemp` fails (e.g. unwritable `TMPDIR`), fall back to `2>&1 </dev/null`: on non-zero exit, save `wt_err=$wt_out`, clear `wt_out=""`, and set `wt_failed=1`.
   - When `wt_failed=1`, allow `cmd_list` to proceed past the `"neither docker nor sbx is installed: nothing to list"` gate (`((wt_active || wt_failed))`) so a worktree listing failure on a host without docker or sbx is reported with its own reason rather than masked by the missing-programs message. When `codeo-worktree.sh` succeeds with empty output (e.g. no worktrees directory), `wt_failed=0` and `wt_active=0`, preserving the existing `neither docker nor sbx is installed` behavior.
   - At the worktree-row merge point (after docker rows and before `--pool-rows` return and `sbx` rows), if `((wt_failed))`, call `warn_listing "worktrees" "$wt_err"` and set `failed=1`. This matches `warn_listing "docker containers"`, `warn_listing "docker volumes"`, and `warn_listing "sbx sandboxes"`:
     - Prints `codeo: could not list worktrees` on stderr, followed by the script's first error line indented by two spaces (when non-empty).
     - Still prints container, volume, sandbox, and pool rows.
     - Suppresses `"no issue containers or sandboxes"` when no rows remain (`elif ((!failed))`).
     - Returns exit status `1` (both in normal mode and `--pool-rows` mode).

2. **Update help text, comments, and man page**:
   - `templates/containers/.devcontainer/codeo`: update `help_text` (`list` DESCRIPTION and EXIT STATUS) and `cmd_list` comment so worktree listing failures are documented consistently with docker and sbx.
   - `templates/containers/.devcontainer/codeo.1`: replace `a failure to list worktrees is silent.` in `codeo list` DESCRIPTION and include worktrees in `EXIT STATUS` (`1`).
   - Run `bash tools/man-embed.sh` to refresh the embedded `codeo_man_page` heredoc in `templates/containers/.devcontainer/codeo`.
   - Run `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` to update rendered `.devcontainer/codeo`, `.devcontainer/codeo.1`, and `templates/containers.manifest`.

3. **Tests (TDD, Bash 3.2 & BSD/macOS portable)**:
   - `tests/codeo-command.test.sh`: add `t_list_worktree_down` covering:
     1. Failing `codeo-worktree.sh` (multi-line stderr) alongside docker container and sbx sandbox rows -> exit 1, container + sandbox rows printed, stderr is `codeo: could not list worktrees\n  <first line>`.
     2. Failing `codeo-worktree.sh` that prints a partial stdout row before failing with stderr -> exit 1, partial worktree row dropped, stderr reports the stderr reason (not the stdout row).
     3. Failing `codeo-worktree.sh` with empty stderr and empty docker/sbx -> exit 1, empty stdout (no `"no issue containers or sandboxes"`), stderr is `codeo: could not list worktrees`.
     4. Failing `codeo-worktree.sh` when neither docker nor sbx is installed -> exit 1, reports worktree warning instead of `"neither docker nor sbx is installed"`.
     5. `codeo list --pool-rows` with failing `codeo-worktree.sh` and a docker container -> exit 1, container row emitted, stderr warns about worktrees.
     6. Succeeding `codeo-worktree.sh` alongside container and sandbox rows (even with stray stderr) -> exit 0, empty stderr, unchanged output with all three kinds.
   - `tests/worktree-pool.test.sh`: add `t_list_real_worktree_script_failure` exercising `codeo list` end-to-end against the real `codeo-worktree.sh` (invalid `CODEO_WORKTREE_ROOT`, real worktree directory with failing `gh`, and working success case, plus help/man-page checks).

4. **Changelog**:
   - Add `changelog.d/628.md`.

## Verification

- `bash tests/codeo-command.test.sh` (with `ANTIGRAVITY_*` / `AGY_*` / `JETSKI_*` stripped)
- `bash tests/worktree-pool.test.sh`
- `bash tests/containers.test.sh`
- `bash tests/manpage.test.sh`
- `bash tests/man-embed.test.sh`
- `bash tests/codeo-help.test.sh`
- `bash scripts/containers.sh --check`
- `bash tools/shellcheck.sh`
- `bash scripts/dossier-check.sh .codeo/628`
