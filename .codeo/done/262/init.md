# Issue #262 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/262 |
| Branch | `feat/262-add-codeo-update-dry-run` |
| Owner | kbajpai |
| Updated | 2026-12-02 |

## Where this stands

Branch `feat/262-add-codeo-update-dry-run` cut off `main` at c702cea and pushed. Approved in advance by the engineer's request to mark Ready and init this issue. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2026-12-02 — approved in advance by the command that started this run
- 2026-12-02 — the issue says it depends on #260, which was still open when this was started; `/codeo:plan` should check whether it has landed.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/262 — Add codeo update --dry-run/--check |
| State | open · labels `enhancement`, `priority: low` |
| Branch | `feat/262-add-codeo-update-dry-run` off `main` at c702cea |
| Board | Ready → In progress |

**Problem.** `codeo update` cannot say what would change without changing it. Add `--dry-run`/`--check`, which lists the files that would change and the version change and writes nothing, and which exits non-zero when an update is available.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] It exits 0 when current.
- [ ] It exits non-zero and lists files when behind.
- [ ] It makes no change to any installed file.

**Out of scope.** Not stated in the issue.

**Open at intake.** The issue's Reference says "Depends on #260", which was open at intake.

## Log

- 2026-12-02 — initialized: branch feat/262-add-codeo-update-dry-run off main at c702cea · cost: unavailable (usage.sh not run in a multi-issue batch)
