# Issue #628 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/628 |
| Branch | `fix/628-codeo-list-silently-drops-worktree` |
| Updated | 2026-12-25 |

## Where this stands

Round 1 QC clear. Diff audit, targeted test suites, `containers.sh --check`, `shellcheck.sh`, and `dossier-check.sh` all pass. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

2026-12-25

- Graded base: `15bfaf46b3db630ca5f303ac5ed2984eebf39db8`
- Commit graded: `49f8ffd64005b653326c066f234b5bd93824ff97`
- Suites verified:
  - `bash scripts/containers.sh --check` — pass (all managed files `ok`)
  - `bash tools/shellcheck.sh` — pass
  - `bash tests/worktree-pool.test.sh` — pass (`9 cases passed`)
  - `bash tests/codeo-command.test.sh` — pass (`all cases passed`)
  - `bash tests/containers.test.sh` — pass (`all cases passed`)
  - `bash tests/manpage.test.sh` — pass (`all cases passed`)
  - `bash tests/man-embed.test.sh` — pass (`all cases passed`)
  - `bash tests/codeo-help.test.sh` — pass (`all cases passed`)
- Diff audit (`git diff origin/main...HEAD`):
  - `templates/containers/.devcontainer/codeo` (`cmd_list`, `help_text list`, embedded `codeo_man_page`) and `templates/containers/.devcontainer/codeo.1` cleanly report worktree listing failures via `warn_listing "worktrees"` with stderr captured separately (signal-safe `mktemp` cleanup restoring `prog_trap_default`, plus `2>&1` fallback), keep container/volume/sandbox/pool rows, exit `1` on failure (normal and `--pool-rows`), and leave successful output unchanged.
  - Bash 3.2 and BSD/macOS portable; all comments within 120 columns; rendered `.devcontainer/codeo`, `.devcontainer/codeo.1`, and `templates/containers.manifest` in sync.
  - Blocking findings: none.

| Acceptance Criterion | Verdict | Evidence |
|---|---|---|
| When the worktree listing fails, `codeo list` prints a warning and exits non-zero. | Met | `cmd_list()` calls `warn_listing "worktrees" "$wt_err"` and sets `failed=1` (returns 1); verified in `t_list_worktree_down` and `t_list_real_worktree_script_failure`. |
| Container and sandbox rows still appear. | Met | `cmd_list()` still lists docker containers/volumes, sbx sandboxes, and pool rows when `wt_failed=1`; verified in `t_list_worktree_down` and `t_list_real_worktree_script_failure`. |
| A test covers it. | Met | `t_list_worktree_down` (6 subcases in `tests/codeo-command.test.sh`) and `t_list_real_worktree_script_failure` (4 subcases against real `codeo-worktree.sh` in `tests/worktree-pool.test.sh`) all pass. |

- Documentation pages changed under `docs/`: none (plan doc added in `docs/plans/`; CLI help text and `codeo.1` updated).
- **Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25 — QC round 1: clear (diff audit, containers --check, shellcheck, and 6 targeted test suites green); forwarded to `/codeo:close` · cost: unavailable · time: unavailable
