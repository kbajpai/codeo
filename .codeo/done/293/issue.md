# Issue #293 — issue

Filed from `/codeo:triage` 2026-12-06 (consolidated from several questions; the engineer chose "go with your picks & file them"), no question pass beyond that. Body:

### Description

Fix the unfiled doctor, ruleset and documentation findings of the server-side backstop (#201) and the tools check (#272).

### Motivation / Context

#201's QC rounds 3 and 4 and implement notes list "later work, no issue number" items; the most concrete is that the head-run `qc-verdict` job still exists in `.github/workflows/ci.yml`, so "a pull request that edits `scripts/qc-verdict.sh` can satisfy the required check through that run" until the standalone workflow replaces it. #272's QC lists four small findings, one of which shares a line (`docs/skills.md:320`) with a #201 item.

### Key Requirements

**#201**
- Once `.github/workflows/qc-verdict.yml` is on `main`, remove the head-run `qc-verdict` job from `ci.yml` and give the workflow an `edited` trigger; it fetches the event's SHA rather than `refs/pull/N/head`; check it on a live pull request (F1, r2 F10).
- Decide whether the default branch's `plugin.sha` is binding on a checkout's pin, since a branch can pick an older tag of an allowed repo and omit `plugin.sha` (r3 F2); `scripts/codeo-init.sh` writes a pin without `plugin.sha`.
- Ruleset matching honours `exclude`, `exempt` and wildcard includes; `tools/rulesets.sh check` stops matching by substring and checks the CODEOWNERS owner; `ruleset-branches` handles more than 30 rulesets; `ruleset-bypass` flags `exempt` as well as `always` (r3 F5, r4 F12, implement minors).
- Decide `ruleset-tags` in consumer projects (r4 F10) and the non-Actions required-check failure message (r4 F11), and describe both in the docs.
- `doctor` reads the base config with the same `origin/HEAD` fallback `plugins.sh` has, and treats an empty `plugin.sha` as `plugins.sh` does (r3 F5, implement r2/r3).
- Documentation and messages: `docs/setting-up.md:11` and `docs/troubleshooting.md:91` list `ruleset-tags` among the `skipped:` rows (r3 F3, r4 F7); the comment at `scripts/doctor.sh:321` states the integration-id rule the code applies (r3 F4); `docs/configuration.md:7` no longer says doctor ignores `labelTypes` (r4 F6); the "27-line output" is 28 lines (r4 F8); the `plugin-pin` "behind" message cannot be read as "set `plugin.sha` to the tag" (r4 F9); `docs/configuration.md:32` says `plugins.sh` also refuses when the tag cannot be looked up (r4 F13).
- Tests: a tag ruleset whose `enforcement` is not `active`; a CODEOWNERS read failing with something other than 404.

**#272**
- `docs/skills.md:320` and `skills/doctor/SKILL.md` count and name doctor's conditional checks, including `tools` (F1).
- A `tools` string entry with an embedded newline is one entry in the TODO, not two (F2); an empty-string entry shows in its message (F4).
- The docs say that only a name in `tools` that the image lacks is reported; a package in the Dockerfile but not in `tools` triggers nothing (F3).
- The parked minors: whitespace nits in `tests/devcontainer.test.sh`, a `jq` filter run twice in `doctor.sh`, `docs/troubleshooting.md` ordering, a doubled "and" in `docs/configuration.md`.

### Acceptance Criteria

- [ ] A pull request that edits `scripts/qc-verdict.sh` cannot satisfy the required check through its own run.
- [ ] `tools/rulesets.sh check` and `doctor` agree on a ruleset using `exclude`, a wildcard include, and `refs/tags/*`.
- [ ] Every documentation and message item above reads correctly against the code.
- [ ] The suite passes.

### Out of Scope

Applying the live rulesets, which is a post-merge host step (see the live-checks issue). Whether refs, not only tags, are allow-listed (a plan decision of #201).

### Reference

Surfaced by `/codeo:triage` 2026-12-06 Q8, Q10. Sources: `origin/main:.codeo/done/201/{qc,implement,close}.md`, `.codeo/done/272/{qc,implement}.md`; `scripts/doctor.sh`, `tools/rulesets.sh`, `.github/workflows/`.

## Outcome

Filed as #293, board Backlog.
