# Plan #622 — Priority/Load-Aware Pool Scheduling with Controller Fallback & Remote Linux Worker Offloading for `codeo gate`

## Summary

Implement heterogeneous pool scheduling and remote Linux gate offloading across `codeo`:
1. **Priority / fallback tier & live load-aware pool scheduling:**
   - Extend `codeo-serve.sh info` to report live host CPU cores (`cores`), 1-minute load average (`load1`), and normalized per-core load (`load_norm = load1 / cores`), portable across Linux (`/proc/loadavg` + `nproc`) and macOS (`sysctl -n vm.loadavg` + `sysctl -n hw.ncpu`).
   - Support backward-compatible scheduling metadata in `pool.conf` (`priority=<1..999>`, `role=<active|fallback>`, `max_containers=<1..999>`, `max_load=<dec>`) and `serve.conf` (`controller_role`, `priority`, `max_containers`, `max_load`), strictly validated on every read in both `codeo-pool.sh` and `.devcontainer/scripts/home-launch.sh`.
   - Add `codeo serve set <name|local> [--caps ...] [--priority ...] [--max-containers ...] [--max-load ...] [--fallback|--active]` and extend `codeo serve add` with the same optional scheduling flags.
   - Make `local` default to the fallback tier (effective priority `100` vs worker default `10`) whenever workers exist in `pool.conf` unless explicitly set to `role=active` or given a custom `priority=`.
   - Update `home-launch.sh`, `codeo-pool.sh pick`, and `codeo issue` (when the controller is configured as fallback) to select the least-loaded under-threshold healthy primary worker matching capabilities first, breaking ties with the round-robin cursor, and spilling over onto `local` with a clear stderr notice explaining why primary workers were skipped only when every matching primary worker is unreachable or at/above its container/load threshold.
   - Preserve explicit `--host <name>` overrides (including `--host local`) regardless of fallback tier or capacity thresholds.
2. **Fast handling of intermittent / dual-boot workers:**
   - Introduce `CODEO_POOL_CONNECT_TIMEOUT` (positive integer seconds, default `3`, clamped to `CODEO_POOL_TIMEOUT`) and pass `-o ConnectTimeout="$ctmo" -o ConnectionAttempts=1 -o BatchMode=yes -o ForwardAgent=no -o ClearAllForwardings=yes` during pool probing (`codeo serve hosts`, `codeo-pool.sh pick`, `home-launch.sh` pool probes, `codeo update` worker drift check).
   - Run `home-launch.sh` pool `status`, `ping`, and `info` probes in parallel so offline/dual-boot workers booted into Windows are skipped in one short connect timeout window without stalling healthy workers.
   - Extend `codeo serve hosts` table with `TIER` and `LOAD` columns (`HOST TARGET ROLE TIER STATUS DOCKER CONTAINERS LOAD PLATFORM CODEO`).
3. **Remote Linux worker offloading for `codeo gate`:**
   - Add `gate.linuxHost` (explicit SSH host / `user@host[:port]` or `"pool"` to auto-pick the least-loaded healthy Linux worker from `pool.conf`), `gate.linuxMode` (`off`, `optional`, `required`; defaults to `required` when `linuxHost` is set, else `off`), and `CODEO_GATE_LINUX_HOST` env override, mirroring `gate.macHost` / `gate.macMode` / `CODEO_GATE_MAC_HOST` in `lib/gate-user.sh`, `lib/config-keys.tsv`, `lib/env.sh`, and `scripts/gate.sh`.
   - Add hardened `scripts/gate-linux.sh` mirroring `scripts/gate-mac.sh`: tar-over-SSH with `repo.bundle` (both `refs/codeo-gate/base` and `refs/codeo-gate/trial`), `suites.tsv`, and `trusted-config.json`; per-`$repo_slug/$sname` `flock`; strict `env -i` allowlist; base-branch preflight + Dockerfile; container hardening (`--cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512`, resource limits, `--network=none` or base-branch Compose); PR exit-code remapping `3,124,137,255 -> 1`; stdin-EOF cancel watchdog; SSH `-o ForwardAgent=no -o ClearAllForwardings=yes`.
   - Run matched Linux suites on the remote Linux worker in parallel with `gate.macHost` `runner: "macos"` suites. Under `linuxMode: "optional"`, fall back cleanly to local controller execution with a clear stderr diagnostic when the worker (or pool) is unreachable/unavailable; under `required`, fail closed with exit `4` (`EX_INFRA`) and keep the PR label.
   - Update `scripts/doctor.sh` (`gate` row) to validate `tar`/`ssh` and probe `gate.linuxHost` (or resolve `pool`) with hardened SSH options.
