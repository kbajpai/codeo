# Issue #610 — plan

| | |
|---|---|
| Issue | [#610](https://github.com/kbajpai/codeo/issues/610) — Harden container runtime: gate composeFile, isolate home/issue volumes, drop NOPASSWD sudo, and build from base branch |
| Branch | `feat/610-harden-container-runtime-gate-composefile` |
| Updated | 2026-12-26 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/610-harden-container-runtime.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/610-harden-container-runtime.md`.

Decisions:

- Gate `container.composeFile` and non-loopback 3-part `container.ports` specs behind host privileged opt-in (`privileged.json` / `--allow-privileged`). Inspect Compose YAML portably via POSIX `awk` to reject `privileged: true` (or truthy), `network_mode: host|container:*`, `pid: host|container:*`, `ipc: host|container:*`, `cap_add`, `devices`, and host bind mounts (`type: bind`, `bind:`, or non-named-volume sources) unless `{"<owner/repo>": {"composePrivileged": true}}` is explicitly set in `privileged.json`, and run `docker compose` with an isolated empty `--project-directory` (`<serve_home>/.compose-<name>.d`).
- Isolate the home container's `git` and `.gemini` volumes (`<codename>-home-git-<slug>`, `<codename>-home-gemini-<slug>`) from issue containers (`<codename>-git-<slug>`, `<codename>-gemini-<slug>`), scope VS Code `devcontainer.json` seed volumes with `${localEnv:USER:shared}`, and refuse `start-worktree` in `codeo-serve.sh` unless `allow_start_worktree=1` is explicitly set in `serve.conf`.
- Remove `sudo` and `dev ALL=(root) NOPASSWD:ALL` from both `templates/containers/.devcontainer/Dockerfile` and `.devcontainer/Dockerfile`, handle missing passwordless sudo non-fatally in `.devcontainer/scripts/devcontainer-start.sh`, and redesign `proof_fetch` / `container_check` in `codeo` so host `GH_TOKEN` is never injected into a running issue container (falling back to host-side `git ls-remote` verification instead).
- Build issue container Dockerfiles, stage `.devcontainer/scripts/*` (including `devcontainer-start.sh`, `plugins.sh`, and `gcp-guard.sh`), and read `.sbx/claude-image` from committed `origin/<base>` by default unless explicitly opted in via `--allow-branch-container`, `CODEO_ALLOW_BRANCH_CONTAINER=1`, or `{"<owner/repo>": {"branchContainer": true}}` in `privileged.json`; parse `devcontainer.json` with host `jq` directly (never `docker run --entrypoint jq` inside an image).

Documentation pages changed under `docs/`: `docs/configuration.md`.

### Footprint

```
files:      templates/containers.manifest, templates/containers/.devcontainer/Dockerfile, templates/containers/.devcontainer/devcontainer.json, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo-pool.sh, templates/containers/.devcontainer/codeo-serve.sh, templates/containers/.sbx/codeo-sandbox.sh, .devcontainer/Dockerfile, .devcontainer/devcontainer.json, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/codeo-container.sh, .devcontainer/codeo-pool.sh, .devcontainer/codeo-serve.sh, .devcontainer/README.md, .devcontainer/scripts/devcontainer-start.sh, .devcontainer/scripts/plugins.sh, .devcontainer/scripts/codeo-root.sh, .devcontainer/scripts/window-title.sh, .sbx/codeo-sandbox.sh, .sbx/README.md, examples/csharp-angular/.devcontainer/Dockerfile, lib/container-config.sh, docs/configuration.md, docs/plans/610-harden-container-runtime.md, changelog.d/610.md, tests/env-allow.tsv, tests/container-config.test.sh, tests/container-runtime.test.sh, tests/cmd-mode.test.sh, tests/devcontainer.test.sh, tests/codeo-command.test.sh, tests/codeo-help.test.sh, tests/sandbox.test.sh, tests/serve.test.sh, tests/worktree-pool.test.sh, tests/owner.test.sh, tests/completion.test.sh, tests/fixtures/codeo-command-lib.sh
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-26 — planned: docs/plans/610-harden-container-runtime.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable
