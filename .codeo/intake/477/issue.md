# Issue #477 — issue

| | |
|---|---|
| Draft | `new-403-home-sync-leftovers.kbajpai` |
| Updated | 2026-12-18 |

## Where this stands

Called by `/codeo:triage` (run 2026-12-18, Q3: file F1-F6 and F8; dismiss F10). Checked on `main`: F1 (`home-sync.sh:115-116`), F2 (line 75), F3 and F4 (header, line 127) and F8 (`mac-check.sh` has no `home-sync`). F5 and F6 are from QC's wording. At the review gate.

## Questions

None.

## Notes

- F7 and F9 not filed (doc wording); F10 dismissed by the engineer as a container-only `rm` guard artefact.

## Draft

**Title:** Close the home-checkout sync notice, timeout and test leftovers from #403

**Labels:** `bug`. **Priority:** `priority: low` (polish; nothing is waiting on it).

**Body:** /tmp/claude-1000/s/635329261056/scratchpad/i-403/body-with-section.md

## Outcome

Filed as #477 with labels bug, priority: low, approved by the engineer at the review gate.

## Log

- 2026-12-18 — drafted from /codeo:triage Q3; at the review gate.
- 2026-12-18 — approved and filed as #477.
