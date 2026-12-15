# Issue #427 — init

| | |
|---|---|
| Issue | [#427](https://github.com/kbajpai/codeo/issues/427) |
| Branch | `fix/427-fix-red-macos-ci-job` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

Initialized. Branch `fix/427-fix-red-macos-ci-job` off `main` at `421fced6884f05610757a413ff5620ee15bf8a5c`. Nothing is open. Next is `/codeo:plan`, in the issue's container; read this file first rather than re-fetching the issue.

## Questions

None.

## Notes

- 2026-12-14 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/427 — Fix the red macos CI job on main: serve-portable (BSD sed -i), cmd-mode and the 30-minute timeout |
| State | open · labels `bug`, `priority: high` |
| Branch | `fix/427-fix-red-macos-ci-job` off `main` at `421fced6884f05610757a413ff5620ee15bf8a5c` |
| Board | Ready → In progress |

**Problem.** The `macos` CI job added by #366 is red on `main`. On its first run on `main` (CI run 49220957513, commit `35e07b3`) `mac-check.sh` reported `serve-portable FAILED` (`sed: 1: "/var/folders/…": invalid command code f`, a BSD `sed -i` call) and `cmd-mode FAILED` (`home_creates_builds_clones_and_starts`: the docker call sequence differed from the one expected on macOS). #366's `qc.md` N1 predicted a `cmd-mode` failure from `sha256sum` (no `shasum -a 256` fallback at lines 127, 172, 186 of `tests/cmd-mode.test.sh`); that cause has not been shown. The next run (CI run 49275722033, commit `99749b5`) was cancelled after 30 minutes. While the job is red on every `main` push it catches nothing.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] The `macos` job is green on `main` for a push that changes nothing else.
- [ ] `serve-portable` and `cmd-mode` either pass on the macOS runner or are removed from `tests/mac-check.sh`'s list with the reason written beside the entry.
- [ ] The job's wall time on `main` is recorded and sits comfortably below its timeout (it was cancelled at 30 minutes).
- [ ] No GNU-only tool or flag (`sed -i` without a suffix, `sha256sum`) is used by a case that stays in the list.

**Out of scope.** The `pins.sh` `shasum` fallback and unpadded `wc` (#398); choosing the fix for each failure (`/codeo:plan` decides).

**Open at intake.** None recorded in the issue. Key requirements to carry into the plan: each case `tests/mac-check.sh` lists passes on stock macOS (bash 3.2, BSD `sed`, no GNU coreutils) or leaves the list with a recorded reason; the job finishes well inside its timeout; the cause of each failure is shown, not assumed. Related: #434 wants `review.test.sh` added to the same list and should wait for, or go with, this fix.

## Log

- 2026-12-14 — initialized: branch fix/427-fix-red-macos-ci-job off main at 421fced6884f05610757a413ff5620ee15bf8a5c · cost: codeo 1.1.1 · 0m · sonnet-5-5 23k in + 1.8M cached / 3k out · time: model 0m19s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m25s · on linux-x86_64
