# Issue #759 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/759 |
| Branch | `chore/759-test-update-run-record-pool` |
| Owner | kbajpai |
| Updated | 2026-12-31 |

## Where this stands

Plan Tasks 1 and 2 are built, reviewed and pushed. Tasks 3-5 run on the engineer's hosts and have not been run. Ready for `/codeo:qc`.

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

## Log

- 2026-12-31 — built plan Tasks 1-2 and the review fixes · cost: codeo 1.15.0 · 29m · sonnet-5-6 580k in + 8.7M cached / 100k out · time: model 28m37s · tools 0m04s · network 0m04s · engineer 0m00s · idle 0m00s · wall 28m45s · on macos-arm64
