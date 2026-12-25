# Issue — issue

## Status

Drafted for Review Gate (Phase 5 — Team RBAC, AuthN/AuthZ & 2-User Pilot, plan item `S11`). Approved in principle via `multi-dev-security-implementation-plan.md`; awaiting explicit per-issue Review Gate approval before GitHub creation.

- **Title:** Add GitHub-backed team RBAC (team.roles), scripts/authz.sh, doctor --team drift checks, and override audit comments
- **Issue Type:** none (user-owned repository)
- **Labels:** `enhancement`
- **Priority:** `priority: high` — Core multi-role AuthN/AuthZ capability required for a ~10-person cross-functional team (Owner, SDE, SDET, Non-Tech) to enforce skill, board, lease, and release boundaries.

## Draft Body

### Description

Introduce GitHub-backed role-based access control (`team.roles` and `team.guards`) for multi-role teams (~10 members across Owner, SDE, SDET, and Non-Tech stakeholders), enforced via a shared `scripts/authz.sh` helper, verified against live GitHub Org/Team/CODEOWNERS settings by `/codeo:doctor --team`, and backed by tamper-evident GitHub audit comments on overrides and lease steals.

### Motivation / Context

When a cross-functional team (1 Owner, SDEs, SDETs, and Non-Tech PM/Design/Ops staff) uses `codeo` on external projects, all collaborators cannot share one flat trust level:
- Non-tech staff (`stakeholder` / GitHub `Triage`) should file issues and review/comment without being able to run `/codeo:init`/`implement` or move issues to `Ready`.
- SDEs (`sde` / GitHub `Write`) should implement and peer-review app code without bypassing Owner `CODEOWNERS` on `.github/`/`.codeo/`/`.devcontainer/`, bypassing SDET `CODEOWNERS` on `tests/e2e/`/`qa/`, taking `qa`-restricted leases, or publishing releases.
- SDETs (`sdet` / GitHub `Write`) should own E2E/QA test paths, lease `qa`/`staging`, and optionally provide a required QA sign-off before `/codeo:release` publishes.
- Local `--override` and `lease steal` records currently live only in mutable dossiers/branches with no immutable server-side audit trail.

### Key Requirements

1. **Declarative `team` schema in `.codeo/config.json` (read strictly from `origin/<baseBranch>`):**
   - Add config keys (`team.org`, `team.roles.{owner,sde,sdet,stakeholder}.team`, `team.guards.{readyApprovers[],releaseApprovers[],qaSignoffRoles[],envLeases.*}`) in `lib/config-keys.tsv` and `lib/env.sh`.
   - When `team` is absent, existing single-developer / unconfigured repos continue working with zero breaking changes.
2. **GitHub-verified `scripts/authz.sh` helper wired into skills & scripts:**
   - Resolve the caller's verified GitHub login (`gh api user`) and real GitHub Org Team membership + repository permission (`admin`, `maintain`, `write`, `triage`, `read`), failing closed when an action requires a role the caller does not hold.
   - Enforce:
     - Skill eligibility (`stakeholder` blocked from `/codeo:init`, `plan`, `implement`, `qc`, `close`; only `releaseApprovers` can run `/codeo:release` / `codeo release`).
     - `Backlog → Ready` board transitions in `scripts/board.sh set` gated by `team.guards.readyApprovers` (default `["owner"]`).
     - Role-scoped shared-environment leases (`team.guards.envLeases`) in `scripts/intake.sh lease take/steal`.
     - Optional SDET QA sign-off check (`team.guards.qaSignoffRoles`) before `/codeo:release` (`#608`) publishes.
3. **GitHub server-side drift verification (`doctor.sh --team`):**
   - Verify GitHub Org 2FA (when accessible), confirm team memberships and repo permission tiers match `team.roles` (flagging drift such as a `stakeholder` with `write` or an `sde` with `admin`), verify `CODEOWNERS` maps protected/config paths to `@org/owners` and QA/test paths to `@org/sdet`, and warn if a non-owner token carries overly broad scopes (e.g., `workflows` or `admin`).
4. **Tamper-evident GitHub audit comments on privileged exceptions:**
   - Automatically post a timestamped audit comment to the GitHub issue/PR whenever `lock.sh --override`, `codeo rm --override`, or `intake.sh lease steal` succeeds, attributing the exception server-side to the authenticated GitHub actor.

### Acceptance Criteria

- [ ] `scripts/authz.sh` accurately resolves `owner`, `sde`, `sdet`, and `stakeholder` roles from GitHub Org Team membership + repo permissions and fails closed on unauthorized actions.
- [ ] `board.sh set <N> ready` refuses non-`readyApprovers` when `team` is configured; `intake.sh lease take/steal` enforces `team.guards.envLeases`; and `/codeo:release` enforces `releaseApprovers` + optional `qaSignoffRoles`.
- [ ] `doctor.sh --team` detects permission drift between GitHub Org Teams/`CODEOWNERS` and `.codeo/config.json` and reports clear remediation steps.
- [ ] `--override` and `lease steal` operations post a structured audit comment on the corresponding GitHub issue.
- [ ] Repos without a `team` config block retain full backward compatibility.
- [ ] `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Non-tech no-git `/codeo:issue` mode, Issue Forms, and `offboard.sh` (tracked in S12).
- Custom external IdP/OIDC servers outside GitHub Organizations (GitHub Org + Teams is the identity source of truth).

### Open Questions

For `/codeo:plan`:
- For small non-Org personal repos that still want lightweight role checks during early evaluation, should `team.roles.<role>.users[]` be supported as an explicit fallback (with a `doctor.sh` warning that server-side `Triage`/team `CODEOWNERS` requires a GitHub Org)?
- How should `scripts/authz.sh` handle GitHub API rate limits / short-lived caching inside a single skill run without becoming stale across role changes?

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

- `lib/identity.sh`, `lib/config-keys.tsv`, `lib/env.sh`
- `scripts/board.sh`, `scripts/intake.sh`, `scripts/lock.sh`, `scripts/doctor.sh`, `scripts/github.sh`
- `skills/{init,plan,implement,qc,close,triage,issue}/SKILL.md`
- Depends on: S5, S7, `#608` (`/codeo:release`)
