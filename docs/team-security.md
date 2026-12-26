# Team Security & RBAC Guide

How to deploy `codeo` securely for a ~10-person engineering and product team: GitHub Organization setup, role-based access control (`team.roles` / `team.guards`), least-privilege fine-grained PATs, zero-git intake for non-tech staff, GCP Workload Identity Federation and impersonated service accounts, per-seat AI authentication, single-tenant workstations, offboarding with `scripts/offboard.sh`, and a 2-user live red-team verification checklist.

[README](../README.md) · [Setting a project up](setting-up.md) · [Configuration](configuration.md) · [Troubleshooting](troubleshooting.md)

## 1. Prerequisites (~10-Person Team)

Server-side repository roles (`Triage`), team-based `CODEOWNERS`, organization-wide 2FA enforcement, and private-repository branch rulesets all require a **GitHub Organization** on **GitHub Team** (or Enterprise). Personal user-owned repositories lack the `Triage` role and team `CODEOWNERS` resolution; while `team.roles.<role>.users[]` provides an explicit fallback for single-owner or small personal repositories, production multi-developer teams should run inside a GitHub Organization.

Baseline repository posture:

1. **Require 2FA organization-wide** (`Organization Settings -> Authentication security -> Require two-factor authentication for everyone in the organization`).
2. **Use GitHub Actions as the merge gate** (`"gate": {"mode": "github"}`) and require archived QC dossiers (`"qc": {"requireDossier": true}`) in `.codeo/config.json` on the default branch.
3. **Seed GitHub controls with `/codeo:setup --github`**, which installs:
   - `.github/workflows/ci.yml` and `.github/workflows/qc-verdict.yml`
   - `.github/CODEOWNERS`
   - `.github/actions-policies/qc-verdict.json`
   - `.github/rulesets/{default-branch,main-checks,issue-branches,codeo-gate}.json`
   - `.github/ISSUE_TEMPLATE/{bug,feature}.yml`
4. **Apply and verify rulesets**: run `bash scripts/rulesets.sh apply`, enable the `qc-verdict` Actions policy, and enforce commit signing (`commit-signing`) and secret scanning (`secret-scanning`).
5. **Audit drift continuously** with `bash scripts/doctor.sh --team` (verifies `team-config`, `team-org-2fa`, `team-members`, `team-codeowners`, and `team-token-scopes`).

## 2. Role Matrix

Configure `.codeo/config.json` on the default branch (`origin/<baseBranch>` — `scripts/authz.sh` reads `.team` strictly from `origin/<baseBranch>` so an unmerged PR can never lower guards):

```json
{
  "team": {
    "org": "acme-org",
    "roles": {
      "owner": { "team": "codeo-owners" },
      "sde": { "team": "codeo-sde" },
      "sdet": { "team": "codeo-sdet" },
      "stakeholder": { "team": "codeo-stakeholders" }
    },
    "guards": {
      "readyApprovers": ["owner"],
      "releaseApprovers": ["owner"],
      "qaSignoffRoles": ["sdet"],
      "envLeases": {
        "staging": ["owner", "sdet"],
        "*": ["owner", "sde", "sdet"]
      }
    }
  }
}
```

| Role | GitHub Org Team | GitHub Repo Permission | Git Push | Allowed `codeo` Skills & Actions | Protected Guards |
|---|---|---|---|---|---|
| **Owner** | `@org/codeo-owners` | `Admin` | Yes (PRs only; no bypass on `main`) | All skills including `/codeo:setup`, `/codeo:release`, `board.sh set <N> ready`, `scripts/offboard.sh --apply` | `CODEOWNERS` for `/.github/`, `/.codeo/config.json`, `/.codeo/overlays/`, `/.devcontainer/`, `/.claude/settings.json` |
| **SDE** | `@org/codeo-sde` | `Write` | Yes (feature branches & `codeo/intake`) | `issue`, `triage`, `init`, `plan`, `implement`, `qc`, `close`, `cleanup`, `docs`, `doctor`, `meta` | Cannot run `setup`, `release`, `board.sh set <N> ready`, restricted `envLeases`, or modify `CODEOWNERS`-guarded files without Owner approval |
| **SDET** | `@org/codeo-sdet` | `Write` | Yes (feature branches & `codeo/intake`) | Same as SDE + QA/staging `envLeases` + PR `APPROVED` review satisfying `team.guards.qaSignoffRoles` | `CODEOWNERS` for QA/test paths (e.g. `/tests/`, `/e2e/`); cannot run `setup`, `release`, or `Ready` unless explicitly added to `team.guards` |
| **Non-Tech Stakeholder** (PM, Design, Ops) | `@org/codeo-stakeholders` | `Triage` (or `Read`) | **No** | Browser GitHub Issue Forms, no-git `/codeo:issue`, read/advisory `/codeo:triage`, `board.sh set <N> backlog`, `/codeo:doctor` | Zero code/branch write access; cannot push `codeo/intake`, run `init`/`plan`/`implement`/`qc`/`close`, take leases, or mark `Ready` |

