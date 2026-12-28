# Issue (draft) — issue

| | |
|---|---|
| Draft | `new-spark-worker-test-failures.kbajpai` |
| Updated | 2026-12-28 |

## Where this stands

Collecting evidence from spark; not drafted yet.

## Questions

### Q1 — What do the spark environment and the full failure messages show?

Needed for the reproduction and observed-versus-expected: tool versions, the full `FAIL` blocks, where `clock` stops, and whether `gate-suites.test.sh` hangs when run alone.

**Answer:**

## Notes

- Gate run for PR #710 on spark (linux/arm64), suite `tests`, runner host: five files failed, `gate-suites.test.sh` never finished (178/179); interrupted by the engineer.
- Run alone on spark at `release/v1.13.2`: `intake-lease`, `gnu-free-intake-lease`, `wiki`, `agy-boundary` exit 1; `clock` exit 5 with no `FAIL` line.
- In the x86_64 home container: `intake-lease` (on `efac254`), `gnu-free-intake-lease`, `wiki`, `agy-boundary`, `clock` and `gate-suites` pass.
- PR #709's Linux suites passed on ubuntu.lan.
