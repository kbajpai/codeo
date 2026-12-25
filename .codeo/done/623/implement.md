# Issue #623 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/623 |
| Branch | `fix/623-codeo-rm-container-removes-pool` |
| Updated | 2026-12-25 |

## Where this stands

Implementation complete and pushed. Ready for `/codeo:qc` (full test suites + independent code review).

## Questions

None.

## Outcome

Implemented `docs/plans/2026-12-25-pool-kind-flag-623.md` with zero deviations:

- `templates/containers/.devcontainer/codeo`: updated `pool_run()` and `cmd_open()` to gate the `holder_kind == worktree` fallback on `-z "$kind_flag"`, so explicit `--container` / `--runtime container` is passed faithfully to pool hosts across `rm`, `shell`, `open`, and `done` while unflagged and `--worktree` invocations keep existing behavior.
- Updated `shell`, `open`, `rm`, and `done` help descriptions and `templates/containers/.devcontainer/codeo.1`, embedded via `bash tools/man-embed.sh`, and stamped/rendered via `bash scripts/containers.sh --stamp && --force && --check`.
- Added two comprehensive Bash 3.2-safe test cases in `tests/worktree-pool.test.sh` (`t_pool_explicit_container_flag_honored_over_worktree_holder` and `t_pool_end_to_end_rm_container_vs_worktree_on_worker`) covering `--container`, `--runtime container`, `--force`, only-worktree, both-container-and-worktree, `shell`, `open`, `done`, unflagged, `--worktree`, and help/man-page text (using separate controller `cbin` and worker `wbin` paths, independent container/volume state, and explicit `ssh` call assertions).
- Added `changelog.d/623.md`.
- Verified targeted suites (`worktree-pool`, `codeo-command*`, `codeo-help`, `manpage`, `man-embed`, `containers`), `scripts/containers.sh --check`, and `tools/shellcheck.sh` — all passing.

## Log

- 2026-12-25 — implemented: docs/plans/2026-12-25-pool-kind-flag-623.md (targeted tests, containers --check, and shellcheck green) · cost: unavailable · time: unavailable
- 2026-12-25 — QC round 1 fix: separated controller/worker docker stubs (`cbin`/`wbin`), fixed `docker volume ls` + container/volume state tracking and `ssh` assertions (B1), added runtime `done 5 --container` check (NB1), and quoted `'done'` for shellcheck SC1010 (NB2) · cost: unavailable · time: unavailable
