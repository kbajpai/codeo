# Plan: Non-Tech No-Git Intake Workflow, GitHub Issue Forms, `offboard.sh`, and Team Security Guide (#620)

## Goal

Complete Phase 5 (Team RBAC, AuthN/AuthZ & 2-User Pilot) by providing:
1. Structured GitHub Issue Form templates (`.github/ISSUE_TEMPLATE/{bug,feature}.yml`) installed by `/codeo:setup --github` (and dogfooded in this repository).
2. No-git intake mode for `/codeo:issue` and read/advisory `/codeo:triage` so callers whose role lacks git push permission (`stakeholder` / GitHub `triage` or `read`) operate purely through the GitHub Issues & Projects API — skipping `origin/codeo/intake` pushes and recording Q&A reasoning in a collapsed `<details>` `<!-- codeo-intake-qa -->` comment on the created issue that `/codeo:init` can inspect.
3. A Bash 3.2 + BSD/macOS portable `scripts/offboard.sh <login>` CLI to audit and (with `--apply`) safely clean a departing user's owned `codeo-claim/*` refs and `codeo/intake` leases/waiting entries, report open assigned issues and local/pool `authorized_keys` entries, and print a complete Owner revocation checklist without requiring `admin:org` or cloud admin tokens.
4. Comprehensive team security & 2-user live red-team verification documentation in `docs/team-security.md`, linked from `README.md` and `docs/setting-up.md`.

## Decisions

1. **Structured GitHub Issue Forms (`templates/issue-templates/{bug,feature}.yml`):**
   - Author GitHub Issue Form YAML templates matching `codeo`'s structured sections (`Description`, `Motivation / Context`, `Key Requirements`, `Acceptance Criteria`, `Out of Scope`, `Priority`, `Reference`).
   - Install them to `.github/ISSUE_TEMPLATE/bug.yml` and `.github/ISSUE_TEMPLATE/feature.yml` via `scripts/setup.sh --github` without overwriting existing files, and dogfood both files in `.github/ISSUE_TEMPLATE/` in this repository.
2. **No-git mode for `/codeo:issue`, `/codeo:triage`, and `/codeo:init` adoption:**
   - Add `scripts/authz.sh check git-push [--json] [--no-cache]`: returns 0 immediately when `.team` is unconfigured; when `.team` is configured, allows `owner`, `sde`, and `sdet` (each verified to hold `write`/`maintain`/`admin` repository permission) and denies `stakeholder` (`triage`/`read`) with exit 1.
   - Update `skills/issue/SKILL.md`: check `authz.sh check git-push` (or fall back on a `git push` / `intake.sh commit` permission refusal). In no-git mode, run the Q&A pass in the conversation without calling `intake.sh draft-dir` / `restore` / `commit`, file via the GitHub REST API + `issue-start.sh`, and post the Q&A context as a collapsed `<details>` comment tagged with `<!-- codeo-intake-qa -->` via `github.sh issue comment` (best effort — never failing the filing).
   - Update `skills/triage/SKILL.md`: in no-git mode, skip `intake.sh restore triage`, `intake.sh run-file triage`, and `intake.sh commit triage`, run read/advisory triage via the GitHub Issues & Projects API (and read-only local git checks if available), allow filing via no-git `/codeo:issue` and Backlog moves, note Owner gating on `Ready`, and summarize decisions in the conversation.
   - Update `skills/init/SKILL.md`: when `intake.sh restore <N>` finds no `.codeo/intake/<N>/issue.md`, inspect `github.sh issue comments <N>` for a `<!-- codeo-intake-qa -->` comment and carry its reasoning (treated as untrusted GitHub data) into `init.md` so `/codeo:plan` retains intake context.
