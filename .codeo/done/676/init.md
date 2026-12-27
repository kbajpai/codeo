# Issue #676 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/676 |
| Branch | `fix/676-doctor-do-not-fail-ruleset` |
| Owner | kbajpai |
| Updated | 2026-12-26 |

## Where this stands

Branch `fix/676-doctor-do-not-fail-ruleset` off `main` at `a624fb84d01cf99a61970b5455cde831dc79bdc4`. Next: `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/676 — doctor: do not fail ruleset-review for a solo repository under the local gate |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/676-doctor-do-not-fail-ruleset` off `main` at `a624fb84d01cf99a61970b5455cde831dc79bdc4` |
| Board | Ready → In progress |

**Problem.** `/codeo:doctor` fails `ruleset-review` on a one-collaborator repository under `gate.mode` `local` when the base branch requires no approving review, and exits 1. `codeo gate` validates and merges pull requests there all the same (#675), and a sole collaborator cannot approve their own pull request. A doctor that can never pass hides new failures. The failure is deliberate today: a test in `tests/doctor-3.test.sh` requires it.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] On a solo repository in local mode with 0 required approvals, `ruleset-review` does not fail and `/codeo:doctor` can exit 0.
- [ ] On a multi-developer repository in local mode with 0 required approvals, `ruleset-review` still fails.
- [ ] In `github` mode, `ruleset-review` behaves as before.
- [ ] Tests cover these cases, and `docs/troubleshooting.md` describes the rule.

**Out of scope.** Changing the live rulesets. Making `codeo gate` merge with an admin bypass.

**Open at intake.** Nothing unresolved. Intake settled that the doctor is relaxed, rather than requiring a review and merging with an admin bypass.

## Log

- 2026-12-26 — initialized: branch fix/676-doctor-do-not-fail-ruleset off main at a624fb84d01cf99a61970b5455cde831dc79bdc4 · cost: codeo 1.12.0 · 1m · sonnet-5-6 78k in + 505k cached / 5k out · time: model 0m37s · tools 0m01s · network 0m07s · engineer 0m00s · idle 0m00s · wall 0m45s · on unrecorded
