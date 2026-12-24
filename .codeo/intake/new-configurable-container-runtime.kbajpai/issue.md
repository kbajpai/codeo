# Issue #draft — issue

| | |
|---|---|
| Draft | `new-configurable-container-runtime.kbajpai` |
| Updated | 2026-12-24 |

## Where this stands

Round 1 Q&A for Phase 2 (configurable container runtime for polyglot cloud backends: `.codeo/config.json` `container.*`, Compose sidecars, dependency cache volumes, and GCP guardrails). Waiting on engineer answers to Q1–Q3 before drafting the issue body.

## Questions

### Q1 — Should Phase 2 include Compose sidecars and per-stack container profiles together, or split profiles out?

**Why it matters:** `codeo-container.sh` currently hardcodes a single `docker run --memory=4g` with no ports, devices, Docker socket, cache volumes, mounts, env files, Compose sidecars, or multi-Dockerfile profiles. Including everything in one issue makes the scope much larger than splitting profiles out.
**Options:**
- (a) (Recommended) Include single-container `container.*` settings (`memory`, `cpus`, `shmSize`, `ports`, `devices`, `dockerSocket`, `mounts`, `cacheVolumes`, `envFile`) **plus** optional `composeFile` sidecar support (for Postgres/Redis/GCP emulators) in Phase 2; defer multi-Dockerfile stack `profiles` (e.g., separate `.NET` vs `Python` images in one monorepo) to a Phase 2b follow-up.
- (b) Include everything (single-container `container.*`, `composeFile` sidecars, **and** multi-Dockerfile `profiles`) in Phase 2.
- (c) Keep Phase 2 to single-container `container.*` settings only; put both `composeFile` sidecars and `profiles` in a follow-up.

**Answer:**

### Q2 — Should the GCP dev-project allowlist guardrail be part of Phase 2?

**Why it matters:** Mounting cloud credentials (`~/.config/gcloud`, `~/.kube`) into autonomous agent containers introduces cloud blast radius unless `/codeo:doctor` and container start verify the active GCP project is on an allowed dev/sandbox list.
**Options:**
- (a) (Recommended) Yes — include the GCP dev-project allowlist check (`doctor` + container start) in Phase 2 alongside credential mounts.
- (b) No — track cloud guardrails in a separate security issue.

**Answer:**

### Q3 — How should privileged container options (`dockerSocket`, host `devices` like `/dev/kvm`, host `mounts`) be authorized?

**Why it matters:** Unlike `memory` or `ports`, mounting `/var/run/docker.sock`, `/dev/kvm`, or arbitrary host paths (`~/.config/gcloud`) grants host-level or cloud-level privileges and shouldn't activate silently if someone runs `codeo` on an untrusted repo.
**Options:**
- (a) (Recommended) Read `container.*` only from the committed base-branch `.codeo/config.json` (never an unmerged PR branch) AND require explicit per-host opt-in in user config (`$XDG_CONFIG_HOME/codeo/`) or a CLI flag (`--allow-privileged`) for `dockerSocket`, `devices`, and host `mounts`.
- (b) Trust the committed base-branch `.codeo/config.json` directly without an extra host-level opt-in.

**Answer:**

## Notes

- Phase 2 of 4 for running polyglot cloud backends (.NET, Python, GCP emulators, Testcontainers) and Android builds inside `codeo` issue containers.
- Related code: `templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/devcontainer.json`, `scripts/doctor.sh`, `docs/configuration.md`.

## Outcome

_Pending — written at filing._

## Log

- 2026-12-24 — Q1-Q3 raised · cost: codeo 1.8.0 · 1m · gemini-4-neon-high 19k in + 922k cached / 2k out
