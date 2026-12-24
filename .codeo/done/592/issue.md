# Issue #592 — Phase 2: Add configurable container runtime (container.*), Compose sidecars, and GCP dev-project guardrails

URL: https://github.com/kbajpai/codeo/issues/592

### Description

Make `codeo`'s dev container runtime configurable per project in `.codeo/config.json` (`container.*`) — supporting resource limits, port publishing, optional `/dev/kvm` and Docker socket passthrough, shared dependency cache volumes, host credential/env mounts, optional Docker Compose sidecar services (such as Postgres, Redis, and GCP emulators), and a GCP dev-project allowlist safety guardrail.

### Motivation / Context

`templates/containers/.devcontainer/codeo-container.sh` currently launches a single `docker run` container with `--memory=4g`, no published ports, no device or Docker socket opt-in, no cross-issue package cache volumes, no Compose sidecars, and no cloud credential mounts. Real polyglot cloud backends (`.NET`, `Python`, GCP emulators, Testcontainers) and Android builds routinely exceed 4 GB RAM, need local DB/queue sidecars and host port access, suffer slow cold dependency downloads on every issue container, and require a dev-only project guardrail before mounting `~/.config/gcloud` into autonomous agent containers.

### Key Requirements

- Add a `container` configuration section in `.codeo/config.json` validated by `/codeo:doctor` and consumed by `codeo-container.sh`:
  - Resource limits: `memory`, `cpus`, `shmSize` (retaining sensible defaults such as `4g` when unset).
  - Networking & local dev access: `ports` publishing (with safe handling when multiple issue containers run concurrently) and `envFile` injection for gitignored local environment variables.
  - Persistent dependency caches: `cacheVolumes` (named Docker volumes mounted across an owner's issue containers for NuGet, `uv`/pip, Gradle, npm, etc.).
  - Privileged / host integrations: `dockerSocket` (for Testcontainers / Docker builds), `devices` (e.g., `/dev/kvm` for Android emulators), and `mounts` (e.g., `~/.config/gcloud`, `~/.kube`, private Artifact Registry auth configs).
  - Sidecar services: optional `composeFile` so each issue container can start and tear down isolated companion services (Postgres, Redis, Firestore/Pub/Sub emulators) on a per-issue Compose project/network, cleaned up on `codeo rm` / `codeo done`.
- Enforce a strict security boundary on privileged options:
  - Always read `container.*` from the committed base-branch `.codeo/config.json`, never from an unmerged PR or untrusted checkout.
  - Require explicit per-host opt-in (stored in `$XDG_CONFIG_HOME/codeo/` or passed via `--allow-privileged`) before enabling `dockerSocket`, `devices`, or host `mounts`; refuse clearly with remediation instructions when not opted in.
- Add a GCP dev-project allowlist guardrail (configured in `.codeo/config.json`, e.g., `cloud.gcp.allowedProjects` or equivalent) checked by container start and `/codeo:doctor`: fail closed when GCP credentials are mounted or active and the active `gcloud` / `CLOUDSDK_CORE_PROJECT` project is not in the allowlist.

### Acceptance Criteria

- [ ] `.codeo/config.json` accepts and validates `container.*` (`memory`, `cpus`, `shmSize`, `ports`, `devices`, `dockerSocket`, `mounts`, `cacheVolumes`, `envFile`, `composeFile`) and fails clearly in `/codeo:doctor` on invalid shapes or values.
- [ ] Issue containers launched by `codeo issue` honor configured resource limits, port mappings, `envFile`, and shared `cacheVolumes` (verified to persist across separate issue containers of the same project/owner).
- [ ] Privileged options (`dockerSocket`, `devices`, host `mounts`) are read only from committed base-branch config and are refused unless explicitly opted in on the host via user config or `--allow-privileged`.
- [ ] When `composeFile` is configured, `codeo issue` starts isolated per-issue sidecar services reachable from the issue container, and `codeo rm` / `codeo done` tears down those sidecar containers and networks cleanly.
- [ ] When GCP allowlist settings are configured (or GCP credentials are mounted), container start and `/codeo:doctor` fail closed if the active GCP project is outside the allowed dev/sandbox project list.
- [ ] Existing repositories with no `container` section in `.codeo/config.json` continue to behave identically to `v1.8.0`.

### Out of Scope

- Multi-Dockerfile per-stack container `profiles` (e.g., selecting separate `.NET` vs `Python` Dockerfiles within one monorepo) — deferred to a Phase 2b follow-up.
- Ephemeral per-PR cloud preview `teardown` hooks in GCP (Cloud Run / GKE).
- Native macOS worktree workspaces (Phase 4) and suite-driven `codeo gate` execution (Phase 3).

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #592`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell 592` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #592`. It prints the commands to run on the host. Run them there, then `codeo shell 592`.
3. **One command from the host.** Run `codeo go 592`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue 592`, then `codeo shell 592`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue 592 --sandbox`, then `codeo shell 592 --sandbox`. `codeo open 592` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #592` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `templates/containers/.devcontainer/codeo-container.sh`
- `templates/containers/.devcontainer/devcontainer.json`
- `scripts/doctor.sh`
- `docs/configuration.md`
- `examples/csharp-angular/`

