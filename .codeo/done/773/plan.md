# Issue #773 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/773 |
| Branch | `fix/773-fix-tests-update-live-restore` |
| Updated | 2027-01-02 |

## Where this stands

Planned and ready for `/codeo:implement`.

## Questions

None.

## Notes

- Checked `inflight.sh --except 773`: no other workflow in flight.
- No invariants document, no shared environment, and no `wiki` module configured.

## Outcome

Plan: `docs/plans/2027-01-02-773-update-live-leftovers.md` (one pull request, three tasks: fix `tests/update-live.sh` for F16/F13/F15/F17–F20/F22/F24, add/update tests in `tests/update-live.test.sh` including F21/F23, and add `changelog.d/773.md`).
Shape: an executable implementation plan under `docs/plans/`.

**Decided.**
1. Exclude `$unsettled` workers from restore and normal-path updates by invoking `codeo update --host <name>` per settled worker when any worker is unsettled (F16).
2. Verify post-restore state via both captured worker `codeo:` notes and post-restore `codeo update --check` (pool-wide or `--host` per settled worker) so a failed host plugin update is never reported as `restored` (F13).
3. Include `CODEO_HOME` (even with `CODEO_SERVE_HOME`/`--pool`) and `XDG_DATA_HOME` (when active) in `restore_command` (F15); rename post-restore version check phase to `after restore` (F17); preserve `errexit` in `run` and tolerate log write errors in `say` (F18); report any unreported `unsettled` workers in `conclude` (F19); cap per-probe `worker_ssh` timeout to remaining `drain_limit` and document SIGTERM behaviour (F20); add process-group signal test and `pgrep` skip guard (F21); pass `--` to `tee` (F22); fix `pool_setup` comment (F23); skip `settle` for workers whose step back printed `<name>: failed: could not connect` (F24).

**Rejected.**
- Running pool-wide `codeo update` and only warning after the fact: violates the main requirement that a busy worker gets no `codeo update`.
- Skipping `--check` after restore and relying only on `codeo:` notes: misses older workers (`<= v1.15.0`) that suppress plugin notes under `-q`.

**Documentation.** No page under `docs/` moves; updated header comment in `tests/update-live.sh` and added `changelog.d/773.md`.

**Intake questions resolved.** None.

### Footprint

```
files:      tests/update-live.sh, tests/update-live.test.sh, changelog.d/773.md, docs/plans/2027-01-02-773-update-live-leftovers.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2027-01-02 — planned: docs/plans/2027-01-02-773-update-live-leftovers.md (engineering:architecture unavailable; applied options/trade-off structure directly) · cost: codeo 1.15.0 · 123m · gemini-4-neon-high 1.3M in + 22.6M cached / 66k out · gemini-helium-tiered-xhigh 83k in + 753k cached / 18k out · time: model 11m15s · tools 5m01s · network 3m31s · engineer 65m14s · idle 37m32s · wall 122m33s · on unrecorded
