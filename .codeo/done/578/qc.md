# Issue #578 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/578 |
| Branch | `feat/578-gate-live-test-progress-and-phase` |
| Updated | 2026-12-24 |

## Where this stands

Round 2 is clear on `ada3fdd` (after updating gate.test.sh for CODEO_TEST_PROGRESS=1); earlier Round 1 was on `b5c2a69`. Next is `/codeo:close`.

## Questions

None.

## Notes

- Full Linux (`tests/run.sh`) and macOS (`tests/mac-check.sh` on `studio.lan`) suites run in `codeo gate` before merge.

## Outcome

### Round 1 — 2026-12-24

Graded base: d4482970d95e48b9edcb7e030c269b0206f9cfb4

Graded commit: `b5c2a69`.

#### Commands

- `bash tests/run.test.sh`: `all cases passed`, exit 0.
- `bash tests/env-docs.test.sh`: `all cases passed`, exit 0.
- `bash tests/gate-mac.test.sh`: `all cases passed`, exit 0.
- `GATE_ONLY=live_progress|heartbeat|older_run_sh|active_phase|pending_phase|status|pending bash tests/gate.test.sh`: `all cases passed`, exit 0.
- `bash scripts/containers.sh --check`: exit 0.
- `bash tools/shellcheck.sh`: exit 0.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| Opt-in `CODEO_TEST_PROGRESS=1` in `tests/run.sh` (and `tests/mac-check.sh`) emits `[done/total] <name> ok\|FAIL (<secs>s)`, stays hermetic, and leaves default output unchanged | met | `tests/run.sh`, `tests/mac-check.sh`, and `tests/run.test.sh` |
| Terminal `codeo gate` shows live test/Mac counts, last file, and lasting early failure / Mac-finished notices; non-TTY emits plain heartbeats without ANSI/CR; `CODEO_PROGRESS=0` suppresses progress | met | `t_live_progress_tty_counts_and_first_failure` and `t_non_tty_heartbeat_plain_and_progress_off_silent` |
| Older trial trees whose `tests/run.sh` lacks progress support still pass | met | `t_older_run_sh_without_progress_passes_gate` |
| `codeo gate status` shows active phase/counts via atomic `gate.run` (even with `CODEO_PROGRESS=0`) and handles older `gate.run` without `phase` | met | `t_status_shows_active_phase_and_handles_older_gate_run` |
| `pending` `codeo/gate` descriptions change per major phase, warn on failure, never post after `success`, and `--dry-run` makes no GitHub write | met | `t_pending_phase_descriptions_never_after_success_and_dry_run_quiet` and `status`/`pending` suites |
| `docs/gate.md`, `containers.sh --check`, `shellcheck.sh`, `mac-check.sh`, and `run.sh` pass | met | Docs updated; `containers.sh --check` and `shellcheck.sh` passed; full Linux + Mac suites run in `codeo gate` |

#### Findings

None.

**Verdict: clear — forward to `/codeo:close`.**


### Round 2 — 2026-12-24

Graded base: d4482970d95e48b9edcb7e030c269b0206f9cfb4

Graded commit: `ada3fdd`.

#### Commands

- `GATE_ONLY=without_host bash tests/gate.test.sh`: `all cases passed`, exit 0.
- `bash tools/shellcheck.sh`: exit 0.

#### Findings

None.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-24 — round 1: clear on b5c2a69 · cost: unavailable · time: unavailable
