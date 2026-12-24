# Issue #579 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/579 |
| Branch | `fix/579-harden-codeo-gate-status-cleanup` |
| Updated | 2026-12-23 |

## Where this stands

Planned and approved for unattended overnight execution. Next is `/codeo:implement`.

## Questions

None.

## Notes

- Open questions resolved cleanly:
  1. Initial `pending` status write fails fast (exit 4 before running gates) on HTTP 401/403/404 permission/auth refusals while keeping transient network/5xx errors as warnings.
  2. Exact `required_status_checks` list matching (`context` + normalized `integration_id // null`) applies uniformly to all `required_status_checks` rulesets (`codeo-gate` and `main-checks`).

## Outcome

**Decided.**
- `scripts/gate.sh`: check `gh pr view --json state` in `gate_cleanup()` when `gate_status_last == success`, skipping the `error` write if the PR is already `MERGED`; fail fast with exit 4 on non-transient permission/auth refusals during the initial `pending` write.
- `tools/rulesets.sh`: require exact normalized `required_status_checks` entries (`context` and `integration_id // null`) on `required_status_checks` rules.
- `docs/gate.md`: document both status behaviors accurately.
- Tests in `tests/gate.test.sh`, `tests/fixtures/gate-lib.sh`, and `tests/rulesets.test.sh`, plus `changelog.d/579.md`.

### Footprint

```
files:      scripts/gate.sh, tools/rulesets.sh, docs/gate.md, tests/gate.test.sh, tests/fixtures/gate-lib.sh, tests/rulesets.test.sh, changelog.d/579.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-23 — planned inline for #579 · cost: unavailable · time: unavailable
