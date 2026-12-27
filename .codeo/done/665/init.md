# Issue #665 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/665 |
| Branch | `fix/665-close-codeo-docs-docs-branch` |
| Owner | kbajpai |
| Updated | 2026-12-26 |

## Where this stands

Initialized: branch `fix/665-close-codeo-docs-docs-branch` off `main` at `a624fb84d01cf99a61970b5455cde831dc79bdc4`.
Next is `/codeo:plan`, in the issue's container.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/665 — Close the /codeo:docs and docs-branch.sh leftovers from #607 (F12–F16) |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/665-close-codeo-docs-docs-branch` off `main` at `a624fb84d01cf99a61970b5455cde831dc79bdc4` |
| Board | Ready → In progress |

**Problem.** Five non-blocking findings (F12–F16) from #607's QC round 2 remain in `/codeo:docs`.
It can advise `/codeo:docs wiki` when that does not apply, a failing `post-checkout` hook or a
revert after exit 22 can orphan `docs/refresh-*` branches, the skill misstates the commit-hook
exit codes, and some wording and one test assertion are loose.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] After opening a docs PR, `/codeo:docs` does not advise running `/codeo:docs wiki` when `wiki.publish` is disabled or when the run only requested `docs` or `man`, and `docs/wiki.md` states one consistent behavior.
- [ ] In `scripts/docs-branch.sh open`, a failing `post-checkout` hook leaves neither an orphan worktree nor an orphan `docs/refresh-*` branch behind, and the failure message names a non-empty cause.
- [ ] Reverting edits after an exit-22 PR-creation failure does not silently leave an orphaned `docs/refresh-*` branch on `origin` with no pull request (it either removes/reports it explicitly with the cleanup command).
- [ ] `skills/docs/SKILL.md` accurately distinguishes exit 1 (refusing commit hook / other failure) from exit 2 (hook changed the commit), matching `docs-branch.sh`'s actual exit codes.
- [ ] The four `F16` leftovers (`clean <work>` duplication, "One refusal" wording, tighter R6 `remove` assertion in `tests/docs-skill.test.sh`, and the comma splice in `docs/clock.md:280`) are resolved.
- [ ] `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

**Out of scope.** Removing `scripts/github.sh pr files`; redesigning `/codeo:docs` wiki
fingerprinting or branch naming conventions.

**Open at intake.** Nothing.

## Log

- 2026-12-26 — initialized: branch fix/665-close-codeo-docs-docs-branch off main at a624fb84d01cf99a61970b5455cde831dc79bdc4 · cost: codeo 1.12.0 · 1m · sonnet-5-6 74k in + 439k cached / 3k out · time: model 0m33s · tools 0m01s · network 0m05s · engineer 0m00s · idle 0m00s · wall 0m39s · on unrecorded
