# Issue #264 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/264 |
| Branch | `fix/264-one-codeo-update-should-install` |
| Owner | kbajpai |
| Updated | 2026-12-02 |

## Where this stands

Branch `fix/264-one-codeo-update-should-install` cut off `main` at c702cea and pushed. Approved in advance by the engineer's request to mark Ready and init this issue. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2026-12-02 — approved in advance by the command that started this run
- 2026-12-02 — the issue references #260, which was still open when this was started; `/codeo:plan` should check how it relates.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/264 — One codeo update should install the man page on a codeo that predates it |
| State | open · labels `bug`, `priority: low` |
| Branch | `fix/264-one-codeo-update-should-install` off `main` at c702cea |
| Board | Ready → In progress |

**Problem.** An installed `codeo` that predates the man page never fetches it, so `codeo update` has to be run twice, and the README says so. Make one `codeo update` install the man page for every older `codeo`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] From a `codeo` that predates the man page, one `update` installs it.
- [ ] The README's "run it a second time" line is removed.

**Out of scope.** Not stated in the issue.

**Open at intake.** The issue's Reference is "README, Updating; #260", and #260 was open at intake.

## Log

- 2026-12-02 — initialized: branch fix/264-one-codeo-update-should-install off main at c702cea · cost: unavailable (usage.sh not run in a multi-issue batch)
