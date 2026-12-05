# Issue #194 — init

| | |
|---|---|
| Branch | `feat/194-make-codeo-safe-several-engineers` |
| Owner | kbajpai |

## Where this stands

Initialized. Branch `feat/194-make-codeo-safe-several-engineers` off `main` at `6d076a5337c58ec081d5de521a6c09af917e3496`. Next: `/codeo:plan` in the issue's container.

## Questions

1. All seven child issues (#195-#201) are closed. What does this workflow do? — answered: verify the remaining acceptance criteria against what has merged, fix any gaps, then close the tracker (engineer: "go with your picks")

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/194 — Make codeo safe for several engineers working at once (tracking) |
| State | open · labels `enhancement`, `priority: high` |
| Branch | `feat/194-make-codeo-safe-several-engineers` off `main` at `6d076a5337c58ec081d5de521a6c09af917e3496` |
| Board | Ready → In progress |

**Problem.** Tracking issue for making codeo safe when several engineers use one repository at once. An audit found 56 places where a second user can override, release, delete or act as another user's work, reducing to four root causes: no owner checks, a claim keyed on an editable branch name, checks that fail open, and no server-side backstop. Fixed through child issues #195-#201.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Every child issue is closed.
- [ ] A second engineer cannot release, take over, close, stash, abandon, delete or overwrite another engineer's in-flight workflow, lease, signal, branch or container without an explicit, recorded override.
- [ ] A failed or unreadable check refuses the action instead of reading as "all clear".
- [ ] The repository settings the guards rely on are documented, checked by `codeo doctor`, and listed in the release checklist.

**Out of scope.** A hosted REST service or separate datastore for issue status. Git and GitHub remain the source of truth.

**Open at intake.** None recorded in the issue.

## Log

- 2026-12-05 — initialized: branch feat/194-make-codeo-safe-several-engineers off main at 6d076a5 · cost: codeo 1.0.14 · 2m · sonnet-5-5 22k in + 742k cached / 5k out
