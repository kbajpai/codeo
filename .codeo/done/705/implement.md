# Issue #705 — implement

| | |
|---|---|
| Issue | [#705](https://github.com/kbajpai/codeo/issues/705) — fix(gate): the Mac worker discards standard error after the first suite |
| Branch | `fix/705-fix-gate-mac-worker-discards` |
| Updated | 2026-12-29 |

## Where this stands

All tasks in `docs/plans/705-gate-mac-stderr.md` completed and committed. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- TDD red confirmed before editing `scripts/gate-mac.sh`: all 5 new assertions in `t_gate_mac_preserves_stderr_on_failure_and_subsequent_suites` failed on unmodified `scripts/gate-mac.sh`.

## Outcome

- **What was built:**
  - `scripts/gate-mac.sh`: replaced all 7 `exec 8>&- 2> /dev/null || true` occurrences with `exec 8>&- || true` so closing FD 8 no longer redirects FD 2 to `/dev/null` for the remainder of the script.
  - `tests/gate-mac.test.sh`: added `t_gate_mac_preserves_stderr_on_failure_and_subsequent_suites` testing a single failing suite (exit 2), two suites where the first passes and the second writes stderr and fails (exit 4), and a mapped infra exit code (3 -> 1) preserving stderr and `gate-mac: suite <name> FAIL (exit <rc>)`.
  - `changelog.d/705.md`: added single-bullet changelog fragment.
- **Documentation pages changed:** None (per plan).
- **Build result:** All configured suites' build commands (`true`) exit 0.
- **Deviations from plan:** None.

## Log

- 2026-12-29 — implemented all tasks from docs/plans/705-gate-mac-stderr.md · cost: unavailable · time: unavailable
