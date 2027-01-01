# Issue #759 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/759 |
| Branch | `chore/759-test-update-run-record-pool` |
| Owner | kbajpai |
| Updated | 2027-01-01 |

## Where this stands

Round 3 is clear: forward to `/codeo:close`. All four criteria are met. The open findings are non-blocking.

## Questions

None.

## Notes

- 2026-12-31 — F1 and F2 were reproduced by the reviewer with a stub `ssh`; this pass read the cited lines and did not rerun the reproductions.

## Outcome

### Round 1 — 2026-12-31

Graded base: 200400be4617401428f6319d7b6cd62f9976e31b

Graded `371338d0`. `sync-main`: the branch already contains `origin/main`. `overlap.sh 759` and `overlap.sh --outside 759` printed nothing.

Scope (`scope.sh origin/main HEAD`): `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true` (each named `changelog.d/759.md` and the dossier files as unclassified paths).

Build: each suite's build command is `true`; nothing to compile.

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0; last line `containers: ok .sbx/codeo-sandbox.sh` |
| `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | exit 0 |
| `bash tests/run.sh` | `tests-exit=0` |
| `bash tests/run.sh '^update-live'` | `all cases passed`, exit 0 |
| `bash tests/run.sh '^update-live'` with `timeout` and `gtimeout` masked from `PATH` | exit 1: `t_interrupted_run_restores`, `t_broken_stdout_pipe_still_restores`, `t_pool_home_is_removed_after_the_restore` (`exit 0, expected 130`) |
| `bash tests/mac-check.sh` (suite `mac`, runner `macos`) | not run: this checkout is Linux. Not counted as a pass. |

| Criterion | Verdict | Settled by |
|---|---|---|
| `codeo update --check` and `codeo update` across the pool are recorded on this issue with their output. | not met | The issue has one comment, codeo's tracking table; plan Tasks 3-5 have not run |
| `codeo update --host <worker>` is recorded on this issue. | not met | As above |
| A run from a macOS controller under `/bin/bash` 3.2 is recorded, or the reason it does not apply. | not met | Neither a run nor the reason is on the issue |
| Each failure found has its own issue. | not yet checkable | No run has been made on the pool |

Documentation: the diff changes no product behaviour, so no page under `docs/` moves, as the plan says. The script is documented in its header; its privacy line is incomplete (F10).

Findings:

- F1 — blocking, `/codeo:implement`. After an interrupted step back, `finish` (`tests/update-live.sh:293-303`) runs `codeo update` at once and reads no worker version afterwards. Killing the local `ssh` does not stop the worker's own update, so it can finish after the restore. Reproduced by the reviewer: the log said `restored` with 0 FAIL and the worker was on 1.14.1. From reading, a step back that times out or drops its connection has the same race.
- F2 — blocking, `/codeo:implement`. INT, TERM and HUP stay trapped to `exit` during the restore (`tests/update-live.sh:289-313`), and the child `codeo update` gets the signal too. A second Ctrl-C or hangup ends the restore with no `restore failed` line, no summary and the `--pool` temporary directory left behind. Reproduced by the reviewer for INT and HUP.
- F3 — blocking, `/codeo:implement`. The new test fails where SIGINT is ignored at entry, which `tests/run.sh` does on a host without `timeout` and `gtimeout` (a stock Mac): the suite then exits 1. Confirmed by this pass (table above). `tests/cmd-mode.test.sh` detects this case and skips.
- F4 — blocking, `/codeo:implement`. Plan Tasks 3-5 have not run, so criteria 1-3 are not met. They follow the F1 and F2 fixes, on the engineer's hosts.
- F5 — non-blocking, `/codeo:implement`. `--from` accepts releases older than v1.1.0 (`tests/update-live.sh:85`), which `codeo` cannot bring forward: v1.0.13's `cmd_update` refuses any argument. The planned runs pass v1.14.1.
- F6 — non-blocking, `/codeo:implement`. The restore command is not shell-quoted (`:274-283`), and a relative home works only from the original directory.
- F7 — non-blocking, `/codeo:implement`. A rerun truncates the log (`:165`), which after SIGKILL is the only record of the restore command.
- F8 — non-blocking, `/codeo:implement`. The controller role and `CODEO_RAW_URL` are not checked before the run; on a host that is not a controller every step back is refused but that host is still updated.
- F9 — non-blocking, `/codeo:implement`. The version read (`:233-242`) has no time limit and ignores the worker's `serve.conf` `path=`, so it can stall the run or read a different `codeo`.
- F10 — non-blocking, `/codeo:implement`. The warning (`:29`) names only host and user names; the log can also hold addresses, ports, home paths and raw ssh output.
- F11 — non-blocking, `/codeo:implement`. `--no-timeout` drops `PATH` directories with spaces and checks only `bash`, `ssh`, `git` and `gh`, so `claude`, `agy` or `docker` can go missing unnoticed.
- F12 — non-blocking, `/codeo:plan`. Task 5 posts the raw log with `--body-file`, which GitHub renders as Markdown and can garble the restore command.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-31

Graded base: 200400be4617401428f6319d7b6cd62f9976e31b

Graded `1b1a773f`. `sync-main`: the branch already contains `origin/main`. `overlap.sh 759` and `overlap.sh --outside 759` printed nothing.

Scope (`scope.sh origin/main HEAD`): `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true` (each named `changelog.d/759.md` and the dossier files as unclassified paths).

Build: each suite's build command is `true`; nothing to compile.

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0; last line `containers: ok .sbx/codeo-sandbox.sh` |
| `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | exit 0 |
| `bash tests/run.sh` | exit 0; `all cases passed` |
| `bash tests/run.sh '^update-live'` with `timeout` and `gtimeout` masked from `PATH` | exit 0; `all cases passed` |
| `bash tests/mac-check.sh` (suite `mac`, runner `macos`) | not run: this checkout is Linux. Not counted as a pass. |

