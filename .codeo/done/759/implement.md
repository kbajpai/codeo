# Issue #759 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/759 |
| Branch | `chore/759-test-update-run-record-pool` |
| Owner | kbajpai |
| Updated | 2027-01-01 |

## Where this stands

Round 3: plan Tasks 3-5 have run on the engineer's hosts and are recorded on #759 (`qc.md` F4). Ready for `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-31 — ruling: the expected release is the controller's `codeo --version` read after the plain update, and every worker must report it. If wrong, the run gives a false FAIL.
- 2026-12-31 — ruling: the restore (a plain `codeo update`) applies from the first step back until a plain update succeeds; when it fails, the log gives the command to run.
- 2026-12-31 — plan gap, for the Task 5 run: posting a raw log with `--body-file` renders it as Markdown, which can garble `$`, `<...>`, `_` and `*`. Post it inside a `text` fence instead.
- 2026-12-31 — plan gap, for Tasks 3 and 4: a host that already has the local branch also needs `git pull --ff-only`; Task 4 also needs `ubuntu.lan`'s host key in `studio`'s `known_hosts` (`ssh -o BatchMode=yes USER@ubuntu.lan true` checks both); the two log files are written in the checkout and are not gitignored.
- 2026-12-31 — deferred minor: a rerun truncates the default log, which can lose an earlier restore command; `update-live.log` is not gitignored.
- 2026-12-31 — deferred minor: printed commands do not quote `CODEO_SERVE_HOME`, `CODEO_HOME` or `CODEO_BIN`.
- 2026-12-31 — deferred minor: the worker version read ignores the worker's `serve.conf` `path=`, puts raw ssh output in the log on failure, and has no overall time limit.
- 2026-12-31 — deferred minor: the broken-pipe test passes without the fix when its runner already ignores SIGPIPE.
- 2026-12-31 — deferred minor: `--pool` help does not say that the plain update also updates this host.
- 2026-12-31 — deferred minor: a second signal during the restore skips the scratch removal and the summary.
- 2026-12-31 — deferred minor: `--no-timeout` drops `PATH` directories with spaces and checks only `bash`, `ssh`, `git` and `gh` through the mirror.
- 2026-12-31 — deferred minor: `--pool` cannot express an IPv6 address with a port, and one test does not prove the mirrored `ssh` is the stub.
- 2026-12-31 — deferred minor: worker versions are not read again after a restore, so "restored" rests on the exit status.

- 2026-12-31 — deferred minor from the round 2 review: the header says a busy or unprobeable worker "is not restored", but `codeo update` is still sent to it; it is only never reported restored.
- 2026-12-31 — deferred minor: a worker that goes idle after the 300 s wait still ends the run as a FAIL.
- 2026-12-31 — deferred minor: an unreachable worker costs 300 s per wait, up to three waits, and during a restore Ctrl-C is only logged, so stopping it takes `kill` from another terminal.

- 2027-01-01 — deferred: `qc.md` F13 and F15-F21 are not changed in round 3, so the runs posted on #759 are of the script's code as committed; round 2 was sent back for F4 only.
- 2027-01-01 — deferred minor from the pool runs: a step back that never connected (`could not connect`) is still treated as possibly running, which adds a wait, a `not restored` line and a second restore.

## Outcome

Built, as `docs/plans/2026-12-31-update-live-run-759.md` describes (commits `f9903e22`..`0ffc45ac`):
- `tests/update-live.sh` and `tests/update-live.test.sh`: the step back, `--check`, update and `--check` run on a controller, logged, with a restore on failure or interrupt.
- `--pool` (a temporary controller) and `--no-timeout` (the Bash watchdog).
- `changelog.d/759.md`.

