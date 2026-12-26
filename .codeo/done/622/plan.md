# Issue #622 — plan

| | |
|---|---|
| Issue | [#622](https://github.com/kbajpai/codeo/issues/622) — Add priority/load-aware pool scheduling with controller fallback and remote Linux worker offloading for codeo gate |
| Step | plan |
| Branch | `feat/622-add-priority-load-aware-pool` |
| Owner | `kbajpai` |
| Plan doc | `docs/plans/622-priority-load-aware-pool-and-gate-linux.md` |

## Where this stands

Plan completed and ready for implementation.

## Questions

### Q1 — Config surface & defaults for controller fallback and `pool.conf`
**Answer:** `local` automatically defaults to fallback tier (effective priority `100` vs worker default `10`) whenever workers exist in `pool.conf`, unless `serve.conf` explicitly sets `controller_role=active` or `priority=`. Optional validated `key=value` tokens (`caps=`, `priority=`, `role=`, `max_containers=`, `max_load=`) extend `pool.conf` backward-compatibly and are managed via `codeo serve add` and `codeo serve set`.

### Q2 — Portable CPU load metric across Linux and macOS
**Answer:** `codeo-serve.sh info` reports `cores`, `load1`, and normalized per-core load `load_norm` (`load1 / cores`, formatted `%.2f` via `awk`) using `/proc/loadavg` + `nproc` on Linux and `sysctl -n vm.loadavg` + `sysctl -n hw.ncpu` on macOS, enabling fair comparisons across heterogeneous hosts (4-core, 10-core, 18-core, and 20-core).

### Q3 — `codeo gate` remote Linux transport and pool integration
**Answer:** Mirror `scripts/gate-mac.sh` with a hardened `scripts/gate-linux.sh` streamed over SSH (`ForwardAgent=no`, `ClearAllForwardings=yes`, `repo.bundle` holding both base and trial refs, `suites.tsv`, `trusted-config.json`, per-suite `flock`, `env -i` allowlist, container hardening, PR exit-code remapping). Support both explicit `user@host[:port]` / SSH alias and `gate.linuxHost: "pool"` auto-selection via `codeo-pool.sh pick --linux-worker`, controlled by `gate.linuxMode` (`off`, `optional`, `required`) and `CODEO_GATE_LINUX_HOST`.

## Outcome

Design written to `docs/plans/622-priority-load-aware-pool-and-gate-linux.md`.

### Footprint
files: templates/containers/.devcontainer/codeo-serve.sh, templates/containers/.devcontainer/codeo-pool.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, .devcontainer/codeo-serve.sh, .devcontainer/codeo-pool.sh, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/scripts/home-launch.sh, templates/containers.manifest, scripts/gate-linux.sh, scripts/gate.sh, lib/gate-user.sh, lib/config-keys.tsv, lib/env.sh, scripts/doctor.sh, docs/gate.md, docs/configuration.md, docs/plans/622-priority-load-aware-pool-and-gate-linux.md, .devcontainer/README.md, changelog.d/622.md, tests/env-allow.tsv, tests/fixtures/gate-lib.sh, tests/readme.test.sh, tests/completion.test.sh, tests/codeo-help.test.sh, tests/serve-hosts.test.sh, tests/home-launch.test.sh, tests/gate-user.test.sh, tests/gate.test.sh, tests/pool-scheduling.test.sh, tests/gate-linux.test.sh
wiki: none
exclusive: none
sequenced: none

## Log

- 2026-12-26 — planned priority/load-aware pool scheduling with controller fallback, fast dual-boot worker handling, and remote Linux worker offloading for codeo gate · cost: unavailable · time: unavailable
