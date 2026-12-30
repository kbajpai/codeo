# Issue #729 — implement

| | |
|---|---|
| Issue | #729 |
| Branch | fix/729-release-tty-sigint |
| Plan | docs/plans/2026-12-29-729-release-tty-sigint-and-run-env.md |

## Where this stands

Both tasks implemented and committed; build checks pass. Ready for `/codeo:qc`.

## Questions

_None._

## Notes

_None._

## Outcome

2026-12-29

- **Task 1 (`scripts/release.sh` & `tests/release-runner.test.sh`):** Updated TTY `rel_run_gate_cmd` and Step 5 `--dry-run` TTY test execution to start the progress watcher in the background and execute the test suite / gate in the foreground so child processes inherit default `SIGINT`/`SIGQUIT` (removing `_rel_child_pid`), and added a TTY `SIGINT` check (`bash -c 'kill -INT $$'`) in `tests/release-runner.test.sh` Case 29.
- **Task 2 (`tests/run.sh`, `tests/run.test.sh`, `changelog.d/729.md`):** Added `ANTIGRAVITY_*` to the environment scrub loop in `tests/run.sh`, added an `ANTIGRAVITY_*` scrub assertion in `tests/run.test.sh`, and added `changelog.d/729.md`.
- **Build result:** `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, and `bash tests/run.sh '^release-runner' '^run.test' '^pool-scheduling' '^intake-lease.test' '^gnu-free.test' '^pipefail-safe' '^env-docs'` all exited `0` (`all cases passed`).

## Log

- 2026-12-29 — implemented Tasks 1–2 of #729 plan and confirmed build · cost: unavailable · time: unavailable
