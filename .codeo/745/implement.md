# Issue #745 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/745 |
| Branch | `feat/745-feat-update-update-pool-workers` |
| Owner | kbajpai |
| Updated | 2026-12-31 |

## Where this stands

Round 3 (plan round 2, Tasks 5-7) is committed. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-31 — deferred minor review findings: the failure reason reads `codeo update exited <n>` when a worker's `codeo --version` itself fails; a BusyBox `timeout` has no `--foreground`, so every worker call would fail on such a controller; no tests for temporary-directory removal, `--host local` on an unconfigured host, `--host <worker>` without ssh, or `--check -q` with workers.
- 2026-12-31 — deferred minor findings from the round 2 review: `upd_printable` makes one pass, so doubled C1 lead bytes from a worker get a terminal control sequence through; under `--check`, one bad `serve.conf` value drops only that key, where a real update drops them all; a `path=` line printed by a worker's login profile now wins over `serve env`'s; no test for stderr relayed on the would-change branch; `docs/updating.md` does not say a successful worker's stderr is shown.
- 2026-12-31 — deferred minor findings from round 3: an adopted project's controller never fails, and `--check` says nothing, on a bad `pool.conf` line; no hint after a plain update under `CODEO_RAW_URL`; `--host` with an unreadable `pool.conf` also says "no such host"; no test for no-ssh with a bad line or for the version-match boundaries; the watchdog's INT trap has no effect (its parent stops it with TERM); SIGQUIT is not handled in `upd_bounded`; SIGTERM sent only to the controller's process waits for the current call; `docs/updating.md` has one comma splice in "Each worker gets one line"; the test fixture now passes `LC_ALL` through.
- 2026-12-31 — nothing was tried against a real worker or macOS bash 3.2; the tests stub `ssh`.

- 2026-12-31 — two more deferred minors from round 3: `docs/updating.md` says an invalid `pool.conf` line is named `line 3` in the summary, which holds only with more than one entry; `codeo help update` says `--check` writes nothing, although git may refresh its index cache.

## Outcome

Built, as `docs/plans/2026-12-30-update-pool-workers-745.md` describes (commits `bb669217`..`3344d5a0`):
- A plain update on a pool controller updates each worker and prints one line per worker and a summary.
- `--host <name>`, with its refusals; `--check` covers the workers, and a failure (1) beats would-change (100).

Documentation: `codeo.1`, `codeo help update`, `docs/updating.md`, `docs/quickstart.md`, `.devcontainer/README.md`, `changelog.d/745.md`.

Build: each suite's build command (`containers`, `shellcheck`, `tests`, `mac`) is `true`, so there is nothing to compile. The implementer agents report `bash tests/run.sh`, `tools/shellcheck.sh` and `scripts/containers.sh --check` exiting 0; grading is `/codeo:qc`'s. No shared environment, so no deployment.

Deviations from the plan:
- Three files outside the footprint (`overlap.sh --outside 745`): `tests/env-allow.tsv` and `tests/codeo-help.test.sh` (guard tests require `CODEO_UPDATE_REMOTE` to be listed), and `docs/quickstart.md` (it described the old behaviour). `qc-verdict` fails a pull request whose footprint omits a changed path, and only a plan round can add them.
- `--host <worker>` is refused from a project that publishes no releases.
- Every remote command sets `CODEO_NO_MAN_PAGE=1`, so `--check` writes no man page on a worker.
- The remote-run test uses a wrapper script instead of changing the shared test fixture.
- The pool drift hint now reads the worker's version through the same login shell and `PATH` as the update.

### Round 2

2026-12-31
(send-back from qc.md round 1)

Built (commit `e0f424de`), covering the findings `qc.md` assigns to implement:
- F1: under `--check` the controller reads each worker's `serve.conf` with a read-only shell command and no `codeo` call, so nothing is installed there.
- F4: a failed host-plugin update on a worker reaches stderr and the controller shows it. A worker reports it only once it runs a release with this change.
- F5, F6: a connection dropped during the update reads `connection lost`; a failed version check reads `codeo --version exited <n>`.
- F10: a repeated `--host` is a usage error.
- F12, F14: `docs/quickstart.md` and `docs/updating.md` corrected.

F2, F3, F7, F8, F9, F11, F13 and F15 are assigned to `/codeo:plan` and were not touched.

Build: every suite's build command is `true`, so there is nothing to compile. The implementer agent reports `bash tests/run.sh && bash tools/shellcheck.sh && bash scripts/containers.sh --check` exiting 0; grading is `/codeo:qc`'s. A task review passed it with minor findings only (in `## Notes`). No shared environment, so no deployment. The `mac` suite was not run.

Base: `origin/main` was already contained; no overlaps.

Deviations from the plan:
- Under `--check` the controller does not run `codeo serve env`, which the plan names: that command writes on the worker, against the plan's own rule that `--check` writes nothing.
- `~/codeo` counts as the worker's home whenever it is a directory that is not a checkout, as the worker's own code decides it.

### Round 3

2026-12-31
(after plan.md round 2)

Built Tasks 5-7 of the plan:
- Task 5 (`61e137f5`): `--project` for workers on v1.9.x and v1.10.x; an invalid or unreadable `pool.conf` fails a controller's run; `--cli-only` refusal for workers older than v1.6.0; new worker, summary and hint lines.
- Task 6 (`828d860e`, `6d0ab2f2`): keepalives; a time limit on every controller, with a bash watchdog where `timeout` is absent; the control-character, `--check` and interrupt-help fixes.
- Task 7 (`93dd484f`): documentation.
- Whole-branch review fixes (`547f80b2`): help, man and `docs/updating.md` wording; `LC_ALL=C` on the worker-version parse.

Documentation: `docs/updating.md`, `.devcontainer/README.md`, `docs/quickstart.md`, `codeo.1`, `codeo help update`, `changelog.d/745.md`.

Base: merged `origin/main` (1 commit, the #747 test fix) before starting; no conflicts, no overlaps.

Build: every suite's build command is `true`, so there is nothing to compile. The implementer agent reports `bash tests/run.sh && bash tools/shellcheck.sh && bash scripts/containers.sh --check` exiting 0 at `547f80b2`; grading is `/codeo:qc`'s. No shared environment, so no deployment. The `mac` suite was not run; nothing ran on bash 3.2, macOS or a real worker.

Deviations from the plan:
- A stall under a BusyBox `timeout` is reported as timed out (exit 143 or 255 past the limit).
- `--check` still downloads into a temporary directory on a worker and removes it; the docs say `--check` installs nothing.
- A bad `pool.conf` line also fails the run with `CODEO_RAW_URL` set or no `ssh`.

## Log

- 2026-12-31 — built the four plan tasks and the review fixes · cost: codeo 1.14.1 · 76m · sonnet-5-6 1.4M in + 21.1M cached / 147k out · time: model 66m46s · tools 0m06s · network 0m00s · engineer 9m18s · idle 0m00s · wall 76m10s · on linux-x86_64
- 2026-12-31 — round 2: fixed F1, F4, F5, F6, F10, F12, F14 · cost: codeo 1.14.1 · 11m · sonnet-5-6 449k in + 5M cached / 39k out · time: model 10m20s · tools 0m05s · network 0m00s · engineer 0m51s · idle 0m00s · wall 11m16s · on linux-x86_64
- 2026-12-31 — round 3: built plan Tasks 5-7 · cost: codeo 1.14.1 · 69m · sonnet-5-6 1.1M in + 24.6M cached / 171k out · time: model 57m00s · tools 0m03s · network 0m02s · engineer 11m57s · idle 0m00s · wall 69m02s · on linux-x86_64
