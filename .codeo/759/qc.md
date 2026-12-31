# Issue #759 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/759 |
| Branch | `chore/759-test-update-run-record-pool` |
| Owner | kbajpai |
| Updated | 2026-12-31 |

## Where this stands

Round 1 is not clear: back to `/codeo:implement` (F1, F2, F3). Do not run `tests/update-live.sh` on the pool until F1 and F2 are fixed.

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

## Log

- 2026-12-31 — round 1: back to implement (F1-F4) · cost: codeo 1.15.0 · 6m · opus-5-6 399k in + 1.5M cached / 21k out · sonnet-5-6 60k in + 1.1M cached / 3k out · time: model 4m47s · tools 0m38s · network 0m01s · engineer 0m11s · idle 0m00s · wall 5m37s · on macos-arm64
