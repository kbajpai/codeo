# Issue #757 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/757 |
| Branch | `fix/757-fix-update-pool-update-can` |
| Updated | 2027-01-01 |

## Where this stands

Round 1: back to `/codeo:plan`. The suites pass; F1, F2, F5 and F6 are blocking.

## Questions

None.

## Notes

- The reviewer was dispatched on the review brief written directly, without loading `superpowers:requesting-code-review` through the Skill tool.

## Outcome

### Round 1 — 2027-01-01

Graded base: 200400be4617401428f6319d7b6cd62f9976e31b

Graded head: 5695a666. `sync-main: the branch already contains origin/main`; `overlap.sh 757` and `overlap.sh --outside 757` printed nothing.

#### Commands

`scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true` (each for the dossiers and `changelog.d/757.md` as unclassified paths). No `deploy=` line.

| Suite | Build | Test command | Result |
|---|---|---|---|
| containers | exit 0 | `bash scripts/containers.sh --check` | exit 0; 22 `containers: ok` lines, no other line |
| shellcheck | exit 0 | `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | exit 0, no output |
| tests | exit 0 | `bash tests/run.sh` | exit 0; `run.sh: files 33, workers 20`, `all cases passed` |
| mac | exit 0 | `bash tests/mac-check.sh` | exit 0; `mac-check: suites ok (179s)` — run on Linux aarch64 with bash 5.3.9, not on macOS |

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| A failed home checkout sync or completion update on a worker is shown on the controller. | met | `upd_step_note`, `upd_sync_report` and the `-q` filter in `upd_worker`; `tests/codeo-command-update-3.test.sh` (remote-run sync, checkout-not-synced, completion and man page cases). The first update from v1.15.0 or older does not show them (Q2, documented; F4). |
| A worker whose version after the update is not the requested tag is not counted as updated. | met | `upd_worker`'s read-back; the left-on-another-version and version-cannot-be-read cases in the same file. |
| On a worker with two installs, the one the pool scripts use is updated. | met | `upd_remote`'s `PATH` order; the login-`PATH` case in the same file. F1 and F2 are the limits. |
| `docs/updating.md` matches the behaviour, including for older workers. | not met | F2, F5, F6. |

#### Documentation

`docs/updating.md` (text and diagram), `.devcontainer/README.md`, `codeo.1`, the help text and `changelog.d/757.md` were read against the code. No overlay documentation rules. Untrue statements are F2, F5, F6, F8 and F9.

#### Review

Independent reviewer (opus), on the criteria and the diff only. It ran `tests/codeo-command-update-3.test.sh` and `tests/man-embed.test.sh` (both passed) and reproduced F1 and F2 in a scratch copy. No Critical finding.

#### Findings

- **F1** — blocking, `/codeo:plan`. A macOS worker that `codeo update` could update can now fail. `upd_remote` appends `/opt/homebrew/bin` after the login `PATH` instead of putting it first. `codeo` is `#!/usr/bin/env bash` and needs bash 4.3 or later, so where the bash login profile does not add Homebrew, `env bash` finds `/bin/bash` 3.2 and the worker reports `failed: codeo --version exited 2`. Reproduced with a stand-in old bash, not on a Mac. Such a worker is outside `docs/quickstart.md`'s requirement that Homebrew be first on `PATH`, and the pool scripts' `bash -lc` calls fail on it too; it is still a regression in the command that would repair it. The code does what Q3 and plan Task 1 say.
- **F2** — blocking, `/codeo:plan`. "The worker's `codeo` is the one on its login `PATH`" is untrue when the worker's `serve.conf` has `path=`: `upd_worker` prefixes those directories, so a `codeo` there is updated and reported, and the login `PATH` one is left old. Reproduced. `codeo serve env|register|deauthorize` use the plain login `PATH`, while `issue`, `rm`, `shell`, `open` and `list` use the prefix. The sentence is the plan's fact 1.
- **F3** — non-blocking, `/codeo:plan`. An update to a release before v1.0.12, which has no `--version`, installs and is then reported `could not read its version after the update`, exit 1. By reading and a run of the old tags' `--version`.
- **F4** — non-blocking, `/codeo:plan`. The first update from v1.15.0 or older shows no failed sync or completion step, because the old `codeo` is sent `-q`. Decided at Q2 and documented; recorded as the limit on criterion 1.
- **F5** — blocking, `/codeo:plan`. "Run `codeo update --host <name>` again to see them" holds only when the release installed is newer than v1.15.0; after `--version v1.14.1` the rerun shows nothing either (`docs/updating.md`, help, man page).
- **F6** — blocking, `/codeo:implement`. The `plugins.sh did not finish` advice says to run `plugins.sh` "in the worker's home checkout". `home-sync.sh` runs `plugins.sh` only inside a container (`/.dockerenv` or `/run/.containerenv`), so the line comes from the home container; following the advice on the host installs plugins into the host's engine (`docs/updating.md`, help, man page).
- **F7** — non-blocking, `/codeo:implement`. The home container branch of the new reporting has no test under `CODEO_UPDATE_REMOTE`; no test covers `path=` with two installs.
- **F8** — non-blocking, `/codeo:implement`. "v1.15.0 or older does not report … completion" is wrong for v1.1.0, which prints its completion note under `-q`.
- **F9** — non-blocking, `/codeo:implement`. `codeo.1`'s `-q, --quiet` option entry says notes are silenced, without the controller exception.

**Verdict: back to `/codeo:plan`.**

## Log

- 2027-01-01 — qc round 1: back to /codeo:plan (F1, F2, F5, F6) · cost: codeo 1.15.0 · 10m · opus-5-6 131k in + 900k cached / 16k out · sonnet-5-6 202k in + 3M cached / 12k out · time: model 9m43s · tools 0m06s · network 0m03s · engineer 0m00s · idle 0m00s · wall 9m52s · on linux-aarch64
