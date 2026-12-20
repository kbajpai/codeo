# Issue #519 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/519 |
| Updated | 2026-12-20 |

## Where this stands

Delegated by `/codeo:triage` (run 5, Q2). Problem restated and checked against `tests/review.test.sh:486-501` on `origin/main`; no duplicate among open issues (#510 and #514 are different scopes). Two questions open before drafting (Q1-Q2).

## Questions

### Q1 — Scope: only this one case, or every test that shims `rm` / calls `command -v rm`?

**Why it matters:** one case is a small fix; a sweep adds an audit requirement and acceptance criterion.
**Options:** this case only; sweep `tests/` for the same pattern and fix any hit (proposed: this case only, and name any other hit in the issue as a follow-up).

**Answer:**

### Q2 — What does done look like?

**Why it matters:** fixes the acceptance criteria.
**Options:** (a) `bash tests/review.test.sh` passes in a Claude Code container shell and still passes on native Linux and in CI, and the case still fails closed (exit 15) when the header file cannot be removed (proposed); (b) also record the triage-ledger rows `qc:403:F10`-style dismissals as obsolete.

**Answer:**

## Notes

Evidence: `tests/review.test.sh:488` `real_rm=$(command -v rm)`, and the shim at line 496 ends `exec <real_rm> "$@"`. QC for #491 (F2) reproduced exit 127 (want 15) on `origin/main` in the container; I did not re-run it here. Eight earlier QC runs dismissed it: qc:403:F10, qc:451:F4, qc:473:F6, qc:489:F1, qc:428:rm-shim, qc:500:F5, qc:342:F5, qc:499:F4.
Proposed title: Make the review.test.sh rm-shim case pass in a Claude Code container shell.
Proposed labels: `enhancement`? — a test fix, closest existing label to be chosen at the gate; priority `low` (follow-up nobody is blocked on, though it recurs in every container QC run — the engineer may raise it to `medium`).

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-20 — draft started from triage; Q1-Q2 raised
- 2026-12-20 — Q1-Q2 answered with the proposed defaults; filed as #519 with `bug`, `priority: medium` (engineer raised from low); engineer added: keep the real-rm lookup compliant with tests/system-path.test.sh