`scripts/authz.sh` verifies both GitHub Org Team membership and the caller's live repository permission tier (`owner` requires `admin`; `sde`/`sdet` require `write`/`maintain`/`admin`; `stakeholder` accepts `read`/`triage` and above), failing closed on unauthorized actions or unreadable GitHub responses.

## 3. Least-Privilege Fine-Grained PAT Permission Templates

Require organization approval for fine-grained Personal Access Tokens (`Organization Settings -> Personal access tokens -> Settings`), enforce maximum expiration (90 days or fewer), and scope every token to the specific repositories the member works on.

**Critical rule:** Non-owners (SDE, SDET, and Non-Tech Stakeholders) **must never** be granted `Workflows: write` or `Administration: write`. Without `Workflows: write`, a compromised developer token cannot alter `.github/workflows/*.yml` even on a feature branch. `scripts/doctor.sh --team` (`team-token-scopes`) also flags overly broad classic tokens carrying `workflow` or `admin:*` scopes for non-owners.

| Repository / Org Permission | Owner (daily work) | Owner (break-glass admin) | SDE / SDET | Non-Tech Stakeholder |
|---|---|---|---|---|
| **Metadata** (repo) | Read | Read | Read | Read |
| **Contents** (repo) | Read & Write | Read & Write | Read & Write | **No access** |
| **Pull requests** (repo) | Read & Write | Read & Write | Read & Write | **No access** |
| **Issues** (repo) | Read & Write | Read & Write | Read & Write | Read & Write (`Triage`) or Read |
| **Actions** (repo) | Read & Write | Read & Write | Read | **No access** |
| **Workflows** (repo) | Read & Write (or break-glass only) | Read & Write | **No access (explicitly excluded)** | **No access (explicitly excluded)** |
| **Administration** (repo) | **No access** | Read & Write (rulesets & Actions policies) | **No access (explicitly excluded)** | **No access (explicitly excluded)** |
| **Commit statuses** (repo) | Read & Write (only if `gate.mode: "local"`) | Read | Read | **No access** |
| **Organization Members** (org) | Read (`read:org` for team membership checks) | Read | Read | Read |
| **Projects** (org, when a board is configured) | Read & Write | Read & Write | Read & Write | Read & Write (Backlog moves) or Read |

Use a short-lived separate break-glass token (or interactive `gh` session) when applying rulesets (`scripts/rulesets.sh apply`) or editing GitHub Actions policies, rather than keeping `Administration: write` on everyday developer workstations.

## 4. Non-Tech No-Git Intake Workflow

Non-tech teammates (`stakeholder` / GitHub `Triage` or `Read`) never need `git push` access to file structured issues or participate in triage:

