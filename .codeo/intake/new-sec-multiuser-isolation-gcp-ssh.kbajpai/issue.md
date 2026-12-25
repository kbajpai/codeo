# Issue — issue

## Status

Drafted for Review Gate (Phase 1 — Host & Container Trust Boundary, plan item `S3`). Approved in principle via `multi-dev-security-implementation-plan.md`; awaiting explicit per-issue Review Gate approval before GitHub creation.

- **Title:** Harden multi-user host isolation: hash owner_slug, credential-safe --override, GCP guard, worktrees, and pool SSH hygiene
- **Issue Type:** none (user-owned repository)
- **Labels:** `enhancement`
- **Priority:** `priority: high` — Prevents cross-developer credential collisions/takeover, GCP guard bypasses, and SSH agent forwarding across shared/multi-dev environments.

## Draft Body

### Description

Harden multi-user isolation across containers, worktrees, sandboxes, GCP credential guards, and pool/serve SSH connections so multiple developers cannot collide on ownership slugs, take over another user's credentials via `--override`, bypass GCP project guards, or leak SSH agents/keys on shared or pool hosts.

### Motivation / Context

Audit of multi-developer host, pool, worktree, and GCP mechanics revealed several concrete gaps:
- `owner_slug()` truncates GitHub logins (up to 39 chars) to 24 chars and collapses `_`/`-`, causing collisions; `codeo-gh-*`/`codeo-git-*`/`codeo-gemini-*` volumes lack `codeo.owner` label checks; and `--override` hands over the original owner's mounted credential volumes to the caller.
- `codeo-worktree.sh` creates mirrors/worktrees with default umask (`0755`), omits `<owner-slug>` from directory names, and runs host `git fetch` with `GH_TOKEN` without `core.hooksPath=/dev/null` / `core.fsmonitor=false`.
- `.sbx/codeo-sandbox.sh` has no owner slug or `owner_gate` on sandbox names.
- GCP guard (`codeo-container.sh` + `gcp-guard.sh`) uses first-match instead of Docker's last-wins on `envFile`, misses custom service-account JSON mounts, defaults `container.mounts` to read-write, checks only leaf symlinks on `envFile`, and falls back to working-tree `baseBranch` when `origin/HEAD` is unset.
- Pool/serve SSH calls omit `ForwardAgent=no` / `ClearAllForwardings=yes`, `home-launch.sh` omits `-F /dev/null`, `upd_drift_summary` omits `--`, `serve.*`/`pool.*` files use default umask, and `codeo serve uninstall` leaves `<project>-serve-<slug>` private keys and pool worker `authorized_keys` behind.

### Key Requirements

1. **Collision-free `owner_slug`, labeled credential volumes, and credential-safe `--override`:**
   - Include a deterministic short hash of the full lowercased GitHub login in `owner_slug` (with clean migration/fallback handling) so 39-char logins cannot collide.
   - Label and verify `codeo.owner` on `codeo-gh-*`, `codeo-git-*`, and `codeo-gemini-*` volumes before mounting.
   - On `--override` (`rebuild --override`), mount the **caller's** credential volumes rather than the previous owner's, and refuse `shell --override` into a container holding another owner's credential volumes.
   - Add owner namespacing and `owner_gate` to `.sbx/codeo-sandbox.sh` and `.devcontainer/codeo-worktree.sh`.
2. **Worktree & GCP guard hardening:**
   - Create `codeo-worktree.sh` root, mirrors, and worktrees under `umask 077`, include `<owner-slug>` in worktree paths, and harden `git_run_auth` with `-c core.hooksPath=/dev/null -c core.fsmonitor=false -c http.proxy= -c http.sslVerify=true`.
   - Fix GCP guard: last-wins `envFile` parsing + leading whitespace + `CLOUDSDK_ACTIVE_CONFIG_NAME`, canonicalized parent-directory symlink check for `envFile`, service-account JSON key detection + `project_id` inspection, default `readonly: true` on GCP mounts, and `git ls-remote --symref origin HEAD` fallback in `gcp-guard.sh` instead of reading working-tree `baseBranch`.
3. **SSH, pool, and log hygiene:**
   - Pass `-o ForwardAgent=no -o ClearAllForwardings=yes` on all pool/serve SSH calls, add `-F /dev/null` in `home-launch.sh`, validate `pool.conf` fields and pass `--` in `upd_drift_summary` and `doctor.sh` SSH probes.
   - Create `serve_home` (`0700`) and all `serve.*`/`pool.*`/`docker-config/*` files under `umask 077` (`0600`), and write the serve SSH key volume using a minimal digest-pinned utility image rather than the project's `$home_image`.
   - Update `codeo serve uninstall` to wipe/remove all `<project>-serve-<slug>` volumes from `serve-projects.conf` and deauthorize the controller key on reachable pool workers (warning clearly for unreachable workers).
   - Reuse `codeo-track.sh`'s broader credential redaction rules in `codeo-container.sh`, `codeo-serve.sh`, and `codeo` build/start logs.

### Acceptance Criteria

- [ ] Two distinct GitHub logins sharing a 24-char prefix produce distinct `owner_slug` values, and credential volumes verify `codeo.owner` labels before mounting.
- [ ] `--override` never mounts another user's `gh`/`git`/`.gemini` credential volumes into a rebuilt container or allows `shell --override` into another user's credentialed container.
- [ ] `codeo-worktree.sh` creates `0700` owner-scoped worktrees with sanitized git execution, and `.sbx/codeo-sandbox.sh` enforces owner namespacing.
- [ ] GCP guard tests cover last-wins `envFile`, nested symlink `envFile`, custom service-account JSON mounts, read-only GCP mounts, and unset `origin/HEAD` without trusting working-tree `baseBranch`.
- [ ] Pool/serve SSH calls pass `ForwardAgent=no` and `ClearAllForwardings=yes`, `serve.*`/`pool.*` files are mode `0600`, and `codeo serve uninstall` cleans secondary project serve volumes and deauthorizes pool workers.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Replacing Docker daemon trust on shared multi-user Linux machines (documented as single-tenant boundary; multi-user shared hosts require per-user rootless Docker or VMs).
- Rewriting GCP auth to Workload Identity Federation (documented in S12).

### Open Questions

For `/codeo:plan`:
- How should `owner_slug` handle backward compatibility with existing `<codename>-<old-slug>-home` containers and volumes on a single-developer host (e.g., lookup existing legacy slug before creating new hashed slug, or one-time migration notice)?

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

- `.devcontainer/codeo-container.sh`, `.devcontainer/scripts/gcp-guard.sh`
- `.devcontainer/codeo-worktree.sh`, `.sbx/codeo-sandbox.sh`
- `.devcontainer/codeo-serve.sh`, `.devcontainer/codeo-pool.sh`, `.devcontainer/scripts/home-launch.sh`, `.devcontainer/codeo`
- `scripts/doctor.sh` (SSH probe `--`)
- Coordinate with: `#606`, S1, S2
