# Issue #676 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/676 |
| Branch | `fix/676-doctor-do-not-fail-ruleset` |
| Updated | 2026-12-26 |

## Where this stands

Plan approved and saved. Next: `/codeo:implement`. No open questions. In flight: #665 is at init, with no footprint yet.

## Questions

None.

## Notes

The engineer asked for these to be noted for triage:

- Later work: set `gate.appId` so the `codeo/gate` status on `main` is pinned to an integration id (doctor `ruleset` warning).
- Later work: decide whether `main` should require signed commits (doctor `commit-signing` advisory).
- Later work: make the git email verifiable, by granting the `user:email` scope or using the noreply address (doctor `git-identity` warning).
- Later work: run `/codeo:doctor` on the host, where the `gate` checks skipped in the container are judged.
- Later work: `main` now requires 1 approval with code-owner review and the repository has one collaborator; `codeo gate` merges without `--admin`, so its merge is expected to be blocked (not tried).

## Outcome

Plan: `docs/plans/2026-12-26-doctor-solo-ruleset-review.md` (a scoped plan under `docs/plans`), approved by the engineer and left unstaged.

**Decisions.** `ruleset-review` is exempt only under committed `gate.mode` `local`, with 0 required approvals, `gate.requireApproval` not `true`, and exactly one collaborator with push access. A failed collaborator read fails the row. Code-owner review on warns instead of passing.

**Rejected.** Reusing `gate.sh`'s `requireApproval` derivation (a multi-developer repository with 0 approvals would read as solo); a config key declaring the repository solo.

**Documentation.** `docs/troubleshooting.md` (the `ruleset-review` paragraph) and `changelog.d/676.md`.

**Found while planning.** The live `main` ruleset now requires 1 approval with code-owner review, so this repository no longer reproduces the issue.

### Footprint

```
files:      scripts/doctor.sh, tests/doctor-3.test.sh, tests/fixtures/doctor-lib.sh, docs/troubleshooting.md, docs/plans/2026-12-26-doctor-solo-ruleset-review.md, changelog.d/**
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-26 — drafted, awaiting approval (`superpowers:brainstorming`, `writing-plans`) · cost: codeo 1.12.0 · 2m · sonnet-5-6 116k in + 897k cached / 8k out · time: model 1m22s · tools 0m07s · network 0m03s · engineer 0m00s · idle 0m00s · wall 1m32s · on linux-x86_64
- 2026-12-26 — planned: docs/plans/2026-12-26-doctor-solo-ruleset-review.md · cost: codeo 1.12.0 · 2m · sonnet-5-6 125k in + 1.3M cached / 14k out · time: model 1m38s · tools 0m07s · network 0m09s · engineer 0m35s · idle 0m00s · wall 2m29s · on linux-x86_64
