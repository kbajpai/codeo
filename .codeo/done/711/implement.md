# Issue #711 — implement

| | |
|---|---|
| Issue | [#711](https://github.com/kbajpai/codeo/issues/711) — fix: tests fail on the Ubuntu 24.04 arm64 pool worker (clock token table, interrupted lease, file order) |
| Branch | `fix/711-fix-tests-fail-ubuntu-24` |
| Updated | 2026-12-29 |

## Where this stands

All tasks in `docs/plans/711-ubuntu-24-arm64-fixes.md` completed and committed. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- All 4 defects were reproduced directly on `spark.lan` (Ubuntu 24.04 aarch64, bash 5.2.21, jq 1.7, GNU coreutils 9.4) before editing.

## Outcome

- **What was built:**
  - `scripts/clock.sh`: parenthesized the `$rows` array concatenation on line 396 and `unclocked: (($all | length) - ($counted | length))` on line 267 for jq 1.7 compatibility.
  - `scripts/intake.sh`: changed bare `return` in `tip()` to `return 0` (and explicit `return 0`/`return 1` in `own_wait_lapsed()`) so Bash 5.2 `EXIT`-trap cleanup does not return the interrupting signal's exit code (`143`/`130`).
  - `scripts/gate.sh`: changed `gate_prog_spin_stop()` to stop the spinner with `kill -KILL` and remove its per-PID `gate.run.tmp.*` file after `wait` (and `gate_cleanup()` to sweep `"$gate_run_file".tmp.*`), preventing Bash 5.2's `initialize_subshell()` dropped-`SIGTERM` deadlock.
  - `tests/wiki.test.sh` and `tests/agy-boundary.test.sh`: pinned `LC_ALL=C` on sorted multi-entry `ls` assertions so GNU coreutils `en_US.UTF-8` collation does not reorder output.
  - `changelog.d/711.md`: added single-bullet changelog fragment.
- **Documentation pages changed:** None (per plan).
- **Build result:** All configured suites' build commands (`true`) exit 0.
- **Deviations from plan:** In `scripts/intake.sh` line 1044 (`own_wait_lapsed`), used `((end <= now)) && return 0; return 1` rather than bare `return 0` to preserve the predicate's boolean return value.

## Log

- 2026-12-29 — implemented all tasks from docs/plans/711-ubuntu-24-arm64-fixes.md · cost: unavailable · time: unavailable
