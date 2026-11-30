# Issue #197 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/197 |
| Branch | `feat/197-claim-per-issue-make-shared` |
| Owner | kbajpai |
| Updated | 2026-11-30 |

## Where this stands

Branch `feat/197-claim-per-issue-make-shared` cut off `main` at 6a00a37 and pushed. Nothing is open. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2026-11-30 — approved by the engineer's "Yes, please go ahead" after the card was marked Ready from Backlog in this session.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/197 — Claim per issue, and make shared-state checks and board moves fail closed and conditional |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/197-claim-per-issue-make-shared` off `main` at 6a00a37 |
| Board | Ready → In progress |

**Problem.** A claim is keyed on a branch name derived from the issue's editable title and labels, so two `init`s after a retitle both succeed, and the assignee is added after the claim and only additively. The shared-state checks fail open: a failed fetch in `inflight.sh` and a discarded status in `overlap.sh` read as "no overlap", and the tracking comment is read-modify-written without a lock, matched by marker alone and its failures ignored. Board moves are unconditional, so a late stash or a triage answer on a stale run file can move a card backwards. Make claims atomic per issue and make these checks and writes fail closed and conditional.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Retitling an issue between two `init`s leaves the second refused.
- [ ] Two concurrent `init`s of one issue: exactly one succeeds.
- [ ] `--resume` still works on the claimed branch.
- [ ] Tests cover each case.
- [ ] With the remote unreachable, overlap and start refuse with one line.
- [ ] Two simultaneous tracker adds both survive.
- [ ] A foreign comment containing the marker is not treated as the tracker.
- [ ] Tests cover each case.
- [ ] A move whose `--from` no longer matches is refused with the current status shown.
- [ ] Triage does not move a card that has since been started.
- [ ] Tests cover each case.

**Out of scope.** Changing the branch naming scheme. A separate status service. Locking the project board.

**Open at intake.** Nothing in the issue is left unresolved. Parent is #194. The issue's own dossier on the intake branch is adopted as `issue.md`.

## Log

- 2026-11-30 — initialized: branch feat/197-claim-per-issue-make-shared off main at 6a00a37 · cost: unavailable
