# Issue #622 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/622 |
| Branch | `feat/622-add-priority-load-aware-pool` |
| Updated | 2026-12-26 |

## Where this stands

Implementation complete across pool scheduling, host service metrics, remote Linux gate offloading, documentation, man page, completions, and tests. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

Implemented `docs/plans/622-priority-load-aware-pool-and-gate-linux.md`:

- **Host service live load metrics (`templates/containers/.devcontainer/codeo-serve.sh`):**
  - Added `host_load_metrics()` reporting portable CPU cores, 1-minute load average, and normalized per-core load (`cores=`, `load1=`, `load_norm=`) in `codeo-serve.sh info` on Linux (`/proc/loadavg` via `${CODEO_PROC_LOADAVG:-/proc/loadavg}` + `nproc`/`getconf`/`/proc/cpuinfo`) and macOS (`sysctl -n hw.ncpu` + `sysctl -n vm.loadavg`).
  - Updated `write_conf()` to preserve scheduling metadata (`controller_role`, `priority`, `max_containers`, `max_load`) in `serve.conf`.
- **Priority/load-aware pool scheduling & controller fallback (`templates/containers/.devcontainer/codeo-pool.sh`, `.devcontainer/scripts/home-launch.sh`, `templates/containers/.devcontainer/codeo`):**
  - Extended `pool.conf` backward-compatibly with strictly validated optional `key=value` tokens (`caps=`, `priority=`, `role=`, `max_containers=`, `max_load=`), defaulting workers to `priority=10` and `local` to fallback tier (`priority=100`) whenever workers exist unless configured active.
  - Added `codeo serve add --priority|--max-containers|--max-load|--fallback|--active` and `codeo serve set <name|local>` to manage host scheduling metadata and re-sync the serve volume.
  - Added `CODEO_POOL_CONNECT_TIMEOUT` (default `3`s) with `-o ConnectionAttempts=1 -o ForwardAgent=no -o ClearAllForwardings=yes` and parallel bounded probing across `codeo serve hosts`, `codeo-pool.sh pick`, and `home-launch.sh` so offline/dual-boot workers are skipped quickly without stalling selection.
  - Extended `codeo serve hosts` to display `TIER` and `LOAD` columns alongside `STATUS`, `DOCKER`, `CONTAINERS`, `PLATFORM`, and `CODEO` while keeping `--plain` backward-compatible.
  - Updated `codeo-pool.sh pick` (including `--linux-worker --format target`) and `home-launch.sh` to select the least-loaded healthy matching primary worker (`round(load_norm * 100) + running * 25`), spilling over to `local` with a clear stderr notice only when matching primary workers are unavailable or at/above their configured thresholds, while always honoring explicit `--host <name>` overrides.
  - Updated `codeo issue` to auto-dispatch via `codeo-pool.sh pick` when the controller is explicitly configured as fallback (`controller_role=fallback` or `priority > 10`).
  - Preserved Bash 3.2 + BSD/macOS portability (zero `=(` constructs in host/serve/pool scripts).
- **Remote Linux worker offloading for `codeo gate` (`scripts/gate-linux.sh`, `scripts/gate.sh`, `lib/gate-user.sh`, `lib/config-keys.tsv`, `lib/env.sh`, `scripts/doctor.sh`):**
  - Added `gate.linuxHost` (explicit host, `user@host[:port]`, or `pool` auto-selection), `gate.linuxMode` (`off`, `optional` default when `linuxHost` is set, `required`), `CODEO_GATE_LINUX_HOST`, and `codeo gate config set|unset|get|show` support.
  - Added hardened `scripts/gate-linux.sh` mirroring `scripts/gate-mac.sh`: tar-over-SSH (`ForwardAgent=no`, `ClearAllForwardings=yes`) carrying `repo.bundle` (base + trial refs), `suites.tsv`, and `trusted-config.json`; per-`<repo-slug>/<suite>` `flock`; strict `env -i` allowlist for `host` suites; base-branch Dockerfile (unless `--allow-pr-dockerfile`) and `--cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512` container hardening; PR exit-code remapping (`3,124,137,255 -> 1`).
  - Integrated parallel remote Linux + Mac (`gate.macHost`) execution in `scripts/gate.sh` with clean local fallback under `optional` and exit `4` infrastructure diagnostics under `required`.
  - Extended `scripts/doctor.sh`'s `gate` row to probe `gate.linuxHost` / `pool` over SSH.
- **Docs, man page, completions, templates, changelog, and tests:**
  - Updated `templates/containers/.devcontainer/codeo.1` (embedded via `bash tools/man-embed.sh`), `--help`, bash/zsh completions, `docs/gate.md`, `docs/configuration.md`, `.devcontainer/README.md` (including controller-as-fallback and dual-boot Linux worker enrollment guide), `tests/env-allow.tsv`, and `changelog.d/622.md`.
  - Re-stamped and rendered container templates (`bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`).
  - Updated existing tests (`tests/readme.test.sh`, `tests/completion.test.sh`, `tests/codeo-help.test.sh`, `tests/serve-hosts.test.sh`, `tests/home-launch.test.sh`, `tests/gate-user.test.sh`, `tests/gate.test.sh`, `tests/fixtures/gate-lib.sh`) and added `tests/pool-scheduling.test.sh` and `tests/gate-linux.test.sh`.

## Log

- 2026-12-26 — implemented priority/load-aware pool scheduling, controller fallback, fast offline worker handling, remote Linux worker offloading for codeo gate, docs, man page, templates, and tests · cost: unavailable · time: unavailable
