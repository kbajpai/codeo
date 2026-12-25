# Issue — issue

## Status

Drafted for Review Gate (Phase 3 — Server-Side Git, CI, Rulesets & Merge Gate, plan item `S8`). Approved in principle via `multi-dev-security-implementation-plan.md`; awaiting explicit per-issue Review Gate approval before GitHub creation.

- **Title:** Harden codeo gate and gate-mac.sh isolation, PR approval checks, and GitHub App status pinning
- **Issue Type:** none (user-owned repository)
- **Labels:** `enhancement`
- **Priority:** `priority: high` — Closes unsandboxed PR code execution on privileged gatekeeper/Mac hosts and restores peer-review, labeler, and integration-ID enforcement in local gate mode.

## Draft Body

### Description

Harden `scripts/gate.sh` and `scripts/gate-mac.sh` so `gate.mode: "local"` never strips peer-review or `CODEOWNERS` protections, verifies PR approvals and labeler permissions, supports GitHub App `integration_id` pinning for `codeo/gate`, runs PR code in hardened base-branch containers instead of exposing gatekeeper host credentials, and locks shared macOS caches safely.

### Motivation / Context

In a multi-developer repository using `codeo gate`:
- `tools/rulesets.sh` zeroes `required_approving_review_count` and `require_code_owner_review` in `local` mode, `doctor.sh` skips all 6 ruleset checks in committed `local` mode, `.github/rulesets/codeo-gate.json` pins no `integration_id` (so any writer can spoof `codeo/gate=success`), and `gate.sh` checks neither `reviewDecision == "APPROVED"` nor **who applied `ready-to-merge`** (any `triage` user can trigger auto-merge).
- `gate_run_host_suite` runs untrusted PR tests directly on the gatekeeper host with access to `GH_TOKEN`, `~/.config/gh`, `~/.ssh`, Docker socket, and `$main_wt`.
- `gate_run_container_suite` builds `.devcontainer/Dockerfile` from `$trial_wt` (the unmerged PR!) and launches `docker run` without `--cap-drop=ALL`, `--security-opt=no-new-privileges`, or `--pids-limit`.
- `gate.sh` reads `gate.*` and `review.*` from the invoking working tree (`$gate_cfg_file`) instead of `$main_wt/.codeo/config.json`.
- `gate-mac.sh` lacks per-suite `flock` locking (concurrent runs corrupt shared caches) and passes the full Mac SSH environment to PR code.
- Bot PRs (`dependabot[bot]`) stall `codeo gate next` because collaborator lookup returns HTTP 404 (`EX_INFRA`).

### Key Requirements

1. **Preserve rulesets, peer reviews, labeler checks, and GitHub App pinning in `local` mode:**
   - Stop zeroing `required_approving_review_count` and `require_code_owner_review` in `local` mode, and keep `doctor.sh`'s base/branch/tag/review ruleset checks active in `local` mode.
   - Add config support (e.g., `gate.appId` / `gate.requireApproval`) to pin `codeo/gate`'s `integration_id` to a GitHub App in `codeo-gate.json` and require `reviewDecision == "APPROVED"` before `gate.sh` executes or merges a PR.
   - Verify via the GitHub issue events API that the user who applied `gate.queueLabel` has `write`/`maintain`/`admin` permission (rejecting labels applied by `triage` users).
   - Distinguish HTTP 404 in `pr_trust` collaborator lookup (`EX_USAGE`, skip PR cleanly) from 5xx/transport errors (`EX_INFRA`) so bot PRs do not head-of-line block the queue.
2. **Isolate PR execution in `gate.sh` and `gate-mac.sh`:**
   - Read `gate.*` and `review.*` strictly from `$main_wt/.codeo/config.json` (never the invoking working tree).
   - In `gate_run_container_suite`, build `.devcontainer/Dockerfile` strictly from `$main_wt` by default, harden `docker run` with `--cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512` (and `--network=none` when no Compose stack is used), isolate `$trial_wt` between suites, and prune stale `codeo-gate-*` images.
   - Sanitize the environment in `gate_run_host_suite` (`env -i` allowlist stripping `GH_TOKEN`/`GITHUB_TOKEN`/`SSH_AUTH_SOCK`/cloud creds), and warn/require explicit opt-in when `runner: "host"` is used in a multi-dev repo (`gate.mode: "github"` recommended in docs).
   - In `gate-mac.sh`, acquire a per-`$repo_slug/$sname` `flock` before touching shared `cacheDirs`, sanitize the environment passed to suite commands, and document ephemeral VM isolation for multi-dev Mac workers.

### Acceptance Criteria

- [ ] `local` mode preserves `required_approving_review_count` and `require_code_owner_review` in rulesets, and `doctor.sh` continues verifying rulesets when `gate.mode == "local"`.
- [ ] `gate.sh` verifies who applied `gate.queueLabel` (refusing `triage`-applied labels), enforces `reviewDecision == "APPROVED"` when configured, and skips non-collaborator/bot PRs without stalling the queue.
- [ ] `gate.sh` reads `gate.*`/`review.*` and builds `.devcontainer/Dockerfile` from `$main_wt`, runs container suites with dropped capabilities and `no-new-privileges`, and strips credentials from host-runner env.
- [ ] `gate-mac.sh` serializes concurrent runs per repo/suite via `flock` and sanitizes suite env.
- [ ] `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Operating a hosted SaaS merge-queue service (multi-dev teams are steered to `gate.mode: "github"` + GitHub Actions + GitHub Merge Queue).

### Open Questions

For `/codeo:plan`:
- Should `gate.requireApproval` default to `false` for solo repos (`required_approving_review_count == 0`) and `true` automatically whenever `team` or `required_approving_review_count >= 1` is configured?
- How should a PR that legitimately updates `.devcontainer/Dockerfile` be validated under `gate.sh` (e.g., only after CODEOWNERS approval, or via an explicit `--allow-pr-dockerfile` flag)?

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

- `scripts/gate.sh`, `scripts/gate-mac.sh`, `scripts/doctor.sh`, `tools/rulesets.sh`
- `.github/rulesets/codeo-gate.json`, `docs/gate.md`
- Depends on: S7
