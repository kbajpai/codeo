# Issue — issue

## Status

Drafted for Review Gate. Awaiting explicit engineer approval before GitHub creation.

- **Title:** Add priority/load-aware pool scheduling with controller fallback and remote Linux worker offloading for codeo gate
- **Issue Type:** none (user-owned repository)
- **Labels:** `enhancement`
- **Priority:** `priority: medium` — worth doing; there is a workaround (`--host` / running `codeo gate` directly on a fast worker over SSH), and the default when neither `blocker`, `high` nor `low` fits.

## Questions Answered

- **Q1 (Scope):** Both in one cohesive issue — priority/load-aware pool scheduling with controller fallback AND offloading `codeo gate` Linux test suites to a fast Linux worker.
- **Q2 (Controller spillover rule):** Option (a) — host priority/fallback tier + live running-container / CPU-load threshold check; pick least-loaded healthy fast worker first, spilling onto `local` only when every matching worker is unreachable or heavily loaded.
- **Q3 (Dual-boot / intermittent worker ergonomics):** Option (b) — include fast offline/dual-boot worker skipping (short connect timeout, no stall or loud failure) plus dual-boot worker setup docs (e.g., enrolling the i9-10900K desktop).

## Draft Body

### Description

Make `codeo`'s host pool prefer faster, less-loaded worker hosts (such as Mac Studio, DGX Spark, and an enrolled i9-10900K desktop) over a slower controller host (`local`), spilling issue workspaces onto the controller only when matching workers are offline or heavily loaded, and allow `codeo gate` to offload Linux test suites from the controller to a fast Linux worker (mirroring `gate.macHost`). Also handle intermittent / dual-boot workers gracefully so an offline worker does not stall host selection or pool commands.

### Motivation / Context

In a heterogeneous home/team pool where the controller is a modest always-on Linux box (for example a 4-core i7-4770) alongside much faster workers (18–20 core hosts like Mac Studio, DGX Spark, or a dual-boot i9-10900K desktop):
- `.devcontainer/scripts/home-launch.sh` currently schedules issue containers using blind round-robin across every host in `pool.conf` including `local`, sending work to the slow controller even when fast workers are idle.
- `.devcontainer/codeo-pool.sh` (`cmd_pick`) checks `local` first and returns it immediately whenever capabilities match.
- `scripts/gate.sh` offloads `runner: "macos"` suites to `gate.macHost` (`scripts/gate-mac.sh`), but always runs Linux `host`/`container` suites directly on the slow controller (~16–20 minutes instead of ~2–5 minutes on a fast worker).
- A dual-boot desktop worker booted into Windows (offline on Linux) should be skipped cleanly and rapidly without blocking `codeo go`, `codeo issue`, or `codeo serve hosts`.

### Key Requirements

1. **Priority / fallback tier & live load-aware pool scheduling:**
   - Support assigning host scheduling priority/tier (including marking the controller `local` as a fallback host when workers are enrolled, and optional per-host priority/weight and max-container / CPU-load thresholds configured via `codeo serve`).
   - Extend host probes (`codeo-serve.sh info` / `home-launch.sh` / `codeo-pool.sh pick`) to consider live running container counts and host CPU load / core capacity when selecting a host.
   - Select the least-loaded healthy primary worker matching required capabilities first; only spill a new issue workspace onto the `local` controller (or lower-tier fallback hosts) when every matching primary worker is unreachable or at/above its configured container/load threshold.
   - Preserve explicit `--host <name>` overrides (allowing the engineer to target `local` or any specific worker directly when desired).
2. **Fast handling of intermittent / dual-boot workers:**
   - Ensure an offline or dual-boot worker (e.g., a desktop currently booted into Windows) is skipped quickly with a bounded short connect timeout during host selection and `codeo serve hosts`, reporting its offline status clearly without stalling or failing the run when other workers are healthy.
