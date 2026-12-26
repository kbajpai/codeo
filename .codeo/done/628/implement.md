# Issue #628 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/628 |
| Branch | `fix/628-codeo-list-silently-drops-worktree` |
| Updated | 2026-12-25 |

## Where this stands

Implementation complete. Ready for QC.

## Questions

None.

## Outcome

Implemented `docs/plans/2026-12-25-list-worktree-failure-628.md` with zero deviations:

- `templates/containers/.devcontainer/codeo`: updated `cmd_list()` to capture `codeo-worktree.sh` stderr separately via `mktemp "${TMPDIR:-/tmp}/@CODENAME@-wt-err.XXXXXX"` (with signal-safe `EXIT`/`INT`/`TERM` trap cleanup restoring `prog_trap_default`, plus a `2>&1` fallback if `mktemp` fails). On non-zero exit, `wt_out` is cleared, `wt_failed=1` is recorded (preventing the missing-programs check from masking worktree failures), `warn_listing "worktrees" "$wt_err"` prints the warning and the script's first error line to stderr, container/volume/sandbox/pool rows still print, and `cmd_list()` exits `1` (including in `--pool-rows` mode). On success, stdout and stderr behavior are unchanged.
- Updated `help_text` (`list` DESCRIPTION and EXIT STATUS), `cmd_list` comments, and `templates/containers/.devcontainer/codeo.1` to document worktree listing failures alongside docker and sbx; embedded via `bash tools/man-embed.sh` and stamped/rendered via `bash scripts/containers.sh --stamp && --force && --check`.
- Added `t_list_worktree_down` in `tests/codeo-command.test.sh` (6 subcases: multi-line stderr with container + sandbox rows, partial stdout + stderr failure, silent empty failure, neither docker nor sbx installed, `--pool-rows` failure, and success with stray stderr) and `t_list_real_worktree_script_failure` in `tests/worktree-pool.test.sh` (real `codeo-worktree.sh` invalid root, real worktree dir with failing `gh` + docker down, working success case, and help/man-page assertions).
- Added `changelog.d/628.md`.
- Verified `tests/worktree-pool.test.sh`, `tests/codeo-command.test.sh`, `tests/containers.test.sh`, `tests/manpage.test.sh`, `tests/man-embed.test.sh`, `tests/codeo-help.test.sh`, `scripts/containers.sh --check`, and `tools/shellcheck.sh` — all passing.

## Log

- 2026-12-25 — implemented: docs/plans/2026-12-25-list-worktree-failure-628.md (targeted tests, containers --check, and shellcheck green) · cost: unavailable · time: unavailable
