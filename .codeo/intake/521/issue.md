# Issue #521 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/521 |
| Updated | 2026-12-20 |

## Where this stands

Delegated by `/codeo:triage` (run 6, Q1 + Q2 folded). The engineer chose to file it, folding the false refusals in. Draft presented at the review gate with the proposed defaults below; no open question.

## Questions

### Q1 — Done means a parser, or a better text lint?

**Why it matters:** #441's plan ruled a parser out; a parser changes the size of the issue.
**Options:** keep a text lint, refuse the listed shapes, name what remains in the header (proposed) · allow a parser if planning finds it necessary.

**Answer:** Proposed default taken into the draft; the engineer approves or changes it at the gate.

## Notes

Evidence: on `origin/main`, `tools/pins.sh` has `group_depth` (line 202), `hand_re` already matching `fi)` (line 232) and `apt_re` already handling `<&` (line 230), so two of the recorded minors look fixed; the draft says to re-check each at planning.
Duplicates: none (#513 is macOS portability, #441 is closed).
Proposed: title "Close the fail-open gaps and false refusals left in the tools/pins.sh lint by #441"; labels `bug`, `priority: medium` (limited effect: each shape needs unusual quoting right after a check; no workaround is needed for normal use).

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-20 — draft written from triage
- 2026-12-20 — filed as #521 with bug, priority: medium; engineer approved the draft
