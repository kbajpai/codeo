# Issue #746 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/746 |
| Branch | `fix/746-fix-ui-remaining-spinner-stops` |
| Updated | 2026-12-31 |

## Where this stands

All tasks implemented and pushed. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- Applied `#733`'s `kill -STOP` + `pgrep -P` child `kill -KILL` + `kill -KILL` + `wait` pattern to `inst_spin_stop`, `prog_spin_stop`, `pool_spin_stop`, and `cap_spin_stop`, plus direct-child reaping in `gate_prog_spin_stop` and `kill -STOP` before `_codeo_kill_tree KILL` in `rel_dry_test_watch_stop`.
- Guarded all six listed `read -r -t <> <(:)` tick sites (`install.sh`, `.devcontainer/codeo`, `scripts/gate.sh` x2, `scripts/release.sh` x2) plus `codeo-pool.sh` and `codeo-container.sh` with `2>/dev/null <> <(:) || rr=$?` and `((rr <= 128))` `sleep` fallback.
- Widened `lib/ui.sh:93` comment beyond Bash 5.2 (noting 4.4, 5.2 and 5.3).
- Stamped and synced container templates via `scripts/containers.sh --stamp && scripts/containers.sh --force`.
- Added `tests/spinner-stops.test.sh` and registered `^spinner-stops` in `tests/mac-check.sh`; added `changelog.d/746.md`.

## Outcome

Implemented all planned tasks for `#746`. Ready for `/codeo:qc`.

## Log

- 2026-12-31 — implemented #746 spinner stops, guarded tick waits, comment update, and tests · cost: unavailable · time: unavailable
