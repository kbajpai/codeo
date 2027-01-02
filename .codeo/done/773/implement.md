# Issue #773 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/773 |
| Branch | `fix/773-fix-tests-update-live-restore` |
| Updated | 2027-01-02 |

## Where this stands

Round 2 complete (86cf4475, addressing qc.md round 1 F1–F5); Round 1 complete for Tasks 1–3 (`fb86d6df`, `709e4473`); build (`true`) exits 0 and pre-flight checks (`dossier-check.sh`, `overlap.sh --outside 773`) are clean. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- 2027-01-02 — `sync-main.sh`: branch already contained `origin/main` (`095a926e`). `overlap.sh 773` printed nothing (exit 0). No shared environment configured.

## Outcome

Plan: `docs/plans/2027-01-02-773-update-live-leftovers.md`, Tasks 1–3 completed.

**Built:**
- Tasks 1–2 (`fb86d6df`): updated `tests/update-live.sh` to exclude unsettled workers from `codeo update` during restore and normal updates (restoring settled workers via `--host`, F16), check post-restore worker `codeo:` notes and `codeo update --check` so failed host plugin updates are never reported `restored` (F13), preserve `CODEO_HOME` and `XDG_DATA_HOME` in `restore_command` (F15), rename the post-restore version phase label to `after restore` (F17), preserve `errexit` in `run` and tolerate log write errors in `say` (F18), report unreported unsettled workers in `conclude` on every exit (F19), bound `settle` strictly to `drain_limit` with per-probe remaining budget and document SIGTERM behaviour (F20), pass `--` to `tee` (F22), and skip `settle` for workers that never connected (`<name>: failed: could not connect`, F24). Updated `tests/update-live.test.sh` to fix the `pool_setup` comment (F23), add process-group signal testing and `pgrep` skip guard (F21), and add regression tests for all changed behaviours.
- Task 3 (`709e4473`): added `changelog.d/773.md`.

**Documentation changed:** Header comment in `tests/update-live.sh` updated; no page under `docs/` changed; added `changelog.d/773.md`.

**Build result:** All four configured suites (`containers`, `shellcheck`, `tests`, `mac`) have build command `true` → exit 0 each.

**Pre-flight:** `overlap.sh --outside 773` exited 0; `overlap.sh 773` exited 0; `dossier-check.sh .codeo/773` exited 0.

**Deviations from the plan:** Combined Tasks 1 and 2 into one commit (`fb86d6df`) since `tests/update-live.test.sh` stubs and assertions updated alongside `tests/update-live.sh`.

### Round 2

2027-01-02
(send-back from qc.md round 1)

Fixed F1–F5 in `86cf4475`:
- F1: removed workers from `maybe_busy` only after `update-live-probe=1` proves them idle or after adding them to `unsettled`; moved `current_step_worker=""` after `add_maybe_busy`; added `t_interrupt_during_settle_still_skips_busy_worker`.
- F2: fixed `t_interrupt_after_update_still_logs_unsettled` to gate `SIGTERM` via `STUB_SIGNAL_AFTER='update --host ubuntu'` onto the second `update --check` (after `restore_needed=0`), asserting `restoring the workers` never ran and `conclude()` emitted `not restored: spark`.
- F3: updated `t_settle_respects_drain_limit_with_hanging_workers` to fail both workers (`STUB_FAIL='update --host *'`) and assert `ubuntu` gets `still not probed within 2s`.
- F4: tracked `check_failed_workers` in `restore()` and logged `FAIL restore check` unconditionally whenever `check_rc != 0`.
- F5: clarified header line 30 to mention `--check --host <worker>` per settled worker.

**Build result:** All four suites (`containers`, `shellcheck`, `tests`, `mac`) have build `true` → exit 0.

## Log

- 2027-01-02 — implemented Tasks 1–3 of docs/plans/2027-01-02-773-update-live-leftovers.md · cost: codeo 1.15.0 · 129m · gemini-4-neon-high 1.4M in + 25.8M cached / 88k out · gemini-helium-tiered-xhigh 83k in + 753k cached / 18k out · time: model 11m50s · tools 6m56s · network 3m46s · engineer 65m14s · idle 40m57s · wall 128m43s · on unrecorded
- 2027-01-02 — implemented round 2 fixes for qc.md round 1 (F1–F5) · cost: codeo 1.15.0 · 135m · gemini-4-neon-high 1.4M in + 28.7M cached / 99k out · gemini-helium-tiered-xhigh 210k in + 2.1M cached / 55k out · time: model 13m00s · tools 7m12s · network 4m09s · engineer 65m14s · idle 45m21s · wall 134m56s · on unrecorded
