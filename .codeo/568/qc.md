# Issue #568 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/568 |
| Branch | `feat/568-wire-single-engine-host-modes` |
| Updated | 2026-12-23 |

## Where this stands

Round 1 stopped at step 2: the branch conflicts with `main`. Back to `/codeo:implement`.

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

## Log

- 2026-12-23 — round 1: stopped at step 2, conflicts with main; back to /codeo:implement · cost: codeo 1.7.0 · 1m · opus-5-6 177k in + 579k cached / 4k out · time: model 0m27s · tools 0m07s · network 0m02s · engineer 0m00s · idle 0m00s · wall 0m36s · on linux-x86_64
