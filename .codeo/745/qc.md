# Issue #745 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/745 |
| Branch | `feat/745-feat-update-update-pool-workers` |
| Owner | kbajpai |
| Updated | 2026-12-31 |

## Where this stands

Round 2 graded `ac168498`: one blocking finding (F16), back to `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-31 — F3 needs a `/codeo:plan` round before the pull request can pass `qc-verdict`.

## Outcome

### Round 1 — 2026-12-31

Graded base: f1520019aa7028f302dc3b5b5a9c04baf8bcfc5f

Sync: `sync-main: the branch already contains origin/main`. `overlap.sh 745` printed nothing. No other workflow in flight.

Scope (`scope.sh origin/main HEAD`): `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true` (each also named `changelog.d/745.md` and the dossier files as unclassified paths).

Build: every suite's `build` is `true`; nothing to compile.

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | `containers: ok .sbx/codeo-sandbox.sh` (last line), `exit=0` |
| `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | `exit=0` |
| `bash tests/run.sh` | `all cases passed`, `exit=0` |
| `bash tests/mac-check.sh` (suite `mac`, runner `macos`) | not run: this checkout is Linux. Not counted as a pass; the gate runs it. |

Acceptance criteria (every test stubs `ssh`; no real worker was used):

| Criterion | Verdict | Settled by |
|---|---|---|
| One `codeo update` leaves a controller and two older workers on one release | met | `t_pool_update_brings_both_workers_to_the_release` |
| `--version <tag>` puts every machine on the tag, a newer worker included | met | `t_pool_update_version_moves_a_newer_worker_back` |
| `--host <worker>` updates only that worker, to the controller's version | met | `t_host_worker_gets_the_controllers_version_and_nothing_else_changes` |
| `--host local` updates only this machine | met | `t_host_local_updates_only_this_machine` |
| One unreachable worker: others updated, it is named, non-zero exit | met | `t_pool_update_names_an_unreachable_worker` |
| `--check` writes nothing on any machine; 100 when any would change, else 0 | not met | F1; the exit statuses hold (`t_check_exits_0_when_nothing_would_change`, `t_check_exits_100_for_a_worker_alone`) |
| `--host` refusals exit non-zero, name the problem, change nothing | met | `t_host_refusals_change_nothing` |
| Help, `codeo.1`, completions, `docs/updating.md` and tests cover it | met | the diff; `tests/completion.test.sh` lists `--host` |

Documentation: `codeo.1`, `codeo help update`, `docs/updating.md`, `docs/quickstart.md`, `.devcontainer/README.md` and `changelog.d/745.md` checked. `docs/updating.md` says `--check` "writes nothing on any machine", which F1 makes untrue. F12 and F14 below. The mermaid diagram was not rendered; its messages hold `<tag>`, which a renderer may drop.

Review: one independent reviewer (opus). It read no dossier and no plan.

Findings:

