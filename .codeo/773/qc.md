# Issue #773 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/773 |
| Branch | `fix/773-fix-tests-update-live-restore` |
| Updated | 2027-01-02 |

## Where this stands

Round 2 done: **clear — forward to `/codeo:close`**. All Round 1 findings (F1–F5) fixed; suites pass; independent `pro` review is Ready to merge: Yes (0 Critical, 0 Important). All suites pass, but the independent `pro` code review identified two Important (blocking) findings: a signal-interruption race in `settle()` that clears `maybe_busy` before probing, and an F19 test that interrupts before `restore_needed=0`.

## Questions

None.

## Notes

- No invariants document, no shared environment, and no `qc/invariants-extra` or `qc/wiki-rules` overlay are configured.

## Outcome

### Round 1 — 2027-01-02

Graded base: 095a926e388c7bdd87d1551c7aaf403c152b6b83

Graded head: `9f9c9af2f78a2929b165efa87daf8619846081b6`. `sync-main.sh --abort-on-conflict` exited 0 (`already contains origin/main`). `overlap.sh 773` and `overlap.sh --outside 773` printed nothing (exit 0).

**Build.** All four suites (`containers`, `shellcheck`, `tests`, `mac`) have build command `true` → exit 0 each.

**Suites.**
- `containers`: `bash scripts/containers.sh --check` → exit 0.
- `shellcheck`: `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` → exit 0.
- `tests`: `bash tests/run.sh '^update-live' gnu-free.test pipefail-safe system-path changelog template-manifest containers.test` → exit 0 (`all cases passed`).
- `mac`: `bash tests/mac-check.sh` runs on `studio.lan` via `codeo gate`.

**Acceptance criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| With one worker still busy after the wait, that worker gets no `codeo update`, the other workers are restored, and the log names it with a restore command. | not met — race if interrupted mid-`settle()` (F1) | `tests/update-live.sh:342-343` clears `maybe_busy` before probing. |
| A failed host plugin update on a worker is not reported as `restored` (F13). | met | `tests/update-live.sh:492-529`, `t_restore_fails_on_failed_host_plugin_update`. |
| F15 and F17 to F24 are each fixed, or documented in the script's header with the reason. | met | Verified across `tests/update-live.sh` and `tests/update-live.test.sh` (see F3–F5 minor polish). |
| The cases above that change behaviour have tests in `tests/update-live.test.sh`. | not met — F19 test interrupts before `restore_needed=0` (F2) | `tests/update-live.test.sh:819-832`. |

**Review (independent `research` subagent, `pro` model, `QC review: #773`).** Handed only verbatim acceptance criteria and non-`.codeo/` diff (`095a926e..9f9c9af2`). Verdict: Ready to merge: No (2 Important, 3 Minor).

**Findings.**

