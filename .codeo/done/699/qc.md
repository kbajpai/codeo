# Issue #699 — qc

| | |
|---|---|
| Issue | [#699](https://github.com/kbajpai/codeo/issues/699) — fix(gate): fail over across remaining Linux pool workers on infra errors and surface failure reason |
| Branch | `fix/699-gate-linux-pool-failover` |
| Updated | 2026-12-27 |

## Where this stands

Round 1 clear after fixing the reviewer's finding (`gate_linux_fail_reason` excluding `gate-linux:` ok markers and stripping NULs) and formatting `changelog.d/699.md` as a bullet fragment. Forward to `/codeo:close`.

## Questions

None.

## Notes

- Independent code review (`QC Code Reviewer #699`) flagged one blocking issue on `0316f372` (`gate_linux_fail_reason` could match `gate-linux: suite <name> ok (<secs>s)` on mid-run infra failures) and three minor polish items (empty `pname` label formatting, `--all` in `codeo-pool.sh` DESCRIPTION, and control-byte test coverage). All were fixed in `d36dc9aa` and re-verified as `CLEAR`.
- `mac-check.sh` caught a `### Fixed` heading in `changelog.d/699.md` via `release.test.sh`; reformatted as a plain bullet in `6186b8ec` and re-verified with `release.test.sh` and `gnu-free-release.test.sh` passing.

## Outcome

### Round 1

2026-12-27

#### Checks

- `bash scripts/containers.sh --check` — pass (all 22 files ok)
- `bash tools/shellcheck.sh` — pass (0 warnings)
- `bash scripts/dossier-check.sh .codeo/699` — pass (0 FAIL findings)
- `bash scripts/overlap.sh --outside 699 --base origin/main` — pass (empty; all changed paths inside footprint)
- Targeted suites (`env -i` + `LANG=C.UTF-8` + default `HUP`/`INT`/`QUIT`): `tests/pool-scheduling.test.sh`, `tests/gate-linux.test.sh`, `tests/codeo-pool.test.sh`, `tests/gate.test.sh`, `tests/gnu-free.test.sh`, `tests/links.test.sh`, `tests/readme.test.sh`, `tests/release.test.sh`, `tests/gnu-free-release.test.sh`, and `tests/mac-check.sh` (30/31 + re-verified `release.test.sh` after `changelog.d/699.md` fix) — pass
- Independent code review (`QC Code Reviewer #699` on `d36dc9aa`) — `CLEAR`

#### Acceptance Criteria

| Criterion | Verdict | Evidence |
|---|---|---|
| With `gate.linuxHost: "pool"` and two healthy Linux workers where the top-ranked worker exits with an infrastructure code (`3`, `124`, `137`, or `255`), `codeo gate` automatically retries on the next healthy Linux worker in priority/load order and succeeds without falling back to local execution. | met | `codeo-pool.sh pick --linux-worker --format target --all` emits all eligible healthy Linux workers in `(cover, priority, load_score, config_order)` order; `gate_resolve_linux_candidates` and `gate_run_linux_remote` in `scripts/gate.sh` iterate remaining candidates on exits `3`, `124`, `137`, and `255`. Verified in `tests/pool-scheduling.test.sh` (`t_pick_all_returns_ranked_healthy_linux_workers`) and `tests/gate-linux.test.sh` (`t_pool_failover_retries_next_healthy_worker_and_keeps_mac_running`). |
| Each failed Linux worker is tried at most once per gate run; when all healthy Linux pool workers fail with infrastructure errors, `gate.linuxMode: "optional"` falls back to local execution and `gate.linuxMode: "required"` exits `4` (`EX_INFRA`) while keeping the PR label. | met | `gate_resolve_linux_candidates` deduplicates by `target:port` and `gate_run_linux_remote` iterates each candidate once; pool exhaustion returns `10` under `optional` and exits `4` keeping the label under `required`. Verified in `tests/gate-linux.test.sh` (`t_pool_exhaustion_tries_each_worker_once_under_optional_and_required`). |
| When a remote Linux worker returns a genuine PR suite failure (non-infra exit code), `codeo gate` stops immediately, fails the PR, and does not retry on other pool workers. | met | Non-infra exit codes exit the candidate loop immediately via `gate_fail` + `return "$EX_FAIL"`. Verified in `tests/gate-linux.test.sh` (`t_pool_does_not_failover_on_pr_suite_failure`). |
| When a Linux worker fails with an infrastructure error under either pool failover or `gate.linuxMode: "optional"` fallback, `codeo gate` displays the worker's error reason / `linux.log` tail alongside the exit code. | met | `gate_linux_fail_reason` strips NULs/control bytes and excludes `gate-linux:` ok markers; both failover notices and `optional` fallback emit the reason plus `gate_log_tail`. Verified in `tests/gate-linux.test.sh` (`t_pool_failover_retries_next_healthy_worker_and_keeps_mac_running`, `t_pool_exhaustion_tries_each_worker_once_under_optional_and_required`, `t_optional_explicit_host_surfaces_error_reason_and_log_tail`, `t_fail_reason_ignores_ok_markers_and_sanitizes_control_chars`). |
| When `gate.macHost` is running in parallel during Linux pool failover, the `macos` run continues uninterrupted across Linux worker retries. | met | `mac_start` is invoked once before the candidate loop and only cancelled on PR failure or `required` exhaustion. Verified in `tests/gate-linux.test.sh` (`t_pool_failover_retries_next_healthy_worker_and_keeps_mac_running` asserting `studio` SSH called once and `MAC` passed once). |
| Automated tests cover multi-worker Linux pool failover, pool exhaustion under both `optional` and `required`, non-retry on PR failure, and surfaced error diagnostics. | met | Added 1 comprehensive case in `tests/pool-scheduling.test.sh` and 6 new test functions in `tests/gate-linux.test.sh` (including legacy `codeo-pool.sh` `--all` fallback and mid-run disconnect sanitization). |

#### Findings

- Blocking findings: none remaining (Round 1 reviewer finding resolved in `d36dc9aa` and re-verified `CLEAR`).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-27 — qc round 1 clear: independent review CLEAR, containers, shellcheck, dossier-check, overlap, targeted suites, and release/mac checks passed · cost: unavailable
