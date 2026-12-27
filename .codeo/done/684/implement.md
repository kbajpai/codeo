# Issue #684 — implement

| | |
|---|---|
| Issue | [#684](https://github.com/kbajpai/codeo/issues/684) — fix(serve): codeo issue ignores the pool's implicit fallback default for the controller |
| Branch | `fix/684-fix-serve-codeo-issue-ignores` |
| Updated | 2026-12-27 |

## Where this stands

Implementation complete and targeted tests + static checks pass. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- All changes stay within the declared `### Footprint` in `.codeo/684/plan.md`.
- Verified TDD red phase reproduced the exact failures: `default` mode on a controller with workers in `pool.conf` and no `controller_role`/`priority` in `serve.conf` ran locally with the legacy `#405` note instead of dispatching through `codeo-pool.sh`, and a comments-only `pool.conf` also printed the local-start note.

## Outcome

Implemented all tasks from `docs/plans/684-codeo-issue-controller-fallback-default.md`:

1. **Aligned `codeo issue` with `codeo-pool.sh`'s implicit controller fallback default (`templates/containers/.devcontainer/codeo`, rendered to `.devcontainer/codeo`):**
   - Added `pool_has_workers` (ignoring CR, blank lines, and `#` comments to match `pool_lines` / `has_workers` in `codeo-pool.sh`) and reused it in both `cmd_issue` and `list_pool_has_hosts`.
   - Added `controller_is_fallback` (first-match `serve.conf` parsing matching `conf_value` and `effective_priority` / `tier_label` in `codeo-pool.sh`): returns true (fallback) when `controller_role=fallback`, or valid `priority > 10`, or neither `controller_role=active` nor valid `priority <= 10` is set; returns false (active) when `controller_role=active` (without `priority > 10`) or valid `priority <= 10` (without `controller_role=fallback`).
   - Updated `cmd_issue` to dispatch container/worktree starts through `codeo-pool.sh pick` + `start` whenever `serve_role == controller`, `pool_has_workers` succeeds, `CODEO_ISSUE_QUIET_POOL_NOTE` is unset, and `controller_is_fallback` succeeds — unless `--host local` is explicitly passed. Kept the local-start pool note only when the controller is explicitly kept active alongside workers.
2. **Documentation & changelog (`templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `.devcontainer/codeo.1`, `.devcontainer/README.md`, `changelog.d/684.md`):**
   - Updated `codeo issue --help`, `codeo.1` (`codeo issue` and `codeo serve`, all input lines `<= 80` bytes), `.devcontainer/README.md`, and `changelog.d/684.md` to document the implicit fallback default, note the behavior change for existing pools without config edits, and state how to opt out (`codeo serve set local --active`, `controller_role=active`, `priority <= 10`, or `--host local`).
   - Ran `bash tools/man-embed.sh` and `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
3. **Tests (`tests/fixtures/codeo-command-lib.sh`, `tests/codeo-command.test.sh`, `tests/pool-scheduling.test.sh`):**
   - Extended `pool_stub` with `pick` and `start` support.
   - Replaced the legacy `#405` default-local test in `tests/codeo-command.test.sh` with `t_issue_dispatches_to_pool_by_default_on_a_controller` and `t_issue_notes_the_local_start_when_controller_is_active`, and added a comments-only `pool.conf` assertion to `t_issue_prints_no_note_without_a_pool`.
   - Added `t_codeo_issue_and_serve_hosts_agree_on_controller_role` in `tests/pool-scheduling.test.sh` verifying agreement between `codeo serve hosts` and `codeo issue` across `default`, `fallback`, `active`, `prio10`, `prio11`, `host_local`, `no_workers`, and `comments_only`.

## Log

- 2026-12-27 — implemented #684 fix, docs, changelog, and regression tests · cost: unavailable