| Criterion | Verdict | Settled by |
|---|---|---|
| `codeo update --check` and `codeo update` across the pool are recorded on this issue with their output. | not met | The issue's one comment is codeo's tracking table; plan Tasks 3 and 5 have not run |
| `codeo update --host <worker>` is recorded on this issue. | not met | As above |
| A run from a macOS controller under `/bin/bash` 3.2 is recorded, or the reason it does not apply. | not met | The plan gives the reason; neither it nor a run is on the issue |
| Each failure found has its own issue. | not yet checkable | No run has been made on the pool |

Documentation: no product behaviour changes, so no page under `docs/` moves, as the plan says. The changelog line is wrong in one claim (F14).

Earlier findings:

- F1 (blocking in round 1) — fixed by `76cc5e2a`: the run waits for a step back to end and reads each worker's version before saying `restored`.
- F2 (blocking in round 1) — fixed by `76cc5e2a`: the restore runs in its own process group. The reviewer ran Ctrl-C and a closed terminal on a real pty with a stub `ssh`; both restored.
- F3 (blocking in round 1) — fixed by `76cc5e2a`: the masked run above passes.
- F5-F11 (non-blocking in round 1) — fixed by `76cc5e2a`; what is left of them is in F15.

Findings:

- F4 — blocking, `/codeo:implement`. Plan Tasks 3-5 have still not run, so criteria 1-3 are not met. They need the engineer's hosts. Nothing found in this round stops them.
- F12 — non-blocking, `/codeo:plan`. Task 5 posts the raw log with `--body-file`, which GitHub renders as Markdown. Post it inside a `text` fence.
- F13 — non-blocking, `/codeo:implement`. A restore can say `restored` while a worker's host plugin is still on the old release: with one engine, a failed plugin update is a note and `codeo update` exits 0 (`upd_plugin_note`), and `restore` judges only that status and `codeo --version` (`tests/update-live.sh:445-464`). The note is in the log. The normal path is covered by the final `--check`. Read, not reproduced.
- F14 — non-blocking, `/codeo:implement`. `changelog.d/759.md` says `--pool` runs without touching the real serve home. Only `serve.conf` and `pool.conf` are left alone: the plain update installs the helper scripts into `script_home`, which by default is the same directory. Neither the changelog nor the header says that the temporary controller itself is updated.
- F15 — non-blocking, `/codeo:implement`. The printed restore command leaves out `XDG_DATA_HOME` when it decides where `pool.conf` is, and `CODEO_HOME` when `CODEO_SERVE_HOME` or `--pool` is also in play (`:419-434`). Run without them it can miss the workers.
- F16 — non-blocking, `/codeo:implement`. A worker still busy after the wait is sent `codeo update` anyway (`:449-450`, `:574-578`), though the header says it is not restored. Two updates could then run there at once. The run still logs a FAIL and the restore command. Reproduced by the reviewer.
- F17 — non-blocking, `/codeo:implement`. `restored` is also the phase label of the version read, so a log can hold `worker ubuntu restored: codeo 1.14.1` before the FAIL line (`:453`, `:384`).
- F18 — non-blocking, `/codeo:implement`. `run` turns `set -e` back on inside the restore (`:248`), so a failed log write there ends it with no verdict or summary and leaves the temporary directory. Reproduced by the reviewer with the log on `/dev/full`.
- F19 — non-blocking, `/codeo:implement`. An interrupt after a successful plain update skips the `not restored` line for an unsettled worker (`:579`, `:591-593`). The earlier FAIL line and restore command remain.
- F20 — non-blocking, `/codeo:implement`. The header's "at most 300 s" is checked only after a full pass, each probe taking up to 60 s; and a SIGTERM sent to the script alone waits for the current codeo call to end, which it does not say.
- F21 — non-blocking, `/codeo:implement`. The tests send the first signal only to the script's pid, never to its process group as Ctrl-C does, and the probe test fails rather than skips without `pgrep`.

Not verified: anything on macOS (BSD `pgrep`, `tee`, the masked `PATH`), Bash 3.2, and real SSH hosts.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2027-01-01

Graded base: 200400be4617401428f6319d7b6cd62f9976e31b

