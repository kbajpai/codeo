# Issue #592 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/592 |
| Updated | 2026-12-24 |

## Where this stands

Round 1 Q&A for Phase 2 (configurable container runtime for polyglot cloud backends: `.codeo/config.json` `container.*`, Compose sidecars, dependency cache volumes, and GCP guardrails). Filed as https://github.com/kbajpai/codeo/issues/592. Ready for `/codeo:triage` (to mark Ready) and `/codeo:init #592`.

## Questions

### Q1 — Should Phase 2 include Compose sidecars and per-stack container profiles together, or split profiles out?

**Why it matters:** `codeo-container.sh` currently hardcodes a single `docker run --memory=4g` with no ports, devices, Docker socket, cache volumes, mounts, env files, Compose sidecars, or multi-Dockerfile profiles. Including everything in one issue makes the scope much larger than splitting profiles out.
**Options:**
- (a) (Recommended) Include single-container `container.*` settings (`memory`, `cpus`, `shmSize`, `ports`, `devices`, `dockerSocket`, `mounts`, `cacheVolumes`, `envFile`) **plus** optional `composeFile` sidecar support (for Postgres/Redis/GCP emulators) in Phase 2; defer multi-Dockerfile stack `profiles` (e.g., separate `.NET` vs `Python` images in one monorepo) to a Phase 2b follow-up.
- (b) Include everything (single-container `container.*`, `composeFile` sidecars, **and** multi-Dockerfile `profiles`) in Phase 2.
- (c) Keep Phase 2 to single-container `container.*` settings only; put both `composeFile` sidecars and `profiles` in a follow-up.

**Answer:**
(a) Include single-container `container.*` (`memory`, `cpus`, `shmSize`, `ports`, `devices`, `dockerSocket`, `mounts`, `cacheVolumes`, `envFile`) plus `composeFile` sidecars in Phase 2; defer multi-Dockerfile stack `profiles` to a Phase 2b follow-up.

### Q2 — Should the GCP dev-project allowlist guardrail be part of Phase 2?

**Why it matters:** Mounting cloud credentials (`~/.config/gcloud`, `~/.kube`) into autonomous agent containers introduces cloud blast radius unless `/codeo:doctor` and container start verify the active GCP project is on an allowed dev/sandbox list.
**Options:**
- (a) (Recommended) Yes — include the GCP dev-project allowlist check (`doctor` + container start) in Phase 2 alongside credential mounts.
- (b) No — track cloud guardrails in a separate security issue.

**Answer:**
(a) Yes — include the GCP dev-project allowlist check (`doctor` + container start) in Phase 2 alongside `~/.config/gcloud` mount support.

### Q3 — How should privileged container options (`dockerSocket`, host `devices` like `/dev/kvm`, host `mounts`) be authorized?

**Why it matters:** Unlike `memory` or `ports`, mounting `/var/run/docker.sock`, `/dev/kvm`, or arbitrary host paths (`~/.config/gcloud`) grants host-level or cloud-level privileges and shouldn't activate silently if someone runs `codeo` on an untrusted repo.
**Options:**
- (a) (Recommended) Read `container.*` only from the committed base-branch `.codeo/config.json` (never an unmerged PR branch) AND require explicit per-host opt-in in user config (`$XDG_CONFIG_HOME/codeo/`) or a CLI flag (`--allow-privileged`) for `dockerSocket`, `devices`, and host `mounts`.
- (b) Trust the committed base-branch `.codeo/config.json` directly without an extra host-level opt-in.

**Answer:**
(a) Read `container.*` only from committed base-branch `.codeo/config.json` AND require explicit per-host opt-in (`$XDG_CONFIG_HOME/codeo/` or `--allow-privileged`) for `dockerSocket`, `devices`, and host `mounts`.

## Notes

- Phase 2 of 4 for running polyglot cloud backends (.NET, Python, GCP emulators, Testcontainers) and Android builds inside `codeo` issue containers.
- Related code: `templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/devcontainer.json`, `scripts/doctor.sh`, `docs/configuration.md`.

### Draft for review gate

- **Title:** Phase 2: Add configurable container runtime (`container.*`), Compose sidecars, and GCP dev-project guardrails
- **Issue Type:** _(none — user-owned repository)_
- **Labels:** `enhancement`
- **Priority:** `priority: high` — Gap blocking real polyglot cloud backend (.NET/Python/GCP) and Android workloads inside issue containers with no acceptable workaround.

```markdown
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

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `templates/containers/.devcontainer/codeo-container.sh`
- `templates/containers/.devcontainer/devcontainer.json`
- `scripts/doctor.sh`
- `docs/configuration.md`
- `examples/csharp-angular/`
```

## Outcome

- **Issue:** https://github.com/kbajpai/codeo/issues/592
- **Title:** Phase 2: Add configurable container runtime (container.*), Compose sidecars, and GCP dev-project guardrails
- **Labels:** `enhancement`, `priority: high`

## Log

- 2026-12-24 — Q1-Q3 raised · cost: codeo 1.8.0 · 1m · gemini-4-neon-high 19k in + 922k cached / 2k out
- 2026-12-24 — Q1-Q3 answered and draft prepared for Step 6 review gate · cost: codeo 1.8.0
- 2026-12-24 — filed as #592 (https://github.com/kbajpai/codeo/issues/592) · cost: codeo 1.8.0
