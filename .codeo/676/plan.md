# Issue #676 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/676 |
| Branch | `fix/676-doctor-do-not-fail-ruleset` |
| Updated | 2026-12-26 |

## Where this stands

Round 2 approved and saved. Next: `/codeo:implement`.

## Questions

### Q1 — How does round 2 handle #665, which also changes `docs/skills.md`?

#665: branch `fix/665-close-codeo-docs-docs-branch`, assignee kbajpai, at plan (waiting for `/codeo:implement`). It edits the `## docs` section; this round edits the `ruleset-review` sentence.

`overlap.sh` prints this as `665 glob:docs/skills.md`.

**Why it matters:** sequencing stops planning here; re-scoping leaves qc F2 half-answered.
**Options:** proceed and coordinate · sequence after #665 · re-scope.

**Answer:**
Proceed and coordinate (asked in the conversation, 2026-12-26).

### Q2 — How does round 2 handle #677, which also changes `docs/configuration.md`?

#677: branch `fix/677-gate-cannot-merge-solo-repository`, assignee kbajpai, at plan (waiting for `/codeo:implement`). It also changes `scripts/gate.sh`, whose approval rule this round mirrors, and shares `glob:changelog.d/**` (each issue writes its own fragment). Its plan file is not pushed, so the rule change could not be checked.

`overlap.sh` prints these as `677 glob:docs/configuration.md` and `677 changelog.d/676.md`; #677 is named here as `#677`.

**Why it matters:** sequencing stops planning here; proceeding accepts that whichever merges second follows the other.
**Options:** proceed and coordinate · sequence after #677 · re-scope.

**Answer:**
Proceed and coordinate (asked in the conversation, 2026-12-26).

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

### Round 2

2026-12-26
(send-back from qc.md round 1)

Plan: `docs/plans/2026-12-26-doctor-solo-approval-rule.md`, approved by the engineer and left unstaged.

**Decisions.** The solo exemption applies only when the gate's effective `requireApproval` is `false`, computed as `scripts/gate.sh` does; one helper in `doctor.sh` serves the `ruleset-review` and `gate` rows; a non-boolean value is not exempt.

**Rejected.** Asking `gate.sh settings` (fails on any bad gate setting); patching only the exemption (a third copy of the rule).

**Documentation.** `docs/troubleshooting.md`, `docs/skills.md`, `docs/configuration.md`, `changelog.d/676.md`.

### Footprint

```
files:      scripts/doctor.sh, tests/doctor-3.test.sh, tests/fixtures/doctor-lib.sh, docs/troubleshooting.md, docs/skills.md, docs/configuration.md, docs/plans/2026-12-26-doctor-solo-ruleset-review.md, docs/plans/2026-12-26-doctor-solo-approval-rule.md, changelog.d/**
wiki:       none
exclusive:  none
sequenced:  beside #665 — docs/skills.md and glob:changelog.d/** (Q1); beside #677 — docs/configuration.md and glob:changelog.d/** (Q2)
```

## Log

- 2026-12-26 — drafted, awaiting approval (`superpowers:brainstorming`, `writing-plans`) · cost: codeo 1.12.0 · 2m · sonnet-5-6 116k in + 897k cached / 8k out · time: model 1m22s · tools 0m07s · network 0m03s · engineer 0m00s · idle 0m00s · wall 1m32s · on linux-x86_64
- 2026-12-26 — planned: docs/plans/2026-12-26-doctor-solo-ruleset-review.md · cost: codeo 1.12.0 · 2m · sonnet-5-6 125k in + 1.3M cached / 14k out · time: model 1m38s · tools 0m07s · network 0m09s · engineer 0m35s · idle 0m00s · wall 2m29s · on linux-x86_64
- 2026-12-26 — round 2 drafted, Q1-Q2 raised and answered, awaiting approval · cost: codeo 1.12.0 · 2m · fable-5-2 254k in + 1.1M cached / 9k out · time: model 1m26s · tools 0m05s · network 0m01s · engineer 0m35s · idle 0m00s · wall 2m07s · on linux-x86_64
- 2026-12-26 — planned: docs/plans/2026-12-26-doctor-solo-approval-rule.md · cost: codeo 1.12.0 · 7m · fable-5-2 258k in + 1.4M cached / 10k out · sonnet-5-6 29k in + 546k cached / 2k out · time: model 1m53s · tools 0m07s · network 0m10s · engineer 4m57s · idle 0m00s · wall 7m07s · on linux-x86_64