Graded `c969d82f`. `sync-main`: the branch already contains `origin/main`. `overlap.sh 759` and `overlap.sh --outside 759` printed nothing. No further invariants or documentation rules (`overlay.sh` exit 3 for both), and no invariants file.

Scope (`scope.sh origin/main HEAD`): `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true` (each named `changelog.d/759.md` and the dossier files as unclassified paths).

Build: each suite's build command is `true`; nothing to compile.

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0; last line `containers: ok .sbx/codeo-sandbox.sh` |
| `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | exit 0 |
| `bash tests/run.sh` | exit 0; `all cases passed` |
| `bash tests/run.sh '^update-live'` with `timeout` and `gtimeout` masked from `PATH` | exit 0; `all cases passed` |
| `bash tests/mac-check.sh` (suite `mac`, runner `macos`) | not run: this checkout is Linux. Not counted as a pass. |

| Criterion | Verdict | Settled by |
|---|---|---|
| `codeo update --check` and `codeo update` across the pool are recorded on this issue with their output. | met | [comment 8284667744](https://github.com/kbajpai/codeo/issues/759#issuecomment-8284667744): `spark`, `studio`, `wsl`; `--check` exit 100, `update` exit 0, final `--check` exit 0; `summary: 12 ok, 0 FAIL` |
| `codeo update --host <worker>` is recorded on this issue. | met | The same comment: `--host spark`, `studio` and `wsl`, each exit 0 with the version read back |
| A run from a macOS controller under `/bin/bash` 3.2 is recorded, or the reason it does not apply. | met | [comment 8284689740](https://github.com/kbajpai/codeo/issues/759#issuecomment-8284689740) gives the reason (`codeo` needs Bash 4.3); [comment 8284689362](https://github.com/kbajpai/codeo/issues/759#issuecomment-8284689362) records a Darwin arm64 run under Bash 5.3.20, `summary: 6 ok, 0 FAIL` |
| Each failure found has its own issue. | met | The 12 FAIL lines of [comment 8284667419](https://github.com/kbajpai/codeo/issues/759#issuecomment-8284667419) all come from `ubuntu.lan` not resolving; `codeo` reported it, updated the others and exited 1. No `codeo` defect was found, so no issue was filed |

`ubuntu`, which the plan names, is out of rotation; `wsl` took its place.

Documentation: no product behaviour changes, so no page under `docs/` moves, as the plan says. The release note's `--pool` claim is now accurate. One header statement is not (F16).

Earlier findings:

- F4 (blocking in round 2) — fixed by the runs on #759, recorded in `c969d82f`.
- F14 (non-blocking in round 2) — fixed by `61e30e6c`.
- F12 — non-blocking, `/codeo:plan`. The plan's Task 5 still says `--body-file`; the logs were posted in `text` fences.
- F13, F15, F17, F18, F19, F21 — non-blocking, `/codeo:implement`, unchanged since round 2.
- F16 — non-blocking, `/codeo:implement`, unchanged. The reviewer reproduced it again: the header says a busy or unprobeable worker "is not restored", but it is still sent `codeo update`.
- F20 — non-blocking, `/codeo:implement`, unchanged. Reproduced again: the 300 s wait can be exceeded by about 61 s for each hanging worker.

New findings:

- F22 — non-blocking, `/codeo:implement`. An `--out` name starting with `-` is read by `tee` as an option (`tests/update-live.sh:247`), so `codeo`'s output reaches neither the log nor the terminal while checks still say `ok`. Reproduced by the reviewer.
- F23 — non-blocking, `/codeo:implement`. The comment above `pool_setup` (`tests/update-live.test.sh:497-498`) describes a `pool_live` function.
- F24 — non-blocking, `/codeo:implement`. A step back that never connected is treated as possibly still running, which adds a wait, a `not restored` line and a second restore. Seen in comment 8284667419.

The independent reviewer answered "Ready to merge? Yes", with no critical or important finding.

Not verified: `tests/mac-check.sh`, and the automated tests on macOS.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-31 — round 1: back to implement (F1-F4) · cost: codeo 1.15.0 · 6m · opus-5-6 399k in + 1.5M cached / 21k out · sonnet-5-6 60k in + 1.1M cached / 3k out · time: model 4m47s · tools 0m38s · network 0m01s · engineer 0m11s · idle 0m00s · wall 5m37s · on macos-arm64
- 2026-12-31 — round 2: back to implement (F4, the pool runs) · cost: codeo 1.15.0 · 8m · opus-5-6 314k in + 1.2M cached / 33k out · sonnet-5-6 182k in + 605k cached / 6k out · time: model 7m43s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 7m47s · on macos-arm64
- 2027-01-01 — round 3: clear · cost: codeo 1.15.0 · 5m · opus-5-6 345k in + 1.4M cached / 18k out · sonnet-5-6 44k in + 900k cached / 4k out · time: model 4m33s · tools 0m50s · network 0m01s · engineer 0m00s · idle 0m00s · wall 5m24s · on macos-arm64
