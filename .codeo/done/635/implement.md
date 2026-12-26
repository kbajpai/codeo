# Issue #635 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/635 |
| Branch | `fix/635-codeo-gate-status-shows-pr` |
| Updated | 2026-12-25 |

## Where this stands

Implementation complete and pushed. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

Implemented `docs/plans/2026-12-25-gate-next-pr-status-635.md` with zero deviations:

- `scripts/gate.sh`:
  - `gate_lock_take`: accept optional `<pr>` (default `""`) and `<phase>` (default `"starting"`); on busy lock (`! flock -n 9`), print `codeo gate: busy: PR #$hpr by pid $pid` only when `hpr` matches `^[1-9][0-9]*$`, otherwise print `codeo gate: busy: another run holds the lock (pid $pid)` (or `another run holds the lock` when `pid` is absent); write the initial `gate.run` atomically via `gate_run_write "$phase"`.
  - `cmd_next`: take the lock with `gate_lock_take "" "checking queue"` instead of `gate_lock_take "-"`; once `queued_pr` picks `$pr`, update `gate_run_pr=$pr` and `gate_run_started=$(date +%s)` and atomically write `gate.run` via `gate_run_write "starting"` (replacing the raw `printf ... > "$gate_run_file"`).
  - `run_pr`: defensively set `gate_run_pr=$pr` at entry so every subsequent phase update (`gate_prog_start`, `gate_prog_spin_start`) keeps the picked PR number in `gate.run`.
  - `cmd_status`: format `PR #$hpr, ` only when `hpr` matches `^[1-9][0-9]*$`, omitting it before a PR is picked (or for legacy `pr=-` run files) so output reads `busy: phase: checking queue, pid ...` or `busy: pid ...` rather than `PR #-`.
- `tests/gate.test.sh`: added three TDD test cases (`t_next_status_and_busy_report_picked_pr_across_phases`, `t_watch_once_status_and_busy_report_picked_pr_after_phase_update`, `t_legacy_dash_pr_in_gate_run_does_not_look_like_a_pr_number`) verified red before the fix and green after.
- `changelog.d/635.md`: added `Fixed` fragment for `#635`.
- Verified `bash tools/shellcheck.sh`, `bash scripts/containers.sh --check`, `tests/gate-user.test.sh`, `tests/gate-mac.test.sh`, `tests/gate-suites.test.sh`, and `tests/gate.test.sh` (note: `t_hangup_after_success_overwrites_it` verified with default `SIGHUP` since the harness shell inherits `SIG_IGN` for `HUP`).

## Log

- 2026-12-25 — implemented: docs/plans/2026-12-25-gate-next-pr-status-635.md (shellcheck, containers --check, and gate* suites green) · cost: unavailable · time: unavailable
