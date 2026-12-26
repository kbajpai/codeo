# Issue #619 — plan

| | |
|---|---|
| Issue | [#619](https://github.com/kbajpai/codeo/issues/619) — Add GitHub-backed team RBAC (team.roles), scripts/authz.sh, doctor --team drift checks, and override audit comments |
| Branch | `feat/619-add-github-backed-team-rbac` |
| Updated | 2026-12-26 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/2026-12-25-github-team-rbac-authz-619.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-github-team-rbac-authz-619.md`.

Decisions:

- Support `team.roles.<role>.users[]` as an explicit fallback for non-org personal repositories while still verifying real GitHub repository permissions (`admin`/`write`/`triage`/`read`) and emitting a `doctor.sh` warning (`unverified`) that server-side `Triage` and team `CODEOWNERS` require a GitHub Organization.
- Read `.team` strictly from `origin/<baseBranch>:.codeo/config.json` whenever an `origin` remote is configured (failing closed if unreadable), falling back to local `.codeo/config.json` only in local-only repos without an `origin` remote, and returning full backward-compatible pass-through when `.team` is absent.
- Cache GitHub team membership and repository permission lookups per `(verified_login, base_config_hash)` inside `<git-dir>/codeo-authz-cache/` for `CODEO_AUTHZ_CACHE_TTL` seconds (default 60, `0` disables, `--no-cache` bypasses; failures never cached) while always resolving the caller's verified GitHub login (`codeo_whoami`) so role changes or identity switches never read stale state.
- Wire `scripts/authz.sh` into `scripts/board.sh` (`readyApprovers` and status tier checks), `scripts/intake.sh` (`envLeases` on `take`/`steal`), `scripts/release.sh` (`releaseApprovers` and optional `qaSignoffRoles` PR review verification before merge/publish), and `skills/{init,plan,implement,qc,close,triage,issue,release}/SKILL.md`.
- Add `scripts/doctor.sh --team` checks (`team-config`, `team-org-2fa`, `team-members`, `team-codeowners`, `team-token-scopes`) detecting Org 2FA, team/collaborator permission drift, `CODEOWNERS` owner/SDET path mapping, broad non-owner token scopes, and personal-repo `users[]` fallback.
- Post standalone timestamped GitHub audit comments on `scripts/lock.sh verify --override`, `scripts/intake.sh lease steal`, and `templates/containers/.devcontainer/codeo` (`commit_override` for `rm`/`shell`/`issue --override`) while keeping existing offline/stubbed tests green.

Documentation pages changed under `docs/`: `docs/configuration.md`, `docs/troubleshooting.md`.

### Footprint

```
files:      lib/config-keys.tsv, lib/env.sh, scripts/authz.sh, scripts/board.sh, scripts/intake.sh, scripts/lock.sh, scripts/release.sh, scripts/doctor.sh, templates/containers/.devcontainer/codeo, .devcontainer/codeo, templates/containers.manifest, skills/init/SKILL.md, skills/plan/SKILL.md, skills/implement/SKILL.md, skills/qc/SKILL.md, skills/close/SKILL.md, skills/triage/SKILL.md, skills/issue/SKILL.md, skills/release/SKILL.md, skills/doctor/SKILL.md, docs/configuration.md, docs/troubleshooting.md, docs/plans/2026-12-25-github-team-rbac-authz-619.md, changelog.d/619.md, tests/authz.test.sh, tests/board.test.sh, tests/intake-lease-steal.test.sh, tests/lock-verify.test.sh, tests/release-runner.test.sh, tests/doctor-3.test.sh, tests/codeo-command-rm.test.sh, tests/readme.test.sh, tests/env-allow.tsv
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-26 — planned: docs/plans/2026-12-25-github-team-rbac-authz-619.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable
