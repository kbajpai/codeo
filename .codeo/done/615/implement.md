# Issue #615 — implement

| | |
|---|---|
| Issue | [#615](https://github.com/kbajpai/codeo/issues/615) — Harden GitHub rulesets, expand CODEOWNERS, add commit/secret checks, and ship /codeo:setup --github templates |
| Branch | `feat/615-harden-github-rulesets-expand-codeowners` |
| Updated | 2026-12-26 |

## Where this stands

Implementation complete on commit `859cf1f4` following `docs/plans/2026-12-25-harden-rulesets-codeowners-setup-github-615.md`. All 23 targeted test suites, `bash tests/mac-check.sh` (30 suites), `bash tools/shellcheck.sh`, `bash scripts/containers.sh --check`, and `bash scripts/overlap.sh --outside 615 --base origin/main` pass. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

Implemented all planned tasks in commit `859cf1f4f90122b88775666963730dd72769957c`:

1. **Hardened default rulesets, `CODEOWNERS`, and `tools/rulesets.sh`:**
   - Enabled `dismiss_stale_reviews_on_push`, `require_last_push_approval`, and `required_review_thread_resolution` in `.github/rulesets/default-branch.json` (retaining `codeo-home`'s solo-maintenance `pull_request` admin bypass).
   - Enabled `strict_required_status_checks_policy` in `.github/rulesets/main-checks.json`.
   - Updated `.github/rulesets/issue-branches.json` to target `~ALL` excluding `refs/heads/main`, `refs/heads/codeo-claim/**`, and `refs/heads/codeo-live/**`.
   - Expanded `.github/CODEOWNERS` and `tools/rulesets.sh` `required_paths` to cover `/templates/`, `/scripts/gate*.sh`, `/scripts/run-suites.sh`, `/scripts/scope.sh`, `/scripts/doctor.sh`, `/scripts/setup.sh`, `/scripts/codeo-init.sh`, `/scripts/review.sh`, `/scripts/rulesets.sh`, and `/lib/gate-user.sh`, using exact `awk` matching and updating `conditions_ok` for target-aware `~ALL` and `exclude` verification.
2. **Portable templates and `scripts/rulesets.sh`:**
   - Added `templates/workflows/ci.yml` (fetches pinned codeo plugin and invokes `scripts/run-suites.sh --base`), `templates/CODEOWNERS`, `templates/actions-policies/qc-verdict.json`, and `templates/rulesets/{default-branch,main-checks,issue-branches,codeo-gate}.json` (omitting admin bypass in portable `default-branch.json`).
   - Added portable `scripts/rulesets.sh` (`check`/`--check`, `apply`/`--apply`, `--repo`, `--offline`, `--dry-run`) reading `repo`, `baseBranch`, `gate.mode`, and `ci.requiredChecks` from `.codeo/config.json` and checking expanded `CODEOWNERS` coverage.
3. **Wired `/codeo:setup --github` and `scripts/codeo-init.sh --github`:**
   - Updated `scripts/setup.sh`, `scripts/codeo-init.sh`, and `skills/setup/SKILL.md` to support `--github` (fresh or over an existing config, never overwriting existing files, filling missing plugin pin) and default newly created configs to `gate.mode: "github"` and `qc.requireDossier: true`.
4. **Hardened `scripts/doctor.sh` checks:**
   - Added advisory warnings on `ruleset` (`strict_required_status_checks_policy`) and `ruleset-review` (`dismiss_stale_reviews_on_push`, `require_last_push_approval`, `required_review_thread_resolution`).
   - Expanded `codeowners_covers` and `ruleset-review` to check `/.codeo/overlays/`, `/.devcontainer/`, and `/.claude/settings.json` when present.
   - Added advisory `commit-signing` (`required_signatures` with `codeo-claim/**` and `codeo-live/**` exclusion checks) and `secret-scanning` (`repos/$repo` `security_and_analysis`) rows, cleanly distinguishing GitHub Free HTTP 403 / unavailable metadata as `unverified` (`⚠️`) rather than `fail`.
   - Added advisory verified GitHub email / `<id>+<login>@users.noreply.github.com` alignment check to `git-identity`.
5. **Docs, changelog, and tests:**
   - Updated `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`, `tests/readme.test.sh`, `tests/fixtures/doctor-lib.sh`, `tests/doctor.test.sh`, `tests/doctor-2.test.sh`, `tests/doctor-3.test.sh`, `tests/rulesets.test.sh`, `tests/setup.test.sh`, `tests/init.test.sh`, and added `changelog.d/615.md` and `tests/rulesets-portable.test.sh`.

## Log

- 2026-12-26 — implemented all tasks on commit 859cf1f4; 23 targeted suites, mac-check (30 suites), shellcheck, containers --check, and overlap --outside passed · cost: unavailable · time: unavailable
