# Issue #310 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/310 |
| Branch | `fix/310-apply-checked-rulesets-so-codeo` |
| Owner | kbajpai |
| Updated | 2026-12-08 |

## Where this stands

Branch `fix/310-apply-checked-rulesets-so-codeo` cut off `main` at `0cded90d491a89efcf5a0f5d62c68726da52443b`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-08 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/310 — Apply the checked-in rulesets so /codeo:doctor's ruleset-review, ruleset-bypass and ruleset-branches pass |
| State | open · labels `bug`, `priority: high` |
| Branch | `fix/310-apply-checked-rulesets-so-codeo` off `main` at `0cded90` |
| Board | Ready → In progress |

**Problem.** `/codeo:doctor` fails `ruleset-review`, `ruleset-bypass` and `ruleset-branches`: the live GitHub rulesets differ from `.github/rulesets/*.json`. Live, main requires 0 approving reviews with code-owner review off, RepositoryRole 5 bypasses `always`, and nothing protects `chore/**`, `docs/**`, `feat/**`, `fix/**`. The checked-in files already hold the intended values, so the live state is stale; if a file is itself wrong (e.g. `main-checks.json` with `required_approving_review_count: 0`), the decision is recorded and the file corrected first.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `bash tools/rulesets.sh check` exits 0.
- [ ] `/codeo:doctor` shows ruleset-review, ruleset-bypass and ruleset-branches as ✅ (exit 0).
- [ ] A pull request to main still merges for the owner through the pull-request bypass.

**Out of scope.** The other live checks in #294; fixing doctor or `rulesets.sh` themselves (#293).

**Open at intake.** Nothing: the issue leaves no question open.

**Adopted.** `.codeo/310/issue.md`, from `codeo/intake`.

**Footprint note (for `/codeo:plan`).** Known files: `.github/rulesets/*.json`, `tools/rulesets.sh` (run, not changed). The work changes live repository settings outside git, which are outward-facing and hard to reverse: `plan` should name each ruleset change and get it confirmed before it is applied. In flight: #291 and #309, neither touching rulesets.

## Log

- 2026-12-08 — initialized: branch fix/310-apply-checked-rulesets-so-codeo off main at 0cded90 · cost: codeo 1.1.0 · 0m · sonnet-5-5 16k in + 103k cached / 435 out
