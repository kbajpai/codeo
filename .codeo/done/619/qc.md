# Issue #619 — qc

| | |
|---|---|
| Issue | [#619](https://github.com/kbajpai/codeo/issues/619) — Add GitHub-backed team RBAC (team.roles), scripts/authz.sh, doctor --team drift checks, and override audit comments |
| Branch | `feat/619-add-github-backed-team-rbac` |
| Updated | 2026-12-26 |

## Where this stands

Round 1 graded `1acc608f` against `origin/main` merge-base `11410a4f20bd9da87a253a8f2a654f88b65671fd`: `tests/authz.test.sh` (16 cases), all targeted test suites, `bash tests/mac-check.sh` (30 suites), `bash tools/shellcheck.sh`, `bash scripts/containers.sh --check`, `bash scripts/overlap.sh --outside 619 --base origin/main`, and `bash scripts/dossier-check.sh .codeo/619` pass with zero blocking findings. Clear to `/codeo:close`.

## Questions

None.

## Notes

## Outcome

### Round 1 — 2026-12-26

Graded base: 11410a4f20bd9da87a253a8f2a654f88b65671fd

HEAD `1acc608f` (implementation commit `38f8ecda` + `implement.md`).

#### Commands

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 (`ok` on all managed files) |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash scripts/overlap.sh --outside 619 --base origin/main` | exit 0 (empty output — footprint covers all changed files) |
| `bash scripts/dossier-check.sh .codeo/619` | exit 0 (0 FAILs; only benign adopted intake `issue.md` drift) |
| `bash tests/authz.test.sh` | exit 0 (16 cases, `all cases passed`) |
| `bash tests/run.sh '^env-docs.test' '^git-env.test' '^gnu-free.test' '^readme.test' '^skills' '^pipefail-safe.test' '^changelog.test' '^init-skill' '^plan-skill' '^implement-skill' '^qc-skill' '^close-skill' '^triage-skill' '^issue-skill' '^release-skill' '^cleanup-skill' '^docs-skill' '^meta-skill'` | exit 0 (`all cases passed`) |
| `bash tests/run.sh '^authz.test' '^board.test' '^doctor' '^github.test' '^lock.test' '^lock-verify.test' '^gnu-free-' '^codeo-command-rm.test' '^release'` | exit 0 (`all cases passed`) |
| `bash tests/run.sh '^board.test' '^intake-lease' '^lock-verify' '^release-runner' '^codeo-command-rm' '^track.test'` | exit 0 (`all cases passed`) |
| `bash tests/mac-check.sh` | exit 0, 30 files, `mac-check: suites ok` |

#### Criteria

| Acceptance criterion | Verdict | Settled by |
|---|---|---|
| `scripts/authz.sh` accurately resolves `owner`, `sde`, `sdet`, and `stakeholder` roles from GitHub Org Team membership + repo permissions and fails closed on unauthorized actions | met | `scripts/authz.sh` (`whoami`, `check`, `qa-signoff`, `validate-config`), reading `.team` strictly from `origin/<baseBranch>:.codeo/config.json`, enforcing minimum repo permissions per role, failing closed on unverified logins / API errors / outsiders, with per-session TTL cache (`CODEO_AUTHZ_CACHE_TTL`) and personal-repo `users[]` fallback; verified by `tests/authz.test.sh` |
| `board.sh set <N> ready` refuses non-`readyApprovers` when `team` is configured; `intake.sh lease take/steal` enforces `team.guards.envLeases`; and `/codeo:release` enforces `releaseApprovers` + optional `qaSignoffRoles` | met | `scripts/board.sh`, `scripts/intake.sh`, `scripts/release.sh`, and `skills/{init,plan,implement,qc,close,triage,issue,release}/SKILL.md`; verified by `tests/authz.test.sh`, `tests/board.test.sh`, `tests/intake-lease*.test.sh`, `tests/release-runner.test.sh`, and `tests/*-skill.test.sh` |
| `doctor.sh --team` detects permission drift between GitHub Org Teams/`CODEOWNERS` and `.codeo/config.json` and reports clear remediation steps | met | `scripts/doctor.sh` (`--team`, `team-config`, `team-org-2fa`, `team-members`, `team-codeowners`, `team-token-scopes`) and `skills/doctor/SKILL.md`; verified by `tests/authz.test.sh` and `tests/doctor*.test.sh` |
| `--override` and `lease steal` operations post a structured audit comment on the corresponding GitHub issue | met | `scripts/authz.sh audit`, `scripts/lock.sh` (`verify --override`), `scripts/intake.sh` (`lease steal`), and `templates/containers/.devcontainer/codeo` (`commit_override`); verified by `tests/authz.test.sh`, `tests/lock-verify.test.sh`, `tests/intake-lease-steal.test.sh`, and `tests/codeo-command-rm.test.sh` |
| Repos without a `team` config block retain full backward compatibility | met | `scripts/authz.sh` exits 0 immediately without calling `gh` when `.team` is absent; verified by `tests/authz.test.sh` and all existing regression suites |
| `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass | met | `tools/shellcheck.sh`, `tests/mac-check.sh` (30 suites), and all targeted `tests/run.sh` suites passed cleanly |

#### Documentation

`docs/configuration.md`, `docs/troubleshooting.md`, `lib/env.sh`, `lib/config-keys.tsv`, `skills/{init,plan,implement,qc,close,triage,issue,release,doctor}/SKILL.md`, and `changelog.d/619.md` accurately document all `team.*` config keys, `CODEO_AUTHZ_CACHE_TTL`, `scripts/authz.sh`, `doctor.sh --team` checks, and override audit comments. Verified by `tests/readme.test.sh`, `tests/env-docs.test.sh`, `tests/skills.test.sh`, `tests/skills-doc.test.sh`, and `tests/changelog.test.sh`.

#### Review

Inspected full diff against merge-base `11410a4f20bd9da87a253a8f2a654f88b65671fd` (31 files changed including dossiers):

- Bash 3.2 and BSD/macOS portability verified via `tests/gnu-free.test.sh`, `tests/gnu-free-*.test.sh`, and `tests/mac-check.sh` (30/30 suites).
- `tests/git-env.test.sh` confirmed `tests/authz.test.sh` sources `tests/git-env.sh` immediately after `set -euo pipefail`.
- `tests/env-docs.test.sh` confirmed `CODEO_AUTHZ_CACHE_TTL` is documented in `docs/configuration.md`.
- `tests/pipefail-safe.test.sh`, `tools/shellcheck.sh`, and `scripts/containers.sh --check` passed with zero findings.
- `scripts/overlap.sh --outside 619 --base origin/main` printed empty output; `scripts/dossier-check.sh .codeo/619` exited 0 with 0 FAILs.
- Blocking findings: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — round 1: authz.test.sh (16 cases), targeted suites, mac-check (30 suites), shellcheck, containers --check, overlap --outside, and dossier-check passed with zero blocking findings; clear · cost: unavailable · time: unavailable
