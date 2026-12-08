# Issue #302 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/302 |
| Branch | `docs/302-make-codeo-issue-add-how` |
| Owner | kbajpai |
| Updated | 2026-12-08 |

## Where this stands

Branch `docs/302-make-codeo-issue-add-how` cut off `main` at `f95d3213ce1a2b31ca32afcd2438b5202e2e1b51`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-08 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/302 — Make `/codeo:issue` add a "How to start this issue" section to every issue it files |
| State | open · labels `documentation`, `enhancement`, `priority: low` |
| Branch | `docs/302-make-codeo-issue-add-how` off `main` at `f95d321` |
| Board | Ready → In progress |

**Problem.** An issue filed by `/codeo:issue` says what to build but not how to start it; a new developer has to find the start paths in `docs/quickstart.md` and `docs/first-workflow.md`. Every filed issue should end with a "How to start this issue" section, before `Reference`, with the real number in each command. The number exists only after filing, so the skill edits the issue once (or the plan picks another way). A project can replace the text through a new overlay extension point; without one the default text is used.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] An issue filed through `/codeo:issue` contains a "How to start this issue" section with the real issue number in every command.
- [ ] The section names each start path the docs describe and the Ready-first requirement.
- [ ] A project overlay can replace the section's text; without one, the default text is used.
- [ ] The new extension point is listed in `lib/extension-points.tsv` and documented in `docs/extension-points.md`, and `tests/overlay.test.sh` covers it.
- [ ] A test fails if the default section text names a command that `codeo --help` does not list.
- [ ] `docs/skills.md` describes the section, and `tests/skills-doc.test.sh`, `tests/skills-lint.test.sh` and `tests/inventory.test.sh` pass.

**Out of scope.** Editing issues already filed (#301 carries its section by hand); changing how any start path itself works; adding other sections to the issue template.

**Open at intake.** None.

## Log

- 2026-12-08 — initialized: branch docs/302-make-codeo-issue-add-how off main at f95d3213ce1a2b31ca32afcd2438b5202e2e1b51 · cost: unavailable
