# Issue #568 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/568 |
| Branch | `feat/568-wire-single-engine-host-modes` |
| Updated | 2026-12-23 |

## Where this stands

Round 2 graded 33c079f: all checks pass; F3 and F4 are blocking. Back to `/codeo:plan`.

## Questions

_None._

## Notes

## Outcome

### Round 1 — 2026-12-23

Stopped at step 2. `sync-main.sh --abort-on-conflict` exited 2 and left the tree at 1a31fed:

```
sync-main: conflict: .devcontainer/codeo-container.sh
sync-main: conflict: .devcontainer/scripts/devcontainer-start.sh
sync-main: conflict: templates/containers.manifest
sync-main: conflict: templates/containers/.devcontainer/codeo-container.sh
sync-main: conflict: tests/codeo-command.test.sh
```

`origin/main` is at 618d968. Two commits landed since this branch started: e51765d (#570, a quiet start names the failing step and its reason) and 618d968 (#572, `mac-check` runs the codeo-command suites). No build, suite, overlap check or code review ran.

| Acceptance criterion | Verdict | Settled by |
|---|---|---|
| `install.sh` and `codeo update` install and update for `agy` without `claude`, and vice versa | not yet checkable — pass stopped at step 2 | — |
| Start-up initializes `codeo` in `agy`-only mode without Claude auth or Claude-only TODOs | not yet checkable — pass stopped at step 2 | — |
| Docs and `codeo.1` document native `agy` use, single-engine defaults and cross-engine opt-in | not yet checkable — pass stopped at step 2 | — |
| `containers.sh --check`, `shellcheck.sh`, `mac-check.sh` and `run.sh` pass | not yet checkable — pass stopped at step 2 | — |

Findings:

- **F1** — blocking, `/codeo:implement`'s. The branch does not merge with `main`. Read from a trial merge that changed nothing here:
  - `.devcontainer/scripts/devcontainer-start.sh`, plugins step: `main` captures `plugins.sh`'s output and puts its last error line in the TODO; this branch skips the step when the engine is unknown and prefixes the printed command with `CODEO_HOST_MODE=agy` under `agy`. Both behaviours are needed: `main`'s new TODO text has no prefix.
  - `.devcontainer/scripts/devcontainer-start.sh`, window-title step: `main`'s comment and this branch's prefix.
  - `tests/codeo-command.test.sh`, the plugin-root comparison: this branch's engine variables and expected results, and `main`'s `PATH="$cm_dir/sys:$mirror"`.
  - `.devcontainer/codeo-container.sh` and its template: only the `codeo-template` stamp conflicts (64 here, 62 on `main`). `templates/containers.manifest` follows from the stamps.
- **F2** — non-blocking, `/codeo:implement`'s to re-check with F1. `main`'s `mac-check` runs the codeo-command suites, so the cases this branch adds to them are now part of that check. These files changed on both sides and merge without a conflict: `docs/troubleshooting.md`, `tests/codeo-command-go-done-serve.test.sh`, `tests/codeo-command-update-2.test.sh`, `tests/devcontainer.test.sh`, `tests/fixtures/codeo-command-lib.sh`.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-23

Graded base: c23905dfc8388706837f301bb1a8d936204aa206

HEAD 33c079f. F1 (blocking in round 1) — fixed by ac6d99d. F2 — re-checked: the merged tree passes `mac-check`.

#### Commands

| Command | Result |
|---|---|
| `sync-main.sh --abort-on-conflict` | `sync-main: the branch already contains origin/main` |
| `overlap.sh 568`, `overlap.sh --outside 568` | exit 0, nothing printed |
| `scope.sh origin/main HEAD` | `scope: suite shell needed for unclassified paths: …`, `suite.shell=true` |
| `bash -c true` (build) | exit 0 |
| `bash tests/run.sh` | exit 0, `all cases passed` |
| `bash tests/mac-check.sh` (on Linux, not macOS) | exit 0, `all cases passed`, `mac-check: suites ok (404s)` |
| `bash scripts/containers.sh --check` | exit 0 |
| `bash tools/shellcheck.sh` | exit 0 |

#### Criteria

| Acceptance criterion | Verdict | Settled by |
|---|---|---|
| `install.sh` and `codeo update` install and update for `agy` without `claude`, and vice versa | met | the agy cases in `tests/install.test.sh` and `tests/codeo-command-update-2.test.sh`, in the passing `run.sh`; F7 is about a host with both |
| Start-up initializes `codeo` in `agy`-only mode without Claude auth or Claude-only TODOs | met | the agy start-up cases in `tests/devcontainer.test.sh`; see F6 for a later hand re-run |
| Docs and `codeo.1` document native `agy` use, single-engine defaults and cross-engine opt-in | not met | F4 |
| `containers.sh --check`, `shellcheck.sh`, `mac-check.sh` and `run.sh` pass | met | the table above |

No real `agy` run of `codeo go` or `/codeo:init` backs any of this.

#### Documentation

Every page the plan names is changed. F4 lists statements that are untrue; F10 is a page the plan did not name. No wiki module; no invariants file; no overlay rules.

#### Review

Claude (opus) on c23905d..33c079f, without the dossiers or the plan. No critical finding. Its findings are F3 and F5-F10 below.

#### Findings

- **F3** — blocking, `/codeo:plan`'s. `codeo-container.sh` `sync_env_args` sets `agy` when `agy` is on `PATH` and `claude` is not. A host service runs on a narrowed `PATH` (`codeo-serve.sh` `tool_dirs`: the directories of docker, git, gh, plus system ones), so a `claude` in `~/.local/bin` is missed while an `agy` elsewhere on that `PATH` is found. A Claude user's container is then set up for `agy`, with nothing printed. The reviewer reproduced the function's answer with stubs; no real service was run. The code does what the plan says (the service host uses its own auto-detect): the plan's premise that `PATH` shows what is installed is wrong there.
- **F4** — blocking, `/codeo:implement`'s. Untrue statements:
  - `codeo.1` and `codeo help go` (template `codeo` about 1178 and 5279, `codeo.1` 114): "the saved deny rules stay, but they do not stop a shell command". A saved `command()` deny does stop it (findings run s3); only file-read denies miss the shell. `.devcontainer/README.md` and `docs/quickstart.md` say it correctly.
  - `docs/installing.md` about 150: without `claude`, `--scope project` prints "needs claude". With `agy` present it is instead the exit 2 usage error at `install.sh:258`.
  - `.devcontainer/README.md` 375: a service host uses "its `CODEO_HOST_MODE`". The service does not get the user's environment. Depends on F3's answer.
- **F5** — non-blocking, `/codeo:implement`'s. `sudo still asks` (`codeo.1`, help): never run; headless, an ask is refused.
- **F6** — non-blocking, `/codeo:implement`'s. `devcontainer-start: to re-run this script: CODEO_HOST_MODE=agy …` matches no pattern in `cap_notices` or `go_notices`, so a non-verbose `codeo home`, `issue` or `go` drops it, while several TODOs say only "re-run this script".
- **F7** — non-blocking, `/codeo:implement`'s. With both engines, a failure in the Claude half of `install.sh` exits before `agy` is tried; if `agy` fails after Claude updated, `codeo update` does not say Claude was updated. Read, not reproduced.
- **F8** — non-blocking, `/codeo:plan`'s. `scripts/doctor.sh` on a host under `agy` with a newer plugin than the pin says to install the older release; Claude users are told to move the pin forward. The plan asked for either direction.
- **F9** — non-blocking, `/codeo:plan`'s. `codeo-serve.sh` records no engine, so exporting `CODEO_HOST_MODE` on a service host has no effect. Part of F3.
- **F10** — non-blocking, `/codeo:plan`'s. `docs/uninstalling.md` has no `agy` removal commands and does not mention the saved `engine` file; the plan named no task for it.

**Verdict: back to `/codeo:plan`.**

## Log

- 2026-12-23 — round 1: stopped at step 2, conflicts with main; back to /codeo:implement · cost: codeo 1.7.0 · 1m · opus-5-6 177k in + 579k cached / 4k out · time: model 0m27s · tools 0m07s · network 0m02s · engineer 0m00s · idle 0m00s · wall 0m36s · on linux-x86_64
- 2026-12-23 — round 2: all checks pass; F3, F4 blocking; back to /codeo:plan · cost: codeo 1.7.0 · 33m · opus-5-6 496k in + 2.3M cached / 25k out · sonnet-5-6 75k in + 1.2M cached / 7k out · time: model 32m35s · tools 0m07s · network 0m02s · engineer 0m00s · idle 0m00s · wall 32m44s · on linux-x86_64
