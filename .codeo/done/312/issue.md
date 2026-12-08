# Issue #312 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/312 |
| Branch | none |
| Updated | 2026-12-07 |

## Where this stands

Request restated, no duplicate found (searched issues for "agy" and "second reviewer"; only unrelated closed issues). The engineer approved the design and approved filing. Draft below awaits review at the gate (title, body, labels, priority).

## Questions

No open questions. Settled in conversation before drafting:

### Q1 — Which skills get agy?

**Why it matters:** decides how many review points the issue covers.

**Answer:**
`qc`, `issue`, `triage`, and `plan` too ("Please extend to issue & triage & if possible plan too").

### Q2 — What does "agy" mean for the skills where Claude drafts?

**Why it matters:** they have no Claude reviewer to replace, so "agy only does it" needs a meaning.

**Answer:**
"Yes, go with your picks": Claude drafts as today and agy reviews the draft independently; nothing or "claude" is today's behaviour.

### Q3 — Whole skills run by agy, in this issue?

**Why it matters:** the spike showed codeo's guards do not enforce under agy.

**Answer:**
"Lean towards safer & MVP delivery": deferred to a follow-up; "agy" said to a skill with no review point stops with one line.

### Q4 — Should agy see the repo?

**Why it matters:** a diff-only reviewer cannot check claims against the code, but the tree goes to Google.

**Answer:**
"Go with your picks": diff-only by default, the committed tree as a per-project opt-in.

### Q5 — Dedicated per-engine skills?

**Why it matters:** the alternative to a per-invocation cue.

**Answer:**
Asked and answered in conversation: not now; a per-skill default engine is a later, config-only follow-up.

## Notes

Spike on the engineer's host (agy 1.5.25), reproduced from the conversation:

- `agy --output-format json --json-schema <schema> --print='<prompt>'` returns `status`, `response`, `structured_output`; a bad model exits 1 with `status: ERROR`; `--print-timeout` expiry exits 3 with `finished_reason: print_timeout`; `--print` takes the next token as its prompt.
- Default mode created files in the working directory, with and without `--sandbox`; `--mode plan` wrote `implementation_plan.md` under `~/.gemini/antigravity-cli/brain/`.
- agy read and quoted `.codeo/9/implement.md` from the working tree.
- `agy plugin install` converted codeo (11 skills, hooks PreToolUse/PostToolUse; UserPromptSubmit and SessionEnd skipped) and `/codeo:doctor` ran; a write in a throwaway checkout whose `role.sh` printed `home` was allowed with and without `CLAUDE_PROJECT_DIR`. The hooks match Claude tool names and fields and deny in Claude's `hookSpecificOutput` shape.
- Models offered include Gemini 4 (Neon, Carbon, Hydrogen) and Claude Opus 5.5 and Sonnet 5.5.

Open for /codeo:plan, not the engineer: the helper's interface, the findings format, prompt wording and exit-code numbering.

## Draft

**Title:** Add agy (Antigravity CLI) as an opt-in second reviewer for /codeo:qc, /codeo:plan, /codeo:issue and /codeo:triage

**Issue Type:** none (the repository has no Issue Types). **Labels:** `enhancement`, `priority: medium`.

**Priority:** medium — worth doing; Claude's own review remains and nothing is blocked without it.

### Description

Let the engineer choose, per invocation and by saying so, who reviews at four review points in codeo: `/codeo:qc` (the code review), `/codeo:plan` (the draft before its approval gate), `/codeo:issue` (the draft before its review gate) and `/codeo:triage` (the collected items before the questions are written). The reviewer that can be chosen is agy, the Antigravity CLI, as an independent second opinion beside Claude. Claude stays primary and is what runs when nothing is said.

### Motivation / Context

A reviewer from a different model family catches different defects: a "second doctor". The engineer wants this opt-in per run, not a project-wide switch.

agy was spiked on the engineer's host (agy 1.5.25), and the findings shape the requirements:
- agy can run non-interactively and return structured output; it needs a prior sign-in.
- It is **not read-only** by default: it created files in the working directory with and without `--sandbox`, and its `plan` mode writes planning artifacts of its own.
- It **reads the working tree**, including `.codeo/<N>/implement.md`, which a reviewer must never see.
- codeo installs into agy and `/codeo:doctor` runs there, but codeo's hooks (`home-guard`, `subagent-model`) **do not enforce** under agy: a write was allowed in a checkout that claims to be `home`. So agy cannot yet run whole skills safely; that is out of scope here.

### Key Requirements

