# Issue #371 — issue

| | |
|---|---|
| Issue | not filed yet |
| Branch | none |
| Updated | 2026-12-11 |

## Where this stands

Called from /codeo:triage run 2026-12-11.kbajpai.3, Q2. Reproduced with the line-209 sed expression: `token <x>`, bare 40-hex and `user:pass@` URL pass through. Correction to the triage question: the cause is printed to the terminal, not posted in an issue comment. Draft below awaits the review gate.

## Questions

### Q1 — Unprefixed 40-hex tokens: redact, keyword-only, or leave?

**Why it matters:** redacting any 40-hex also hides commit SHAs in errors.
**Options:** redact all, accept hidden SHAs · redact only after a keyword · leave bare hex alone.

**Answer:**
Redact them, accept hidden SHAs.

## Notes

Proposed: no Issue Type, labels bug, priority: low. Triage said "a credential could be published in an issue comment"; reading the code shows the cause is printed, not posted, so the exposure is narrower (scrollback, logs, a session transcript) and the issue is proposed as low. No agy review requested.

## Outcome

_Pending — written at the hand-off._
