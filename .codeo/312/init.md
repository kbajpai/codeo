# Issue #312 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/312 |
| Branch | `feat/312-add-agy-antigravity-cli-opt` |
| Owner | kbajpai |
| Updated | 2026-12-07 |

## Where this stands

Initialized: branch `feat/312-add-agy-antigravity-cli-opt` off `main` at `423f6ba`, claimed by kbajpai. Next: `/codeo:plan`, run in the issue's container. #293 holds the `skill:doctor` lease, which #312's doctor change will need to plan around.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/312 — Add agy (Antigravity CLI) as an opt-in second reviewer for /codeo:qc, /codeo:plan, /codeo:issue and /codeo:triage |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/312-add-agy-antigravity-cli-opt` off `main` at `423f6ba` |
| Board | Ready → In progress |

**Problem.** Let the engineer choose, per invocation and by saying so, who reviews at four review points: `/codeo:qc` (code review), `/codeo:plan` (the draft before its gate), `/codeo:issue` (the draft before its gate) and `/codeo:triage` (the collected items). agy, the Antigravity CLI, is an opt-in independent second opinion beside Claude, which stays primary and is what runs when nothing is said. agy is not read-only and reads the working tree (including the dossier), and codeo's hooks do not enforce under it, so it only ever reviews, from a scratch location, with the reviewer's input and nothing else.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `/codeo:qc` with no cue behaves exactly as before; with "agy" no Claude reviewer is dispatched and agy's findings are classified in step 8; with "agy & claude" both run and `qc.md` has separate, labelled blocks for each.
- [ ] A QC round whose only requested reviewer failed says it had no independent review and does not pass.
- [ ] With "agy" or "agy & claude", `/codeo:plan`, `/codeo:issue` and `/codeo:triage` show agy's findings at their gate or under the affected questions and record them in the dossier; the draft is unchanged unless the engineer asks.
- [ ] No input handed to agy ever includes `implement.md` or another dossier file; a test fails if one does.
- [ ] agy is run from a scratch location outside the repository holding only the review input, removed afterwards; with the repo-context setting on, it additionally holds an export of the committed tree without `.codeo/`.
- [ ] Before every agy call the engineer is told which files, and how many bytes, are being sent.
- [ ] Each failure cause (not installed, not signed in, timeout, agy error, unusable output) produces a distinct, named message; each is exercised by a test against a stub `agy`.
- [ ] "agy" said to a skill without a review point stops with one line and does not run.
- [ ] The new settings are documented in `docs/configuration.md`, the README key list and the config-key table, and the existing documentation tests pass.
- [ ] `doctor` reports agy's presence and sign-in and the Claude-model warning, and never fails because of agy.
- [ ] Tests never call a real `agy`; a host's real binary is kept out of the test run.
- [ ] Every documentation surface above has been reviewed against the final behaviour: affected pages are updated (the cue and what it means per skill, the failure rules, the privacy note, the new settings, the agy limits and the deferred whole-skill work), and the QC record lists each page as updated or reviewed-and-unchanged.
- [ ] No page, diagram or man-page line still describes the code review as Claude-only, or the review points as having no engine choice.

**Out of scope.**
- agy running whole skills (for example triage authored by agy, or `init`/`implement`/`close` at all). It needs a hook adapter so the guards enforce under agy, then a launch command, then a decision on who writes when both engines run a write-capable skill. A follow-up issue.
- A per-skill default engine in configuration. Separate per-engine copies of skills were considered and rejected: they drift, double the upkeep and drop the second opinion.
- Reconciling or ranking disagreements between reviewers.
- A Claude reviewer on `plan`, `issue` and `triage`.

**Open at intake.** None recorded in the issue. (Adopted `issue.md` carries the Q&A and the agy spike notes.)

## Log

- 2026-12-07 — initialized: branch feat/312-add-agy-antigravity-cli-opt off main at 423f6ba · cost: codeo 1.1.0 · 1m · sonnet-5-5 21k in + 1M cached / 6k out
