# Issue #757 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/757 |
| Branch | `fix/757-fix-update-pool-update-can` |
| Updated | 2027-01-01 |

## Where this stands

Round 4: clear. Next: `/codeo:close`.

## Questions

None.

## Notes

- The reviewer was dispatched on the review brief written directly, without loading `superpowers:requesting-code-review` through the Skill tool.

- Later work, not filed: F22 (first) — on a worker with a running home container whose `gh` cannot answer, `codeo update` installs the release and exits 1 with no output, skipping the plugin and home sync (`upd_find_running_home` → `need_login`). With it F17, F18, F19, F20, F21 and F23 from round 4 and round 3. The engineer asked for an issue; `/codeo:issue` is refused in this checkout.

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

### Round 2 — 2027-01-01

Graded base: 7dee5b511e4ee78651a4f030192b290932604a7a
Behind: merged 1 commit(s) from origin/main before grading

Graded head: 363065cc. `overlap.sh 757` and `overlap.sh --outside 757` printed nothing.

also changed on main: #759 (7dee5b51) added `tests/update-live.sh`, `tests/update-live.test.sh`, `changelog.d/759.md`, its plan and dossier. Re-checked against this branch: F10.

#### Commands

`scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`. No `deploy=` line.

| Suite | Build | Test command | Result |
|---|---|---|---|
| containers | exit 0 | `bash scripts/containers.sh --check` | exit 0; 22 `containers: ok` lines, no other line |
| shellcheck | exit 0 | `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | exit 0, no output |
| tests | exit 0 | `bash tests/run.sh` | exit 0; `all cases passed` |
| mac | exit 0 | `bash tests/mac-check.sh` | exit 0; `mac-check: suites ok (183s)` — run on Linux aarch64, not on macOS |

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| A failed home checkout sync or completion update on a worker is shown on the controller. | met | `upd_step_note`, `upd_sync_report`, the `-q` filter in `upd_worker`; the remote-run cases in `tests/codeo-command-update-3.test.sh`, the home container one included. Not on the first update from v1.15.0 or older (Q2, documented). |
| A worker whose version after the update is not the requested tag is not counted as updated. | met | `upd_worker`'s read-back; the left-on-another-version and version-cannot-be-read cases. |
| On a worker with two installs, the one the pool scripts use is updated. | met | `upd_remote`'s lookup; the login-`PATH` and `serve.conf` `path=` cases. F11 is the limit. |
| `docs/updating.md` matches the behaviour, including for older workers. | not met | F13. |

#### Documentation

`docs/updating.md`, `.devcontainer/README.md`, `codeo.1`, the help text and `changelog.d/757.md` were read against the code. No overlay documentation rules. Untrue or incomplete statements are F12, F13 and F14.

#### Review

Independent reviewer (opus), on the criteria and the diff from the merged base only. It ran `tests/codeo-command-update-3.test.sh`, `tests/update-live.test.sh` (both passed), `containers.sh --check`, and the command `upd_remote` sends under 13 worker setups. No Critical finding. It judged criterion 4 not fully met on F12 and F13, both Minor in its rating.

#### Round 1 findings

- F1 (blocking in round 1) — fixed by 27033e7a, 192cc1f8.
- F2 (blocking in round 1) — fixed by 27033e7a, 67117c1e.
- F5 (blocking in round 1) — fixed by 67117c1e, e308c8f8; F13 is a narrower case of the new wording.
- F6 (blocking in round 1) — fixed by 67117c1e.
- F3 — its premise was wrong: the current updater cannot install a release older than v1.0.12, and the pages say so. F4 stands as decided at Q2. F7 fixed by 17ffa8cf and 27033e7a; F8, F9 fixed by 67117c1e.

#### Findings

- **F10** — blocking, `/codeo:plan`. `tests/update-live.sh`, which arrived on `main` with #759, keeps the old lookup order (install directories first), so on a worker with two installs it reads a different `codeo` from the one `codeo update` updates. It can report a failed step back or restore that succeeded, or pass on an unused copy. Its comments saying it matches `upd_remote` are untrue, and `tests/update-live.test.sh` pins only part of the `PATH` string. Reproduced by the reviewer with both command forms in one home. The file is outside the plan and its footprint.
- **F11** — non-blocking, `/codeo:plan`. `command -v codeo` also finds a function or alias. With a profile function `codeo() { command codeo "$@"; }` and two installs, the `~/.local/bin` one is updated and reported while the login one stays old; with `expand_aliases` and an alias, the worker fails as `codeo not found on its PATH`. Both reproduced. The plan's Task 5 names `command -v`.
- **F12** — non-blocking, `/codeo:plan`. The behind hint (`upd_drift_summary`) reads no `serve.conf`, so with `path=` it can name a worker a pool update has just updated, and its advice never clears the line. `docs/updating.md`'s paragraph on the hint does not say so. By reading.
- **F13** — blocking, `/codeo:plan`. "One moved to an older release shows nothing" on a rerun is untrue for a plugin failure that sets a non-zero exit: v1.14.1 prints `codeo: could not update host … plugin` under `-q` and exits 1 (codeo in both engines, or an unverifiable `install.sh`), so the rerun shows `failed: codeo update exited 1` with that line. Checked in `git show v1.14.1:.devcontainer/codeo`. Same sentence in the help text and man page. The wording follows plan Task 7 item 2.
- **F14** — non-blocking, `/codeo:plan`. The comment above `upd_remote` says `$c` is the one the pool scripts use; `codeo-pool.sh` uses `path=` for `list`, `issue`, `shell`, `open` and `rm`, but the plain login `PATH` for `serve env`, `holds` and authorize calls. By reading.
- **F15** — non-blocking, `/codeo:implement`. The no-codeo case returns as a pass on a machine with `codeo` in `/usr/local/bin` or `/opt/homebrew/bin`; no case covers a function or alias named `codeo`.

**Verdict: back to `/codeo:plan`.**

### Round 3 — 2027-01-01

Graded base: b95fe3d8930ba936c995d12d8c26a9c7c2e61864

Graded head: 90739f6f. The branch already contained `origin/main`. `overlap.sh 757` and `overlap.sh --outside 757` printed nothing.

#### Commands

`scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`. No `deploy=` line.

| Suite | Build | Test command | Result |
|---|---|---|---|
| containers | exit 0 | `bash scripts/containers.sh --check` | exit 0; 22 `containers: ok` lines, no other line |
| shellcheck | exit 0 | `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | exit 0, no output |
| tests | exit 0 | `bash tests/run.sh` | **exit 1**; `failed: codeo-command.test.sh`, one case: `FAIL t_comments_within_120_columns: comment lines over 120 columns: 6103(122)` |
| mac | exit 0 | `bash tests/mac-check.sh` | **exit 1**; `mac-check: suites FAILED (211s)`, the same case — run on Linux aarch64, not on macOS |

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| A failed home checkout sync or completion update on a worker is shown on the controller. | met | `upd_step_note`, `upd_sync_report`, the `-q` filter in `upd_worker`; the remote-run and successful-stderr cases in `tests/codeo-command-update-3.test.sh`. Not on the first update from v1.15.0 or older (documented). |
| A worker whose version after the update is not the requested tag is not counted as updated. | met | `upd_worker`'s read-back; the wrong-version and unreadable-version cases. |
| On a worker with two installs, the one the pool scripts use is updated. | met | `upd_remote`'s lookup; the login-`PATH`, `serve.conf` `path=`, function and alias cases. |
| `docs/updating.md` matches the behaviour, including for older workers. | met | The older-worker statements match v1.15.0 and v1.14.1 (reviewer, against the tags). F17-F19 are narrower inaccuracies outside that. |