Not run: Tasks 3-5 (the runs on `linux.lan` and `studio`, and recording them on #759), which need the engineer's hosts. The script has not run against a real worker or on macOS.

Documentation: no page under `docs/` changes, as planned.

Build: each suite's build command is `true`, so there is nothing to compile. The Task 2 implementer reports `bash tests/run.sh`, `bash tools/shellcheck.sh` and `bash tests/changelog.test.sh` passing at `0ffc45ac`; grading is `/codeo:qc`'s. No shared environment, so no deployment. The `mac` suite was not run.

Base: `origin/main` was already contained; no overlaps, and `overlap.sh --outside 759` prints nothing.

Reviews: Task 1 was not approved at first (a dead output pipe skipped the restore, plus two gaps in the same checks); fixed in `c79e8787` and re-reviewed. Task 2 and the whole branch passed with minor findings only (in `## Notes`).

Deviations from the plan: the worker's install directories are held in a variable, which keeps `tests/system-path.test.sh` from matching the remote `PATH`.

### Round 2

2026-12-31
(send-back from qc.md round 1)

Built (commit `76cc5e2a`), covering the findings `qc.md` assigns to implement:
- F1: the run waits (up to 300 s) until no step back is still running on a worker, and says "restored" only after every worker reports the controller's release.
- F2: the restore runs in its own process group, so a second Ctrl-C or a hangup does not end it.
- F3: the signal tests skip, visibly, where SIGINT is ignored at entry.
- F5-F11: `--from` below v1.1.0 is refused; the restore command is quoted; the log is appended to; the controller role and `CODEO_RAW_URL` are checked first; the version read has a time limit and applies the worker's `path=`; the privacy warning is complete; `--no-timeout` also checks `claude`, `agy` and `docker`.

F4 (the pool runs, plan Tasks 3-5) needs the engineer's hosts and is not done. F12 is assigned to `/codeo:plan`.

Build: every suite's build command is `true`. The implementer agent reports `bash tests/run.sh` and `bash tools/shellcheck.sh` exiting 0, and `run.sh '^update-live'` passing with `timeout` and `gtimeout` masked; grading is `/codeo:qc`'s. A scoped review found every finding addressed and three minor points (in `## Notes`). The `mac` suite was not run.

Base: `origin/main` was already contained; no overlaps.

### Round 3

2027-01-01
(send-back from qc.md round 2)

F4: the engineer ran plan Tasks 3-5 and posted the results on #759, each log inside a `text` fence.

| Run | Pool | Result | On #759 |
|---|---|---|---|
| Task 3, `linux.lan`, 2026-12-31 23:20 UTC | `spark`, `studio`, `ubuntu`, `wsl` | 12 ok, 12 FAIL | [comment](https://github.com/kbajpai/codeo/issues/759#issuecomment-8284667419) |
| Task 3, `linux.lan`, 2027-01-01 14:12 UTC | `spark`, `studio`, `wsl` | 12 ok, 0 FAIL | [comment](https://github.com/kbajpai/codeo/issues/759#issuecomment-8284667744) |
| Task 4, `studio` under Homebrew Bash 5.3.20, 2027-01-01 15:38 UTC | `wsl` through `--pool` | 6 ok, 0 FAIL, watchdog as the time limit | [comment](https://github.com/kbajpai/codeo/issues/759#issuecomment-8284689362) |
| Task 5, the Bash 3.2 reason and notes on the runs | | | [comment](https://github.com/kbajpai/codeo/issues/759#issuecomment-8284689740) |

Failures: every FAIL line of the first `linux.lan` run comes from `ubuntu.lan` not resolving while `ubuntu`, out of rotation, was still in `pool.conf`. `codeo` reported it as failed, updated the other workers and exited 1. A first `studio` attempt gave `studio`'s own address as the `wsl` worker and failed at SSH host key verification (0 ok, 12 FAIL); no worker was reached, and it is not posted. Neither is a `codeo` defect, so no issue was filed.

Also built (commit `61e30e6c`), for F14: the release note and the script header say that `--pool`'s plain update still updates the host it runs on. Text only; edited directly, without an implementer or task review.

Deviations from the plan:
- `wsl` (WSL2 on `desktop.lan`, port 2222) replaced `ubuntu` in Tasks 3 and 4.
- Task 3 was run twice; Task 4's address and log file name differ from the plan's.
- Task 5 posted the logs in `text` fences, not with `--body-file <log>`.

Build: every suite's build command is `true`. `bash tests/run.sh '^update-live'`, `bash tests/run.sh '^changelog'` and `bash tools/shellcheck.sh` exit 0 after the text change; grading is `/codeo:qc`'s. The `mac` suite was not run.

Base: `origin/main` was already contained; no overlaps, and `overlap.sh --outside 759` prints nothing.

## Log

- 2026-12-31 — built plan Tasks 1-2 and the review fixes · cost: codeo 1.15.0 · 29m · sonnet-5-6 580k in + 8.7M cached / 100k out · time: model 28m37s · tools 0m04s · network 0m04s · engineer 0m00s · idle 0m00s · wall 28m45s · on macos-arm64
- 2026-12-31 — round 2: fixed F1-F3, F5-F11 · cost: codeo 1.15.0 · 41m · sonnet-5-6 270k in + 6.9M cached / 81k out · time: model 41m40s · tools 0m04s · network 0m02s · engineer 0m00s · idle 0m00s · wall 41m46s · on macos-arm64
- 2027-01-01 — round 3: recorded the pool runs (F4), corrected the --pool wording (F14) · cost: codeo 1.15.0 · 2m · sonnet-5-6 37k in + 872k cached / 5k out · time: model 0m33s · tools 1m27s · network 0m01s · engineer 0m00s · idle 0m00s · wall 2m01s · on macos-arm64