- **The cue.** The engineer picks the reviewer by words in the invocation (for example `/codeo:qc agy`, "triage with agy and claude"). Nothing, or "claude", means today's behaviour. No configuration key turns agy on.
- **`/codeo:qc`.** "agy" means agy reviews and no Claude reviewer is dispatched. "agy & claude" (also "agy and claude", "both") means both review in parallel, independently: same input, neither sees the other's output, nothing merged or de-duplicated, each reported under its own label. Step 8 classifies every finding from either reviewer and tags its source; the verdict logic does not change.
- **`/codeo:plan`, `/codeo:issue`, `/codeo:triage`.** The draft is Claude's own work, so with "agy" or "agy & claude" Claude drafts as today and agy reviews the draft independently. The findings are shown beside the draft at the engineer's gate (for triage, as a line under each affected question) and recorded in the dossier. agy never edits a draft, files an issue or approves anything.
- **What agy may read.** Only the review input for that point (qc: acceptance criteria, invariants, overlay rules and the diff; plan: the draft and the issue's acceptance criteria; issue: the draft and the engineer's original request; triage: the collected items with their quoted evidence and the open issue titles). Never the implementer's account or any dossier. It runs where it cannot touch the project, and nothing it writes survives the run.
- **Repo context is opt-in.** By default agy sees only that input. A per-project setting can also give it a copy of the committed tree (never `.codeo/`, `.git` or untracked files), at the cost of sending the whole tracked tree to Google.
- **Privacy.** Before each call codeo says what is about to be sent, and sends nothing unless the engineer asked for agy.
- **Failure is stated, never hidden.** In `qc` with "agy", a failed agy stops the round and offers "claude"; there is no silent fallback. In `qc` with both, the other reviewer's report is still delivered and the failure recorded. In `plan`, `issue` and `triage` the review is advisory: a failed agy is stated with its cause and the work goes on. The cause is specific (not installed, not signed in, timed out, agy's own error, unusable output).
- **Other skills.** "agy" said to any skill with no review point (`init`, `implement`, `close`, `cleanup`, `doctor`, `setup`, `meta`) stops with one line and offers "claude"; it never silently runs on Claude.
- **Documentation.** Every documentation surface is reviewed, not just the ones the change obviously touches, and updated where it is affected: the README, every page under `docs/` (configuration, handoff, skills, the skills inventory, extension points, quickstart, first workflow, troubleshooting and the rest), the `codeo` man page and `--help` text, and each affected skill's own text. A page that does not need to change is recorded as reviewed and unchanged, so the review is checkable. New text describes the system as it is, never "now" or an issue number.
- **Configuration.** Optional settings for the agy command, model, effort, timeout and the repo-context choice, each documented and covered by the existing documentation tests. `doctor` reports whether agy is installed and signed in, as information only, and warns when the configured model is a Claude model, since that defeats the purpose.

### Acceptance Criteria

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

### Out of Scope

- agy running whole skills (for example triage authored by agy, or `init`/`implement`/`close` at all). It needs a hook adapter so the guards enforce under agy, then a launch command, then a decision on who writes when both engines run a write-capable skill. A follow-up issue.
- A per-skill default engine in configuration. Separate per-engine copies of skills were considered and rejected: they drift, double the upkeep and drop the second opinion.
- Reconciling or ranking disagreements between reviewers.
- A Claude reviewer on `plan`, `issue` and `triage`.

### Reference

- agy spike results (agy 1.5.25): `--output-format json --json-schema` returns `status`, `response`, `structured_output`; exits 0 on success, 1 on an invalid model, 3 on a print timeout; `--print` takes the next token as its prompt, so it is written `--print='…'`; a sign-in is required.
- `skills/qc/SKILL.md` step 7 (the review) and step 8 (classification); `scripts/qc-verdict.sh` derives the verdict from classified findings, not from a reviewer's own verdict.
- `skills/plan/SKILL.md` step 9, `skills/issue/SKILL.md` step 6, `skills/triage/SKILL.md` steps 3–4 (the review points).
- `hooks/home-guard.sh` and `hooks/subagent-model.sh` (what does not enforce under agy yet), `docs/handoff.md → Spinning out subagents`.

## Outcome

Filed as #312 with labels enhancement and priority: medium; the engineer approved the draft at the gate after adding the documentation-review requirement.

## Log

- 2026-12-07 — drafted, awaiting review gate
- 2026-12-07 — gate: engineer asked for a full documentation review; added a requirement and two criteria, re-presented
- 2026-12-07 — approved at the gate; filed as #312
