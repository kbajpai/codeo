# Issue #263 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/263 |
| Branch | `feat/263-ship-bash-zsh-completions-codeo` |
| Owner | kbajpai |
| Updated | 2026-12-02 |

## Where this stands

Branch `feat/263-ship-bash-zsh-completions-codeo` cut off `main` at c702cea and pushed. Approved in advance by the engineer's request to mark Ready and init this issue. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2026-12-02 — approved in advance by the command that started this run
- 2026-12-02 — the issue references #260, which was still open when this was started; `/codeo:plan` should check how it relates.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/263 — Ship bash and zsh completions for codeo |
| State | open · labels `enhancement`, `priority: low` |
| Branch | `feat/263-ship-bash-zsh-completions-codeo` off `main` at c702cea |
| Board | Ready → In progress |

**Problem.** `codeo` has no tab completion. Ship bash and zsh completions for the commands and each command's flags, installed next to the man page by the install line and refreshed by `codeo update`. A failure to install them never fails an update.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Tab completes the commands and each command's flags.
- [ ] They are installed and refreshed by `update`.
- [ ] A failure to install them leaves the update successful.

**Out of scope.** Not stated in the issue.

**Open at intake.** The issue's Reference is "#260", which was open at intake.

## Log

- 2026-12-02 — initialized: branch feat/263-ship-bash-zsh-completions-codeo off main at c702cea · cost: unavailable (usage.sh not run in a multi-issue batch)
