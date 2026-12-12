# Issue #363 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/363 |
| Branch | none |
| Updated | 2026-12-11 |

## Where this stands

Called from /codeo:triage run 2026-12-11.kbajpai.3, Q1. Reproduction attempted: not reproduced in this session (10 sequential runs, 3 rounds of 6 parallel runs, all passed); the cause is taken from #338's qc.md F2. Draft below awaits the review gate.

## Questions

### Q1 — How wide should the fix reach?

**Why it matters:** the same SIGPIPE pattern may exist in other hook tests (#220's family).
**Options:** no-jq cases only · sweep all hook tests.

**Answer:**
No-jq cases only.

## Notes

Proposed: no Issue Type, labels bug, priority: medium (the suite is the gate and rerunning is a workaround). The `agy` label is not used: agy has no part in this. No agy review requested.

## Outcome

Filed as #363 with labels bug, priority: medium. No agy review requested.