#### Documentation

`docs/updating.md`, `.devcontainer/README.md`, `codeo.1`, the help text and `changelog.d/757.md` were read against the code. No overlay documentation rules. F17-F19 are the sentences that are not exact.

#### Review

Independent reviewer (opus), on the criteria and the diff from the merged base only. It ran `codeo-command-update-3`, `update-live`, `man-embed`, `pipefail-safe`, `gnu-free` and `system-path` (all passed) and fake-worker login profiles. No Critical or Important finding; in its words, ready to merge with the wording fixes optional. It did not see the suite failure.

#### Earlier findings

- F10 (blocking in round 2) — fixed by fe7d9b73; the difference left is F17.
- F13 (blocking in round 2) — fixed by bdfffcdd.
- F11, F14, F15 — fixed by 63d9030c and ef82d170. F12 — documented by bdfffcdd.

#### Findings

- **F16** — blocking, `/codeo:implement`. `.devcontainer/codeo:6103` and the same line of the template: a comment line is 122 columns, so `tests` and `mac` fail. Cause: ef82d170 added text to the `upd_remote` comment; the test reading that width was not run after it.
- **F17** — non-blocking, `/codeo:plan`. The documented lookup order and `tests/update-live.sh`'s header assume `path=` is always applied. A real update learns `path=` only by running `serve env` with a `codeo` on the login `PATH` or in the install directories, so a worker whose only `codeo` is in a `path=` directory fails as `codeo not found on its PATH`, while `--check` and the live script read `serve.conf` and find it. Reproduced by the reviewer. It fails loudly, and the behaviour predates this branch.
- **F18** — non-blocking, `/codeo:plan`. `docs/updating.md:235` says a successful `-q` run prints nothing; on a controller a worker's failed-step lines still print, as its pool section says. The `-q` entry in `codeo.1` has the same gap.
- **F19** — non-blocking, `/codeo:plan`. "A shell function or alias of that name is passed over" does not hold when the worker has no `codeo` file: the bare name is run. Reproduced by the reviewer.
- **F20** — non-blocking, `/codeo:plan`. Nothing says that the run which installs this change on a controller still updates the workers with the old code; running `codeo update` again uses the new. By reading.
- **F21** — non-blocking, `/codeo:plan`. The `|| exit` the plan specifies makes a worker's login shell run `~/.bash_logout` after a failed update, which can change the reported reason. The worker is still failed. Reproduced by the reviewer.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2027-01-01

