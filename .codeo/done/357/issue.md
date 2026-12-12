# Issue #357 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/357 |
| Branch | none |
| Updated | 2026-12-11 |

## Where this stands

Second of five issues from the reviewed agy dossier. Env stripping and --disable-slash-commands in review.sh run. Draft below awaits the review gate.

## Questions

### Q1 — Strip named secrets, or pass only an allow-list?

**Why it matters:** an allow-list can break agy sign-in or networking; a named strip cannot.
**Options:** strip named secrets · strict allow-list · named strip now, allow-list as open question.

**Answer:**
Strip named secrets (CLAUDE_*, ANTHROPIC_*, GH_TOKEN, GITHUB_TOKEN). The allow-list stays an open question.

## Notes

Proposed: no Issue Type, labels enhancement, agy, priority: medium (the exposure has no committed work waiting on it, and #342 is the real boundary; the privacy docs make it worth doing). No agy review requested.

## Outcome

Filed as #357 with labels enhancement, agy, priority: medium. No agy review requested.