3. **Remote Linux worker offloading for `codeo gate`:**
   - Allow `codeo gate` (via per-user `gate.json` / `codeo gate config` and optional env override, mirroring `gate.macHost`) to run Linux `host` / `container` suites on a configured fast Linux worker (or auto-picked fast Linux pool worker) over SSH while keeping the lightweight controller as the gate coordinator.
   - Keep `gate.macHost` running `runner: "macos"` suites in parallel as today, and preserve `gate.sh`'s security boundaries (reading `.suites[]` from `$main_wt`, remapping PR exit codes, bounded timeouts, and safe fallback/failure reporting when the configured Linux worker is unreachable).
4. **Docs, templates, and tests:**
   - Update `codeo(1)` man page, `--help` text, `docs/gate.md`, `docs/configuration.md`, `.devcontainer/README.md`, and add a short guide covering controller-as-fallback pool topologies and enrolling dual-boot / intermittent Linux workers (such as an i9-10900K desktop).
   - Re-stamp container templates (`scripts/containers.sh --check`) and add unit tests covering priority/fallback ordering, load-based spillover onto `local`, offline worker fast-skip, `--host` override, and `codeo gate` remote Linux offloading.

### Acceptance Criteria

- [ ] With one or more healthy fast workers in the pool and `local` configured as controller fallback, `codeo go` / `codeo issue` / `home-launch.sh` / `codeo-pool.sh pick` schedule new issue workspaces on the least-loaded matching worker rather than `local`.
- [ ] When all matching primary workers are unreachable or at/above their configured container/load threshold, scheduling automatically spills over to `local` (with a clear notice of why `local` was chosen).
- [ ] Passing `--host <name>` explicitly still targets the named host (including `local`) regardless of fallback tier.
- [ ] An unreachable / dual-boot offline worker is skipped quickly without stalling or failing host selection when another matching worker is up, and displays cleanly in `codeo serve hosts`.
- [ ] `codeo gate` can offload Linux test suites to a configured fast Linux worker (mirroring `gate.macHost`), running alongside `macHost` in parallel and reporting clear diagnostics if the worker is unavailable.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Using GPUs to accelerate `codeo`'s Bash/Git test suites (Bash/Git tests are CPU/fork/IO-bound; GPU support for external AI/ML projects is separate).
- Live migration of already-running issue containers between pool hosts after creation.
- Multi-controller active-active pools (single-controller architecture from `#382` stays unchanged).

### Open Questions

For `/codeo:plan`:
- **Config surface & defaults:** Should `local` default to fallback automatically whenever any worker exists in `pool.conf` (with an explicit opt-out like `--role active` / `priority`), or require an explicit setting via `codeo serve`? What exact `pool.conf` / `serve.conf` fields (`priority=`, `max_containers=`, `max_load=`) keep backward compatibility with older workers?
- **Load metric portability:** How should `codeo-serve.sh info` report normalized CPU load across Linux (`/proc/loadavg` + `nproc`) and macOS (`sysctl vm.loadavg` + `hw.ncpu`) so 18-core and 20-core hosts compare fairly against 10-core and 4-core hosts?
- **`codeo gate` remote Linux transport:** Should `codeo gate` reuse the same tar-over-SSH worker script pattern as `scripts/gate-mac.sh` (e.g., `scripts/gate-remote.sh` / `gate.linuxHost`), and should it support picking an available fast Linux worker from `pool.conf` automatically or only an explicitly configured host?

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

- `.devcontainer/scripts/home-launch.sh` (pool probing and round-robin selection)
- `.devcontainer/codeo-pool.sh` (`cmd_pick`, `cmd_hosts`, `pool.conf` schema)
- `.devcontainer/codeo-serve.sh` (`do_info`, `serve.conf`, `request`)
- `scripts/gate.sh`, `scripts/gate-mac.sh`, `lib/gate-user.sh`, `scripts/doctor.sh`
- Related: `#268`, `#382`, `#594`, `#601`, `#616`