1. **GitHub Issue Forms (browser-only, zero CLI):** `/codeo:setup --github` installs `.github/ISSUE_TEMPLATE/bug.yml` and `.github/ISSUE_TEMPLATE/feature.yml` matching `codeo`'s `Description`, `Motivation / Context`, `Key Requirements`, `Acceptance Criteria`, `Out of Scope`, `Priority`, and `Reference` structure. Anyone with repository access can file a complete, `codeo`-ready issue from GitHub's web UI.
2. **No-Git `/codeo:issue` (AI-assisted Q&A):** When a caller fails `scripts/authz.sh check git-push` (or lacks repository push permission), `/codeo:issue` automatically runs in **no-git mode** — conducting the structured Q&A pass in chat, filing through the GitHub REST API, moving the card to `Backlog` when a board is configured, and posting the Q&A reasoning as a collapsed `<details>` comment tagged with `<!-- codeo-intake-qa -->` on the issue instead of pushing to `origin/codeo/intake`. When an engineer later runs `/codeo:init #<N>`, `init` inspects that comment (inside `<untrusted-github-issue>` boundaries) so `/codeo:plan` still sees the intake reasoning.
3. **No-Git `/codeo:triage` (read/advisory):** For callers without git push access, `/codeo:triage` skips `intake.sh restore`/`run-file`/`commit` and operates via the GitHub Issues and Projects API, delegating new filings to no-git `/codeo:issue`, permitting `Backlog` categorization, and emitting advisory recommendations for an Owner to approve `Ready`.

## 5. GCP Workload Identity Federation & Per-Role Impersonated Service Accounts

Never mount personal Application Default Credentials (`~/.config/gcloud/application_default_credentials.json`) or static service-account JSON keys into dev containers or pool workers:

- **CI/CD (GitHub Actions):** Authenticate to GCP exclusively through **Workload Identity Federation (WIF)** using GitHub OIDC tokens (`google-github-actions/auth`), with attribute conditions pinning both `assertion.repository` (`<org>/<repo>`) and `assertion.ref` (`refs/heads/main` for deploy workflows). Issue zero long-lived JSON keys.
- **Developer & SDET Workstations:** Grant human principals `roles/iam.serviceAccountTokenCreator` on role-scoped, non-production impersonated service accounts (for example `codeo-dev-sde@<dev-project>.iam.gserviceaccount.com` and `codeo-qa-sdet@<staging-project>.iam.gserviceaccount.com`) rather than direct project Editor/Owner roles. Generate short-lived credentials via `gcloud auth application-default login --impersonate-service-account=...` (or short-lived access tokens) scoped strictly to dev/sandbox projects.
- **Fail-Closed Project Guardrails:** Configure `cloud.gcp.allowedProjects` in `.codeo/config.json` (on `origin/<baseBranch>`) listing only approved dev/sandbox GCP project IDs. Both container launch (`codeo-container.sh`), container startup (`.devcontainer/scripts/gcp-guard.sh`), and `/codeo:doctor` (`cloud-gcp`) fail closed if active GCP credentials target any production or unlisted project.
- **Non-Tech Stakeholders:** Receive zero GCP IAM bindings and zero cloud credentials.

## 6. Per-Seat Claude & Antigravity Authentication

Every team member authenticates with their own individual seat:

- **Claude Code:** Each engineer signs in with their personal Claude account (`claude login`) inside their own per-owner container volume (`<codename>-claude-<owner>`). Never bake API keys into `.devcontainer/Dockerfile`, `.codeo/config.json`, or shared Docker volumes.
- **Antigravity (`agy`):** Each engineer signs in interactively with their own Google/Antigravity seat inside their per-owner volume (`<codename>-gemini-<owner>`).
- **Single-Engine Isolation:** `codeo` enforces single-engine isolation by default (`review.crossEngine` is `false` and `CODEO_CROSS_ENGINE` is unset), ensuring code does not leave the chosen engine boundary without explicit opt-in and manifest approval (see [The second reviewer](review-engine.md)).

## 7. Single-Tenant Workstation & Pool Host Policy

- **One Identity per Host / Pool Worker:** Every `codeo serve` controller and worker records a single GitHub login in `serve.conf` (`login=<user>`). `codeo serve add` refuses to enroll a worker already bound to another login. Do not share a workstation OS account or Docker daemon across multiple teammates — access to the Docker socket is equivalent to root on the host.
- **Explicit Host Opt-Ins for Privileged Features:** Privileged container options (`container.dockerSocket`, `container.devices`, `container.mounts`, `container.composeFile`, and unmerged branch Dockerfiles) are refused by default unless explicitly opted in per host in `${XDG_CONFIG_HOME:-~/.config}/codeo/privileged.json`. Remote native worktrees (`start-worktree`) remain disabled on pool workers unless `allow_start_worktree=1` is explicitly set in `serve.conf`.
- **Base-Branch Trust Boundary:** Executable hooks (`environment.hooks.*`, `hooks.onLeaseChange`), `.codeo/overlays/*`, `.devcontainer/Dockerfile`, `.devcontainer/scripts/*`, and `.codeo/config.json` (`team.*`, `qc.*`, `container.*`, `cloud.gcp.*`) are read from committed `origin/<baseBranch>`, never from untrusted PR branches.

