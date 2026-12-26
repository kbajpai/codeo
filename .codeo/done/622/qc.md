# Issue #622 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/622 |
| Branch | `feat/622-add-priority-load-aware-pool` |
| Updated | 2026-12-26 |

## Where this stands

Round 1 QC clear. Diff reviewed against `origin/main` (`a18325386a26459e434262f2078c9e13f9cc9c8f`), security invariants from `#611`/`#616` and Bash 3.2 + BSD/macOS portability verified, `containers.sh --check`, `shellcheck.sh`, `mac-check.sh` (31/31), and full `tests/run.sh` (175/175) all passing. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

2026-12-26

- Graded base: `a18325386a26459e434262f2078c9e13f9cc9c8f`
- Commit graded: `dafe538a64ffd6c2bcc15ae285b958807c8f26ed`
- Diff reviewed: `git diff origin/main..HEAD` matches `.codeo/622/plan.md` `### Footprint` with zero outside-footprint files (`bash scripts/overlap.sh --outside 622 --base origin/main` exits 0 with empty output).
- Security & portability check:
  - All SSH calls enforce `-o BatchMode=yes -o ForwardAgent=no -o ClearAllForwardings=yes` and `--` before host targets.
  - `pool.conf` optional scheduling tokens (`caps=`, `priority=`, `role=`, `max_containers=`, `max_load=`) are strictly validated on every read in both `codeo-pool.sh` and `home-launch.sh` without sourcing or `eval`.
  - `scripts/gate-linux.sh` enforces strict `env -i` allowlist, per-`<repo-slug>/<suite>` `flock`, base-branch Dockerfile by default with `--cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512`, and PR exit-code remapping (`3,124,137,255 -> 1`).
  - `scripts/gate.sh` continues to reload all `gate.*`, `suites`, and `container.*` settings strictly from `$main_wt/.codeo/config.json`.
  - Bash 3.2 + BSD/macOS portability verified (`tests/serve-portable.test.sh` and `tests/mac-check.sh` 31/31 pass).
- Suites verified (clean detached environment with `SIGHUP=DEFAULT` and `setsid --wait`):
  - `bash scripts/containers.sh --check` — pass (all managed files `ok`)
  - `bash tools/shellcheck.sh` — pass (0 warnings)
  - `bash tests/links.test.sh` — pass (`all cases passed`)
  - `bash tests/readme.test.sh` — pass (`all cases passed`)
  - `bash tests/env-docs.test.sh` — pass (`all cases passed`)
  - `bash tests/git-env.test.sh` — pass (`all cases passed`)
  - `bash tests/completion.test.sh` — pass (`all cases passed`)
  - `bash tests/manpage.test.sh` — pass (`all cases passed`)
  - `bash tests/codeo-help.test.sh` — pass (`all cases passed`)
  - `bash tests/pool-scheduling.test.sh` — pass (`all cases passed`)
  - `bash tests/gate-linux.test.sh` — pass (`all cases passed`)
  - `bash tests/mac-check.sh` — pass (31/31 files ok, `all cases passed`)
  - `bash tests/run.sh` — pass (175/175 files ok, `all cases passed`)
  - `bash scripts/dossier-check.sh .codeo/622` — pass (0 FAILs)
  - `bash scripts/overlap.sh --outside 622 --base origin/main` — pass (0 files outside footprint)

| Criterion | Verdict | Evidence |
|---|---|---|
| With one or more healthy fast workers in the pool and `local` configured as controller fallback, `codeo go` / `codeo issue` / `home-launch.sh` / `codeo-pool.sh pick` schedule new issue workspaces on the least-loaded matching worker rather than `local`. | met | `codeo-serve.sh info` emits `cores`, `load1`, and `load_norm`; `codeo-pool.sh pick` and `home-launch.sh` default `local` to fallback priority `100` behind workers (`10`) and choose the least-loaded matching primary worker by composite score; `codeo issue` auto-dispatches via `pick` when controller is marked fallback. Verified in `tests/pool-scheduling.test.sh` (`t_serve_info_reports_live_load_metrics_on_linux`, `t_pick_prefers_least_loaded_primary_worker_over_controller_fallback`, `t_codeo_issue_auto_dispatches_when_controller_marked_fallback`) and `tests/home-launch.test.sh` (`t_priority_load_aware_and_controller_fallback_spillover`). |
| When all matching primary workers are unreachable or at/above their configured container/load threshold, scheduling automatically spills over to `local` (with a clear notice of why `local` was chosen). | met | Both `codeo-pool.sh pick` and `home-launch.sh` check `max_containers` and `max_load` thresholds and fall back to `local` with an explicit stderr notice naming each unavailable/overloaded primary worker (`spilling over to local (primary workers unavailable: ...)`). Verified in `tests/pool-scheduling.test.sh` (`t_pick_spills_over_to_local_when_primary_workers_down_or_overloaded`) and `tests/home-launch.test.sh` (`t_priority_load_aware_and_controller_fallback_spillover`). |
| Passing `--host <name>` explicitly still targets the named host (including `local`) regardless of fallback tier. | met | Verified in `tests/pool-scheduling.test.sh` (`t_pick_honors_explicit_host_override_and_linux_worker_format_target`) and `tests/home-launch.test.sh` (`t_priority_load_aware_and_controller_fallback_spillover`). |
| An unreachable / dual-boot offline worker is skipped quickly without stalling or failing host selection when another matching worker is up, and displays cleanly in `codeo serve hosts`. | met | Parallel bounded probing with `CODEO_POOL_CONNECT_TIMEOUT` (default `3`s) and `-o ConnectionAttempts=1` skips unreachable/hung workers without stalling; `codeo serve hosts` renders 10-column table with `TIER` and `LOAD`. Verified in `tests/serve-hosts.test.sh` and `tests/pool-scheduling.test.sh` (`t_offline_dual_boot_worker_skipped_fast_in_parallel`). |
| `codeo gate` can offload Linux test suites to a configured fast Linux worker (mirroring `gate.macHost`), running alongside `macHost` in parallel and reporting clear diagnostics if the worker is unavailable. | met | Added `gate.linuxHost` (explicit host or `pool`), `gate.linuxMode` (`off`/`optional`/`required`), `CODEO_GATE_LINUX_HOST`, hardened `scripts/gate-linux.sh`, parallel execution with `gate.macHost`, local fallback under `optional`, exit `4` under `required`, and `/codeo:doctor` probes. Verified in `tests/gate-linux.test.sh` (all 8 cases), `tests/gate-user.test.sh`, `tests/gate-mac.test.sh`, and `tests/gate.test.sh`. |
| `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass. | met | All four commands executed in clean detached environment and exited 0 (`containers.sh --check`: all `ok`; `shellcheck.sh`: 0 warnings; `mac-check.sh`: 31/31 ok; `tests/run.sh`: 175/175 ok). |

- Blocking findings: none.
- Non-blocking findings: none.
- Documentation pages changed under `docs/`: `docs/gate.md`, `docs/configuration.md`, `docs/plans/622-priority-load-aware-pool-and-gate-linux.md` (plus `.devcontainer/README.md`, `templates/containers/.devcontainer/codeo.1`, and `.devcontainer/codeo.1`).
- **Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — QC round 1: clear (diff inspection, security & Bash 3.2 portability review, containers --check, shellcheck, mac-check 31/31, full tests/run.sh 175/175, dossier-check, and overlap check verified); forwarded to `/codeo:close` · cost: unavailable · time: unavailable
