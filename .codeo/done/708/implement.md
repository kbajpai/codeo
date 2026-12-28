# Issue #708 — implement

| | |
|---|---|
| Issue | [#708](https://github.com/kbajpai/codeo/issues/708) — fix(tests): make tests/run.sh pass in the gate's container runner, without network or caller environment |
| Branch | `fix/708-container-tests-no-network-env` |
| Updated | 2026-12-28 |

## Where this stands

Implementation complete and verified against `shellcheck`, all four offline proxy checks, and the four-way `tests/meta.test.sh` environment matrix. Running `bash tests/gate-container-real.sh` under real Docker `--network=none` flags and independent QC review next.

## Questions

None.

## Notes

- Added missing `ensure_home` base script stubs/copies in isolated test directories without altering `.devcontainer/codeo`, `scripts/gate.sh`, or skipping any test case.
- Unset `CODEO_IMAGE_DOCKERFILE_SHA256`, `CODEO_IMAGE_REF`, `CLAUDE_CONFIG_DIR`, and `GH_CONFIG_DIR` at the top of `tests/meta.test.sh`.

## Outcome

Implemented all changes in `docs/plans/708-container-tests-no-network-env.md`:

- `tests/container-runtime.test.sh`: added executable `codeo-sandbox.sh` stub in `setup_runtime_case` alongside `codeo-host.sh` and `codeo-track.sh`.
- `tests/pool-scheduling.test.sh`: added executable `codeo-sandbox.sh`, `codeo-host.sh`, and `codeo-track.sh` stubs in both `t_codeo_issue_auto_dispatches_when_controller_marked_fallback` and `t_codeo_issue_and_serve_hosts_agree_on_controller_role`.
- `tests/ui.test.sh`: added executable `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, and `codeo-track.sh` stubs in `t_codeo_serve_live_progress_and_stdout_exit`.
- `tests/worktree-pool.test.sh`: copied `$repo/.sbx/codeo-sandbox.sh` into `$chome/codeo-sandbox.sh` in `t_pool_issue_start_forwards_all_four_flags_and_handles_older_host`.
- `tests/meta.test.sh`: unset `CODEO_IMAGE_DOCKERFILE_SHA256`, `CODEO_IMAGE_REF`, `CLAUDE_CONFIG_DIR`, and `GH_CONFIG_DIR` at test startup.

## Log

- 2026-12-28 — implemented plan #708 and verified offline + meta env matrix · cost: unavailable
