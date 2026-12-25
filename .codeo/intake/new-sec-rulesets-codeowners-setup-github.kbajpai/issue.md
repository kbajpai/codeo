# Issue — issue

## Status

Drafted for Review Gate (Phase 3 — Server-Side Git, CI, Rulesets & Merge Gate, plan item `S7`). Approved in principle via `multi-dev-security-implementation-plan.md`; awaiting explicit per-issue Review Gate approval before GitHub creation.

- **Title:** Harden GitHub rulesets, expand CODEOWNERS, add commit/secret checks, and ship /codeo:setup --github templates
- **Issue Type:** none (user-owned repository)
- **Labels:** `enhancement`
- **Priority:** `priority: high` — External adopter teams currently receive no server-side rulesets, CI, or CODEOWNERS out of the box, and default rulesets leave stale-review dismissal and strict checks disabled.

## Draft Body

### Description

Harden GitHub rulesets and `CODEOWNERS` coverage for multi-developer teams, add `/codeo:doctor` checks for commit signing, verified git email matching, and GitHub secret scanning / push protection, and ship portable GitHub workflow/ruleset/`CODEOWNERS`/Actions-policy templates bootstrapped via `/codeo:setup --github`.

### Motivation / Context

When an external team adopts `codeo` via `/codeo:setup`, they currently receive only `.codeo/config.json` and `docs/plans/`:
- No portable `rulesets.sh`, `ci.yml`, `qc-verdict.yml`, `CODEOWNERS`, or `.github/actions-policies/qc-verdict.json` (even though `doctor.sh` instructs adopters to POST `.github/actions-policies/qc-verdict.json`).
- `.github/rulesets/default-branch.json` disables `dismiss_stale_reviews_on_push`, `require_last_push_approval`, and `required_review_thread_resolution`, and `main-checks.json` disables `strict_required_status_checks_policy` — allowing a contributor to push unreviewed code after approval or merge stale branches.
- `.github/rulesets/issue-branches.json` protects only 5 fixed branch prefixes instead of `~ALL` (excluding `codeo-live/**`).
- `doctor.sh`'s `CODEOWNERS` check covers only `/.github/` and `/.codeo/config.json` (missing `.devcontainer/`, `.codeo/overlays/`, and `.claude/settings.json`), and `codeo-home`'s own `CODEOWNERS` omits `templates/workflows/` and key security scripts.
- Commit signing (`required_signatures`), verified git email matching, and GitHub secret scanning / push protection are neither configured nor checked.

### Key Requirements

1. **Harden default ruleset definitions and `doctor.sh` ruleset checks:**
   - Set `dismiss_stale_reviews_on_push: true`, `require_last_push_approval: true`, `required_review_thread_resolution: true` in `default-branch.json`, and `strict_required_status_checks_policy: true` in `main-checks.json`.
   - Update `issue-branches.json` to enforce `non_fast_forward` across `~ALL` branches excluding `refs/heads/codeo-live/**`.
   - Have `doctor.sh` verify these hardening parameters on `main` and warn when disabled.
2. **Expand `CODEOWNERS` protection:**
   - Update `doctor.sh` `CODEOWNERS` checks to require ownership on `/.github/`, `/.codeo/config.json`, `/.codeo/overlays/` (when present), `/.devcontainer/` (when present), and `/.claude/settings.json` (when present).
   - Update `codeo-home`'s `.github/CODEOWNERS` (and `tools/rulesets.sh`) to also cover `/templates/`, `/scripts/gate*.sh`, `/scripts/run-suites.sh`, `/scripts/scope.sh`, `/scripts/doctor.sh`, `/scripts/setup.sh`, `/scripts/codeo-init.sh`, `/scripts/review.sh`, and `/lib/gate-user.sh`.
3. **Ship portable `/codeo:setup --github` templates and `scripts/rulesets.sh`:**
   - Add portable templates under `templates/` for `workflows/ci.yml` (calling `run-suites.sh --base`), `workflows/qc-verdict.yml`, `CODEOWNERS`, `actions-policies/qc-verdict.json`, and `rulesets/*.json`.
   - Promote a portable `scripts/rulesets.sh` (reading `repo`, `baseBranch`, `gate.mode`, and `ci.requiredChecks` from `.codeo/config.json`) and wire `/codeo:setup --github` (and `codeo-init.sh --github`) to install templates cleanly.
   - Default newly set-up multi-dev repos to `gate.mode: "github"` and `qc.requireDossier: true`.
4. **Add commit signing, email-match, and secret-scanning checks to `doctor.sh`:**
   - Check `required_signatures` on the default branch (documenting and validating `codeo-claim/**` and `codeo-live/**` exclusions so enterprise org signing rulesets don't break `codeo`).
   - Add an advisory check warning when `git config user.email` does not match a verified email or `<id>+<login>@users.noreply.github.com` of `gh api user`.
   - Add an advisory check inspecting `repos/$repo` `security_and_analysis` for `secret_scanning` and `secret_scanning_push_protection`.

### Acceptance Criteria

- [ ] `default-branch.json` and `main-checks.json` enable stale-review dismissal, last-push approval, thread resolution, and strict checks, and `doctor.sh` verifies them.
- [ ] `doctor.sh` enforces `CODEOWNERS` coverage for `.devcontainer/`, `.codeo/overlays/`, and `.claude/settings.json`, and `codeo-home`'s own `CODEOWNERS` covers `/templates/` and security-critical scripts.
- [ ] `/codeo:setup --github` creates `ci.yml`, `qc-verdict.yml`, `CODEOWNERS`, `actions-policies/qc-verdict.json`, and starter rulesets in an adopter repo, and `scripts/rulesets.sh --check` validates them.
- [ ] `doctor.sh` reports commit-signing status (with claim/live exclusions), git email vs. GitHub identity alignment, and GitHub secret-scanning/push-protection status.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Team-specific `CODEOWNERS` (`@org/owners`, `@org/sdet`) drift auditing and Issue Forms (tracked in S11 and S12).

### Open Questions

For `/codeo:plan`:
- On GitHub Free private repos (where GitHub returns 403 for rulesets and `security_and_analysis`), how should `doctor.sh` clearly distinguish `unverified` (plan limitation) from `fail` (misconfigured ruleset)?
- Should `codeo-home`'s own `default-branch.json` keep admin `bypass_mode: "pull_request"` for solo maintenance while the portable adopter template omits admin bypass by default?

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `.github/rulesets/*.json`, `.github/CODEOWNERS`, `.github/actions-policies/qc-verdict.json`, `tools/rulesets.sh`
- `scripts/setup.sh`, `scripts/codeo-init.sh`, `scripts/doctor.sh`
- `templates/workflows/qc-verdict.yml`
- Depends on: S6 (`run-suites.sh --base` and `qc.requireDossier`)
