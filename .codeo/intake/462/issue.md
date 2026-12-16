# Issue #462 — issue

## Where this stands

Filed by /codeo:triage (run 2026-12-16.kbajpai.3). The engineer approved the draft at the review gate; no separate question pass was needed because the finding and its evidence came from the archived dossier.

## Questions

None.

## Outcome

Filed as #462, labels set, card moved to Backlog.

## Draft

### Description

When fragments for `tools/changelog.sh assemble` mix a `Safe to bump mid-workflow:` of "no" with a "yes, with a step" note, the assembled line puts the yes-notes after the no-reasons, so a line such as `no — …; yes, with a step: …` is produced and the `yes, with a step:` prefix can repeat. Two dossiers call it a tool artifact and deferred it as out of scope: #340 (qc F10: dropping the leading `yes, ` "makes `tools/changelog.sh` repeat the step three times") and #450 (its implement notes).

The merge is at `tools/changelog.sh` where `safe_line`, `caution` and `yes_notes` are built (about lines 135-145 of the current file).

### Motivation / Context

Release notes read badly each time the fragments mix yes and no, and authors work around it by rewording fragments.

### Key Requirements

- The assembled `Safe to bump mid-workflow:` line reads cleanly when fragments mix no-reasons and yes-notes, with no repeated prefix.
- A line with only yes or only no fragments keeps its current form.

### Acceptance Criteria

- [ ] A test assembles fragments that mix no-reasons and yes-notes and checks the exact line.
- [ ] A test with only yes fragments and one with only no fragments still produces today's line.

### Out of Scope

Rewording any existing changelog section.

### Reference

`.codeo/done/340/qc.md` (F10), `.codeo/done/450/implement.md` notes. Triage fingerprint `implement:340:changelog-safe-line-merge`.
