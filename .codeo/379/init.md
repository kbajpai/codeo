# Issue #379 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/379 |
| Branch | `feat/379-make-codeo-open-attach-vs` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

Branch `feat/379-make-codeo-open-attach-vs` cut off `main` at `508162f19444ad90cccc09caeb9152d8c69843bd`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-13 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/379 — Make `codeo open` attach VS Code to dev containers with extensions, settings and window title open |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/379-make-codeo-open-attach-vs` off `main` at `508162f` |
| Board | Ready → In progress |

**Problem.** Opening VS Code in a fresh `codeo` issue container is manual: attach through the Command Palette, open `/workspaces/codeo-<N>` (a second reload), then install the Claude Code and Google Antigravity extensions. `codeo open` refuses containers (`cmd_open` dies with `open works on sandboxes only`); `codeo-container.sh` builds with plain `docker run` and no `devcontainer.metadata`, so an attach ignores `.devcontainer/devcontainer.json` (opens `/home/dev/`, no extensions, no settings); `devcontainer.json` lacks the Antigravity extension; and `CODEO_CMD_MODE=1` makes `devcontainer-start.sh` skip `window-title.sh`, so the window has no `codeo` title. The change makes `codeo open <N>` / `codeo open home` attach to the container at its workspace folder in one window load (with the same ownership check and `--override` as `codeo shell`, starting a stopped container first, a fallback message when no VS Code CLI is reachable, and a one-line "not supported" for remote pool hosts), gives `codeo-container.sh` containers the Dev Containers metadata (`remoteUser`, `workspaceFolder`, extensions, settings), lists Antigravity in `devcontainer.json`, and writes the window title for those containers. Workspace Trust is not weakened, nothing is shared between owners, and bash 3.2/macOS (`codeo-container.sh`), bash 4.3+ (`codeo`) and the `scripts/containers.sh --check` version/checksum invariants hold. This is Issue A of two; Issue B (per-owner Claude auth, zero-touch `devcontainer-start.sh`) is filed separately.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `codeo open <N>` on a dev container (and `codeo open home`) opens VS Code at `/workspaces/codeo-<N>` (or `/workspaces/codeo-home`) with no manual folder navigation and no second window reload, both locally and from a VS Code Remote-SSH terminal on the Docker host (the attach targets that host's Docker, not the client machine's).
- [ ] `codeo open <N>` starts a stopped container first, and refuses a container owned by another owner exactly as `codeo shell` does, unless `--override` is given.
- [ ] `codeo open <N>` on an `sbx` sandbox behaves as it does today.
- [ ] `codeo open <N>` for a container on a remote pool host prints one line saying it is not supported and changes nothing.
- [ ] When run where no VS Code CLI can be reached, `codeo open` prints a fallback message and exits non-zero.
- [ ] After attaching to a `codeo-container.sh` container, the extensions in `devcontainer.json` (including `anthropic.claude-code` and Google Antigravity) are installed and its VS Code settings apply.
- [ ] The image or container created by `codeo-container.sh` carries `devcontainer.metadata` with `remoteUser`, `workspaceFolder`, extensions and settings.
- [ ] A container created by `codeo-container.sh` has the `codeo` window title set once VS Code attaches.
- [ ] Workspace Trust is unchanged: the prompt still appears for a new container and no setting disables it.
- [ ] `scripts/containers.sh --check` and `bash tests/run.sh` pass, with new tests for container `codeo open`, the ownership refusal, the pool-host message, the metadata, and the window title.

**Out of scope.** Per-owner Claude authentication persistence and zero-touch `devcontainer-start.sh` (Issue B, filed separately). agy sign-in persistence (#358). A `.vscode-server` cache volume, and any container-scoped Workspace Trust override. Opening containers on remote pool hosts. Opening the Claude Code sidebar and running `/codeo:plan` on attach. Changing `sbx` sandbox behaviour beyond keeping `codeo open` working for it. Design: the metadata mechanism, how the window title is triggered, URI encoding, and the Antigravity extension id are left to `/codeo:plan`.

**Open at intake.** None; the issue leaves the design to `/codeo:plan`: the metadata mechanism, how the window title is triggered, URI encoding and the Antigravity extension id.

## Log

- 2026-12-13 — initialized: branch feat/379-make-codeo-open-attach-vs off main at 508162f19444ad90cccc09caeb9152d8c69843bd · cost: codeo 1.1.1 · 0m · sonnet-5-5 23k in + 457k cached / 4k out · time:  · time: model 0m20s · tools 0m10s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m30s · on linux-x86_64
