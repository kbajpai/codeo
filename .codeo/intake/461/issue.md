# Issue #461 — issue

## Where this stands

Filed by /codeo:triage (run 2026-12-16.kbajpai.3). The engineer approved the draft at the review gate; no separate question pass was needed because the finding and its evidence came from the archived dossier.

## Questions

None.

## Outcome

Filed as #461, labels set, card moved to Backlog.

## Draft

### Description

Several docs say less than the code does, or leave out behaviour. Found while closing #340 and recorded there as promised work (`.codeo/done/340/implement.md`). Each item below was re-checked against the current tree.

- `docs/first-workflow.md:78` says agy gets "the names of the suites' files, never their contents". `skills/implement/SKILL.md` sends every file name under the suites' `paths` globs, and says implementation file names are listed too. That understates what goes to Google.
- `docs/setting-up.md:181` and `docs/quickstart.md:158` name only qc, plan, issue and triage as agy's uses. `docs/review-engine.md` also describes a context map at `/codeo:init` and blind spec tests at `/codeo:implement`.

The dossier also named `docs/troubleshooting.md` (refusal list incomplete), `docs/extension-points.md` (`issue/start-section` text is copied as data, not followed) and `docs/clock.md` internals (only spot-checked). I did not re-check those here; the issue's first step is to confirm each one still holds.

### Motivation / Context

The first item understates a disclosure to a third party. This is the opposite direction from #347, which covers wording that says more than the code.

### Key Requirements

- Every claim above is checked against the current code or page, and a claim that no longer holds is dropped.
- Each remaining page says what the code does, no more and no less.

### Acceptance Criteria

- [ ] `docs/first-workflow.md` says the file names under the suites' `paths` globs are sent, implementation file names included, and never their contents.
- [ ] `docs/setting-up.md` and `docs/quickstart.md` name the init and implement roles of agy beside the four review points.
- [ ] Each of the troubleshooting, extension-points and clock items is either fixed or recorded in the issue as no longer true.

### Out of Scope

Wording that says more than the code does (#347). Code changes.

### Reference

Surfaced in `.codeo/done/340/implement.md`, `## Notes`, "promised, not filed". Triage fingerprint `qc:340:docs-say-less-than-code`.
