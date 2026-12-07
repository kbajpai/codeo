# Issue (draft) — Apply the repo's rulesets so doctor's three ruleset checks pass

## Questions

(none open — the engineer supplied the failures, the priority (high) and the goal; the repo's own
`.github/rulesets/*.json` already hold the intended values, so no decision is needed.)

## Draft

Title: Apply the checked-in rulesets so `/codeo:doctor`'s ruleset-review, ruleset-bypass and ruleset-branches pass
Type: none (user-owned repo) · Labels: bug, priority: high — reason: defect with no workaround; the server-side backstop from #201 is off.

### Description
`/codeo:doctor` fails `ruleset-review`, `ruleset-bypass` and `ruleset-branches`. The live GitHub
rulesets differ from `.github/rulesets/*.json`.

### Motivation / Context
`bash tools/rulesets.sh check` reports: `default branch: …: rules differ`, `…: bypass_actors differ`,
`issue branches: no force-push, no delete: not found live`. Live: main requires 0 approving reviews with
code-owner review off, RepositoryRole 5 bypasses `always`, and nothing protects `chore/**`, `docs/**`,
`feat/**`, `fix/**`. The checked-in files already hold the intended values (1 review, code-owner review,
`pull_request` bypass, an issue-branches ruleset), so the live state is stale.

### Key Requirements
- The live rulesets match `.github/rulesets/*.json`.
- If a file is itself wrong (e.g. `main-checks.json` has `required_approving_review_count: 0`), the
  decision is recorded and the file corrected first.

### Acceptance Criteria
- [ ] `bash tools/rulesets.sh check` exits 0.
- [ ] `/codeo:doctor` shows ruleset-review, ruleset-bypass and ruleset-branches as ✅ (exit 0).
- [ ] A pull request to main still merges for the owner through the pull-request bypass.

### Out of Scope
The other live checks in #294; fixing doctor or `rulesets.sh` themselves (#293).

### Reference
`/codeo:doctor` run 2026-12-07; `tools/rulesets.sh`; `.github/rulesets/`; related #294, #293, #201.
