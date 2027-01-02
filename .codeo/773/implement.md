# Issue #773 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/773 |
| Branch | `fix/773-fix-tests-update-live-restore` |
| Updated | 2027-01-02 |

## Where this stands

Round 1 complete for Tasks 1–3 (`fb86d6df`, `709e4473`); build (`true`) exits 0 and pre-flight checks (`dossier-check.sh`, `overlap.sh --outside 773`) are clean. Ready for `/codeo:qc`.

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

## Log

- 2027-01-02 — implemented Tasks 1–3 of docs/plans/2027-01-02-773-update-live-leftovers.md · cost: codeo 1.15.0 · 129m · gemini-4-neon-high 1.4M in + 25.8M cached / 88k out · gemini-helium-tiered-xhigh 83k in + 753k cached / 18k out · time: model 11m50s · tools 6m56s · network 3m46s · engineer 65m14s · idle 40m57s · wall 128m43s · on unrecorded
