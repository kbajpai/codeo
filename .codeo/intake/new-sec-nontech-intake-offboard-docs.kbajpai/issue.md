# Issue — issue

## Status

Drafted for Review Gate (Phase 5 — Team RBAC, AuthN/AuthZ & 2-User Pilot, plan item `S12`). Approved in principle via `multi-dev-security-implementation-plan.md`; awaiting explicit per-issue Review Gate approval before GitHub creation.

- **Title:** Add non-tech no-git intake workflow, GitHub Issue Forms, offboard.sh, and team security guide
- **Issue Type:** none (user-owned repository)
- **Labels:** `enhancement`, `documentation`
- **Priority:** `priority: medium` — Completes zero-git onboarding for non-tech staff and clean offboarding for departing members, building on Track 5 RBAC (S11).

## Draft Body

### Description

Provide a zero-git workflow for non-tech team members (`Triage`/`Read` roles) via structured GitHub Issue Forms and a no-git `/codeo:issue` & `/codeo:triage` mode, add `scripts/offboard.sh <login>` to cleanly audit and revoke a departing member's workflow artifacts, and document the complete ~10-person team security architecture (GitHub Org, fine-grained PATs, GCP WIF/impersonated SAs, per-seat AI AuthN, and 2-user pilot checklist).

### Motivation / Context

Today, `/codeo:issue` and `/codeo:triage` require `git push` access to `origin/codeo/intake`. That forces teams to either grant non-tech staff (PM, Design, Ops) dangerous `Write` permissions to the codebase or lock them out of `codeo`'s structured issue workflow. In addition, when a contractor or teammate leaves a ~10-person team, there is no single command to audit and clean up their open claims, leases, assigned issues, and pool SSH keys, and no consolidated team security guide for external adopters.

### Key Requirements

1. **GitHub Issue Forms & No-Git Intake Mode for Non-Tech Staff:**
   - Ship structured `.github/ISSUE_TEMPLATE/{bug,feature}.yml` templates matching `codeo`'s Problem / Requirements / Acceptance Criteria / Priority structure, installed via `/codeo:setup --github`.
   - Update `/codeo:issue` and `/codeo:triage` so callers whose role lacks git push permission (`stakeholder` / GitHub `triage`) operate purely via the GitHub Issues & Projects API — skipping `origin/codeo/intake` git pushes cleanly (recording any Q&A summary directly in the issue or a collapsible intake comment instead).
2. **Offboarding CLI (`scripts/offboard.sh <login>`):**
   - Scan and report (with `--apply` to clean up) a departing user's open `codeo-claim/*` refs, active `codeo/intake` leases and waiting entries, open assigned GitHub issues, and local/pool `authorized_keys` entries.
   - Print a clear revocation checklist covering GitHub Org removal, fine-grained PAT revocation, GCP IAM / service-account bindings, and workstation/pool containers.
3. **Team Security & 2-User Pilot Documentation (`docs/team-security.md`):**
   - Document the complete ~10-person team setup: GitHub Org & Team plan prerequisites, role matrix (Owner / SDE / SDET / Non-Tech), least-privilege fine-grained PAT permission templates per role (explicitly excluding `workflows: write` for non-owners), GCP Workload Identity Federation / per-role impersonated service accounts (zero personal ADC mounts), per-seat Claude/Antigravity AuthN, single-tenant workstation policy, and the 2-user live red-team verification checklist (Phases A–D).

### Acceptance Criteria

- [ ] `/codeo:setup --github` installs structured `.github/ISSUE_TEMPLATE/{bug,feature}.yml` forms.
- [ ] A `triage`-role user without `git push` access can file a structured issue via `/codeo:issue` (no-git mode) and run read/advisory `/codeo:triage` without failing on `intake.sh commit`.
- [ ] `scripts/offboard.sh <login>` reports open claims, active leases, assigned issues, and pool keys for `<login>`, and `--apply` safely cleans owned workflow refs/leases with confirmation.
- [ ] `docs/team-security.md` is added, linked from `README.md` / `docs/setting-up.md`, and passes `tests/links.test.sh`.
- [ ] `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Automated GitHub Org member removal or GCP IAM API revocation inside `offboard.sh` (printed as explicit Owner verification steps to avoid requiring `admin:org` / cloud admin tokens in `codeo`).

### Open Questions

For `/codeo:plan`:
- When `/codeo:issue` runs in no-git mode for a `triage` user, should Q&A context be appended as a collapsed `<details>` comment on the created issue so `/codeo:init` still sees the reasoning?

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

- `skills/issue/SKILL.md`, `skills/triage/SKILL.md`, `scripts/setup.sh`, `scripts/intake.sh`, `scripts/claim.sh`
- `docs/setting-up.md`, `README.md`
- Depends on: S7, S11
