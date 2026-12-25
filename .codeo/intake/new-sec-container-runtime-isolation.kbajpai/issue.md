# Issue — issue

## Status

Drafted for Review Gate (Phase 1 — Host & Container Trust Boundary, plan item `S2`). Approved in principle via `multi-dev-security-implementation-plan.md`; awaiting explicit per-issue Review Gate approval before GitHub creation.

- **Title:** Harden container runtime: gate composeFile, isolate home/issue volumes, drop NOPASSWD sudo, and build from base branch
- **Issue Type:** none (user-owned repository)
- **Labels:** `enhancement`
- **Priority:** `priority: high` — Eliminates container-to-home-to-host lateral movement and unapproved privileged Compose/Dockerfile execution in multi-developer repos with no acceptable workaround.

## Draft Body

### Description

Close container-to-home and container-to-host privilege escalation paths so untrusted issue branches, third-party dependencies, and AI agents inside issue containers cannot pivot into the privileged home container or host OS.

### Motivation / Context

In a multi-developer workflow where engineers review or resume each other's branches and run agents inside issue containers:
- `container.composeFile` bypasses `privileged.json` opt-in completely and launches `docker compose up -d` from `serve_home` with no YAML inspection, allowing `privileged: true` or arbitrary host bind mounts.
- Issue containers and the home container (which holds the `codeo-serve` SSH private key `id_ed25519`) share read-write `codeo-gh-<slug>`, `codeo-git-<slug>`, and `codeo-gemini-<slug>` volumes, enabling issue → home → host/pool lateral movement.
- `.devcontainer/Dockerfile` grants `dev ALL=(root) NOPASSWD:ALL`, and `codeo rm` (`proof_fetch`) passes the host's `GH_TOKEN` into a running issue container via `docker exec -e GH_TOKEN`.
- `codeo-container.sh` builds `.devcontainer/Dockerfile` and runs `devcontainer-start.sh`, `plugins.sh`, `gcp-guard.sh`, and `jq` from the unmerged issue branch rather than `origin/<base>`, and `.sbx/codeo-sandbox.sh` reads `.sbx/claude-image` from the branch first.
- 3-part `container.ports` (`0.0.0.0:8080:8080`) bind all interfaces without opt-in, and `codeo-serve.sh` exposes `start-worktree` to the home container key by default.

### Key Requirements

1. **Gate and restrict `container.composeFile`:**
   - Require `privileged.json` (or `--allow-privileged`) opt-in for `container.composeFile`.
   - Reject dangerous Compose directives (`privileged: true`, `network_mode: host`, `pid: host`, `ipc: host`, `cap_add`, `devices`, and host bind mounts) unless explicitly opted in, and invoke `docker compose` with an isolated empty `--project-directory` (never `serve_home`).
2. **Isolate home vs. issue credential/config volumes:**
   - Separate the home container's `git` and `.gemini` volumes from issue containers (`codeo-home-git-<slug>`, `codeo-home-gemini-<slug>`) so an issue container cannot poison `git/config` or plugins read by the home container.
   - Scope or document VS Code `.devcontainer/devcontainer.json` volumes so users on a shared Docker daemon do not collide on unscoped `codeo-gh`/`codeo-git`/`codeo-gemini`.
   - Disable `start-worktree` in `codeo-serve.sh` unless explicitly enabled on the host (`serve.conf`).
3. **Remove `NOPASSWD:ALL` sudo and stop injecting host `GH_TOKEN` into running containers:**
   - Remove `dev ALL=(root) NOPASSWD:ALL` from `.devcontainer/Dockerfile` (perform volume `chown` strictly from the host via `docker exec -u root`).
   - Redesign `proof_fetch` so the developer's host `GH_TOKEN` is never injected into an untrusted/running issue container.
4. **Build and run container scaffolding from `origin/<base>` by default & gate non-loopback ports:**
   - Build `.devcontainer/Dockerfile` and read `devcontainer-start.sh`, `plugins.sh`, `gcp-guard.sh`, `devcontainer.json`, and `.sbx/claude-image` from committed `origin/<base>` by default, requiring explicit developer opt-in when an unmerged branch modifies container files.
   - Parse `devcontainer.json` with host `jq` (or a pinned base image), never with `jq` inside an untrusted branch-built image.
   - Require `privileged.json` opt-in for non-loopback 3-part `container.ports` specs (`0.0.0.0:...` or LAN IPs).

### Acceptance Criteria

- [ ] `container.composeFile` is refused unless opted in via `privileged.json` / `--allow-privileged`, runs with an isolated empty `--project-directory`, and rejects unapproved host bind mounts or `privileged: true`.
- [ ] Home and issue containers no longer share read-write `git` or `.gemini` volumes.
- [ ] `.devcontainer/Dockerfile` no longer grants `NOPASSWD:ALL`, and `proof_fetch` does not pass host `GH_TOKEN` into a running issue container.
- [ ] Starting an issue container or sandbox on an unmerged branch that modifies `.devcontainer/*` or `.sbx/claude-image` uses `origin/<base>` by default unless explicitly approved.
- [ ] Non-loopback `container.ports` specs require `privileged.json` opt-in, and `codeo-serve.sh` refuses `start-worktree` unless explicitly enabled in `serve.conf`.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Host-side GitHub credential proxy replacing `codeo-gh-<slug>` entirely (may be tracked as a follow-up if needed after scoping tokens in Phase 5).
- Multi-user `owner_slug`, `--override`, GCP guard, and SSH hygiene (tracked in S3).

### Open Questions

For `/codeo:plan`:
- For `proof_fetch`, should verification run via a short-lived read-only utility container (`ubuntu@sha256:...`) mounting the workspace `:ro`, or by inspecting the clone volume without credentials and running `git ls-remote` on the host?
- For VS Code `devcontainer.json` users who still need clone-volume ownership adjustment on first boot without `NOPASSWD:ALL`, should a minimal locked-down root helper or Docker volume init handle it?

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

- `.devcontainer/codeo-container.sh` (`prepare_container_config`, `apply_container_runtime`, `ensure_container`, `ensure_clone`, `valid_port_spec`, `devcontainer_metadata`)
- `.devcontainer/Dockerfile`, `.devcontainer/devcontainer.json`
- `.devcontainer/codeo` (`proof_fetch`), `.devcontainer/codeo-serve.sh` (`start-worktree`)
- `.sbx/codeo-sandbox.sh` (`read_pin`)
- Templates under `templates/containers/`
- Coordinate with: `#606` (`templates/containers.manifest`)
