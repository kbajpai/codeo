# Issue #610 — implement

| | |
|---|---|
| Issue | [#610](https://github.com/kbajpai/codeo/issues/610) — Harden container runtime: gate composeFile, isolate home/issue volumes, drop NOPASSWD sudo, and build from base branch |
| Branch | `feat/610-harden-container-runtime-gate-composefile` |
| Updated | 2026-12-26 |

## Where this stands

Implementation complete across all container templates, managed container scripts, config validator, example Dockerfile, documentation, changelog, and regression tests. Proceeding to `/codeo:qc`.

## Questions

None.

## Outcome

### Implemented Changes

1. **Gated and restricted `container.composeFile` & non-loopback `container.ports`:**
   - Updated `templates/containers/.devcontainer/codeo-container.sh` (`prepare_container_config`, `apply_container_runtime`, `teardown_compose`, `valid_port_spec`, `port_spec_is_non_loopback`, `privileged_opt_in_explicit`, `validate_compose_yaml`), `templates/containers/.devcontainer/codeo` (`rm_compose_sidecars`), and `lib/container-config.sh`.
   - `container.composeFile` and non-loopback 3-part `container.ports` specs (`0.0.0.0:...` or LAN IPs; loopback `127.0.0.1` and `[::1]` stay unprivileged) now require host privileged opt-in (`privileged.json` or `--allow-privileged`).
   - Added a portable POSIX `awk` Compose YAML validator (`validate_compose_yaml`) that rejects `privileged: true` (and other truthy values), `network_mode: host|container:*`, `pid: host|container:*`, `ipc: host|container:*`, `cap_add`, `devices`, and host bind mounts (`type: bind`, `bind:`, short-syntax non-named-volume sources, and long-syntax `source:` with `/`, `.`, `~`, `$`, or `\`) unless `{"<owner/repo>": {"composePrivileged": true}}` is explicitly set in `privileged.json`.
   - `docker compose up -d` and `down` now run with an isolated empty `--project-directory` (`<serve_home>/.compose-<name>.d`, mode `0700`, never `serve_home`), which is removed on teardown.

2. **Isolated home vs. issue credential/config volumes & gated `start-worktree`:**
   - Updated `templates/containers/.devcontainer/codeo-container.sh` (`ensure_container`) so the home container mounts `<codename>-home-git-<slug>` and `<codename>-home-gemini-<slug>` while issue containers mount `<codename>-git-<slug>` and `<codename>-gemini-<slug>`.
   - Scoped VS Code seed `.devcontainer/devcontainer.json` (template and checked-in copy) named volumes with `${localEnv:USER:shared}` (`@CODENAME@-gh-${localEnv:USER:shared}`, `@CODENAME@-git-${localEnv:USER:shared}`, `@CODENAME@-gemini-${localEnv:USER:shared}`).
   - Updated `templates/containers/.devcontainer/codeo-serve.sh` to refuse `start-worktree` requests (exit 2) unless `allow_start_worktree=1` (or `true`) is explicitly set in `serve.conf`, preserving the setting across `write_conf` rewrites and stripping `CODEO_ALLOW_BRANCH_CONTAINER` on remote starts.

3. **Removed `NOPASSWD:ALL` sudo and stopped injecting host `GH_TOKEN` into running containers:**
   - Removed `sudo` and `dev ALL=(root) NOPASSWD:ALL` (`/etc/sudoers.d/dev`) from `templates/containers/.devcontainer/Dockerfile`, `.devcontainer/Dockerfile`, and `examples/csharp-angular/.devcontainer/Dockerfile`.
   - Updated `.devcontainer/scripts/devcontainer-start.sh` to only attempt non-interactive `sudo -n chown -R` when available and otherwise emit a non-fatal TODO instructing `docker exec -u root <container> chown -R ...` from the host.
   - Redesigned `proof_fetch` / `container_check` in `templates/containers/.devcontainer/codeo` (`container_read_host_refs`) so host `GH_TOKEN` is never passed via `docker exec -e GH_TOKEN` into a running issue container: uncredentialed container `git fetch` runs first, and on failure host-side `gh_git_run git ls-remote` verifies container local branch tips and detached HEAD read via uncredentialed read-only `docker exec`.

4. **Built & staged container scaffolding from committed `origin/<base>` by default & host-side `jq`:**
   - Updated `templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-pool.sh`, `templates/containers/.devcontainer/codeo.1`, `templates/containers/.sbx/codeo-sandbox.sh`, and `.devcontainer/scripts/{devcontainer-start,plugins,codeo-root,window-title}.sh`.
   - Issue containers build `.devcontainer/Dockerfile` and stage `.devcontainer/scripts/*` (into root-owned read-only `/run/codeo-base-scripts` with `CODEO_CLONE_DIR=/workspaces/<folder>`) from committed `origin/<base>` by default unless explicitly opted in via `--allow-branch-container`, `CODEO_ALLOW_BRANCH_CONTAINER=1`, or `{"<owner/repo>": {"branchContainer": true}}` in `privileged.json`.
   - `devcontainer_metadata` now parses `devcontainer.json` using host `jq` directly (never `docker run --entrypoint jq` inside an untrusted image).
   - `.sbx/codeo-sandbox.sh` (`read_pin`) reads `.sbx/claude-image` from committed `origin/<base>` (`origin/HEAD` fallback) by default unless `--allow-branch-container` or `CODEO_ALLOW_BRANCH_CONTAINER=1` is set (with `CODEO_SBX_IMAGE` still taking highest precedence).
   - Embedded `codeo.1` (`tools/man-embed.sh`), stamped and synced all templates (`scripts/containers.sh --stamp && scripts/containers.sh --force && scripts/containers.sh --check`), updated docs (`docs/configuration.md`, `.devcontainer/README.md`, `.sbx/README.md`), `tests/env-allow.tsv`, `changelog.d/610.md`, and regression tests.

## Log

- 2026-12-26 — implemented all 4 runtime hardening requirements, synced templates and man page, updated docs and tests · cost: unavailable · time: unavailable