Graded base: b95fe3d8930ba936c995d12d8c26a9c7c2e61864

Graded head: 2cd9a252. The branch already contained `origin/main`. `overlap.sh 757` and `overlap.sh --outside 757` printed nothing.

#### Commands

`scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true` (each for the dossiers and `changelog.d/757.md` as unclassified paths). No `deploy=` line.

| Suite | Build | Test command | Result |
|---|---|---|---|
| containers | exit 0 | `bash scripts/containers.sh --check` | exit 0; 22 `containers: ok` lines, no other line |
| shellcheck | exit 0 | `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | exit 0, no output |
| tests | exit 0 | `bash tests/run.sh` | exit 0; `all cases passed` |
| mac | exit 0 | `bash tests/mac-check.sh` | exit 0; `run.sh: files 33, workers 20`, `all cases passed`, `mac-check: suites ok (211s)` — run on Linux aarch64 with bash 5.3.9, not on macOS |

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| A failed home checkout sync or completion update on a worker is shown on the controller. | met | `upd_step_note`, `upd_sync_report`, `upd_comp_note`, the `-q` filter in `upd_worker`; the remote-run and successful-stderr cases in `tests/codeo-command-update-3.test.sh`. Not on the first update from v1.15.0 or older (documented). F22 is a worker shown as failed without a reason. |
| A worker whose version after the update is not the requested tag is not counted as updated. | met | `upd_worker`'s read-back; the wrong-version, unreadable-version and after-the-marker cases. |
| On a worker with two installs, the one the pool scripts use is updated. | met | `upd_remote`'s lookup; the login-`PATH`, `serve.conf` `path=`, function and alias cases. |
| `docs/updating.md` matches the behaviour, including for older workers. | met | The older-worker statements match v1.15.0, v1.14.1 and v1.9.0 (reviewer, against the tags). F18, F19, F20 and F22 are narrower gaps outside that. |

#### Documentation

The code and documentation diff from the base was read again. Since round 3 only the `upd_remote` comment, the template stamp and the manifest changed outside `.codeo/`. No overlay documentation rules.

#### Review

Independent reviewer (opus), on the criteria and the range from the merged base. Its report: no Critical finding, one Important (F22), ready to merge "with fixes". It ran `codeo-command-update-3`, `update-live`, `man-embed` and `containers.sh --check` (all passed), seven fake-worker cases in a real login shell, and reproduced F22 with a control. It reported that one of its searches printed about six lines of `.codeo/757/` files before it left them out; those concerned the behind-hint limit and the v1.0.12 floor, and neither is a finding.

#### Earlier findings

- F16 (blocking in round 3) — fixed by afc00c49; `tests` and `mac` pass.
- F17, F18, F19, F20 and F21 — still open, non-blocking, as recorded in round 3; no code they name has changed.

#### Findings

- **F22** — non-blocking, `/codeo:plan`. On a worker with a running home container whose `gh` cannot answer, `codeo update` installs the new release and then exits 1 with no output, before the host plugin and home sync steps; the controller shows `failed: codeo update exited 1` and a rerun does the same. Cause: `upd_find_running_home` runs `upd_hush need_login` in the run's own shell, and `need_login` ends the process with `exit 1`, so the `if` never sees a failure. Reproduced on the worker side by the reviewer; the controller line is from reading. The reviewer rated it Important and would fix it first. It is non-blocking here because the line is on the base branch unchanged and the worker is reported failed, not updated. It also makes the "left unsynced leaves the worker counted as it was" sentences untrue for this case.
- **F23** — non-blocking, `/codeo:plan`. `upd_sync_homes` says nothing when `CODEO_HOME_CLONE` names a missing directory or a clone without `home-sync.sh`, so such a worker is reported updated with no note. On the base branch too. By reading (reviewer).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2027-01-01 — qc round 1: back to /codeo:plan (F1, F2, F5, F6) · cost: codeo 1.15.0 · 10m · opus-5-6 131k in + 900k cached / 16k out · sonnet-5-6 202k in + 3M cached / 12k out · time: model 9m43s · tools 0m06s · network 0m03s · engineer 0m00s · idle 0m00s · wall 9m52s · on linux-aarch64
- 2027-01-01 — qc round 2: back to /codeo:plan (F10, F13) · cost: codeo 1.15.0 · 9m · opus-5-6 443k in + 2.1M cached / 21k out · sonnet-5-6 42k in + 934k cached / 6k out · time: model 9m22s · tools 0m05s · network 0m03s · engineer 0m00s · idle 0m00s · wall 9m30s · on linux-aarch64
- 2027-01-01 — qc round 3: back to /codeo:implement (F16) · cost: codeo 1.15.0 · 10m · opus-5-6 375k in + 1.7M cached / 23k out · sonnet-5-6 61k in + 895k cached / 6k out · time: model 9m57s · tools 0m08s · network 0m05s · engineer 0m00s · idle 0m00s · wall 10m10s · on linux-aarch64
- 2027-01-01 — qc round 4: clear · cost: codeo 1.15.0 · 10m · opus-5-6 380k in + 2.2M cached / 21k out · sonnet-5-6 66k in + 1.1M cached / 6k out · time: model 9m19s · tools 0m05s · network 0m00s · engineer 0m23s · idle 0m00s · wall 9m47s · on linux-aarch64
