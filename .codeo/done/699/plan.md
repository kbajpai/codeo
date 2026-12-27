# Issue #699 — plan

| | |
|---|---|
| Issue | [#699](https://github.com/kbajpai/codeo/issues/699) — fix(gate): fail over across remaining Linux pool workers on infra errors and surface failure reason |
| Branch | `fix/699-gate-linux-pool-failover` |
| Updated | 2026-12-27 |

## Where this stands

Plan complete and ready for `/codeo:implement`.

## Questions

None.

## Notes

- Using `--all` in `codeo-pool.sh pick` probes the pool once in parallel and returns all healthy matching Linux workers in exact `(cover, priority, load_score, config_order)` order, avoiding repeated SSH probe rounds during failover while falling back seamlessly to single-target `pick` if an older `codeo-pool.sh` rejects `--all`.
- Reusing `$dir` across pool failover attempts requires cleaning `$dir/in`, `$dir/hold`, and `$dir/stream.tar` before each attempt so `mkfifo` never collides, and resetting `$log` + `RES_*`/`SECS_*` before each retry while keeping parallel `mac_start` uninterrupted.

## Outcome

Plan: `docs/plans/699-gate-linux-pool-failover.md`.

**Decisions.**
- Add `--all` to `codeo-pool.sh pick` (`templates/containers/.devcontainer/codeo-pool.sh`, synced to `.devcontainer/codeo-pool.sh` and `templates/containers.manifest`) using POSIX `LC_ALL=C sort -k1,1n -k2,2n -k3,3n -k4,4n` for Bash 3.2 / macOS portability.
- Update `scripts/gate.sh` (`gate_resolve_linux_candidates`, `gate_linux_fail_reason`, `GATE_LINUX_PIPELINE`, `gate_run_linux_remote`) to iterate deduplicated pool candidates on infra exits (`3`, `124`, `137`, `255`), surface sanitized worker error reasons and `linux.log` tails on both failover and `optional` fallback, preserve single-attempt non-retry on PR failures, and keep parallel `macHost` running across Linux retries.
- Document pool failover and diagnostics in `docs/gate.md` and `changelog.d/699.md`, and add comprehensive tests in `tests/pool-scheduling.test.sh` and `tests/gate-linux.test.sh`.

**Rejected.** Re-invoking `codeo-pool.sh pick --exclude <host>` on each retry (adds redundant SSH probe latency per retry and requires persisting exclusion lists across subprocess calls); scheduling Linux suites onto macOS hosts (explicitly out of scope); cross-run worker blacklisting (out of scope).

**Documentation.** `docs/gate.md`, `changelog.d/699.md`, and `docs/plans/699-gate-linux-pool-failover.md`.

### Footprint

```
files:      .devcontainer/codeo-pool.sh, templates/containers/.devcontainer/codeo-pool.sh, templates/containers.manifest, scripts/gate.sh, docs/gate.md, docs/plans/699-gate-linux-pool-failover.md, changelog.d/699.md, tests/gate-linux.test.sh, tests/pool-scheduling.test.sh
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-27 — planned: docs/plans/699-gate-linux-pool-failover.md · cost: unavailable
