# new-release-after-223 — issue

| | |
|---|---|
| Issue | _not filed yet_ |
| Branch | _none — intake_ |
| Updated | 2026-11-28 |

## Where this stands

Round 1. Problem restated; no duplicate (the last release issue, #213 for v1.0.11, is closed).
Q1-Q3 open.

**Problem as understood:** cut the next codeo release from `main` once #223 (`/codeo:meta`, host
record) has merged, and pin this project to it, the same way #213 did for v1.0.11. Merged since
v1.0.11 so far: #181 (via #218), #217 (via #221), #207 (via #222); #213's pin (#216) is not a
change to release. #207 introduced changelog fragments (`changelog.d/207.md`), so the release
also gathers fragments into the version section, not only `## Unreleased`.

## Questions

### Q1 — Which version: v1.0.12 (patch, as every earlier release) or v1.1.0?

**Why it matters:** sets the title, every version string the checklist bumps, and the tag. #217
adds new `codeo` commands and #223 adds a new skill, which by semver is a minor bump; every
release so far has been a patch bump regardless.
**Options:** v1.0.12 · v1.1.0 · you pick.

**Answer:**

### Q2 — Gate only on #223, or also on other issues?

**Why it matters:** decides the gating line and the acceptance criterion "… is closed before the
release PR is opened". With #223 only, anything else that merges before the release starts ships
too, and everything open after that waits.
**Options:** #223 only · #223 plus named issues · you pick.

**Answer:**

### Q3 — Same shape as #213: README check, release PR, clean-clone test, tag (yours), GitHub Release, then a pin PR?

**Why it matters:** if yes, the body follows #213's requirements and criteria with the new
version; if not, the steps you want dropped or added change the criteria.
**Options:** same as #213 · changes (say which).

**Answer:**

## Notes

**Answers given in conversation:** "Go with your picks" for Q1-Q3. Picks: v1.0.12 (patch, as every earlier release), gated on #223 only, same shape as #213.

**Draft at the review gate:** title `Release v1.0.12 from main once #223 is closed, check the README, and pin codeo to it`; label `enhancement`; no Issue Type (the repository has none); priority `medium` (worth doing, nothing blocked), the same as #213; body in `body.md`.

- Previous release issues: #213 (v1.0.11), #182 (v1.0.10), #168 (v1.0.9), #146 (v1.0.8), #100 (v1.0.7).
- `docs/release-checklist.md` steps 6-8 are the release procedure.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-11-28 — Q1-Q3 raised
- 2026-11-28 — Q1-Q3 answered ('go with your picks'); draft ready for review
