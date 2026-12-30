# Issue #726 — qc

| | |
|---|---|
| Issue | #726 |
| Branch | feat/726-release-live-progress |
| Plan | docs/plans/2026-12-29-726-release-live-progress.md |

## Where this stands

Round 2 cleared with no blocking findings. Ready for `/codeo:close`.

## Questions

_None._

## Notes

_None._

## Outcome

### Round 1 — 2026-12-29

Graded base: 64093ecc294ff4c6ba261c25572561d3f3393f84

#### Findings

- **F1 (blocking in round 1) — fixed by `75f26692`** — On TTY `--dry-run`, `scripts/release.sh` ran `tests/run.sh` in the background without tracking its PID for `rel_cleanup`.
- **F2 (blocking in round 1) — fixed by `75f26692`** — On TTY live gate and `run_pin_gate`, piping `gate.sh` through `tee` disabled TTY mode and dropped the live elapsed timer.
- **F3 (non-blocking, resolved by `75f26692`)** — `rel_dry_test_watch_stop` now uses `_codeo_kill_tree KILL` to clean up child `sleep` processes on bash < 4.
- **F4 (non-blocking, resolved by `75f26692`)** — `tests/release-runner.test.sh` Cases 29, 30, and 32 expanded to cover TTY live gate, mid-run `--dry-run` streaming, and TTY `CODEO_PROGRESS=0`.

**Verdict: not clear — send back to `/codeo:implement`.**

### Round 2 — 2026-12-29

Graded base: 64093ecc294ff4c6ba261c25572561d3f3393f84

#### Scope (`scripts/scope.sh origin/main HEAD`)

```text
suite.containers=true
suite.shellcheck=true
suite.tests=true
suite.mac=true
```

#### Build and Suites

- `bash scripts/containers.sh --check`: exited `0` (all 21 managed container files `ok`).
- `bash tools/shellcheck.sh`: exited `0` (no warnings).
- `bash tests/run.sh '^release-skill' '^release-runner' '^gnu-free.test' '^inventory' '^links' '^pipefail-safe' '^system-path' '^env-docs' '^script-progress'`: exited `0`, `all cases passed` (1m12s).
- Post-Round-2 `bash tools/shellcheck.sh && bash tests/run.sh '^release-runner'`: exited `0`, `all cases passed` (1m14s).
- Full `tests` (container Linux) and `mac` suites will run under local `codeo gate` on the PR.

#### Acceptance Criteria

| Criterion | Verdict | Evidence |
|---|---|---|
| On a terminal, every `codeo release` step shows a start, a live elapsed time and a finish. | met | `scripts/release.sh` (`rel_step_start`/`rel_step_done`, `rel_dry_test_watch_start`, `rel_gate_watch_start`, `rel_run_gate_cmd`) and `tests/release-runner.test.sh` Case 29 (TTY `--dry-run` and TTY live gate `--prepare-only` both verify spinner frames, cursor restore, live `(0s)`/`(1s)` elapsed time, and `✓ [1/6]`..`[6/6]` finishes). |
| During the `--dry-run` test suite, completed and total test file counts appear as files finish. | met | `scripts/release.sh` passes `CODEO_TEST_PROGRESS=1` in both TTY (`rel_dry_test_watch_start`) and off-TTY (`tee`) paths; verified live mid-run in `tests/release-runner.test.sh` Cases 29 and 30. |
| During a live gate run, progress appears while the gate runs. | met | `scripts/release.sh` (`rel_run_gate_cmd`, `rel_gate_watch_start`); verified mid-run while gate is still executing in `tests/release-runner.test.sh` Cases 29 (TTY) and 31 (off-TTY). |
| A `/codeo:release` run shows the engineer each step while the release is still running. | met | `scripts/release.sh` passes `announce=1` to `lib/ui.sh` step helpers; `skills/release/SKILL.md` step 4 passes `CODEO_PROGRESS=1` and instructs streaming progress; verified in `tests/release-runner.test.sh` Cases 30–31 and `tests/release-skill.test.sh`. |
| With `CODEO_PROGRESS=0`, no progress is printed. | met | `scripts/release.sh` (`rel_progress_enabled`) suppresses all step/test/gate progress on both TTY and non-TTY (still printing logs on failure); verified in `tests/release-runner.test.sh` Case 32 (non-TTY `--dry-run`, non-TTY live gate, and PTY live gate). |
| Tests cover the above. | met | `tests/release-runner.test.sh` Cases 29–32 and `tests/release-skill.test.sh` (`all cases passed`). |

#### Footprint & Documentation Check

- `bash scripts/overlap.sh --outside 726`: exited `0`, empty output (zero files outside approved footprint).
- `docs/release-checklist.md` and `changelog.d/726.md` updated; `tests/links.test.sh`, `tests/inventory.test.sh`, and `tests/gnu-free.test.sh` pass.

#### Independent Code Review (QC Code Reviewer #726, Round 2, `73d6b108`)

- Round 1 findings F1–F4 all verified resolved (`75f26692`).
- **F5 (non-blocking, `/codeo:implement`)** — Under `NO_COLOR=1` on a TTY, a gate status line longer than ~72 chars can exceed the 96-column erase width in `rel_dry_test_watch_stop`.
- **F6 (non-blocking, `/codeo:implement`)** — `rel_cleanup()` sends `SIGTERM` via `_codeo_kill_tree TERM` without a `SIGKILL` fallback if a child ignores `SIGTERM` (both `gate.sh` and `tests/run.sh` handle `SIGTERM`).
- **F7 (non-blocking, informational)** — On TTY live `gate.sh` runs, elapsed time ticks every second while `tests d/N` refreshes at `CODEO_GATE_HEARTBEAT` (default 30s) because `gate.sh` writes to `$glog`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-29 — Round 1 QC found 2 blocking and 2 non-blocking findings; sent back to /codeo:implement · cost: unavailable · time: unavailable
- 2026-12-29 — Round 2 QC passed (0 blocking, 3 non-blocking notes; Round 1 F1–F4 resolved) · cost: codeo 1.13.2 · 25m · gemini-4-neon-high 297k in + 18.4M cached / 90k out · gemini-helium-tiered-xhigh 319k in + 4M cached / 92k out · time: model 6m24s · tools 6m01s · network 1m33s · engineer 0m00s · idle 11m21s · wall 25m19s · on unrecorded
