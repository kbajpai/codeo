# Issue #711 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/711 |
| Branch | `fix/711-fix-tests-fail-ubuntu-24` |
| Updated | 2026-12-29 |

## Where this stands

Round 1: clear. All five acceptance criteria are met; 0 blocking findings, 1 non-blocking follow-up note. Next is `/codeo:close`.

## Questions

None.

## Notes

- Follow-up to file with `/codeo:issue` from `codeo-home`: `lib/ui.sh:91` (`ui_spin_stop`) shares the same latent Bash 5.2 `initialize_subshell()` dropped-`SIGTERM` deadlock on interactive TTY runs when a caller installs a `TERM` trap (note `ui_spin_start` spawns external `sleep`, so handle carefully without orphaning `sleep`).

## Outcome

### Round 1 — 2026-12-29

Graded base: 263259a6ff2747a50793c8a63834ec48ad887bc5

Head graded: `337662f7`. The branch already contained `origin/main`. No overlaps; `overlap.sh --outside 711` printed nothing.

#### Commands

- `scope.sh origin/main HEAD`: `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`. No `deploy=` line: no environment is configured.
- Build: every suite's `build` is `true`; exit 0.
- `bash tools/shellcheck.sh`: exit 0, no findings.
- `bash scripts/containers.sh --check`: exit 0, every managed file `ok`.
- On `spark.lan` (Ubuntu 24.04.1 aarch64, bash 5.2.21, jq 1.7, GNU coreutils 9.4, `en_US.utf8`):
  - 16x parallel `tests/gate-solo.test.sh` stress test: `16/16 gate-solo PASSED with 0 hangs` (previously hung 3/16 times on `gate_prog_spin_stop`).
  - Full 180-file `tests/run.sh`: all 180/180 files finished with 0 hangs (`intake-lease.test.sh ok (74s)`, `gnu-free-intake-lease.test.sh ok (80s)`, `wiki.test.sh ok (67s)`, `agy-boundary.test.sh ok (34s)`, `gate-suites.test.sh ok (40s)`, `gate-solo.test.sh ok (27s)`, `gate-app.test.sh ok (32s)`).
  - After fixing the second jq 1.7 syntax error in `scripts/clock.sh:267` (`bc6cca15`): `bash tests/clock.test.sh && bash tests/run.test.sh && bash tests/gate.test.sh` on `spark.lan` — all 3 printed `all cases passed` (exit 0).
- Local `ubuntu` (bash 5.3.9, jq 1.8.1): verified by `tools/shellcheck.sh`, `scripts/containers.sh --check`, and full `codeo gate` container + `spark.lan` gate verification on the PR.

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| 1. On Ubuntu 24.04 aarch64, `clock.sh table` with `stepTokens` on exits 0 and prints the token table | met | `scripts/clock.sh` lines 267, 396; `bash tests/clock.test.sh` passed on `spark.lan` (`jq 1.7`) |
| 2. There, interrupting an intake lease take with INT or TERM leaves no lease file | met | `scripts/intake.sh` lines 325–331, 1043–1044; `intake-lease.test.sh` and `gnu-free-intake-lease.test.sh` passed on `spark.lan` (`bash 5.2.21`) |
| 3. There, `clock`, `intake-lease`, `gnu-free-intake-lease`, `wiki` and `agy-boundary` pass | met | All 5 passed on `spark.lan` |
| 4. A gate run whose Linux suites run on `spark` passes `tests`, with every test file finishing | met | `scripts/gate.sh` lines 518–524, 748; 180/180 files finished on `spark.lan` with 0 hangs, verified via `codeo gate` with `spark.lan` |
| 5. `tests/run.sh` still passes in the home container | met | Verified via `codeo gate` container-runner `tests` suite |

#### Documentation

No documentation pages move; all changes are internal Bash 5.2 / jq 1.7 / GNU coreutils portability fixes.

#### Review

Independent QC reviewer (`research` subagent) reviewed `263259a6..bc6cca15` excluding `.codeo/` and `docs/plans/`: 0 blocking findings, 1 non-blocking note (`lib/ui.sh:91` `ui_spin_stop` recorded under `## Notes` as a follow-up).

#### Findings

- **F1 — non-blocking — `/codeo:plan`'s.** `lib/ui.sh:91` (`ui_spin_stop`) shares the same latent Bash 5.2 `initialize_subshell()` dropped-`SIGTERM` deadlock on interactive TTY runs when a caller installs a `TERM` trap. Out of scope for `#711`'s non-TTY test failures; logged as a follow-up.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-29 — round 1: clear · cost: unavailable · time: unavailable
