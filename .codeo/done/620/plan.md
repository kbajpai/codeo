# Issue #620 — plan

| | |
|---|---|
| Issue | [#620](https://github.com/kbajpai/codeo/issues/620) — Add non-tech no-git intake workflow, GitHub Issue Forms, offboard.sh, and team security guide |
| Branch | `docs/620-add-non-tech-no-git` |
| Updated | 2026-12-26 |

## Where this stands

Planned under autonomous execution. Plan saved at `docs/plans/620-non-tech-intake-offboard-team-security.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/620-non-tech-intake-offboard-team-security.md`.

Decisions:

- Ship structured GitHub Issue Form templates (`templates/issue-templates/{bug,feature}.yml`) matching `codeo`'s Problem / Motivation / Key Requirements / Acceptance Criteria / Out of Scope / Priority / Reference sections, installed to `.github/ISSUE_TEMPLATE/{bug,feature}.yml` by `/codeo:setup --github` without overwriting existing files (and dogfooded in `.github/ISSUE_TEMPLATE/`).
- Add `scripts/authz.sh check git-push` (returning 0 when `.team` is unconfigured, allowing `owner`/`sde`/`sdet`, and denying `stakeholder`/`triage`/`read`), and update `skills/issue/SKILL.md` and `skills/triage/SKILL.md` with no-git mode so non-push users operate purely through the GitHub Issues & Projects API without failing on `intake.sh commit`. In no-git `/codeo:issue`, append Q&A context as a collapsed `<details>` comment tagged with `<!-- codeo-intake-qa -->`, and update `skills/init/SKILL.md` to inspect that comment when `.codeo/intake/<N>/issue.md` is absent.
- Implement Bash 3.2 + BSD/macOS portable `scripts/offboard.sh <login> [--apply] [--yes] [-h|--help]` to audit open `codeo-claim/*` refs, active `codeo/intake` leases and waiting entries, open assigned GitHub issues, and local/pool `authorized_keys` entries; `--apply` safely cleans owned claim refs (via `--force-with-lease`) and `codeo/intake` leases/waits (via plumbing compare-and-swap retry re-verifying `by:`) with confirmation, prints an explicit Owner revocation checklist, and requires no `admin:org` or cloud admin tokens.
- Write `docs/team-security.md` covering the ~10-person team setup, GitHub Org & Team plan prerequisites, role matrix, least-privilege fine-grained PAT templates per role (excluding `workflows: write` for non-owners), GCP WIF / per-role impersonated service accounts (zero personal ADC mounts), per-seat Claude/Antigravity AuthN, single-tenant workstation policy, offboarding workflow, and 2-user live red-team verification checklist (Phases A–D), linked from `README.md` and `docs/setting-up.md`.

Documentation pages changed under `docs/`: `docs/team-security.md`, `docs/setting-up.md`, `docs/skills.md`.

### Footprint

```
files:      .github/ISSUE_TEMPLATE/bug.yml, .github/ISSUE_TEMPLATE/feature.yml, README.md, changelog.d/620.md, docs/plans/620-non-tech-intake-offboard-team-security.md, docs/setting-up.md, docs/skills.md, docs/team-security.md, scripts/authz.sh, scripts/offboard.sh, scripts/setup.sh, skills/init/SKILL.md, skills/issue/SKILL.md, skills/setup/SKILL.md, skills/triage/SKILL.md, templates/issue-templates/bug.yml, templates/issue-templates/feature.yml, tests/authz.test.sh, tests/gnu-free.test.sh, tests/init.test.sh, tests/issue-skill.test.sh, tests/mac-check.sh, tests/offboard.test.sh, tests/rulesets-portable.test.sh, tests/triage-skill.test.sh
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-26 — planned: docs/plans/620-non-tech-intake-offboard-team-security.md (no open questions) · cost: unavailable · time: unavailable