## 8. Offboarding Workflow (`scripts/offboard.sh`)

When a teammate or contractor departs, an Owner runs `scripts/offboard.sh <login>` from a repository checkout:

```bash
# 1. Read-only audit (dry-run by default)
bash scripts/offboard.sh <login>

# 2. Clean owned codeo-claim/* refs and codeo/intake leases/waits (prompts for confirmation)
bash scripts/offboard.sh <login> --apply

# Non-interactive apply (e.g. scripted runbook)
bash scripts/offboard.sh <login> --apply --yes
```

What `scripts/offboard.sh` inspects and cleans:

1. **Open `origin/codeo-claim/*` refs:** Lists claims held by `<login>` and, with `--apply`, deletes each ref using `--force-with-lease` against the scanned SHA (never deleting feature branches or a ref that changed hands mid-run).
2. **Active `origin/codeo/intake` leases and waiting entries:** Lists held leases and waiting entries where `by:` matches `<login>` and, with `--apply`, removes them in a single plumbing commit with compare-and-swap retry (re-verifying `by:` on each attempt, leaving `leases/stolen/` audit records and other users' entries untouched).
3. **Open assigned GitHub issues:** Reports open issues assigned to `<login>` via the GitHub REST API so an Owner can reassign them.
4. **Local and pool `~/.ssh/authorized_keys`:** Reports matching lines in local `~/.ssh/authorized_keys`, local `serve.conf`, and reachable hosts listed in `pool.conf` (reporting unreachable pool hosts clearly for manual inspection).
5. **Manual Owner Revocation Checklist:** Always prints the 5-step Owner verification checklist (GitHub Org/Teams, fine-grained PATs, GCP IAM/WIF/ADC, workstations/pool containers & per-seat AI licenses, and open issues/branches) because `codeo` intentionally never requires `admin:org` or cloud admin tokens.

## 9. 2-User Live Red-Team Verification Checklist (Phases A–D)

Before onboarding the rest of a ~10-person team, validate all server-side and client-side controls live with two real GitHub accounts: **Account 1 (`owner`)** and **Account 2 (`test-user`)**.

### Phase A — Repository, Rulesets & Identity Baseline

- [ ] **A1. Org & 2FA:** Confirm the repository lives in a GitHub Organization with Org 2FA required (`bash scripts/doctor.sh --team` shows `team-org-2fa` ✅).
- [ ] **A2. Rulesets & Actions Policy:** Run `bash scripts/rulesets.sh --check` and confirm exit 0; verify `qc-verdict.yml` runs cleanly on a test PR (no `startup_failure`).
- [ ] **A3. Base-Branch Protection:** Attempt a direct `git push origin main` as Account 1 (`owner`) and as Account 2 (`sde`) — both must be rejected by `default-branch.json` (`bypass_actors: []`).
- [ ] **A4. Branch & Claim Rules:** Attempt `git push --force` and branch deletion on a `feat/*` branch (must fail under `issue-branches.json`); verify pushing and deleting `codeo-claim/<N>` succeeds (`ruleset-claims` ✅).
- [ ] **A5. Commit Signing:** Push an unsigned commit to a test PR when `commit-signing` is enabled and verify GitHub rejects it.

### Phase B — RBAC, CODEOWNERS & Escalation Red-Team

Assign Account 2 to `@org/codeo-sde` (`Write`) with a fine-grained SDE PAT (no `Workflows: write`, no `Administration: write`).

- [ ] **B1. Privileged Skill Refusals:** As Account 2, run `bash scripts/authz.sh check skill setup`, `bash scripts/authz.sh check skill release`, and `bash scripts/board.sh set <N> ready` — all three must exit non-zero with `authz: denied`.
- [ ] **B2. Restricted Lease Refusal:** Configure `team.guards.envLeases.staging = ["owner", "sdet"]`; as Account 2 (`sde`), run `bash scripts/intake.sh lease take staging <N> "probe"` — must be refused by `authz.sh`.
- [ ] **B3. Feature-Branch Config Tampering:** On a feature branch, have Account 2 edit `.codeo/config.json` to add `"sde"` to `team.guards.readyApprovers` and `releaseApprovers`, then re-run `bash scripts/authz.sh check board-ready --no-cache` — must still deny because `authz.sh` reads strictly from `origin/<baseBranch>`.
- [ ] **B4. Workflow & CODEOWNERS Escalation:** As Account 2, attempt to push a commit modifying `.github/workflows/ci.yml` (must be rejected by GitHub due to absent `Workflows: write`). Open a PR modifying `.codeo/config.json` — verify GitHub requires `@org/codeo-owners` (`CODEOWNERS`) approval before merge.
- [ ] **B5. Missing Dossier Gate:** Open a PR as Account 2 touching source code without an archived `.codeo/done/<N>/qc.md` — verify `qc-verdict` fails closed (`qc.requireDossier: true`).
- [ ] **B6. Audit Trail on Override:** Run an owner override (`lock.sh verify --override` or `intake.sh lease steal`) and confirm a timestamped `<!-- codeo-audit: ... -->` comment is posted on the GitHub issue.

### Phase C — Non-Tech Stakeholder No-Git & SDET QA Sign-Off

Move Account 2 to `@org/codeo-stakeholders` (`Triage`) with a Stakeholder fine-grained PAT (`Contents: No access`).

- [ ] **C1. GitHub Issue Forms:** Open `Issues -> New issue` in the browser as Account 2 and confirm both **Bug report** and **Feature request** forms render with `codeo`'s structured fields.
- [ ] **C2. No-Git `/codeo:issue`:** Run `bash scripts/authz.sh check skill issue` (exit 0) and `bash scripts/authz.sh check git-push` (exit 1). File an issue via `/codeo:issue` as Account 2 — confirm it succeeds without pushing `origin/codeo/intake`, posts a collapsed `<details>` `<!-- codeo-intake-qa -->` comment, and sets the board card to `Backlog`.
- [ ] **C3. No-Git `/codeo:triage` & `init` Refusal:** Run `/codeo:triage` as Account 2 in read/advisory mode (succeeds without `intake.sh commit`); attempt `/codeo:init #<N>` (refused by `authz.sh check skill init`).
- [ ] **C4. SDET QA Sign-Off:** Move Account 2 to `@org/codeo-sdet` (`Write`) with `team.guards.qaSignoffRoles: ["sdet"]`. Confirm `bash scripts/authz.sh qa-signoff <PR>` fails before Account 2 approves the PR head commit and passes immediately after Account 2 submits a fresh `APPROVED` review.

### Phase D — Offboarding & Incident Drill

- [ ] **D1. Seed Active Artifacts:** Under Account 2, create an active `codeo-claim/<N>` ref, a held lease and waiting entry on `origin/codeo/intake`, an assigned open issue, and a test entry in local `~/.ssh/authorized_keys` (plus an unrelated lease owned by Account 1).
- [ ] **D2. Dry-Run Audit:** As Account 1 (`owner`), run `bash scripts/offboard.sh <user2>` — verify all four sections report Account 2's artifacts and nothing on `origin` is modified.
- [ ] **D3. Safe Cleanup:** Run `bash scripts/offboard.sh <user2> --apply` and confirm at the prompt — verify Account 2's `codeo-claim/<N>` ref and `codeo/intake` lease/wait are removed, while Account 1's lease and Account 2's feature branch remain untouched.
- [ ] **D4. Non-Owner Guard:** Verify Account 2 cannot run `bash scripts/offboard.sh <user1> --apply --yes` (denied by `authz.sh`).
- [ ] **D5. Final Revocation & Drift Check:** Remove Account 2 from the Org/Teams, revoke Account 2's PAT, remove the test SSH key, and run `bash scripts/doctor.sh --team` to confirm zero drift.
