# Issue draft — issue

## Where this stands

Drafted, waiting for the engineer's answer to Q1 and approval.

## Questions

### Q1 — Keep the review rule and have the gate bypass it, or keep it off?

**Why it matters:** it decides whether the issue is a gate change or only an early refusal.
**Options:** gate merges with the admin bypass on solo repositories (drafted) · gate only refuses early and the rule is turned off.

**Answer:**

## Notes

### Draft

Title: gate: cannot merge on a solo repository whose base branch requires a review
Labels: bug, priority: high (affects normal use; workaround is turning the rule off). No Issue Type.

### Description

On a repository with one collaborator whose base branch requires an approving review, `codeo gate` is expected to run every suite and then fail to merge. It merges with `gh pr merge --squash` without `--admin`, and the only collaborator cannot approve their own pull request. `merge_pr` retries the "base branch policy prohibits" refusal three times and then exits 4.

This is read from `scripts/gate.sh` and the live ruleset. No merge has been tried since the rule changed.

Expected: a pull request that passes the gate can be merged by it. Expected to happen instead: the merge is refused after the full test run.

### Motivation / Context

`main` on `kbajpai/codeo` has required 1 approval with code-owner review since 2026-12-26T19:31Z, after #675 merged. #665 and #676 are in progress and will reach the gate. A full run of #675 took about 20 minutes. The workaround is to turn the review rule off.

`gate.requireApproval` already defaults to `false` for a solo repository, so the gate itself does not ask for an approval that GitHub then demands.

### Key Requirements

- On a solo repository with a required review and an admin bypass for pull requests, `codeo gate` can merge a pull request that passed every gate.
- The bypass is never used when `gate.requireApproval` is active or the repository has more than one person who can push.
- The pull request's proof comment says that the review rule was bypassed.
- The `codeo/gate` status is still required to merge.
- When the gate cannot merge because of a review rule, it says so before running the suites.

### Acceptance Criteria
- [ ] On a solo repository requiring 1 approval, `codeo gate run` merges a passing pull request and its proof comment records the bypass.
- [ ] On a multi-developer repository, an unapproved pull request is not merged.
- [ ] A pull request the gate cannot merge because of the review rule is refused before any suite runs, with the reason.
- [ ] Tests cover these cases, and `docs/gate.md` describes the behaviour.

### Out of Scope

- `/codeo:doctor`'s `ruleset-review` row (#676).
- Changing which rulesets are live.

### Reference

- `scripts/gate.sh` (`merge_pr`, `gate.requireApproval`), `docs/gate.md`, `.github/rulesets/default-branch.json`, `.github/rulesets/codeo-gate.json`
- #676, #616, #566
