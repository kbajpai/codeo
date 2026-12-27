# Issue #681 — implement

| | |
|---|---|
| Issue | [#681](https://github.com/kbajpai/codeo/issues/681) — fix(gate): tests fail on the remote Linux worker (SIGINT ignored, no origin/main) |
| Branch | `fix/681-fix-gate-tests-fail-remote` |
| Updated | 2026-12-27 |

## Where this stands

Implementation complete and targeted tests + shellcheck pass. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- All changes stay within the declared `### Footprint` in `.codeo/681/plan.md`.
- Verified TDD red phase reproduced the exact PR #678 failure mode (`containers | fail`, `shellcheck | pass`, `tests | skip`, missing `stderr-marker-from-tests`, `SIGINT` returning 0 instead of 130, and `overlay.sh` failing without `origin/<base>`).

## Outcome

Implemented all four fixes from `docs/plans/681-fix-gate-remote-linux-worker.md`:

1. **Default `SIGINT` and `SIGQUIT` in `scripts/gate-linux.sh`:** Restored `SIGINT` and `SIGQUIT` to `SIG_DFL` via `perl` (with `python3` fallback) right before `exec bash -c 'set -m ...'`, and added `trap - INT QUIT` before launching host preflight and suite commands.
2. **`origin/<base>` and `origin/HEAD` in worker checkouts (`scripts/gate.sh`, `scripts/gate-linux.sh`):** Passed validated `$gate_base_branch` from `linux_remote_cmd` as an optional 6th argument to `gate-linux.sh` (falling back to `.baseBranch` in `$dir/trusted-config.json`, else `main`). Populated `refs/remotes/origin/<base>` (verified against `$base_sha`) and `refs/remotes/origin/HEAD` in `unpack_ref` (`$dir/main`, `$dir/repo`) and container suite checkouts (`$suite_wt`).
3. **Preserved stderr and accurate failure attribution (`scripts/gate-linux.sh`, `scripts/gate.sh`):** Replaced all `exec 8>&- 2>/dev/null || true` calls in `scripts/gate-linux.sh` with `exec 8>&- || true` so fd 2 is never redirected to `/dev/null` after closing fd 8; prefixed `ok`/`FAIL` markers with a newline and included per-suite elapsed seconds on `FAIL`; hardened `gate_run_linux_remote` in `scripts/gate.sh` to filter markers against `lnames`, record per-suite `FAIL` durations, and fall back to the first unpassed suite rather than overwriting `lnames[0]`.
4. **Eliminated `SIGPIPE` flake in `tests/serve-multiproject.test.sh`:** Drained piped stdin (`cat >/dev/null`) in the `docker` stub's `run` branch inside `t_pool_add_auto_registers_projects_and_holder_forwards_codename`.
5. **Regression tests & changelog:** Added three regression tests to `tests/gate-linux.test.sh` (`t_remote_linux_gives_suites_default_sigint_and_sigquit`, `t_remote_linux_sets_origin_base_for_overlay`, `t_remote_linux_failure_table_names_failing_suite`) and created `changelog.d/681.md`.

## Log

- 2026-12-27 — implemented fixes and regression tests for #681 · cost: unavailable
