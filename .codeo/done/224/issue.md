# Issue #224 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/224 |
| Branch | _none — intake_ |
| Updated | 2026-11-28 |

## Where this stands

Filed as #224 (labels `enhancement`, `priority: medium`; card in Backlog). Waiting for #223 to
merge, then `/codeo:triage` (mark Ready) and `/codeo:init #224`.

**Problem as understood:** cut the next codeo release from `main` once #223 (`/codeo:meta`, host
record) has merged, and pin this project to it, the same way #213 did for v1.0.11. Merged since
v1.0.11 so far: #181 (via #218), #217 (via #221), #207 (via #222). #207 introduced changelog
fragments (`changelog.d/207.md`), so the release also gathers fragments into the version section,
not only `## Unreleased`.

## Questions

### Q1 — Which version: v1.0.12 (patch, as every earlier release) or v1.1.0?

**Why it matters:** sets the title, every version string the checklist bumps, and the tag. #217
adds new `codeo` commands and #223 adds a new skill, which by semver is a minor bump; every
release so far has been a patch bump regardless.

**Answer:**
_(answered in conversation, see Notes)_

### Q2 — Gate only on #223, or also on other issues?

**Why it matters:** decides the gating line and the acceptance criterion "… is closed before the
release PR is opened".

**Answer:**
_(answered in conversation, see Notes)_

### Q3 — Same shape as #213: README check, release PR, clean-clone test, tag (yours), GitHub Release, then a pin PR?

**Why it matters:** if yes, the body follows #213's requirements and criteria with the new
version; if not, the steps you want dropped or added change the criteria.

**Answer:**
_(answered in conversation, see Notes)_

## Notes

**Answers given in conversation:** "Go with your picks" for Q1-Q3. Picks: v1.0.12 (patch, as every
earlier release), gated on #223 only, same shape as #213.

- Previous release issues: #213 (v1.0.11), #182 (v1.0.10), #168 (v1.0.9), #146 (v1.0.8), #100 (v1.0.7).
- `docs/release-checklist.md` steps 6-8 are the release procedure.

## Outcome

Filed as #224: release v1.0.12 from `main` once #223 is closed, with a README check, a clean-clone
test, the tag (the engineer's own action), a GitHub Release, and a second PR pinning this project.

## Log

- 2026-11-28 — Q1-Q3 raised
- 2026-11-28 — Q1-Q3 answered ('go with your picks'); draft approved
- 2026-11-28 — filed as #224
