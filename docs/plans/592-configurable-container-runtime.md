# Implementation Plan — Issue #592: Configurable Container Runtime (`container.*`), Compose Sidecars, and GCP Dev-Project Guardrails

## Goal

Make `codeo`'s dev container runtime configurable per project via `.codeo/config.json` (`container.*` and `cloud.gcp.*`) while enforcing strict base-branch config trust boundaries, explicit host opt-in for privileged options, per-issue Compose sidecar lifecycle management, and fail-closed GCP dev-project guardrails.

## Architecture Overview

```mermaid
flowchart TD
    A["codeo issue N [--allow-privileged]"] --> B["codeo-container.sh reads committed origin/<base>:.codeo/config.json"]
    B --> C{"container.* present?"}
    C -- no --> D["v1.8.0 default docker run (--memory=4g)"]
    C -- yes --> E["validate container.* fields strictly"]
    E --> F{"dockerSocket / devices / mounts requested?"}
    F -- yes --> G{"--allow-privileged or privileged.json opt-in?"}
    G -- no --> X1["refuse with remediation instructions (exit 1)"]
    G -- yes --> H["host GCP allowlist check if gcloud mounted"]
    F -- no --> I{"composeFile set?"}
    H --> I
    I -- yes --> J["write committed base compose file -> docker compose -p <name> up -d; join <name>_default"]
    I -- no --> K["docker run with memory/cpus/shmSize/ports/envFile/cacheVolumes/privileged args"]
    J --> K
    K --> L["devcontainer-start.sh runs gcp-guard.sh (fails closed on disallowed GCP project)"]
    M["codeo rm N / codeo done N"] --> N["inspect codeo.compose.project -> docker compose -p <proj> down -v --remove-orphans"]
```

## Task Breakdown

1. **Config keys & validator library (`lib/config-keys.tsv`, `lib/env.sh`, `lib/container-config.sh`):**
   - Register `container.{memory,cpus,shmSize,ports[],envFile,cacheVolumes[].{name,target},dockerSocket,devices[],mounts[].{source,target,readonly},composeFile}` and `cloud.gcp.allowedProjects[]`.
   - Implement `lib/container-config.sh` to validate all shapes, regexes, path-traversal guards, and GCP project ID rules.
2. **GCP dev-project guardrail (`templates/containers/.devcontainer/scripts/gcp-guard.sh`, `.devcontainer/scripts/devcontainer-start.sh`, `scripts/doctor.sh`):**
   - Implement `gcp-guard.sh` (managed container script): detect active GCP project (`CLOUDSDK_CORE_PROJECT`, `GOOGLE_CLOUD_PROJECT`, `GCLOUD_PROJECT`, `gcloud`, or `~/.config/gcloud/configurations/config_<active>`) and fail closed when credentials are present without allowlist or when active project is outside `cloud.gcp.allowedProjects`.
   - Wire into `devcontainer-start.sh` (exits 1 fail-closed on guardrail violation) and `scripts/doctor.sh` (`container-config` and `cloud-gcp` rows).
3. **Host container runtime (`templates/containers/.devcontainer/codeo-container.sh`):**
   - Bash 3.2 / BSD compatible.
   - Read `.codeo/config.json` strictly from committed base branch (`git show origin/<base>:.codeo/config.json` or remote API/raw fallback); never read untrusted working tree or PR branch.
   - Support `memory`, `cpus`, `shmSize`, `ports` (localhost-bound, ephemeral host port for bare container ports), `envFile` (repo-relative, no `..`), shared owner-scoped `cacheVolumes` (`@CODENAME@-cache-<name>-<slug>`), and privileged options (`dockerSocket`, `devices`, `mounts`) gated on `--allow-privileged` or `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/privileged.json` (`0700`/`0600`, symlink-refused).
   - Start per-issue Compose sidecars from committed base-branch `composeFile` under project `<container-name>`, attach issue container to `<container-name>_default`, and label `codeo.compose.project=<container-name>`.
   - Enforce host-side GCP allowlist pre-check when mounting `~/.config/gcloud`.
   - Keep zero-config repos (`container` absent) 100% identical to `v1.8.0` (no `jq` required).
4. **Host CLI (`templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`):**
   - Add `--allow-privileged` flag to `codeo issue` (and `codeo go`) and forward to `codeo-container.sh`.
   - Update `cmd_rm` to tear down per-issue Compose sidecar stacks (`docker compose -p <proj> down -v --remove-orphans`, plus label-based fallback) and clean up cached compose files when removing an issue container.
   - Update help text, man page, embedded man page, completions, and stamp/render all templates (`scripts/containers.sh --stamp && scripts/containers.sh --force`).
5. **Tests & Documentation:**
   - Add `tests/container-config.test.sh` (unit tests for `container.*` & `cloud.gcp.*` doctor validation, `gcp-guard.sh`, and `devcontainer-start.sh` fail-closed behavior).
   - Add `tests/container-runtime.test.sh` (tests for `codeo-container.sh` & `codeo`: resource limits, ports, `envFile`, `cacheVolumes`, base-branch-only config trust boundary, `privileged.json` & `--allow-privileged` enforcement, Compose sidecar up & `codeo rm` teardown, and v1.8.0 backward compatibility).
   - Update `docs/configuration.md`, `docs/troubleshooting.md`, `docs/container-templates.md`, `.devcontainer/README.md`, `tests/readme.test.sh`, and `changelog.d/592.md`.