- **F1** — blocking, `/codeo:implement`. `settle()` (`tests/update-live.sh:342-343`) clears `maybe_busy` and `current_step_worker` before probing; a signal arriving mid-`settle()` lets `restore()` → `settle()` see empty candidates and run pool-wide `codeo update` against a possibly busy worker. Also clear `current_step_worker` after `add_maybe_busy` at lines 647-653.
- **F2** — blocking, `/codeo:implement`. `t_interrupt_after_update_still_logs_unsettled` (`tests/update-live.test.sh:819-832`) interrupts before `restore_needed=0` (so `restore()` runs instead of `conclude()`'s F19 guard) and contains an unused first sub-run.
- **F3** — non-blocking, `/codeo:implement`. `t_settle_respects_drain_limit_with_hanging_workers` only probes one worker and has a duplicate `STUB_FAIL` arg.
- **F4** — non-blocking, `/codeo:implement`. `restore()` skips `FAIL restore check` when `update_rc != 0` and omits `--check`-failing workers from `not restored:`.
- **F5** — non-blocking, `/codeo:implement`. Header line 30 omits the per-settled-worker `--check --host` detail.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2027-01-02

Graded base: 095a926e388c7bdd87d1551c7aaf403c152b6b83

Graded head: `62e3f7a1dd558eef0eff9c4388cae1fca7359dd5`. `sync-main.sh --abort-on-conflict` exited 0 (`already contains origin/main`). `overlap.sh 773` and `overlap.sh --outside 773` printed nothing (exit 0).

**Build.** All four suites (`containers`, `shellcheck`, `tests`, `mac`) have build command `true` → exit 0 each.

**Suites.**
- `containers`: `bash scripts/containers.sh --check` → exit 0.
- `shellcheck`: `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` → exit 0.
- `tests`: `bash tests/run.sh '^update-live' gnu-free.test pipefail-safe system-path changelog template-manifest containers.test` → exit 0 (`all cases passed`, 49 cases in `update-live.test.sh`).
- `mac`: `bash tests/mac-check.sh` runs on `studio.lan` via `codeo gate`.

**Acceptance criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| With one worker still busy after the wait, that worker gets no `codeo update`, the other workers are restored, and the log names it with a restore command. | met | `tests/update-live.sh` `settle()`/`restore()`/normal-path settled-only `--host` updates; `t_worker_still_busy_or_unprobeable_is_not_restored` and `t_interrupt_during_settle_still_skips_busy_worker`. |
| A failed host plugin update on a worker is not reported as `restored` (F13). | met | `tests/update-live.sh` `restore()` worker `codeo:` note scan + post-restore `--check`; `t_restore_fails_on_failed_host_plugin_update`. |
| F15 and F17 to F24 are each fixed, or documented in the script's header with the reason. | met | F15 (`restore_command`), F17 (`after restore` phase label), F18 (`say` + `run` `had_e`), F19 (`conclude()` unreported `unsettled`), F20 (per-probe `drain_limit` budget + header SIGTERM note), F21 (process-group signal test + `pgrep` skip), F22 (`tee -a --`), F23 (`pool_setup` comment), F24 (`could not connect` skips `settle`). |
| The cases above that change behaviour have tests in `tests/update-live.test.sh`. | met | 9 new/updated cases in `tests/update-live.test.sh`, all registered in `cases=` and passing. |

**Earlier findings.**
- F1 (blocking in round 1) — fixed by `86cf4475` (`remove_maybe_busy` on idle/unsettled, `current_step_worker=""` after `add_maybe_busy`, tested by `t_interrupt_during_settle_still_skips_busy_worker`).
- F2 (blocking in round 1) — fixed by `86cf4475` (`STUB_SIGNAL_AFTER='update --host ubuntu'` gating `SIGTERM` onto second `update --check` after `restore_needed=0`).
- F3, F4, F5 (non-blocking in round 1) — fixed by `86cf4475`.

**Review (independent `research` subagent, `pro` model, `QC review: #773 round 2`).** Handed only verbatim acceptance criteria and non-`.codeo/` diff (`095a926e..62e3f7a1`). Checked `bash -n`, `shellcheck.sh`, signal safety, F13–F24 semantics, portability, and changelog. Verdict: Ready to merge: Yes, 0 Critical, 0 Important, 5 Minor notes.

**Findings.**

Blocking findings: none.
- **F6** — non-blocking, `/codeo:implement` (Minor). In `restore()`'s `else` branch, a failed `update --host "$name"` fails restore honestly (`update_rc=1`) but omits `$name` from `not restored:` if its `--version` still matches `$expected`.
- **F7** — non-blocking, `/codeo:implement` (Minor). Header line 30 wraps to ~166 columns; line 33 notes `SIGTERM` alone (same applies to `SIGINT`/`SIGHUP` sent to PID alone).
- **F8** — non-blocking, `/codeo:implement` (Minor). Literal `--out -` is interpreted as stdout by GNU `tee` even after `--`.
- **F9** — non-blocking, `/codeo:implement` (Minor). Final hung probe's `sleep 1` kill grace can add ~1.1s to `drain_limit` (pre-existing).
- **F10** — non-blocking, `/codeo:implement` (Minor). Minor negative-case test coverage gaps for F13/F15.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2027-01-02 — qc round 1: back to /codeo:implement (F1, F2) · cost: codeo 1.15.0 · 130m · gemini-4-neon-high 1.2M in + 26.3M cached / 90k out · gemini-helium-tiered-xhigh 210k in + 2.1M cached / 55k out · time: model 11m13s · tools 6m28s · network 3m18s · engineer 65m14s · idle 43m39s · wall 129m52s · on unrecorded
- 2027-01-02 — qc round 2: clear — forward to /codeo:close · cost: codeo 1.15.0 · 136m · gemini-4-neon-high 1.2M in + 29.3M cached / 97k out · gemini-helium-tiered-xhigh 326k in + 2.9M cached / 100k out · time: model 12m02s · tools 6m36s · network 3m49s · engineer 65m14s · idle 48m06s · wall 135m47s · on unrecorded
