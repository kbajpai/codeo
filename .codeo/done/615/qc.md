# Issue #615 — qc

| | |
|---|---|
| Issue | [#615](https://github.com/kbajpai/codeo/issues/615) — Harden GitHub rulesets, expand CODEOWNERS, add commit/secret checks, and ship /codeo:setup --github templates |
| Branch | `feat/615-harden-github-rulesets-expand-codeowners` |
| Updated | 2026-12-26 |

## Where this stands

Round 1 graded `d616927a` against `origin/main` merge-base `a5dea4c39cd91725b4464d6e3a52323d5b56a8b2`: all 23 targeted test suites, `bash tests/mac-check.sh` (30 suites), `bash tools/shellcheck.sh`, `bash scripts/containers.sh --check`, `bash scripts/overlap.sh --outside 615 --base origin/main`, and `bash scripts/dossier-check.sh .codeo/615` pass with zero blocking findings. Clear to `/codeo:close`.

## Questions

None.

## Notes

## Outcome

### Round 1 — 2026-12-26

Graded base: a5dea4c39cd91725b4464d6e3a52323d5b56a8b2

HEAD `d616927a` (implementation commit `859cf1f4` + `implement.md`).

#### Commands

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 (`ok` on all managed files) |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash scripts/overlap.sh --outside 615 --base origin/main` | exit 0 (empty output — footprint covers all changed files) |
| `bash scripts/dossier-check.sh .codeo/615` | exit 0 (0 FAILs; only benign intake `issue.md` drift) |
| `bash tests/run.sh ^rulesets ^setup.test ^init.test ^doctor ^skills ^inventory ^ci-workflow ^git-env.test ^readme.test ^env-docs.test ^env.test ^gnu-free.test ^pipefail-safe.test ^changelog.test ^containers.test ^template-manifest.test` | exit 0, 23 files, `all cases passed` |
| `bash tests/mac-check.sh` | exit 0, 30 files, `mac-check: suites ok` |

#### Criteria

| Acceptance criterion | Verdict | Settled by |
|---|---|---|
| `default-branch.json` and `main-checks.json` enable stale-review dismissal, last-push approval, thread resolution, and strict checks, and `doctor.sh` verifies them | met | `.github/rulesets/default-branch.json`, `.github/rulesets/main-checks.json`, `.github/rulesets/issue-branches.json`, `templates/rulesets/*.json`, and `scripts/doctor.sh` (`ruleset` and `ruleset-review` hardening warnings); verified by `tests/rulesets.test.sh` and `tests/doctor.test.sh` |
| `doctor.sh` enforces `CODEOWNERS` coverage for `.devcontainer/`, `.codeo/overlays/`, and `.claude/settings.json`, and `codeo-home`'s own `CODEOWNERS` covers `/templates/` and security-critical scripts | met | `scripts/doctor.sh` (`codeowners_covers` + conditional presence checks in `ruleset-review`), `.github/CODEOWNERS`, and `tools/rulesets.sh` (`required_paths` + exact `awk` matching); verified by `tests/doctor.test.sh` and `tests/rulesets.test.sh` |
| `/codeo:setup --github` creates `ci.yml`, `qc-verdict.yml`, `CODEOWNERS`, `actions-policies/qc-verdict.json`, and starter rulesets in an adopter repo, and `scripts/rulesets.sh --check` validates them | met | `templates/workflows/ci.yml`, `templates/workflows/qc-verdict.yml`, `templates/CODEOWNERS`, `templates/actions-policies/qc-verdict.json`, `templates/rulesets/*.json`, `scripts/rulesets.sh`, `scripts/setup.sh`, `scripts/codeo-init.sh`, and `skills/setup/SKILL.md`; verified by `tests/rulesets-portable.test.sh`, `tests/setup.test.sh`, and `tests/init.test.sh` |
| `doctor.sh` reports commit-signing status (with claim/live exclusions), git email vs. GitHub identity alignment, and GitHub secret-scanning/push-protection status | met | `scripts/doctor.sh` (`commit-signing`, `secret-scanning`, and `git-identity` verified email / `<id>+<login>@users.noreply.github.com` advisory checks, reporting GitHub Free HTTP 403 as `unverified`); verified by `tests/doctor.test.sh`, `tests/doctor-2.test.sh`, and `tests/doctor-3.test.sh` |
| `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass | met | `scripts/containers.sh --check`, `tools/shellcheck.sh`, `tests/mac-check.sh` (30 suites), and 23 targeted suites via `tests/run.sh` all passed; full Linux+macOS shard matrix runs in CI / `codeo gate` |

#### Documentation

`docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`, `skills/setup/SKILL.md`, and `changelog.d/615.md` accurately document the hardened rulesets, expanded `CODEOWNERS`, portable templates, `/codeo:setup --github`, `scripts/codeo-init.sh --github`, `scripts/rulesets.sh`, and new `/codeo:doctor` checks (`commit-signing`, `secret-scanning`, hardening warnings, and `git-identity` email alignment). Verified by `tests/readme.test.sh`, `tests/skills.test.sh`, `tests/skills-doc.test.sh`, `tests/env-docs.test.sh`, and `tests/changelog.test.sh`.

#### Review

Inspected full `git diff origin/main...HEAD` (35 files changed, +1515 / -115):

- Bash 3.2 and BSD/macOS portability verified via `bash -n`, `tests/gnu-free.test.sh`, `tests/mac-check.sh`, and diff scan confirming zero GNU-only `sed -i`/`date -d`/`sha256sum` forms in shipped scripts/templates.
- `tests/git-env.test.sh` confirmed every test file including new `tests/rulesets-portable.test.sh` sources `tests/git-env.sh`.
- `tests/pipefail-safe.test.sh` and `tools/shellcheck.sh` passed with zero findings.
- `scripts/overlap.sh --outside 615 --base origin/main` printed empty output.
- Blocking findings: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — round 1: 23 targeted suites, mac-check (30 suites), shellcheck, containers --check, overlap --outside, and dossier-check passed with zero blocking findings; clear · cost: unavailable · time: unavailable