- F1 — blocking, `/codeo:implement`. `codeo update --check` can write on a worker. Cause (Phase 1): `upd_worker` calls `upd_worker_env`, which runs `codeo serve env`; `cmd_serve` runs `ensure_home codeo-serve.sh codeo-pool.sh` for it, which creates the home directory and downloads and installs any missing helper script. The reviewer reproduced it with the helpers removed; `ensure_home` and the call sites were read here. The worker's own `--check` then no longer sees those files missing and can answer 0. The plan has the controller read `serve env`, but its "`--check` writes nothing on any machine" binds, and released workers behave this way, so the change is the controller's. The `ssh` stub only prints a file for `serve env`, so no test can see it.
- F2 — non-blocking, `/codeo:plan`. An invalid `pool.conf` line skips that worker and the run exits 0, silently under `-q`. This is the plan note the engineer accepted (an invalid line counts only when `--host` names it); it is worth revisiting.
- F3 — non-blocking, `/codeo:plan`. The branch changed files outside its footprint (`overlap.sh --outside 745`): `docs/quickstart.md`, `tests/codeo-help.test.sh`, `tests/env-allow.tsv`. The work needs all three. The skill's rule makes this non-blocking on a first-round plan, but the `qc-verdict` script's header says a round 1 archive fails on it too.
- F4 — non-blocking, `/codeo:implement`. A worker's host plugin sync failure is lost: the worker runs under `-q`, exits 0, and its stderr is dropped, so the controller reports it updated.
- F5 — non-blocking, `/codeo:implement`. `ssh` status 255 during the update step is reported as `could not connect`, though the version step had connected and the update may still be running.
- F6 — non-blocking, `/codeo:implement`. A failed `codeo --version` on a worker is reported as `codeo update exited <n>`.
- F7 — non-blocking, `/codeo:plan`. With neither `timeout` nor `gtimeout` (stock macOS) a stalled worker hangs the run; the `--host local` hint passes no limit at all.
- F8 — non-blocking, `/codeo:plan`. A same-version worker whose files changed prints `already <tag>`, and `2 of 2 workers updated` prints when all were already current.
- F9 — non-blocking, `/codeo:plan`. `--cli-only` is unknown to workers on v1.1.0 to v1.5.1, which then fail with `codeo update exited 2`.
- F10 — non-blocking, `/codeo:implement`. A repeated `--host` keeps only the last and exits 0.
- F11 — non-blocking, `/codeo:plan`. After `--host local --version <older>`, newer workers are listed as "behind", with advice that would undo the choice.
- F12 — non-blocking, `/codeo:implement`. `docs/quickstart.md` still says drift hints cover a "pool worker update", beside the new sentence that a controller updates workers.
- F13 — non-blocking, `/codeo:plan`. A controller running an adopted project's command neither updates its workers nor mentions them; before, it got the drift hint.
- F14 — non-blocking, `/codeo:implement`. `docs/updating.md` describes the first upgrade onto this behaviour, which is history rather than what the system does; the changelog already says it.
- F15 — non-blocking, `/codeo:plan`. A BusyBox `timeout` has no `--foreground`, so every worker call would fail on such a controller.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-31

Graded base: f1520019aa7028f302dc3b5b5a9c04baf8bcfc5f

Sync: `sync-main: the branch already contains origin/main`. `overlap.sh 745` printed nothing.

Scope (`scope.sh origin/main HEAD`): `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true` (each also named `changelog.d/745.md` and the dossier files as unclassified paths).

