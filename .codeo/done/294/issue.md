# Issue #294 — issue

Filed from `/codeo:triage` 2026-12-06 (consolidated from several questions; the engineer chose "go with your picks & file them"), no question pass beyond that. Body:

### Description

A single checklist of the live checks and post-merge steps that earlier dossiers say only the engineer can run, plus one planning-process question about footprints.

### Motivation / Context

Five merged issues each ended with a step "on the engineer's host" that no issue tracks, so docs claim behaviour that is unverified and the server-side backstop from #201 is not switched on.

### Key Requirements

Run each on a real host and record the result (or the defect found, as its own issue) on this issue:

- [ ] #194 Task 15 / #201 Task 9: `bash tools/rulesets.sh apply`, then `bash tools/rulesets.sh check`, then `/codeo:doctor`. (Doctor's `ruleset` rows must pass afterwards.)
- [ ] #267 Task 10: `bash tests/serve-live.sh` on a Linux host, then a real `/codeo:init` and a VS Code attach.
- [ ] #268 Task 12: the live pool check on a real Mac and in WSL2. The docs say "not verified on a real host" until it has run; update them.
- [ ] #271 Task 8: `codeo home --rebuild`, `docker image inspect` and `/codeo:doctor` before and after a Dockerfile edit; confirm BuildKit's `-o type=local` export of a remote context works.

Also decide, once: the plan footprint missed files in #199 (`tests/cleanup-skill.test.sh`, `tests/host-launch.test.sh`, `tests/containers.test.sh`), #267 (eleven paths), #268 (five files, via `overlap.sh --outside 268`), #271 and #272 (`tests/readme.test.sh`). Either `/codeo:plan` gets a check for tests and docs that the change must touch, or this is accepted as is. Record the decision here.

### Acceptance Criteria

- [ ] Each checkbox above is ticked with the command output or a link to the defect issue it produced.
- [ ] The macOS and WSL2 statements in the docs match what was observed.
- [ ] The footprint decision is recorded.

### Out of Scope

Fixing anything found; each defect is its own issue.

### Reference

Surfaced by `/codeo:triage` 2026-12-06 Q11, Q12. Sources: `origin/main:.codeo/done/{194,199,201,267,268,271,272}/` (`implement.md`, `qc.md`, `close.md`). Release #286 ("check the README against what is released") benefits from this running first.

## Outcome

Filed as #294, board Backlog.
