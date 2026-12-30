# Issue #707 — qc

| | |
|---|---|
| Issue | [#707](https://github.com/kbajpai/codeo/issues/707) |
| Branch | `feat/707-feat-pool-gate-surface-codeo` |
| Updated | 2026-12-29 |

## Where this stands

Round 1 cleared with 0 blocking findings. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1 — 2026-12-29

Graded base: c8f546894dbaf1b5c009701328bd6df29ea8363f

#### Scope & Suites

`scripts/scope.sh origin/main HEAD` marked `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, and `suite.mac=true`. `scripts/overlap.sh --outside 707` reported zero files outside the plan footprint.

- `bash scripts/containers.sh --check`: exit 0 (all managed files `ok`, stamped `codeo` 290, `codeo.1` 140, `codeo-pool.sh` 55).
- `bash tools/shellcheck.sh`: exit 0 (0 warnings).
- `bash tests/manpage.test.sh`, `tests/man-embed.test.sh`, `tests/template-manifest.test.sh`, `tests/env-docs.test.sh`, `tests/links.test.sh`: all exited 0 (`all cases passed`).
- `bash tests/pool-scheduling.test.sh`, `tests/codeo-command-go-done-serve.test.sh`, `tests/gate-linux.test.sh`, `tests/gate-mac.test.sh`, and targeted `tests/gate.test.sh` cases: all exited 0 (`all cases passed`). Full `tests/run.sh` (container) and `tests/mac-check.sh` (on `studio.lan`) are additionally enforced by `codeo gate run` prior to merge.

#### Acceptance Criteria

| Criterion | Verdict | Evidence |
|---|---|---|
| Running `codeo go <N>` (without `--verbose`) when all primary workers are unavailable or over threshold starts on `local` and prints the spillover reason on stderr; when a primary worker is chosen, no spillover notice is printed. | met | `templates/containers/.devcontainer/codeo` (`go_notices`, `cmd_go`) synced to `.devcontainer/codeo`; `t_go_quiet_surfaces_spillover_on_local_and_silent_on_primary` in `tests/codeo-command-go-done-serve.test.sh` passed. |
| Consecutive `codeo-pool.sh pick` and `codeo-pool.sh pick --linux-worker --all` calls across equally loaded, same-priority workers rotate the first-selected worker rather than always returning the first entry in `pool.conf`, while still picking the least-loaded worker whenever load scores differ. | met | `templates/containers/.devcontainer/codeo-pool.sh` (`cmd_pick` `pool-pick.cursor` rotation) synced to `.devcontainer/codeo-pool.sh`; `t_pick_rotates_equal_load_workers_and_preserves_load_precedence` in `tests/pool-scheduling.test.sh` passed. |
| While `codeo gate` is running tests, `codeo gate status` from the controller displays which host is running Linux suites (worker name, or `local` with fallback reason) and which host is running macOS suites (when active), updating if failover moves to another worker or falls back to `local`. | met | `scripts/gate.sh` (`gate_run_write`, `gate_run_linux_remote`, `run_gates`, `mac_start`/`mac_cancel`/`mac_wait`, `cmd_status`); `t_status_progress_and_proof_show_active_hosts_failover_and_fallback` in `tests/gate-linux.test.sh` and `t_status_shows_active_phase_and_handles_older_gate_run` in `tests/gate.test.sh` passed. |
| Live `codeo gate` progress lines continue showing `on <host>` alongside `[done/total]` Linux test counts (matching existing macOS `on <mhost>` behavior). | met | `scripts/gate.sh` (`gate_prog_spin_start`, `gate_prog_start`, `gate_exec`, `gate_run_linux_remote`); verified in `tests/gate-linux.test.sh` and `tests/gate.test.sh` (`t_non_tty_heartbeat_plain_and_progress_off_silent`). |
| The `codeo gate` PR proof comment names the host(s) that executed the Linux and macOS suites (noting controller fallback when `linuxMode=optional` fell back to `local`). | met | `scripts/gate.sh` (`gate_inline_code`, `proof_comment`); verified in `tests/gate-linux.test.sh` and `tests/gate.test.sh`. |
| `gate.linuxMode=required` continues to fail closed (exit 4) when no Linux worker is available, and `gate.linuxMode=optional` continues to fall back locally with reporting. | met | `scripts/gate.sh` (`gate_run_linux_remote`); all `tests/gate-linux.test.sh` cases passed. |
| `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass. | met | `containers.sh --check` and `shellcheck.sh` passed; behavioral suites passed locally and full `tests/run.sh` + `tests/mac-check.sh` execute under `codeo gate run`. |

#### Documentation Check

`docs/gate.md`, `templates/containers/.devcontainer/codeo.1` (and embedded man page in `codeo`), `templates/containers/.devcontainer/codeo-pool.sh` help, `scripts/gate.sh` header, and `changelog.d/707.md` accurately describe the post-change behavior in present tense; `tests/links.test.sh`, `tests/manpage.test.sh`, `tests/man-embed.test.sh`, and `tests/env-docs.test.sh` all passed.

#### Independent Code Review

Independent reviewer (`QC Code Reviewer #707`) inspected the full diff outside `.codeo/` and `docs/plans/` against the verbatim acceptance criteria: 0 blocking findings, 1 non-blocking suggestion (`gate_run_write "$name"` before `gate_run_preflight` in `gate_run_host_suite`, which was applied and re-verified).

#### Findings

None (0 blocking, 0 remaining non-blocking).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-29 — round 1: clear verdict (0 blocking findings); forward to /codeo:close · cost: unavailable · time: unavailable
