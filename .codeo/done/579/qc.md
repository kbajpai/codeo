# Issue #579 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/579 |
| Branch | `fix/579-harden-codeo-gate-status-cleanup` |
| Updated | 2026-12-24 |

## Where this stands

Round 1 is clear on `65c4ab3`. Next is `/codeo:close`.

## Questions

None.

## Notes

- Full Linux (`tests/run.sh`) and macOS (`tests/mac-check.sh` on `studio.lan`) suites run in `codeo gate` before merge.

## Outcome

### Round 1 — 2026-12-24

Graded base: 70ff944f5344e5a7e5b267beaca835860dca473d

Graded commit: `65c4ab3`.

#### Commands

- `bash tools/shellcheck.sh`: exit 0.
- `bash tests/rulesets.test.sh`: `all cases passed`, exit 0.
- `GATE_ONLY=pending bash tests/gate.test.sh`: `all cases passed`, exit 0.
- `GATE_ONLY=signal bash tests/gate.test.sh`: `all cases passed`, exit 0.
- `GATE_ONLY=hangup bash tests/gate.test.sh`: `all cases passed`, exit 0.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| Signal during `merge_pr` after merge landed preserves `success` | met | `gate_cleanup` `MERGED` check and `t_signal_during_merge_that_lands_keeps_success` |
| Initial `pending` write permission error exits 4 before running gates; transient error warns and continues | met | `gate_status_perm_error`, `run_pr`, `t_pending_permission_failure_exits_4_before_gates`, and `t_pending_write_failure_is_a_warning` |
| `tools/rulesets.sh check` catches pinned non-null `integration_id` and extra required status check contexts while accepting explicit `null` | met | `norm_checks` / `rule_ok` and `rulesets_check_rejects_pinned_integration_id_or_extra_context_on_codeo_gate` |
| `docs/gate.md` and `changelog.d/579.md` updated; suites pass | met | `shellcheck.sh` and targeted suites passed; full Linux + Mac suites run in `codeo gate` |

#### Findings

None.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-24 — round 1: clear on 65c4ab3 · cost: unavailable · time: unavailable
