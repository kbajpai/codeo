# Plan: Update doctor row inventory, required `plugin.sha` wording, and warning cases (#740)

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` or `superpowers:executing-plans` to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Align `/codeo:doctor` documentation in `docs/troubleshooting.md` and `docs/skills.md` (plus one stale header comment in `scripts/doctor.sh`) with the checks currently enforced by `scripts/doctor.sh` and `.devcontainer/scripts/plugins.sh`.

**Architecture:** Documentation-and-comment-only sync across three existing files (`docs/troubleshooting.md`, `docs/skills.md`, `scripts/doctor.sh` comment lines 543–551) plus a `changelog.d/740.md` fragment. No runtime check logic or exit codes change.

**Tech Stack:** Markdown documentation, Bash comment (`scripts/doctor.sh`), `shellcheck`, `tests/run.sh`.

**Spec:** GitHub issue #740 and `.codeo/740/plan.md`.

## Global Constraints

- Do not change any runtime check logic or exit codes in `scripts/doctor.sh` or `.devcontainer/scripts/plugins.sh`.
- Do not regenerate the GitHub Wiki or edit `CONTRIBUTING.md`.
- Write documentation in present tense describing what the system does (no issue numbers, no "now", no history).
- Keep all `tests/readme.test.sh`, `tests/skills-doc.test.sh`, `tests/review-docs.test.sh`, `tests/doctor*.test.sh`, and `tools/shellcheck.sh` assertions green.
- No invariants document and no shared environment are configured.

## File Structure

- `docs/troubleshooting.md`: update `**plugin-pin.**`, `**plugin-allow.**`, `**git-identity.**`, `**commit-signing.**`, `**host-service.**`, `**image.**`, and `**plugins: refusing <repo>@<ref>: <reason>.**`
- `docs/skills.md`: update `## doctor` check counts/inventory (all 42 emitted checks: 23 always-run + 19 conditional), `plugin-allow` required-`plugin.sha` wording, `host-service` `--run-probes` ⚠️ case, and `ruleset` ⚠️ gate-mode scoping
- `scripts/doctor.sh`: update stale `plugin-allow` header comment (lines 543–551)
- `changelog.d/740.md`: changelog fragment

## Tasks

### Task 1: Update `plugin.sha` wording and missing ⚠️ warning cases in `docs/troubleshooting.md`

**Files:**
- Modify: `docs/troubleshooting.md`

- [ ] **Step 1:** Update `**plugin-pin.**` (prose and quoted move-forward message) so it states `set plugin.sha to the commit v<version> points at (not to the tag)` with no advice to omit or remove `plugin.sha`.
- [ ] **Step 2:** Update `**plugin-allow.**` so it states `plugin.sha` is required whenever `plugin.ref` is set, documents the `plugin.sha is required when plugin.ref is set; set plugin.sha to the 40-char commit SHA of <ref>` failure, and removes all "when set", "an empty `plugin.sha` counts as unset", and "or remove" wording.
- [ ] **Step 3:** Update `**plugins: refusing <repo>@<ref>: <reason>.**` to include `plugin.sha is required when plugin.ref is set` and `plugin.sha must be 40 hex characters`.
- [ ] **Step 4:** Add missing ⚠️ (`unverified`) outcomes to `**git-identity.**` (unmatched verified GitHub email warning, and cannot verify email against GitHub), `**commit-signing.**` (`gh` not installed, cannot verify on `<repo>@<base>`, and signing ruleset also covering `codeo-claim/**` or `codeo-live/**`), `**host-service.**` (working-tree `.devcontainer/scripts/home-launch.sh` differs from base branch unless `--run-probes` is passed), and `**image.**` (working-tree `.devcontainer/scripts/image-check.sh` differs from base branch unless `--run-probes` is passed).
- [ ] **Step 5: Proof of done.** Run `bash tests/run.sh readme review-docs` → exit 0 (`all cases passed`).

### Task 2: Update `## doctor` in `docs/skills.md` and `plugin-allow` comment in `scripts/doctor.sh`

**Files:**
- Modify: `docs/skills.md`
- Modify: `scripts/doctor.sh` (comment only, lines 543–551)

- [ ] **Step 1:** Update `docs/skills.md` `## doctor`:
  - Update the check inventory and counts to all 42 rows emitted by `scripts/doctor.sh` (23 core checks including `commit-signing` and `secret-scanning`, plus 19 conditional checks including `home-guard`, `qc-config`, `team-config`, `team-org-2fa`, `team-members`, `team-codeowners`, and `team-token-scopes`) and describe each.
  - Add the working-tree-differs (`--run-probes`) ⚠️ case to the `host-service` description paragraph.
  - Clarify the `ruleset` ⚠️ summary entry so the missing-integration-id warning is scoped to local `gate.mode` without `gate.appId` and disabled `strict_required_status_checks_policy` is scoped to non-local `gate.mode`.
  - Update the `plugin-allow` sentence to state that `plugin.sha` is required whenever `plugin.ref` is set.
- [ ] **Step 2:** Update the `plugin-allow` header comment in `scripts/doctor.sh` (lines 543–551) to state that `plugin.sha` is required when `plugin.ref` is set (removing `(when set)` and `an empty plugin.sha counts as unset`).
- [ ] **Step 3: Proof of done.** Run `bash tests/run.sh skills-doc readme review-docs` and `bash tools/shellcheck.sh scripts/doctor.sh` → exit 0.

### Task 3: Add changelog fragment and verify

**Files:**
- Create: `changelog.d/740.md`

- [ ] **Step 1:** Add `changelog.d/740.md` summarizing the `/codeo:doctor` documentation and comment updates `(#740)`.
- [ ] **Step 2: Proof of done.** Verify `git diff scripts/doctor.sh` touches comments only, `bash tools/shellcheck.sh` exits 0, and `bash tests/run.sh readme skills-doc review-docs` exits 0.