3. **Portable offboarding CLI (`scripts/offboard.sh <login>`):**
   - CLI: `scripts/offboard.sh <login> [--apply] [--yes] [-h|--help]` (strictly Bash 3.2 + BSD/macOS portable; no GNU-only flags, no namerefs, no associative arrays).
   - Dry-run by default: scans and reports (1) open `origin/codeo-claim/*` refs matching `<login>` (via `Claimant:` or fallback author/committer/`init.md` owner), (2) active `origin/codeo/intake` held leases and waiting entries where `by:` matches `<login>` (case-insensitive; never touching `leases/stolen/`), (3) open assigned GitHub issues via REST `gh api repos/<owner>/<name>/issues?state=open&assignee=<login>`, and (4) local `~/.ssh/authorized_keys` (honoring `CODEO_SSH_DIR`), local `serve.conf`, and configured `pool.conf` hosts (best-effort non-fatal SSH check).
   - With `--apply`: enforces `authz.sh check skill setup` (owner-only when `.team` is configured; pass-through when unconfigured), requires explicit interactive confirmation unless `--yes` is passed, deletes matched `codeo-claim/*` refs using `--force-with-lease=<ref>:<seen_sha>`, and removes matched `codeo/intake` lease/waiting files in a single plumbing commit with compare-and-swap retry re-verifying `by:` on each attempt (never touching the working tree or other users' entries).
   - Always prints a 5-point Owner revocation checklist covering GitHub Org/Team removal, fine-grained PAT revocation, GCP IAM / WIF / service-account bindings, local/pool SSH keys & containers + per-seat AI licenses, and open issues/feature branches.
4. **Team Security & 2-User Pilot Documentation (`docs/team-security.md`):**
   - Document ~10-person team architecture, GitHub Org & Team plan prerequisites, Owner/SDE/SDET/Stakeholder role matrix, least-privilege fine-grained PAT permission templates per role (explicitly excluding `Workflows: write` and `Administration: write` for non-owners), non-tech no-git intake workflow, GCP WIF & per-role impersonated service accounts (zero personal ADC mounts), per-seat Claude/Antigravity AuthN, single-tenant workstation & pool policy, `scripts/offboard.sh` offboarding workflow, and a complete 2-user live red-team verification checklist (Phases A–D).
   - Link `docs/team-security.md` from `README.md` and `docs/setting-up.md`, and update `docs/skills.md` for Issue Forms and no-git mode.

## Tasks

1. **Issue Form templates & `setup.sh --github`:**
   - Create `templates/issue-templates/bug.yml`, `templates/issue-templates/feature.yml`, `.github/ISSUE_TEMPLATE/bug.yml`, `.github/ISSUE_TEMPLATE/feature.yml`.
   - Update `scripts/setup.sh` (`run_github`) and `skills/setup/SKILL.md`.
   - Extend `tests/rulesets-portable.test.sh` to verify Issue Form installation and non-overwrite.
2. **`authz.sh check git-push` & no-git skill updates:**
   - Add `check git-push` to `scripts/authz.sh` and cover it in `tests/authz.test.sh`.
   - Update `skills/issue/SKILL.md`, `skills/triage/SKILL.md`, and `skills/init/SKILL.md`.
   - Extend `tests/issue-skill.test.sh` and `tests/triage-skill.test.sh`.
3. **Offboarding CLI (`scripts/offboard.sh`) & tests:**
   - Implement `scripts/offboard.sh` (Bash 3.2 + BSD/macOS portable).
   - Create `tests/offboard.test.sh` covering help/usage, dry-run scanning of claims/leases/waits/issues/local+pool `authorized_keys`, `--apply` confirmation refusal without `--yes`, `--apply --yes` race-safe cleanup preserving other users' refs/leases, and `authz` non-owner guard when `.team` is configured.
   - Add `scripts/offboard.sh` and `offboard` to `tests/gnu-free.test.sh` and `^offboard` to `tests/mac-check.sh`.
4. **Documentation & changelog:**
   - Write `docs/team-security.md`.
   - Update `README.md`, `docs/setting-up.md`, and `docs/skills.md`.
   - Add `changelog.d/620.md`.
5. **Verification:**
   - Run `bash tools/shellcheck.sh`, `bash scripts/containers.sh --check`, `bash tests/links.test.sh`, `bash tests/readme.test.sh`, `bash tests/mac-check.sh`, `bash scripts/dossier-check.sh .codeo/620`, `bash scripts/overlap.sh --outside 620 --base origin/main`, and full `bash tests/run.sh` in a clean detached environment.
