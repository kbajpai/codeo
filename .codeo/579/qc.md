# Issue #579 — qc

## Round 1

### Build and suites

- `bash tools/shellcheck.sh` — pass (exit 0)
- `bash tests/rulesets.test.sh` — pass (all cases passed)
- `GATE_ONLY=pending|signal|hangup bash tests/gate.test.sh` — pass (all cases passed)
- Full Linux `tests/run.sh` and macOS `tests/mac-check.sh` (`studio.lan`) run in local `codeo gate` prior to merge.

### Acceptance criteria

- Signal during `merge_pr` after merge landed preserves `success` — verified by `t_signal_during_merge_that_lands_keeps_success`.
- Initial `pending` write permission error exits 4 before running gates while transient error warns and continues — verified by `t_pending_permission_failure_exits_4_before_gates` and `t_pending_write_failure_is_a_warning`.
- `tools/rulesets.sh check` catches pinned non-null `integration_id` and extra required status check contexts while accepting explicit `null` — verified by `rulesets_check_rejects_pinned_integration_id_or_extra_context_on_codeo_gate`.
- `docs/gate.md` and `changelog.d/579.md` updated.

### Independent review

- Reviewer: self-verification against `#579` acceptance criteria and invariants; no blocking findings.

### Findings

- None.

### Verdict

**Verdict: clear to open a pull request.**

## Outcome

qc: passed (round 1)
