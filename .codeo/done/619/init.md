# Issue #619 — init

| | |
|---|---|
| Issue | [#619](https://github.com/kbajpai/codeo/issues/619) — Add GitHub-backed team RBAC (team.roles), scripts/authz.sh, doctor --team drift checks, and override audit comments |
| Step | init |
| Branch | `feat/619-add-github-backed-team-rbac` |
| Owner | `kbajpai` |
| Base | `main` at `11410a4f20bd9da87a253a8f2a654f88b65671fd` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `feat/619-add-github-backed-team-rbac` off `main` at `11410a4f20bd9da87a253a8f2a654f88b65671fd`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** Introduce GitHub-backed role-based access control (`team.roles` and `team.guards`) for multi-role teams (~10 members across Owner, SDE, SDET, and Non-Tech stakeholders), enforced via a shared `scripts/authz.sh` helper, verified against live GitHub Org/Team/CODEOWNERS settings by `/codeo:doctor --team`, and backed by tamper-evident GitHub audit comments on overrides and lease steals.
- **Acceptance Criteria:**
  - [ ] `scripts/authz.sh` accurately resolves `owner`, `sde`, `sdet`, and `stakeholder` roles from GitHub Org Team membership + repo permissions and fails closed on unauthorized actions.
  - [ ] `board.sh set <N> ready` refuses non-`readyApprovers` when `team` is configured; `intake.sh lease take/steal` enforces `team.guards.envLeases`; and `/codeo:release` enforces `releaseApprovers` + optional `qaSignoffRoles`.
  - [ ] `doctor.sh --team` detects permission drift between GitHub Org Teams/`CODEOWNERS` and `.codeo/config.json` and reports clear remediation steps.
  - [ ] `--override` and `lease steal` operations post a structured audit comment on the corresponding GitHub issue.
  - [ ] Repos without a `team` config block retain full backward compatibility.
  - [ ] `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.
- **Out of Scope:** - Non-tech no-git `/codeo:issue` mode, Issue Forms, and `offboard.sh` (tracked in S12). - Custom external IdP/OIDC servers outside GitHub Organizations (GitHub Org + Teams is the identity source of truth).
- **Unresolved Questions:** None.
- **Branch:** `feat/619-add-github-backed-team-rbac` off `origin/main` (`11410a4f20bd9da87a253a8f2a654f88b65671fd`).
- **Adopted Intake Dossier:** `.codeo/619/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch feat/619-add-github-backed-team-rbac off main at 11410a4f20bd9da87a253a8f2a654f88b65671fd · cost: unavailable · time: unavailable
