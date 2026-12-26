# Issue #620 — implement

| | |
|---|---|
| Issue | [#620](https://github.com/kbajpai/codeo/issues/620) — Add non-tech no-git intake workflow, GitHub Issue Forms, offboard.sh, and team security guide |
| Branch | `docs/620-add-non-tech-no-git` |
| Updated | 2026-12-26 |

## Where this stands

All tasks from `docs/plans/620-non-tech-intake-offboard-team-security.md` are implemented and verified by unit and lint tests. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

### Round 1

Implemented all planned tasks for Issue #620:

1. **Structured GitHub Issue Forms & `/codeo:setup --github`:**
   - Added `templates/issue-templates/bug.yml` and `templates/issue-templates/feature.yml` matching `codeo`'s Description / Motivation / Key Requirements / Acceptance Criteria / Out of Scope / Priority / Reference structure.
   - Installed both forms in `.github/ISSUE_TEMPLATE/{bug,feature}.yml` and updated `scripts/setup.sh` (`run_github`) and `skills/setup/SKILL.md` to seed them via `/codeo:setup --github` without overwriting existing files.
   - Extended `tests/rulesets-portable.test.sh` and `tests/init.test.sh` to verify Issue Form installation (10 total `--github` seed files), required fields, and non-overwrite behavior.
2. **No-Git Mode for `/codeo:issue`, `/codeo:triage`, and `/codeo:init` Adoption:**
   - Added `scripts/authz.sh check git-push [--json] [--no-cache]` (allowing `owner`, `sde`, `sdet`, denying `stakeholder`/`triage`/`read`, and passing through when `.team` is unconfigured) and extended `tests/authz.test.sh`.
   - Updated `skills/issue/SKILL.md` so callers lacking git push access run in no-git mode, skip `intake.sh` commits, and post Q&A reasoning in a collapsed `<details>` `<!-- codeo-intake-qa -->` comment via `github.sh issue comment`.
   - Updated `skills/triage/SKILL.md` so callers lacking git push access run in no-git read/advisory mode via the GitHub Issues & Projects API without failing on `intake.sh commit`.
   - Updated `skills/init/SKILL.md` to inspect `<!-- codeo-intake-qa -->` comments (inside `<untrusted-github-issue>` boundaries) when `.codeo/intake/<N>/issue.md` is absent.
   - Extended `tests/issue-skill.test.sh` and `tests/triage-skill.test.sh`.
3. **Offboarding CLI (`scripts/offboard.sh`):**
   - Implemented Bash 3.2 + BSD/macOS portable `scripts/offboard.sh <login> [--apply] [--yes] [-h|--help]` scanning open `origin/codeo-claim/*` refs, active `origin/codeo/intake` held leases and waiting entries, open assigned GitHub issues, and local/pool `~/.ssh/authorized_keys` & `serve.conf` entries, plus printing a 5-point Owner revocation checklist without requiring `admin:org` or cloud admin tokens.
   - `--apply` enforces `authz.sh check skill setup` (owner-only when `.team` is configured), requires interactive confirmation unless `--yes` is passed, deletes owned claim refs with `--force-with-lease`, and removes owned intake leases/waits via a single plumbing commit with compare-and-swap retry re-verifying `by:` on each attempt.
   - Added `tests/offboard.test.sh` and wired `scripts/offboard.sh` / `offboard` into `tests/gnu-free.test.sh` and `tests/mac-check.sh`.
4. **Team Security & 2-User Pilot Documentation & Changelog:**
   - Authored `docs/team-security.md` covering ~10-person team GitHub Org & Team plan prerequisites, role matrix, least-privilege fine-grained PAT templates (explicitly excluding `Workflows: write` and `Administration: write` for non-owners), non-tech no-git intake, GCP WIF & per-role impersonated service accounts (zero personal ADC mounts), per-seat Claude/Antigravity AuthN, single-tenant workstation/pool policy, `scripts/offboard.sh` offboarding workflow, and the 2-user live red-team verification checklist (Phases A–D).
   - Linked `docs/team-security.md` from `README.md` and `docs/setting-up.md`, updated `docs/skills.md`, and added `changelog.d/620.md`.

Deviations from plan: None.

## Log

- 2026-12-26 — implemented all tasks of docs/plans/620-non-tech-intake-offboard-team-security.md and passed targeted suites + shellcheck · cost: unavailable · time: unavailable
