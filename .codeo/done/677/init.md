# Issue #677 — init

| | |
|---|---|
| Issue | [#677](https://github.com/kbajpai/codeo/issues/677) — gate: cannot merge on a solo repository whose base branch requires a review |
| Step | init |
| Branch | `fix/677-gate-cannot-merge-solo-repository` |
| Owner | kbajpai |
| Base | `main` at `a624fb84d01cf99a61970b5455cde831dc79bdc4` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/677-gate-cannot-merge-solo-repository` off `main` at `a624fb84d01cf99a61970b5455cde831dc79bdc4`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/677 — gate: cannot merge on a solo repository whose base branch requires a review |
| State | open · labels `bug`, `priority: high` |
| Branch | `fix/677-gate-cannot-merge-solo-repository` off `main` at `a624fb84d01cf99a61970b5455cde831dc79bdc4` |
| Board | Ready → In progress |

**Problem.** On a solo repository whose base branch requires an approving review, `codeo gate` runs
every suite and then cannot merge: `gh pr merge --squash` has no `--admin`, and the only
collaborator cannot approve their own pull request. `main` has required 1 code-owner approval since
2026-12-26. This was read from `scripts/gate.sh` and the live ruleset; no merge has been tried since.
The fix is a fail-closed admin bypass for solo repositories, plus an early refusal before suites run.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] On a solo repository requiring 1 approval, `codeo gate run` merges a passing pull request and its proof comment records the bypass.
- [ ] With more than one push-capable user (on any page), a failed or 403 collaborator read, `team` configured, or `gate.requireApproval` active, the bypass is not used.
- [ ] An unresolved review thread, `CHANGES_REQUESTED`, another required check failing or pending, or a bypass actor on the `codeo/gate` ruleset each stops the merge.
- [ ] A merging run that cannot merge because of the review rule is refused before any suite runs, leaving no `pending` status and keeping the queue label; `next` skips it and continues.
- [ ] `--no-merge` and `--dry-run` validate an unapproved pull request.
- [ ] Tests cover these cases, and `docs/gate.md` describes the behaviour.

**Out of scope.** `/codeo:doctor`'s `ruleset-review` row (#676); changing which rulesets are live.

**Open at intake.** Nothing left unresolved. `issue.md` records the engineer's decision to keep the
solo admin-bypass approach with five additions; the issue's Key Requirements carry the full conditions.

## Log

- 2026-12-26 — initialized: branch fix/677-gate-cannot-merge-solo-repository off main at a624fb84d01cf99a61970b5455cde831dc79bdc4 · cost: codeo 1.12.0 · 1m · sonnet-5-6 86k in + 956k cached / 6k out · time: model 0m39s · tools 0m12s · network 0m13s · engineer 0m00s · idle 0m00s · wall 1m04s · on unrecorded
