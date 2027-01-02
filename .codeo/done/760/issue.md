# Issue #760 — issue

| | |
|---|---|
| Issue | `#760` |
| URL | https://github.com/kbajpai/codeo/issues/760 |
| Updated | 2026-12-31 |

## Where this stands

Filed as [#760](https://github.com/kbajpai/codeo/issues/760) and moved to Backlog on the project board.

## Questions

No open questions — root cause was reproduced directly from the reported `codeo go 757 --host spark` run on Bash 5.3.9 (`codeo 1.15.0`).

## Notes

- **Title:** `fix(ui): subshells inherit spinner PID and SIGKILL the parent's spinner`
- **Issue Type:** none (user-owned repository has no Issue Types)
- **Labels:** `bug`, `priority: medium`
- **Priority:** `medium` — worth doing; the command still completes normally, so the effect is limited to loud `Killed` job-control output on stderr during `codeo go` steps `[2/7]` and `[6/7]`.

## Outcome

Filed on `kbajpai/codeo` as [#760](https://github.com/kbajpai/codeo/issues/760) with labels `bug`, `priority: medium`, start section filled with `#760`, and placed in Backlog on the project board.

## Log

- 2026-12-31 — Phase 1 root-cause investigation reproduced subshell `Killed` spinner dump on Bash 5.3.9; full draft recorded for review gate · cost: unavailable · time: unavailable
- 2026-12-31 — Approved by engineer; filed as #760 (https://github.com/kbajpai/codeo/issues/760), start section patched, intake dossier renamed to 760 · cost: unavailable · time: unavailable
