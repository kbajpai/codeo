# Issue #615 — init

| | |
|---|---|
| Issue | [#615](https://github.com/kbajpai/codeo/issues/615) — Harden GitHub rulesets, expand CODEOWNERS, add commit/secret checks, and ship /codeo:setup --github templates |
| Step | init |
| Branch | `feat/615-harden-github-rulesets-expand-codeowners` |
| Owner | `kbajpai` |
| Base | `main` at `a5dea4c39cd91725b4464d6e3a52323d5b56a8b2` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `feat/615-harden-github-rulesets-expand-codeowners` off `main` at `a5dea4c39cd91725b4464d6e3a52323d5b56a8b2`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** Harden GitHub rulesets and `CODEOWNERS` coverage for multi-developer teams, add `/codeo:doctor` checks for commit signing, verified git email matching, and GitHub secret scanning / push protection, and ship portable GitHub workflow/ruleset/`CODEOWNERS`/Actions-policy templates bootstrapped via `/codeo:setup --github`.
- **Acceptance Criteria:**
  - [ ] `default-branch.json` and `main-checks.json` enable stale-review dismissal, last-push approval, thread resolution, and strict checks, and `doctor.sh` verifies them.
  - [ ] `doctor.sh` enforces `CODEOWNERS` coverage for `.devcontainer/`, `.codeo/overlays/`, and `.claude/settings.json`, and `codeo-home`'s own `CODEOWNERS` covers `/templates/` and security-critical scripts.
  - [ ] `/codeo:setup --github` creates `ci.yml`, `qc-verdict.yml`, `CODEOWNERS`, `actions-policies/qc-verdict.json`, and starter rulesets in an adopter repo, and `scripts/rulesets.sh --check` validates them.
  - [ ] `doctor.sh` reports commit-signing status (with claim/live exclusions), git email vs. GitHub identity alignment, and GitHub secret-scanning/push-protection status.
  - [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.
- **Out of Scope:** - Team-specific `CODEOWNERS` (`@org/owners`, `@org/sdet`) drift auditing and Issue Forms (tracked in S11 and S12).
- **Unresolved Questions:** None.
- **Branch:** `feat/615-harden-github-rulesets-expand-codeowners` off `origin/main` (`a5dea4c39cd91725b4464d6e3a52323d5b56a8b2`).
- **Adopted Intake Dossier:** `.codeo/615/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch feat/615-harden-github-rulesets-expand-codeowners off main at a5dea4c39cd91725b4464d6e3a52323d5b56a8b2 · cost: unavailable · time: unavailable
