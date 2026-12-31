# Issue #747 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/747 |
| Branch | `fix/747-fix-tests-gate-hangup-case` |
| Updated | 2026-12-30 |

## Where this stands

All tasks in `docs/plans/2026-12-30-747-tests-gate-sighup-ignored.md` are complete and the build commands pass. Handing off to `/codeo:qc`.

## Questions

None.

## Notes

None.

## Outcome

Implemented both tasks from `docs/plans/2026-12-30-747-tests-gate-sighup-ignored.md`:

- **Task 1 (`tests/gate.test.sh`):**
  - Reproduced the failure (`(trap '' HUP; GATE_ONLY=t_hangup_after_success bash tests/gate.test.sh)` → `FAIL: t_hangup_after_success_overwrites_it — exit code: want [129] got [4]`, exit 1).
  - Added pure-bash `sighup_is_ignored` probe using a child `bash -c 'trap "exit 42" HUP; kill -HUP $$ 2>/dev/null; exit 0'`.
  - Updated `signal_while_blocked` so that when `$3 == HUP` and `SIGHUP` is ignored on entry, it restores `SIG_DFL` via `env --default-signal=HUP` or `perl` (each verified with the same exit-42 probe), or removes the FIFO, prints `SKIP: $case_desc — SIGHUP is ignored on entry and cannot be restored to default disposition`, and sets `wrc=skip` when neither can restore it.
  - Updated `t_hangup_after_success_overwrites_it` to return cleanly on `wrc == skip` and keep the unchanged direct exit-129 check under the default `SIGHUP` disposition.
  - Added regression case `t_hangup_under_ignored_sighup_passes` to `cases=(...)`.
- **Task 2 (`changelog.d/747.md`):**
  - Added changelog fragment `changelog.d/747.md`.

**Documentation:** No page under `docs/` changed (per plan).

**Build:** All configured suite `build` commands (`containers`, `shellcheck`, `tests`, `mac`) are `true` (exit 0).

**Deviations:** None.

## Log

- 2026-12-30 — implemented tasks 1–2 from docs/plans/2026-12-30-747-tests-gate-sighup-ignored.md · cost: unavailable · time: unavailable
