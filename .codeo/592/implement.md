# Issue #592 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/592 |
| Branch | `feat/592-configurable-container-runtime` |
| Updated | 2026-12-24 |

## Where this stands

Implemented and verified on `82848ff`. Next is `/codeo:qc`.

## Questions

None.

## Notes

- All 21 managed container templates (including the new `.devcontainer/scripts/gcp-guard.sh`) were embedded (`tools/man-embed.sh`), stamped (`scripts/containers.sh --stamp`), and rendered (`scripts/containers.sh --force`).

## Outcome

**Built.**
- `lib/config-keys.tsv`, `lib/env.sh`, `lib/container-config.sh`, `scripts/doctor.sh` (`c49c724`):
  - Registered and validated `container.{memory,cpus,shmSize,ports[],envFile,cacheVolumes[].{name,target},dockerSocket,devices[],mounts[].{source,target,readonly},composeFile}` and `cloud.gcp.allowedProjects[]`.
  - Added optional `container-config` and fail-closed `cloud-gcp` rows in `/codeo:doctor`.
- `.devcontainer/scripts/gcp-guard.sh`, `.devcontainer/scripts/devcontainer-start.sh` (`c49c724`):
  - Added fail-closed GCP dev-project guardrail detecting active project from `CLOUDSDK_CORE_PROJECT`, `GOOGLE_CLOUD_PROJECT`, `GCLOUD_PROJECT`, `~/.config/gcloud/configurations/config_<active>`, or `gcloud`, and wired it into `devcontainer-start.sh` (exits 1 on violation).
- `templates/containers/.devcontainer/{codeo-container.sh,codeo,codeo.1}`, `templates/containers.manifest`, and rendered `.devcontainer/*` (`a6b011e`):
  - Strictly reads `.codeo/config.json` and `composeFile` from the committed base branch only (`origin/<base>` or remote API/raw fallback); never trusts feature branch or dirty working tree.
  - Applies `memory`, `cpus`, `shmSize`, localhost-bound `ports`, repo-relative `envFile`, shared owner-scoped `cacheVolumes` (`@CODENAME@-cache-<name>-<slug>`), and privileged options (`dockerSocket`, `devices`, `mounts`) gated on `${XDG_CONFIG_HOME:-~/.config}/codeo/privileged.json` or `--allow-privileged`.
  - Enforces host-side GCP allowlist pre-check when mounting GCP credentials; stops newly created container on fail-closed start refusal.
  - Starts per-issue Docker Compose sidecars (`docker compose -p <name> up -d`) on `<name>_default` and tears them down cleanly in `codeo rm` / `codeo done`.
  - Preserves exact v1.8.0 behavior (including zero `jq` requirement) when no `container` section is present.
- `tests/container-config.test.sh`, `tests/container-runtime.test.sh`, and updates to `tests/{containers,codeo-command,readme}.test.sh` (`071804a`).
- `docs/{configuration,troubleshooting,container-templates,setting-up}.md`, `.devcontainer/README.md`, and `changelog.d/592.md` (`82848ff`).

**Build.** Suite `shell`, build command `true`: exit 0.

**Test evidence.** On `82848ff`: `bash tools/shellcheck.sh` exit 0, `bash scripts/containers.sh --check` exit 0, `bash tests/container-config.test.sh` exit 0, `bash tests/container-runtime.test.sh` exit 0, `bash tests/cmd-mode.test.sh` exit 0, `bash tests/containers.test.sh` exit 0, `bash tests/codeo-command.test.sh` exit 0, `bash tests/codeo-command-rm.test.sh` exit 0, `bash tests/codeo-command-go-done-serve.test.sh` exit 0, `bash tests/codeo-help.test.sh` exit 0, `bash tests/completion.test.sh` exit 0, `bash tests/manpage.test.sh` exit 0, `bash tests/man-embed.test.sh` exit 0, `bash tests/gnu-free.test.sh` exit 0, `bash tests/owner.test.sh` exit 0, `bash tests/readme.test.sh` exit 0, `bash tests/devcontainer.test.sh` exit 0, `bash tests/doctor.test.sh` exit 0, `bash tests/doctor-2.test.sh` exit 0, `bash tests/doctor-3.test.sh` exit 0.

## Log

- 2026-12-24 — implemented #592 (`82848ff`), 19 test suites + shellcheck + template checks green · cost: unavailable · time: unavailable
