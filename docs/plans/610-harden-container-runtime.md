# Implementation Plan — Issue #610: Harden Container Runtime

## Goal

Close container-to-home and container-to-host privilege escalation paths so untrusted issue branches, third-party dependencies, and AI agents inside issue containers cannot pivot into the privileged home container or host OS.

## Architecture Overview

```mermaid
flowchart TD
    A["codeo issue N [branch] [--allow-privileged] [--allow-branch-container]"] --> B["codeo-container.sh reads committed origin/<base>:.codeo/config.json"]
    B --> C["validate ports: non-loopback 3-part specs require privileged.json / --allow-privileged"]
    C --> D["validate composeFile: requires privileged.json / --allow-privileged"]
    D --> E["inspect Compose YAML (portable POSIX awk): reject privileged/host-net/pid/ipc/cap_add/devices/bind mounts unless composePrivileged"]
    E --> F["docker compose -p <name> -f <cfile> --project-directory <empty-dir> up -d"]
    B --> G{"--allow-branch-container or privileged.json branchContainer?"}
    G -- no --> H["build Dockerfile & stage .devcontainer/scripts/* from committed origin/<base>"]
    G -- yes --> I["build Dockerfile & run scripts from issue branch"]
    H --> J["parse devcontainer.json with host jq (never untrusted image jq)"]
    I --> J
    J --> K["home uses <cn>-home-git-<slug> & <cn>-home-gemini-<slug>; issue uses <cn>-git-<slug> & <cn>-gemini-<slug>"]
    K --> L["Dockerfile has no NOPASSWD sudo; host chowns volumes via docker exec -u root"]
    M["codeo rm N"] --> N["uncredentialed container fetch; on failure, host-side git ls-remote (never docker exec -e GH_TOKEN)"]
    O["codeo-serve.sh request start-worktree"] --> P{"allow_start_worktree=1 in serve.conf?"}
    P -- no --> Q["refuse (exit 2)"]
    P -- yes --> R["run codeo-worktree.sh"]
```

## Task Breakdown

