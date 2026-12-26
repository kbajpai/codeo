# Issue #676 — issue

## Where this stands

Filed as approved by the engineer.

## Questions

### Q1 — For a solo repository under the local gate, relax the doctor or require the review?

**Why it matters:** it decides whether the change is to the doctor or to the gate's merge step.
**Options:** relax the doctor (drafted) · require the review and have the gate merge with an admin bypass.

**Answer:**
Relax the doctor (approved with the draft).

## Notes

### Draft

Title: doctor: do not fail ruleset-review for a solo repository under the local gate
Labels: bug, priority: medium (the effect is limited: the gate still merges). No Issue Type.

### Description

`/codeo:doctor` fails `ruleset-review` on a repository with one collaborator under `gate.mode` `local` when the base branch requires no approving review: `main requires 0 approving review(s), code-owner review off`. The doctor then exits 1 although `codeo gate` validates and merges pull requests there (#675).

Steps to reproduce: on `kbajpai/codeo` at `a624fb84`, with the live default-branch ruleset at 0 approvals, run `/codeo:doctor`.

### Motivation / Context

A doctor that can never pass hides new failures. The one collaborator cannot approve their own pull request, and `gate.requireApproval` already defaults to `false` for a solo repository. The gate merges with `gh pr merge` without `--admin`, so requiring a review is expected to block that merge (read from the code, not tried).

The current failure is deliberate: a test in `tests/doctor-3.test.sh` requires 0 approvals to fail in local mode.

### Key Requirements

- Under `gate.mode` `local`, a solo repository with no required review is not reported as a failure; the row says the review rule is not required and why.
- A repository with more than one developer is judged as before, and so is `gate.mode` `github`.
- The other `ruleset-*` checks are unchanged.

### Acceptance Criteria
- [ ] On a solo repository in local mode with 0 required approvals, `ruleset-review` does not fail and `/codeo:doctor` can exit 0.
- [ ] On a multi-developer repository in local mode with 0 required approvals, `ruleset-review` still fails.
- [ ] In `github` mode, `ruleset-review` behaves as before.
- [ ] Tests cover these cases, and `docs/troubleshooting.md` describes the rule.

### Out of Scope

- Changing the live rulesets.
- Making `codeo gate` merge with an admin bypass.

### Reference

- `scripts/doctor.sh` (`ruleset-review`), `scripts/gate.sh`, `tests/doctor-3.test.sh`
- `docs/configuration.md` (`gate.requireApproval`), `docs/release-checklist.md`
- #310, #495, #616