4. **Docs, man page, completion, guide, templates, and tests:**
   - Update `templates/containers/.devcontainer/codeo.1` (re-embedded via `tools/man-embed.sh`), `--help`, bash/zsh completions, `docs/gate.md`, `docs/configuration.md`, `.devcontainer/README.md` (including a practical guide for controller-as-fallback pool topologies and enrolling dual-boot / intermittent Linux workers such as an i9-10900K desktop).
   - Re-stamp managed container files (`bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`).
   - Add comprehensive tests (`tests/pool-scheduling.test.sh`, `tests/gate-linux.test.sh`) and update existing tests (`tests/serve-hosts.test.sh`, `tests/home-launch.test.sh`, `tests/gate-user.test.sh`, `tests/gate.test.sh`, `tests/completion.test.sh`, `tests/codeo-help.test.sh`, `tests/readme.test.sh`, `tests/env-allow.tsv`).

## Security & Portability Invariants

- All SSH invocations pass `-o BatchMode=yes -o ForwardAgent=no -o ClearAllForwardings=yes` and `--` before target.
- Every `pool.conf` field (including new `priority=`, `role=`, `max_containers=`, `max_load=` tokens) is strictly validated on every read; unknown keys, duplicates, and bare tokens are refused before any SSH call.
- `gate.sh` reloads `gate.*`, `suites[]`, and `container.*` strictly from `$main_wt/.codeo/config.json`, ships only its own installed `scripts/gate-linux.sh`, remaps PR exit codes `3,124,137,255 -> 1`, enforces `env -i` allowlist and per-suite `flock`, and keeps `gate.requireApproval` / `gate.allowHostRunner` enforcement intact.
- All modified container scripts (`codeo-serve.sh`, `codeo-pool.sh`, `home-launch.sh`) remain Bash 3.2 and BSD/macOS portable (no `local -n`, no `${var,,}`, no GNU-only flags).
- `bash tools/shellcheck.sh` exits 0 with 0 warnings.

## Execution Steps

1. Update `templates/containers/.devcontainer/codeo-serve.sh` (`do_info` load/cores + `write_conf` scheduling key preservation) and `tests/env-allow.tsv` (`CODEO_PROC_LOADAVG`).
2. Update `templates/containers/.devcontainer/codeo-pool.sh` (validated `pool.conf` metadata, `add` flags, `set` subcommand, `hosts` `TIER`+`LOAD` & short connect timeout, load/priority-aware `pick` + `--linux-worker`, spillover notices).
3. Update `.devcontainer/scripts/home-launch.sh` (parallel probes, `CODEO_POOL_CONNECT_TIMEOUT`, validated `pool.conf` metadata, priority/load-aware scheduling with default `local` fallback & spillover notice).
4. Update `templates/containers/.devcontainer/codeo` (`cmd_serve` `set`/`add` flags, `cmd_issue` fallback auto-dispatch, `upd_drift_summary` short connect timeout, help pages, bash/zsh completions).
5. Implement `scripts/gate-linux.sh`, update `lib/gate-user.sh`, `lib/config-keys.tsv`, `lib/env.sh`, `scripts/gate.sh`, and `scripts/doctor.sh`.
6. Update `templates/containers/.devcontainer/codeo.1`, run `bash tools/man-embed.sh`, re-stamp templates (`scripts/containers.sh --stamp && --force && --check`), and update `docs/gate.md`, `docs/configuration.md`, `.devcontainer/README.md`, and `changelog.d/622.md`.
7. Add `tests/pool-scheduling.test.sh` and `tests/gate-linux.test.sh`; update existing test suites where behavior intentionally expanded; run full QC suite (`containers.sh --check`, `shellcheck.sh`, `dossier-check.sh`, `overlap.sh --outside`, `links.test.sh`, `readme.test.sh`, `mac-check.sh`, `tests/run.sh`).
