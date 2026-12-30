# Issue #729 — qc

| | |
|---|---|
| Issue | #729 |
| Branch | fix/729-release-tty-sigint |
| Plan | docs/plans/2026-12-29-729-release-tty-sigint-and-run-env.md |

## Where this stands

Round 1 cleared with no blocking findings. Ready for `/codeo:close`.

## Questions

_None._

## Notes

_None._

## Outcome

### Round 1 — 2026-12-29

Graded base: efba3daab2b753ab518d8d6403501bc0adcddc47

#### Scope (`scripts/scope.sh origin/main HEAD`)

```text
suite.containers=true
suite.shellcheck=true
suite.tests=true
suite.mac=true
```

#### Build and Suites

- `bash scripts/containers.sh --check`: exited `0` (all 21 managed container files `ok`).
- `bash tools/shellcheck.sh`: exited `0` (clean).
- `bash tests/run.sh '^release-runner' '^run.test' '^pool-scheduling' '^intake-lease.test' '^gnu-free.test' '^pipefail-safe' '^env-docs'`: exited `0`, `all cases passed` (1m34s).

#### Acceptance Criteria

| Criterion | Verdict | Evidence |
|---|---|---|
| On a terminal, `scripts/release.sh` runs `--dry-run` tests and gate commands in the foreground (with the progress watcher in the background) so child processes inherit default `SIGINT`/`SIGQUIT` and `codeo release --dry-run` passes SIGINT-sensitive tests. | met | `scripts/release.sh` (`rel_run_gate_cmd` and Step 5 `--dry-run` TTY branch) and `tests/release-runner.test.sh` Case 29 (`kill -INT $$` check). |
| `tests/run.sh` scrubs `ANTIGRAVITY_*` variables alongside `CODEO_*` so tests stay hermetic when run from an Antigravity session. | met | `tests/run.sh:27` and `tests/run.test.sh` (`delta.test.sh`) + `tests/pool-scheduling.test.sh` passing. |
| Tests cover both fixes (`tests/release-runner.test.sh` and `tests/run.test.sh`). | met | `tests/release-runner.test.sh` and `tests/run.test.sh` (`all cases passed`). |

#### Footprint & Documentation Check

- `bash scripts/overlap.sh --outside 729`: exited `0`, empty output.
- `changelog.d/729.md` added.

#### Independent Code Review (QC Code Reviewer #729, `a1c5bd01`)

- **F1 (non-blocking, `/codeo:implement`)** — `tests/release-runner.test.sh` Case 29 verifies default `SIGINT` in the `--dry-run` stub, not also in `$stubbin/tty-gate.sh`.
- **F2 (non-blocking, `/codeo:implement`)** — `tests/run.sh:16-20` header comment still lists only `CODEO_*` and omits `ANTIGRAVITY_*`.
- **F3 (non-blocking, informational)** — Running foreground child defers `TERM` trap sent solely to `release.sh`'s PID until the child exits (Ctrl-C / process-group signals terminate the child immediately).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-29 — Round 1 QC passed (0 blocking, 3 non-blocking notes) · cost: unavailable · time: unavailable
