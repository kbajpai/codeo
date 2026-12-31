# Issue #745 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/745 |
| Branch | `feat/745-feat-update-update-pool-workers` |
| Owner | kbajpai |
| Updated | 2026-12-31 |

## Where this stands

Round 1 graded `e8b4286e`: one blocking finding (F1), back to `/codeo:implement`.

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

## Log

- 2026-12-31 — round 1: back to /codeo:implement (F1) · cost: codeo 1.14.1 · 7m · opus-5-6 449k in + 2.3M cached / 22k out · sonnet-5-6 58k in + 1.6M cached / 8k out · time: model 6m41s · tools 0m05s · network 0m01s · engineer 0m00s · idle 0m00s · wall 6m47s · on linux-x86_64
