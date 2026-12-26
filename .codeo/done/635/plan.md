# Issue #635 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/635 |
| Branch | `fix/635-codeo-gate-status-shows-pr` |
| Updated | 2026-12-25 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/2026-12-25-gate-next-pr-status-635.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-gate-next-pr-status-635.md`.

Decisions:

- Update `cmd_next` in `scripts/gate.sh` to take the lock with `gate_lock_take "" "checking queue"` (no `"-"` placeholder) and, once `queued_pr` picks `$pr`, set `gate_run_pr=$pr` and `gate_run_started=$(date +%s)` and atomically write `gate.run` via `gate_run_write "starting"`; also set `gate_run_pr=$pr` defensively in `run_pr`.
- Update `cmd_status` and `gate_lock_take` in `scripts/gate.sh` to format `PR #$hpr` only when `[[ $hpr =~ ^[1-9][0-9]*$ ]]`, omitting `PR #...` in `cmd_status` (`busy: phase: <phase>, pid ...` / `busy: pid ...`) and reporting `busy: another run holds the lock (pid <pid>)` in `gate_lock_take` before a PR is picked (or for legacy `pr=-` run files).
- Add TDD tests in `tests/gate.test.sh` covering `gate next` before a PR is picked, `gate next` and `gate watch --once` after phase updates (`tests (1/4)`), busy second commands (`run` and `next`), and legacy `pr=-` run files.

Documentation pages changed under `docs/`: none (`docs/gate.md` already documents the intended `busy: PR #<N>, phase: <phase>, pid <pid>, since <time>` format).

### Footprint

```
files:      scripts/gate.sh, tests/gate.test.sh, changelog.d/635.md, docs/plans/2026-12-25-gate-next-pr-status-635.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-25 — planned: docs/plans/2026-12-25-gate-next-pr-status-635.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable
