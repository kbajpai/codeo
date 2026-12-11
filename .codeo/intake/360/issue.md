# Issue #360 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/360 |
| Branch | none |
| Updated | 2026-12-11 |

## Where this stands

Last of five issues from the reviewed agy dossier. Per-point agy model/effort and a CODEO_REVIEW_DEFAULT env var. Draft below awaits the review gate.

## Questions

### Q1 — Where does the personal default live?

**Why it matters:** decides the new surface to build and document.
**Options:** env var · user file · both.

**Answer:**
Env var only, CODEO_REVIEW_DEFAULT.

### Q2 — What does consent look like with a default?

**Why it matters:** today the typed cue is the consent to send files to Google.
**Options:** ask a yes at each manifest · treat the env var as the cue.

**Answer:**
Ask a yes at each manifest.

### Q3 — A project can set env vars in committed container files; how is that handled?

**Why it matters:** keeps "a project can never turn agy on" true.
**Options:** require engineer-set and add a doctor warning · document only.

**Answer:**
Require engineer-set; doctor warns when a committed container file sets it.

## Notes

Proposed: no Issue Type, labels enhancement, agy, priority: low (polish; typing the cue works). No agy review requested. This changes how the cue works, so it touches a stated privacy invariant; Q2 and Q3 keep it.

## Outcome

Filed as #360 with labels enhancement, agy, priority: low. No agy review requested.
