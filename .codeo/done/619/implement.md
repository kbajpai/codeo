# Issue #619 — implement

| | |
|---|---|
| Issue | [#619](https://github.com/kbajpai/codeo/issues/619) — Add GitHub-backed team RBAC (team.roles), scripts/authz.sh, doctor --team drift checks, and override audit comments |
| Branch | `feat/619-add-github-backed-team-rbac` |
| Updated | 2026-12-26 |

## Where this stands

Implementation complete on commit `38f8ecda` following `docs/plans/2026-12-25-github-team-rbac-authz-619.md`. All targeted test suites, `bash tests/authz.test.sh`, `bash tests/mac-check.sh` (30 suites), `bash tools/shellcheck.sh`, `bash scripts/containers.sh --check`, and `bash scripts/overlap.sh --outside 619 --base origin/main` pass. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

Implemented all planned tasks in commit `38f8ecda977a38b723336b75446797f9d1d14f83`:

1. **Declarative `team` schema in `.codeo/config.json` (read strictly from `origin/<baseBranch>`):**
   - Added `team`, `team.org`, `team.roles.{owner,sde,sdet,stakeholder}.{team,users[]}`, and `team.guards.{readyApprovers[],releaseApprovers[],qaSignoffRoles[],envLeases.*}` to `lib/config-keys.tsv`, `lib/env.sh`, `docs/configuration.md`, and `tests/readme.test.sh`.
   - Repositories without a `team` block pass through immediately with zero extra `gh` calls and full backward compatibility.
2. **GitHub-verified `scripts/authz.sh` helper wired across scripts and skills:**
   - Implemented Bash 3.2 + BSD/macOS portable `scripts/authz.sh` (`whoami`, `check skill|board-ready|board-set|lease|release`, `qa-signoff`, `validate-config`, `audit`) reading `.team` strictly from `origin/<baseBranch>:.codeo/config.json` whenever an `origin` remote exists, verifying active GitHub Org Team membership (or `users[]` fallback) alongside real GitHub repository permission tiers (`owner`: `admin`, `sde`/`sdet`: `write`, `stakeholder`: `read`/`triage`), failing closed on unauthorized actions or API/verification failures, and caching per `(verified_login, base_config_hash)` inside `<git-dir>/codeo-authz-cache/` for `CODEO_AUTHZ_CACHE_TTL` seconds (default `60`).
   - Wired into `scripts/board.sh` (`set` gated by `readyApprovers` and role tier), `scripts/intake.sh` (`lease take`/`steal` gated by `envLeases`), `scripts/release.sh` (`releaseApprovers` gate + `qaSignoffRoles` PR head-commit approval verification before merge/publish), and `skills/{init,plan,implement,qc,close,triage,issue,release}/SKILL.md`.
3. **GitHub server-side drift verification (`scripts/doctor.sh --team`):**
   - Added `--team` flag (combinable with `--markdown`) and five checks (`team-config`, `team-org-2fa`, `team-members`, `team-codeowners`, `team-token-scopes`) verifying Org 2FA, team/collaborator permission drift, `CODEOWNERS` owner and SDET path coverage, overly broad non-owner token scopes, and personal-repo `users[]` fallback warnings. Updated `skills/doctor/SKILL.md` and `docs/troubleshooting.md`.
4. **Tamper-evident GitHub audit comments on privileged exceptions:**
   - Posted timestamped, structured GitHub issue audit comments (`<!-- codeo-audit: ... -->`) on `scripts/lock.sh verify --override`, `scripts/intake.sh lease steal`, and `templates/containers/.devcontainer/codeo` (`commit_override` for `codeo rm|shell|issue --override`), stamped and synced `.devcontainer/codeo` and `templates/containers.manifest`.
5. **Tests & changelog:**
   - Added comprehensive `tests/authz.test.sh` (16 end-to-end cases covering role resolution, fail-closed errors, base-branch trust boundary, caching, skill eligibility, `board.sh`, `intake.sh`, `lock.sh`, `release.sh`, `qa-signoff`, and `doctor.sh --team` drift checks), extended `tests/codeo-command-rm.test.sh`, `tests/doctor-3.test.sh`, and `tests/readme.test.sh`, and added `changelog.d/619.md`.

## Log

- 2026-12-26 — implemented all tasks on commit 38f8ecda; authz.test.sh, targeted suites, mac-check (30 suites), shellcheck, containers --check, and overlap --outside passed · cost: unavailable · time: unavailable
