# Issue #615 — plan

| | |
|---|---|
| Issue | [#615](https://github.com/kbajpai/codeo/issues/615) — Harden GitHub rulesets, expand CODEOWNERS, add commit/secret checks, and ship /codeo:setup --github templates |
| Branch | `feat/615-harden-github-rulesets-expand-codeowners` |
| Updated | 2026-12-26 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/2026-12-25-harden-rulesets-codeowners-setup-github-615.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-harden-rulesets-codeowners-setup-github-615.md`.

Decisions:

- Keep `codeo-home`'s `.github/rulesets/default-branch.json` admin `bypass_mode: "pull_request"` for solo maintenance while `templates/rulesets/default-branch.json` omits admin bypass (`"bypass_actors": []`) by default for multi-developer adopter repos.
- Harden `.github/rulesets/default-branch.json` (`dismiss_stale_reviews_on_push: true`, `require_last_push_approval: true`, `required_review_thread_resolution: true`), `.github/rulesets/main-checks.json` (`strict_required_status_checks_policy: true`), and `.github/rulesets/issue-branches.json` (`include: ["~ALL"]`, `exclude: ["refs/heads/main", "refs/heads/codeo-claim/**", "refs/heads/codeo-live/**"]`). Excluding `refs/heads/main` avoids `ruleset-bypass` flagging `issue-branches`'s admin deletion bypass on the default branch (already protected by `default-branch.json` and `main-checks.json`), and excluding `codeo-claim/**` and `codeo-live/**` keeps `ruleset-claims` green.
- Expand `.github/CODEOWNERS` and `tools/rulesets.sh` to cover `/templates/`, `/scripts/gate*.sh`, `/scripts/run-suites.sh`, `/scripts/scope.sh`, `/scripts/doctor.sh`, `/scripts/setup.sh`, `/scripts/codeo-init.sh`, `/scripts/review.sh`, `/scripts/rulesets.sh`, and `/lib/gate-user.sh` using exact field matching in `awk`, and update `scripts/doctor.sh` `CODEOWNERS` coverage checks for `/.codeo/overlays/`, `/.devcontainer/`, and `/.claude/settings.json` when present.
- Ship portable templates under `templates/` (`workflows/ci.yml`, `workflows/qc-verdict.yml`, `CODEOWNERS`, `actions-policies/qc-verdict.json`, `rulesets/*.json`), promote a portable `scripts/rulesets.sh` (reading `repo`, `baseBranch`, `gate.mode`, and `ci.requiredChecks` from `.codeo/config.json`, supporting `check`/`--check`, `apply`/`--apply`, `--offline`, `--dry-run`), wire `/codeo:setup --github` and `scripts/codeo-init.sh --github`, and default newly created `.codeo/config.json` files to `gate.mode: "github"` and `qc.requireDossier: true`.
- Add advisory checks in `scripts/doctor.sh` for ruleset hardening parameters (warnings on `ruleset` and `ruleset-review`), `commit-signing` (`required_signatures` with `codeo-claim/**` and `codeo-live/**` exclusions), `secret-scanning` (`repos/$repo` `security_and_analysis`), and verified git email vs. GitHub identity (`user/emails` + `<id>+<login>@users.noreply.github.com`) inside `git-identity`, clearly reporting GitHub Free `403` plan limitations as `unverified` (⚠️) rather than `fail` (❌).

Documentation pages changed under `docs/`: `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`.

### Footprint

```
files:      .github/rulesets/default-branch.json, .github/rulesets/main-checks.json, .github/rulesets/issue-branches.json, .github/CODEOWNERS, tools/rulesets.sh, templates/workflows/ci.yml, templates/CODEOWNERS, templates/actions-policies/qc-verdict.json, templates/rulesets/default-branch.json, templates/rulesets/main-checks.json, templates/rulesets/issue-branches.json, templates/rulesets/codeo-gate.json, scripts/rulesets.sh, scripts/doctor.sh, scripts/setup.sh, scripts/codeo-init.sh, skills/setup/SKILL.md, docs/troubleshooting.md, docs/setting-up.md, docs/skills.md, docs/plans/2026-12-25-harden-rulesets-codeowners-setup-github-615.md, changelog.d/615.md, tests/fixtures/doctor-lib.sh, tests/doctor.test.sh, tests/doctor-2.test.sh, tests/doctor-3.test.sh, tests/rulesets.test.sh, tests/setup.test.sh, tests/init.test.sh, tests/readme.test.sh, tests/rulesets-portable.test.sh
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-26 — planned: docs/plans/2026-12-25-harden-rulesets-codeowners-setup-github-615.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable
