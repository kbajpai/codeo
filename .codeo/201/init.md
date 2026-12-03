# Issue #201 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/201 |
| Branch | `feat/201-add-server-side-backstop-issue` |
| Owner | kbajpai |
| Updated | 2026-12-03 |

## Where this stands

Branch `feat/201-add-server-side-backstop-issue` cut off `main` at c1c2808 and pushed. Approved in advance by the engineer's `/codeo:init #201` request. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2026-12-03 — approved in advance by the command that started this run
- 2026-12-03 — the issue was filed without `/codeo:issue`, so there is no `issue.md` to adopt. It is broad, so `/codeo:plan` may need to split it; the Out of Scope paragraph leaves the single-collaborator review rule to the plan.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/201 — Add the server-side backstop: issue-branch rules, CODEOWNERS, plugin pin and a full doctor ruleset check |
| State | open · labels `enhancement`, `priority: high` |
| Branch | `feat/201-add-server-side-backstop-issue` off `main` at c1c2808 |
| Board | Ready → In progress |

**Problem.** Nothing server-side protects `issue/*`, `feat/*` or `fix/*` branches, the merge-gating checks run from the PR's own head, required approvals are 0 with no CODEOWNERS, `.codeo/config.json` is an unreviewed trust anchor that `plugins.sh` installs from on every container start, and `doctor` compares only required-check names. Add the server-side rules that back the client-side guards, and make `codeo doctor` and the release checklist assert them. This is a child of #194.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Force-push to and deletion of an issue branch by a non-owner is rejected by GitHub.
- [ ] A PR that edits a gating script or `.codeo/config.json` needs the CODEOWNERS review.
- [ ] `plugins.sh` refuses a repo or ref not on the allow-list.
- [ ] `doctor` fails on each missing rule and passes on the full set.
- [ ] The release checklist lists all rulesets.

**Out of scope.** While the repository has a single collaborator a required second reviewer would block the owner's own merges: the plan decides whether that rule waits for a second collaborator or is enforced by a documented bypass.

**Open at intake.** The single-owner review rule above is left to the plan. The Key Requirements also list a structured field for assignee and override policy (D12), which no acceptance criterion covers.

## Log

- 2026-12-03 — initialized: branch feat/201-add-server-side-backstop-issue off main at c1c2808 · cost: unavailable (usage.sh not run)
