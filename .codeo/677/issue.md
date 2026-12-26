# Issue #677 — issue

## Where this stands

Filed as approved by the engineer, with five additions.

## Questions

### Q1 — Keep the review rule and have the gate bypass it, or keep it off?

**Answer:**
Keep the solo admin-bypass approach, with five additions (collaborator-based solo check, pre-bypass conditions, early refusal for merging runs only, next behaviour, release.sh merge path).

## Notes

### Filed body

### Description

On a repository with one collaborator whose base branch requires an approving review, `codeo gate` is expected to run every suite and then fail to merge. It merges with `gh pr merge --squash` without `--admin`, and the only collaborator cannot approve their own pull request. `merge_pr` retries the "base branch policy prohibits" refusal three times and then exits 4.

This is read from `scripts/gate.sh` and the live ruleset. No merge has been tried since the rule changed.

Expected: a pull request that passes the gate can be merged by it. Expected to happen instead: the merge is refused after the full test run.

### Motivation / Context

`main` on `kbajpai/codeo` has required 1 approval with code-owner review since 2026-12-26T19:31Z, after #675 merged. #665 and #676 are in progress and will reach the gate. A full run of #675 took about 20 minutes. The workaround is to turn the review rule off.

`gate.requireApproval` already defaults to `false` for a solo repository, so the gate itself does not ask for an approval that GitHub then demands.

### Key Requirements

- On a solo repository with a required review and an admin bypass for pull requests, `codeo gate` can merge a pull request that passed every gate, using `--admin`.
- A repository is solo only when the paginated `GET /repos/{owner}/{repo}/collaborators` lists exactly one collaborator with `permissions.push == true` and `type == "User"`. An API error, a 403 included, means not solo (fail closed).
- The bypass is never used when `team` is configured in `.codeo/config.json`, or when `gate.requireApproval` is active.
- Before the bypass is used, all of these hold, and anything unreadable counts as not holding: no unresolved review thread; no `CHANGES_REQUESTED`; no other required check failing or pending; the `codeo/gate` ruleset has no bypass actor.
- The pull request's proof comment says that the review rule was bypassed.
- The `codeo/gate` status is still required to merge.
- A merging run (`run` or `next`) that cannot merge because of the review rule refuses before running any suite, with the reason. `--no-merge` and `--dry-run` still validate an unapproved pull request (`scripts/release.sh --prepare-only` needs this).
- That early refusal behaves like other refusals: exit 2, no `codeo/gate` status written (none is left `pending`), the queue label kept and no comment. `codeo gate next` prints its `skipping PR #<n>: <reason>` line and goes on to the next queued pull request.
- When a condition stops holding during a run, nothing is merged, `codeo/gate` ends neither `pending` nor `success`, and the queue label is kept.

### Acceptance Criteria
- [ ] On a solo repository requiring 1 approval, `codeo gate run` merges a passing pull request and its proof comment records the bypass.
- [ ] With more than one push-capable user (on any page), a failed or 403 collaborator read, `team` configured, or `gate.requireApproval` active, the bypass is not used.
- [ ] An unresolved review thread, `CHANGES_REQUESTED`, another required check failing or pending, or a bypass actor on the `codeo/gate` ruleset each stops the merge.
- [ ] A merging run that cannot merge because of the review rule is refused before any suite runs, leaving no `pending` status and keeping the queue label; `next` skips it and continues.
- [ ] `--no-merge` and `--dry-run` validate an unapproved pull request.
- [ ] Tests cover these cases, and `docs/gate.md` describes the behaviour.

### Out of Scope

- `/codeo:doctor`'s `ruleset-review` row (#676).
- Changing which rulesets are live.

### Reference

- `scripts/gate.sh` (`merge_pr`, `gate.requireApproval`), `docs/gate.md`, `.github/rulesets/default-branch.json`, `.github/rulesets/codeo-gate.json`
- The two merge paths differ: `scripts/release.sh` merges with REST `PUT /repos/{owner}/{repo}/pulls/<pr>/merge`, and `scripts/gate.sh` with `gh pr merge --squash`.
- #676, #616, #566