Build: every suite's `build` is `true`; nothing to compile.

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | `containers: ok .sbx/codeo-sandbox.sh` (last line), `exit=0` |
| `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | `exit=0` |
| `bash tests/run.sh` | `all cases passed`, `exit=0` |
| `bash tests/mac-check.sh` (suite `mac`, runner `macos`) | not run: this checkout is Linux. Not counted as a pass; the gate runs it. |

Reproduction for F16, this pass: each release's `.devcontainer/codeo` from its tag, a temporary `HOME` whose `projects.json` is `{"default":"shop","projects":{"shop":{"repo":"acme/shop","baseBranch":"main"}}}`, run as `codeo update --version v1.14.1 --check -q`:

```
== v1.9.0 rc=2
codeo: this project does not publish codeo releases; --version is for codeo's own command
== v1.10.0 rc=2
codeo: this project does not publish codeo releases; --version is for codeo's own command
== v1.11.0 rc=100
```

(usage lines omitted)

Acceptance criteria (the tests stub `ssh`; no real worker was used):

| Criterion | Verdict | Settled by |
|---|---|---|
| One `codeo update` leaves a controller and two older workers on one release | not met | F16; `t_pool_update_brings_both_workers_to_the_release` passes for workers without a registered project |
| `--version <tag>` puts every machine on the tag, a newer worker included | met | `t_pool_update_version_moves_a_newer_worker_back`; F16 applies here too |
| `--host <worker>` updates only that worker, to the controller's version | met | `t_host_worker_gets_the_controllers_version_and_nothing_else_changes` |
| `--host local` updates only this machine | met | `t_host_local_updates_only_this_machine` |
| One unreachable worker: others updated, it is named, non-zero exit | met | `t_pool_update_names_an_unreachable_worker`; a worker that stalls after connecting is F7 |
| `--check` writes nothing on any machine; 100 when any would change, else 0 | met | `t_check_reads_serve_conf_without_serve_env`, `t_check_sent_read_finds_serve_conf_as_the_worker_does`, `t_check_exits_0_when_nothing_would_change`, `t_check_exits_100_for_a_worker_alone`; F22 |
| `--host` refusals exit non-zero, name the problem, change nothing | met | `t_host_refusals_change_nothing` |
| Help, `codeo.1`, completions, `docs/updating.md` and tests cover it | met | the diff; `tests/completion.test.sh` lists `--host` |

Documentation: `docs/quickstart.md` and `docs/updating.md` now match the round 1 fixes. Untrue or missing: F21, F22, F23. The mermaid diagram was not rendered.

Review: one independent reviewer (opus). It read no dossier, plan or commit message.

Earlier findings:

- F1 (blocking in round 1) — fixed by `e0f424de`: `--check` reads `serve.conf` and no longer runs `codeo serve env` on a worker.
- F4, F5, F6, F10, F12, F14 — fixed by `e0f424de`. F4 takes effect once a worker runs a release with it.
- F2, F7, F8, F9, F11, F13, F15 — still open, non-blocking, `/codeo:plan`. The reviewer rates F2 (skipped `pool.conf` line, and an unreadable `pool.conf`, both exit 0) and F7 (no limit on stock macOS; no `ServerAliveInterval`) as important.
- F3 — still open, non-blocking, `/codeo:plan`: `overlap.sh --outside 745` prints `docs/quickstart.md`, `tests/codeo-help.test.sh`, `tests/env-allow.tsv`.

New findings:

- F16 — blocking, `/codeo:plan`. A worker on v1.9.0 or v1.10.0 whose default or only registered project is not codeo refuses `codeo update --version <tag>` (exit 2), so the controller can never update it and reports `codeo update exited 2` on every run. Cause: those releases resolve the project before `update`; the plan states that a worker on an older release needs no new option. The reviewer reports that `--project codeo` gets past it on those releases and that v1.8.0 and earlier reject `--project`; neither was rerun here. Graded blocking because the first criterion says an older reachable worker ends on the release.
- F17 — non-blocking, `/codeo:implement`. `upd_printable` strips C1 bytes in one pass, so doubled lead bytes in a worker's stderr rejoin into a control sequence. The reviewer reproduced it through `update --host w1`.
- F18 — non-blocking, `/codeo:implement`. The exit 130/143 help text says nothing was changed unless the install had finished; an interrupt during the worker phase can leave workers updated or still updating.
- F19 — non-blocking, `/codeo:implement`. Under `--check` one bad `serve.conf` value drops only that key, where `codeo serve env` fails and a real update passes none.
- F20 — non-blocking, `/codeo:implement`. A `path=` line printed by a worker's login profile now wins over `codeo serve env`'s, since the first key is kept.
- F21 — non-blocking, `/codeo:implement`. `docs/updating.md` describes worker error output for failures only; a successful worker's stderr is shown too. No test covers that relay on the would-change branch.
- F22 — non-blocking, `/codeo:implement`. A worker's `--check` can refresh `.git/index` in its `CODEO_HOME_CLONE` through `git status` (existing check code, now run remotely), against `docs/updating.md`'s "writes nothing on any machine". No file content, ref or setting changes. Read from the code; not reproduced here.
- F23 — non-blocking, `/codeo:plan`. `--host local` on a controller advises `codeo update` to update the workers even where a plain update leaves them alone (an adopted project's command, `CODEO_RAW_URL`).

**Verdict: back to `/codeo:plan`.**

## Log

- 2026-12-31 — round 1: back to /codeo:implement (F1) · cost: codeo 1.14.1 · 7m · opus-5-6 449k in + 2.3M cached / 22k out · sonnet-5-6 58k in + 1.6M cached / 8k out · time: model 6m41s · tools 0m05s · network 0m01s · engineer 0m00s · idle 0m00s · wall 6m47s · on linux-x86_64
- 2026-12-31 — round 2: back to /codeo:plan (F16) · cost: codeo 1.14.1 · 10m · opus-5-6 384k in + 1.2M cached / 21k out · sonnet-5-6 50k in + 1.9M cached / 8k out · time: model 9m32s · tools 0m13s · network 0m01s · engineer 0m07s · idle 0m00s · wall 9m53s · on linux-x86_64