1. **Gate and restrict `container.composeFile` and non-loopback `container.ports` (`templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo`, `lib/container-config.sh`):**
   - Require host privileged opt-in (`privileged.json` or `--allow-privileged`) for `container.composeFile` and for any non-loopback 3-part `container.ports` spec (loopback `127.0.0.1` and `[::1]`, 2-part `host:container`, and bare container ports stay unprivileged).
   - Add a portable POSIX `awk` Compose YAML validator (`validate_compose_yaml`) rejecting `privileged: true` (or truthy), `network_mode: host|container:*`, `pid: host|container:*`, `ipc: host|container:*`, `cap_add`, `devices`, and host bind mounts (`type: bind`, `bind:`, short-syntax `source:target` where `source` is not a plain named volume identifier, or long-syntax `source:` with `/`, `.`, `~`, `$`, or `\`) unless explicitly opted in via `{"<owner/repo>": {"composePrivileged": true}}` in `privileged.json`.
   - Create an isolated empty `--project-directory` (`<serve_home>/.compose-<name>.d`, mode `0700`) for `docker compose up -d` and remove it on `teardown_compose` / `rm_compose_sidecars` (never passing `serve_home` as project directory).
   - Update `lib/container-config.sh` (`codeo_validate_container_config`) to recognize `[::1]` loopback, flag non-loopback `ports` and `composeFile` in `priv_list`.

2. **Isolate home vs. issue credential/config volumes & gate `start-worktree` (`templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/devcontainer.json`, `.devcontainer/devcontainer.json`, `templates/containers/.devcontainer/codeo-serve.sh`):**
   - Mount `<codename>-home-git-<slug>` and `<codename>-home-gemini-<slug>` on the home container while keeping `<codename>-git-<slug>` and `<codename>-gemini-<slug>` on issue containers so issue containers cannot poison home git config or plugins.
   - Scope VS Code seed `.devcontainer/devcontainer.json` (both template and checked-in copy) named volumes with `${localEnv:USER:shared}` (`@CODENAME@-gh-${localEnv:USER:shared}`, `@CODENAME@-git-${localEnv:USER:shared}`, `@CODENAME@-gemini-${localEnv:USER:shared}`) and document shared-daemon volume isolation.
   - Refuse `start-worktree` in `codeo-serve.sh` unless `allow_start_worktree=1` (or `true`) is explicitly set in `serve.conf`; preserve `allow_start_worktree` across `write_conf` rewrites and unset `CODEO_ALLOW_BRANCH_CONTAINER` on `do_start`/`do_start_worktree`.

3. **Drop `NOPASSWD:ALL` sudo and stop injecting host `GH_TOKEN` into running containers (`templates/containers/.devcontainer/Dockerfile`, `.devcontainer/Dockerfile`, `.devcontainer/scripts/devcontainer-start.sh`, `templates/containers/.devcontainer/codeo`):**
   - Remove `sudo` installation and `dev ALL=(root) NOPASSWD:ALL` (`/etc/sudoers.d/dev`) from both `templates/containers/.devcontainer/Dockerfile` and `.devcontainer/Dockerfile`.
   - Update `.devcontainer/scripts/devcontainer-start.sh` so volume ownership fixes only invoke `sudo -n chown -R` if passwordless sudo is explicitly available in a custom image, and otherwise emit a clear non-fatal TODO instructing the user to run `docker exec -u root <container> chown -R ...` from the host.
   - Redesign `proof_fetch` / `container_check` in `templates/containers/.devcontainer/codeo` so host `GH_TOKEN` is NEVER passed via `docker exec -e GH_TOKEN` into a running issue container: attempt uncredentialed container `git fetch` first; if that fails and the host holds credentials, run `git ls-remote` strictly on the host via `gh_git_run` and verify the container's local branch tips and detached HEAD (read via uncredentialed read-only `docker exec`) against the authoritative remote SHAs.

4. **Build and run container scaffolding from `origin/<base>` by default & parse `devcontainer.json` on the host (`templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-pool.sh`, `templates/containers/.devcontainer/codeo.1`, `templates/containers/.sbx/codeo-sandbox.sh`, `.devcontainer/scripts/{devcontainer-start,plugins,codeo-root,window-title}.sh`):**
   - Build issue container images from committed `origin/<base>` by default, requiring explicit `--allow-branch-container`, `CODEO_ALLOW_BRANCH_CONTAINER=1`, or `{"<owner/repo>": {"branchContainer": true}}` in `privileged.json` to build from an unmerged issue branch.
   - Stage `.devcontainer/scripts/*` from committed `origin/<base>` into root-owned read-only `/run/codeo-base-scripts` inside issue containers and execute `devcontainer-start.sh` (plus `plugins.sh`, `gcp-guard.sh`, `codeo-root.sh`, `folder-check.sh`, `image-check.sh`, `host-mode.sh`, `window-title.sh`) from that staged directory with `CODEO_CLONE_DIR=/workspaces/<folder>` unless `--allow-branch-container` is opted in.
   - Parse `devcontainer.json` in `devcontainer_metadata()` using host `jq` directly — never `docker run --entrypoint jq` inside a built image.
   - Update `.sbx/codeo-sandbox.sh` (`read_pin`) to read `.sbx/claude-image` from committed `origin/<base>` (`origin/HEAD` fallback) by default, ignoring unmerged branch modifications unless `--allow-branch-container` or `CODEO_ALLOW_BRANCH_CONTAINER=1` is explicitly set (with `CODEO_SBX_IMAGE` still taking highest precedence).
   - Wire `--allow-branch-container` through `codeo issue` (container & sandbox), `codeo-pool.sh start` (container), help text, completions, and `codeo.1` (`tools/man-embed.sh`), then run `scripts/containers.sh --stamp && scripts/containers.sh --force && scripts/containers.sh --check`.

5. **Tests, Documentation & Changelog:**
   - Update and add comprehensive regression tests in `tests/container-runtime.test.sh`, `tests/container-config.test.sh`, `tests/cmd-mode.test.sh`, `tests/devcontainer.test.sh`, `tests/codeo-command.test.sh`, `tests/codeo-command-rm.test.sh`, `tests/sandbox.test.sh`, `tests/serve.test.sh`, `tests/worktree-pool.test.sh`, `tests/owner.test.sh`, `tests/completion.test.sh`, `tests/fixtures/codeo-command-lib.sh`, and `tests/env-allow.tsv`.
   - Update `docs/configuration.md`, `.devcontainer/README.md`, `.sbx/README.md`, and add `changelog.d/610.md`.
