# Issue #707 — issue

| | |
|---|---|
| Draft | `pool-rotation-fallback-gate-host-visibility` |
| Updated | 2026-12-27 |

## Where this stands

Q1–Q3 answered (1a, 2a, 3a). Full issue draft recorded and awaiting engineer approval before creating on GitHub.

## Problem statement

Although #622, #684, and #699 already implemented priority/load-aware worker selection with `local` fallback (`home-launch.sh`, `codeo-pool.sh`) and remote Linux pool offloading with failover (`scripts/gate.sh`), three gaps remain when operating from a less powerful controller:

1. `codeo go` captures `home-launch.sh` / `codeo issue` output and drops the `spilling over to local (...)` notice on non-`--verbose` runs, so fallback to the controller prints only `host: local` with no reason.
2. `codeo-pool.sh pick` (used by `codeo gate` when `gate.linuxHost=pool` and by `codeo issue`) has no round-robin tie-breaker cursor, so equally loaded/idle workers always select the first worker in `pool.conf` instead of rotating.
3. From the controller, there is no live visibility into which host is running `codeo gate` tests: `gate.run` records only `phase` (not the active Linux/macOS host or controller fallback reason), `codeo gate status` omits execution hosts, and the live progress line drops `on <host>` once Linux `[done/total]` test counts appear.

## Questions

### Q1 — Scope: include all three gaps in one issue?

- **(a) All three in one issue (recommended)**
- **(b) Split**

**Answer:** (a) All three in one issue.

### Q2 — `codeo gate` controller fallback policy

- **(a) Keep `linuxMode` semantics as-is (`optional` = fallback, `required` = fail closed) and improve fallback reporting (recommended)**
- **(b) Also change default/pool fallback behavior**

**Answer:** (a) Keep `linuxMode` semantics as-is and improve fallback reporting.

### Q3 — Where should active test execution hosts be shown?

- **(a) All three surfaces (recommended):** `codeo gate status`, live `codeo gate` progress line, and PR proof comment.
- **(b) Controller CLI only**

**Answer:** (a) All three surfaces.

## Notes

- Checked live controller state on `main` (`88e55c49`): `pool.conf` has `local` as `role=fallback` plus `spark`, `studio`, `ubuntu`; `codeo gate settings` has `linuxHost=pool (user)` and `linuxMode=required (user)`.
- No Issue Types configured (user-owned repo); proposed labels: `enhancement`, `priority: medium`.

## Draft

**Title:** `feat(pool,gate): surface codeo go spillover, rotate equal-load pool picks, and show active gate test hosts`

**Labels:** `enhancement`, `priority: medium`

**Priority rationale:** `medium` — worth doing; there is a workaround (`--verbose`, manual worker checks, and `codeo gate config set linuxMode optional`), and the effect is limited.

### Description

Close three remaining gaps in pool worker scheduling, controller spillover reporting, and `codeo gate` execution-host visibility when operating from a lower-powered controller host:

1. **`codeo go` controller-spillover reporting:** When `codeo go` falls back to the controller (`local`) because primary pool workers are down, unreachable, or over their `max_containers` / `max_load` thresholds, surface the spillover reason to the engineer on normal (non-`--verbose`) runs instead of discarding `home-launch.sh` / `codeo-pool.sh`'s spillover notice inside captured output.
2. **Equal-load worker rotation in `codeo-pool.sh pick`:** Add round-robin tie-breaking rotation (matching `home-launch.sh`'s cursor behavior) to `codeo-pool.sh pick` so `codeo gate` (when `gate.linuxHost=pool`) and `codeo issue` rotate across equally loaded / idle workers instead of always selecting the first matching entry in `pool.conf`.
3. **Live and recorded `codeo gate` test-host visibility from the controller:** Record the active Linux execution host (worker name, or `local` with the controller fallback reason when `gate.linuxMode=optional` falls back) and macOS host in `gate.run`, display them in `codeo gate status` while a run is busy, preserve `on <host>` on live `codeo gate` progress lines alongside `[done/total]` test counts, and include the execution host (and any controller fallback) in the PR proof comment.

### Motivation / Context

On a pool where the controller is a less powerful machine than its workers (e.g., `spark`, `ubuntu`, `studio`), #622, #684, and #699 already implemented priority/load-aware worker selection with `local` fallback (`home-launch.sh`, `codeo-pool.sh`) and remote Linux pool offloading with failover (`scripts/gate.sh`). Three practical gaps remain in day-to-day use:

- When `codeo go` spills over to `local`, `go_start_container` in `.devcontainer/codeo` captures `home-launch.sh` / `codeo issue` output and only reads the `started on <host>` line, so the engineer sees `host: local` with no explanation of why workers were skipped unless `--verbose` was set.
- `codeo-pool.sh pick` iterates `pool.conf` in file order and breaks equal-score ties by index, so idle workers never rotate under `codeo gate` (`gate.linuxHost=pool`) or `codeo issue` — the first listed Linux worker takes every run.
- When `codeo gate` runs in `codeo gate watch`, systemd, or another terminal, `codeo gate status` only shows `phase: tests (42/167)` without naming which worker (or controller fallback) is executing Linux or macOS tests, and live TTY progress overwrites `running on <host>...` once `[done/total]` counts appear.

### Key Requirements

1. **`codeo go` spillover visibility:**
   - Whenever `codeo go` starts an issue container or worktree on `local` after higher-priority pool workers were unavailable or over threshold (via either `home-launch.sh` or host-side `codeo issue` / `codeo-pool.sh`), print the spillover notice/reason clearly on stderr even without `--verbose`.
   - When a primary worker is selected normally, print no spillover notice.
2. **Round-robin tie-breaking in `codeo-pool.sh pick`:**
   - Persist a round-robin cursor for `codeo-pool.sh pick` (supporting both single-host pick and `--all` ordered candidate lists) so equal-priority, equal-load-score workers rotate across consecutive calls (e.g., `spark` → `ubuntu` → `spark`), while still preferring under-threshold hosts, lower priority numbers (workers before `local` fallback), and lower composite load scores whenever hosts differ.
   - An explicit `--host <name>` bypasses rotation as before.
3. **`codeo gate` host visibility & fallback reporting:**
   - Keep existing `gate.linuxMode` semantics (`optional` falls back to controller when all workers are unavailable; `required` fails closed with exit 4).
   - Extend `gate.run` (written atomically by `gate_run_write` / `gate_prog_spin_start`) to record the active Linux execution host (worker label or `local`, plus the fallback reason when `optional` fell back to `local`) and active macOS host when running, updating immediately if pool failover advances from one worker to the next or falls back to `local`.
   - Display the active Linux host (and any controller fallback reason) and macOS host in `codeo gate status` whenever the gate lock is busy.
   - Keep `on <host>` (e.g., `on spark` or `on local (fallback)`) visible in `codeo gate` live progress lines even after `[done/total]` test counts start updating.
   - Include the actual execution host (and whether Linux fell back to `local`) in the PR proof comment posted by `codeo gate`.
4. **Documentation & tests:**
   - Update `docs/gate.md`, `templates/containers/.devcontainer/codeo.1`, and help texts where output/rotation behavior is documented.
   - Add automated tests covering `codeo go` spillover reporting, `codeo-pool.sh pick` tie-breaking rotation (single and `--all`), `codeo gate status` / `gate.run` host & fallback reporting, live progress host display, and PR proof comment host reporting.

### Acceptance Criteria

- [ ] Running `codeo go <N>` (without `--verbose`) when all primary workers are unavailable or over threshold starts on `local` and prints the spillover reason on stderr; when a primary worker is chosen, no spillover notice is printed.
- [ ] Consecutive `codeo-pool.sh pick` and `codeo-pool.sh pick --linux-worker --all` calls across equally loaded, same-priority workers rotate the first-selected worker rather than always returning the first entry in `pool.conf`, while still picking the least-loaded worker whenever load scores differ.
- [ ] While `codeo gate` is running tests, `codeo gate status` from the controller displays which host is running Linux suites (worker name, or `local` with fallback reason) and which host is running macOS suites (when active), updating if failover moves to another worker or falls back to `local`.
- [ ] Live `codeo gate` progress lines continue showing `on <host>` alongside `[done/total]` Linux test counts (matching existing macOS `on <mhost>` behavior).
- [ ] The `codeo gate` PR proof comment names the host(s) that executed the Linux and macOS suites (noting controller fallback when `linuxMode=optional` fell back to `local`).
- [ ] `gate.linuxMode=required` continues to fail closed (exit 4) when no Linux worker is available, and `gate.linuxMode=optional` continues to fall back locally with reporting.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Changing `gate.linuxMode` default semantics or allowing `required` mode to fall back to the controller.
- Changing the composite load scoring formula (`load_norm * 100 + running_containers * 25`) or adding new `pool.conf` schema keys.
- Remote Linux worker checkout isolation (`#704`) or switching this repository's `.codeo/config.json` suites to `runner: "container"` (`#701`).

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `.devcontainer/codeo` (`go_start_container`, lines 6815–6865)
- `.devcontainer/codeo-pool.sh` (`cmd_pick`, lines 1858–2085)
- `.devcontainer/scripts/home-launch.sh` (round-robin cursor & spillover notice, lines 635–688)
- `scripts/gate.sh` (`gate_run_write`, `gate_prog_spin_start`, `gate_run_linux_remote`, `proof_comment`, `cmd_status`)
- Related: #622, #684, #699, #578

## Outcome

Filed as #707 (https://github.com/kbajpai/codeo/issues/707) with labels `enhancement`, `priority: medium`.

## Log

- 2026-12-27 — Q1–Q3 answered (1a, 2a, 3a); full draft recorded for review gate · cost: unavailable · time: unavailable

- 2026-12-27 — filed #707 (https://github.com/kbajpai/codeo/issues/707), board: Backlog · cost: unavailable · time: unavailable
