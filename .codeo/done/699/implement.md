# Issue #699 — implement

| | |
|---|---|
| Issue | [#699](https://github.com/kbajpai/codeo/issues/699) — fix(gate): fail over across remaining Linux pool workers on infra errors and surface failure reason |
| Branch | `fix/699-gate-linux-pool-failover` |
| Updated | 2026-12-27 |

## Where this stands

Implementation complete and verified with targeted tests (`pool-scheduling`, `gate-linux`, `gnu-free`, `links`, `readme`, `codeo-pool`, `containers.sh --check`, `shellcheck.sh`). Forward to `/codeo:qc`.

## Questions

None.

## Notes

- `codeo-pool.sh pick --all` sorts eligible healthy hosts using POSIX `LC_ALL=C sort -k1,1n -k2,2n -k3,3n -k4,4n` for full Bash 3.2 and BSD/macOS portability.
- `scripts/gate.sh` cleans `$dir/stream.tar`, `$dir/in`, and `$dir/hold` before every candidate dispatch so reusing `$dir` across retries never hits `mkfifo: File exists`.
- `scripts/gate.sh` falls back automatically to single-target `codeo-pool.sh pick --linux-worker --format target` when an older installed `codeo-pool.sh` exits `2` or prints `usage:` on `--all`.

## Outcome

Implemented all steps of `docs/plans/699-gate-linux-pool-failover.md`:

- Added `--all` ranked candidate listing to `templates/containers/.devcontainer/codeo-pool.sh` and re-stamped/synced `.devcontainer/codeo-pool.sh` and `templates/containers.manifest`.
- Replaced single-target `gate_resolve_linux_host` with deduplicated multi-candidate `gate_resolve_linux_candidates`, added sanitized `gate_linux_fail_reason`, and updated `gate_run_linux_remote` in `scripts/gate.sh` to fail over across all remaining healthy Linux pool workers on infra exits (`3`, `124`, `137`, `255`), preserve parallel `macHost` execution across retries, never retry on genuine PR suite failures, and surface worker error reasons and `linux.log` tails on both pool failover and `linuxMode: optional` fallback.
- Updated `docs/gate.md` and added `changelog.d/699.md`.
- Added automated test coverage in `tests/pool-scheduling.test.sh` and `tests/gate-linux.test.sh`.

## Log

- 2026-12-27 — implemented plan #699 and verified targeted checks · cost: unavailable
