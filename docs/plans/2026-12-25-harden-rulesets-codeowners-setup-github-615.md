# Issue #615 — Harden GitHub rulesets, expand CODEOWNERS, add commit/secret checks, and ship `/codeo:setup --github` templates

**Issue:** [#615](https://github.com/kbajpai/codeo/issues/615) (S7, Phase 3 — Server-Side Git, CI, Rulesets & Merge Gate)
**Branch:** `feat/615-harden-github-rulesets-expand-codeowners`
**Date:** 2026-12-26

## Goals

1. Harden default branch and check rulesets (`default-branch.json`, `main-checks.json`, `issue-branches.json`) and have `scripts/doctor.sh` verify hardening parameters on the base branch.
2. Expand `CODEOWNERS` enforcement in `scripts/doctor.sh` (`/.github/`, `/.codeo/config.json`, plus `/.codeo/overlays/`, `/.devcontainer/`, `/.claude/settings.json` when present) and expand `codeo-home`'s own `.github/CODEOWNERS` and `tools/rulesets.sh` required path list to protect `/templates/` and security-critical scripts.
3. Ship portable GitHub templates (`templates/workflows/ci.yml`, `templates/workflows/qc-verdict.yml`, `templates/CODEOWNERS`, `templates/actions-policies/qc-verdict.json`, `templates/rulesets/*.json`), promote a portable `scripts/rulesets.sh`, wire `/codeo:setup --github` and `scripts/codeo-init.sh --github`, and default newly set-up repos to `gate.mode: "github"` and `qc.requireDossier: true`.
4. Add commit-signing (`required_signatures` with `codeo-claim/**` and `codeo-live/**` exclusions), verified git-email vs. GitHub identity alignment, and GitHub secret-scanning / push-protection (`security_and_analysis`) advisory checks to `scripts/doctor.sh`, cleanly distinguishing GitHub Free plan limitations (`unverified` / ⚠️) from misconfiguration (`fail` / ❌).

## Design Decisions (Resolving Open Questions)

1. **Admin bypass in `default-branch.json` (`codeo-home` vs. portable adopter template):**
   - `codeo-home`'s `.github/rulesets/default-branch.json` keeps `"bypass_actors": [{"actor_id": 5, "actor_type": "RepositoryRole", "bypass_mode": "pull_request"}]` for solo maintenance (so the single owner can still merge PRs while requiring PRs and status checks).
   - The portable adopter template `templates/rulesets/default-branch.json` sets `"bypass_actors": []` by default so multi-developer teams have zero admin bypass unless they opt in explicitly.
2. **`issue-branches.json` `~ALL` protection without conflicting with `ruleset-bypass` or `ruleset-claims`:**
   - Update `.github/rulesets/issue-branches.json` to target `"include": ["~ALL"]` with `"exclude": ["refs/heads/main", "refs/heads/codeo-claim/**", "refs/heads/codeo-live/**"]` (and `templates/rulesets/issue-branches.json` with `"refs/heads/{{BASE_BRANCH}}"` rendered from `.baseBranch`).
   - Excluding `refs/heads/<baseBranch>` avoids `ruleset-bypass` flagging `issue-branches`'s admin deletion bypass on `<baseBranch>` (`<baseBranch>` is already protected by `default-branch.json` and `main-checks.json` with `deletion` + `non_fast_forward` and no `always` bypass).
   - Excluding `refs/heads/codeo-claim/**` and `refs/heads/codeo-live/**` prevents blocking `claim.sh --release` and `live.sh` force-push/delete operations, keeping `ruleset-claims` green.
   - Update `conditions_ok` in `tools/rulesets.sh` and `scripts/rulesets.sh` so `~ALL` probes target-appropriate refs (`branch` vs. `tag`) and verifies that live rulesets do NOT apply to patterns listed in the file's `exclude` array.
3. **GitHub Free private repos (`HTTP 403`) vs. misconfiguration in `scripts/doctor.sh`:**
   - Under `gate.mode: "github"`, required ruleset rows (`ruleset*`) keep failing when rulesets are unavailable on the plan (matching existing `doctor_gate_github_keeps_failing_when_rulesets_are_unavailable_on_the_plan`), while `gate.mode: "local"` treats plan-unavailable rulesets as `ok` on `ruleset-claims`.
   - New advisory checks (`commit-signing`, `secret-scanning`, and `git-identity` email alignment) NEVER fail doctor:
     - On GitHub Free 403 (`Upgrade to GitHub Pro or make this repository public` / missing `security_and_analysis` / missing `user:email` scope), they report `unverified` (⚠️ in `--markdown`, `ok` in plain text) with a clear plan/scope-limitation message.
     - On disabled hardening settings (`strict_required_status_checks_policy`, `dismiss_stale_reviews_on_push`, `require_last_push_approval`, `required_review_thread_resolution`), `ruleset` and `ruleset-review` report `unverified` (⚠️ warning, plain `ok`) naming the disabled flags without breaking existing non-hardened setups.
     - `commit-signing` and `secret-scanning` print whenever `config_ok == 1` (omitted when config is unusable, matching conditional rows like `actions-policy` and `qc-config`), placed right after `ruleset-claims`.
4. **Portable `scripts/rulesets.sh` vs. repo-local `tools/rulesets.sh`:**
   - `scripts/rulesets.sh` runs from any adopted repository via `lib/env.sh`, reads `repo`, `baseBranch`, `gate.mode`, and `ci.requiredChecks` from `.codeo/config.json`, supports both positional (`check`, `apply`) and flag (`--check`, `--apply`) forms plus `--repo <owner/name>`, `--offline` (local validation without `gh`), and `--dry-run` (for `apply`), validates `.github/rulesets/*.json` against live GitHub rulesets (applying `ci.requiredChecks` to `main-checks.json` and `gate.mode` overrides), and checks `CODEOWNERS` using gitignore-style matching for `/.github/`, `/.codeo/config.json`, plus `/.codeo/overlays/`, `/.devcontainer/`, and `/.claude/settings.json` when present.
   - `tools/rulesets.sh` remains `codeo-home`'s strict repo-local checker with its expanded `required_paths` (including `/templates/`, `/scripts/gate*.sh`, `/scripts/run-suites.sh`, `/scripts/scope.sh`, `/scripts/doctor.sh`, `/scripts/setup.sh`, `/scripts/codeo-init.sh`, `/scripts/review.sh`, `/scripts/rulesets.sh`, `/lib/gate-user.sh`) using exact `awk` field matching (safe for glob characters like `*` in `/scripts/gate*.sh`).
5. **Multi-developer defaults in `scripts/setup.sh`:**
   - Newly created `.codeo/config.json` files include `"gate": {"mode": "github"}` and `"qc": {"requireDossier": true}` alongside `schema`, `repo`, `baseBranch`, `suites`, and `resources`.
   - `/codeo:setup --github` (and `scripts/codeo-init.sh --github`) works on both fresh setups and existing configs (without `--stack`), fills a missing plugin pin (failing soft if no release is found), and seeds `.github/workflows/ci.yml`, `.github/workflows/qc-verdict.yml`, `.github/CODEOWNERS`, `.github/actions-policies/qc-verdict.json`, and `.github/rulesets/{default-branch,main-checks,issue-branches,codeo-gate}.json` without overwriting existing files.

## Implementation Tasks

1. **Task 1 — Harden `.github/rulesets/*.json`, `.github/CODEOWNERS`, and `tools/rulesets.sh`:**
   - Enable `dismiss_stale_reviews_on_push`, `require_last_push_approval`, `required_review_thread_resolution` in `.github/rulesets/default-branch.json`.
   - Enable `strict_required_status_checks_policy` in `.github/rulesets/main-checks.json`.
   - Update `.github/rulesets/issue-branches.json` to `include: ["~ALL"]`, `exclude: ["refs/heads/main", "refs/heads/codeo-claim/**", "refs/heads/codeo-live/**"]`.
   - Expand `.github/CODEOWNERS` and `tools/rulesets.sh` `required_paths`; fix `CODEOWNERS` matching for glob patterns (`awk`) and `conditions_ok` for `~ALL` + `exclude`.
   - Update `tests/rulesets.test.sh`.
2. **Task 2 — Portable templates under `templates/` and portable `scripts/rulesets.sh`:**
   - Create `templates/workflows/ci.yml` (fetches pinned codeo plugin and calls `run-suites.sh --base` on PRs / `run-suites.sh` on base-branch pushes), `templates/CODEOWNERS`, `templates/actions-policies/qc-verdict.json`, and `templates/rulesets/{default-branch,main-checks,issue-branches,codeo-gate}.json`.
   - Create `scripts/rulesets.sh` (Bash 3.2 + BSD/macOS portable).
3. **Task 3 — Wire `/codeo:setup --github` and `scripts/codeo-init.sh --github`:**
   - Update `scripts/setup.sh` to default new configs to `gate.mode: "github"` and `qc.requireDossier: true`, accept `--github` (standalone or with `--containers` / existing config), render templates cleanly without overwriting existing files, and print apply instructions.
   - Update `scripts/codeo-init.sh` to accept `--github` and install the GitHub templates cleanly.
   - Update `skills/setup/SKILL.md`.
   - Add tests in `tests/setup.test.sh`, `tests/init.test.sh`, and `tests/rulesets-portable.test.sh`.
4. **Task 4 — Harden `scripts/doctor.sh` checks:**
   - Verify hardening parameters (`strict_required_status_checks_policy`, `dismiss_stale_reviews_on_push`, `require_last_push_approval`, `required_review_thread_resolution`) with advisory warnings when disabled.
   - Expand `codeowners_covers` and `ruleset-review` to check `/.codeo/overlays/` (when present), `/.devcontainer/` (when present), and `/.claude/settings.json` (when present).
   - Add `commit-signing` check (`required_signatures` + claim/live exclusion status + GitHub Free 403 `unverified`).
   - Add `secret-scanning` check (`repos/$repo` `security_and_analysis` + GitHub Free 403 `unverified`).
   - Add verified git-email vs. GitHub identity (`user/emails` + `<id>+<login>@users.noreply.github.com`) advisory check to `git-identity`.
   - Update `tests/fixtures/doctor-lib.sh`, `tests/doctor.test.sh`, `tests/doctor-2.test.sh`, and `tests/doctor-3.test.sh`.
5. **Task 5 — Docs, changelog, and full verification:**
   - Update `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`, `tests/readme.test.sh`, and add `changelog.d/615.md`.
   - Run all relevant test suites, `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, `bash scripts/overlap.sh --outside 615 --base origin/main`, and `bash scripts/dossier-check.sh .codeo/615`.
