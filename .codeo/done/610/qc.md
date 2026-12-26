# Issue #610 — qc

| | |
|---|---|
| Issue | [#610](https://github.com/kbajpai/codeo/issues/610) — Harden container runtime: gate composeFile, isolate home/issue volumes, drop NOPASSWD sudo, and build from base branch |
| Branch | `feat/610-harden-container-runtime-gate-composefile` |
| Updated | 2026-12-26 |

## Where this stands

QC Round 1 complete. All acceptance criteria met, zero blocking findings, all verification suites and lint/portability/dossier/footprint checks pass.

## Questions

None.

## Outcome

### Round 1

#### Acceptance Criteria

| Criterion | Verdict | Evidence |
|---|---|---|
| `container.composeFile` is refused unless opted in via `privileged.json` / `--allow-privileged`, runs with an isolated empty `--project-directory`, and rejects unapproved host bind mounts or `privileged: true`. | met | `templates/containers/.devcontainer/codeo-container.sh` (`prepare_container_config`, `validate_compose_yaml`, `apply_container_runtime`, `teardown_compose`) and `lib/container-config.sh` gate `composeFile` behind `privileged.json` / `--allow-privileged`, launch `docker compose` with an isolated empty `<serve_home>/.compose-<name>.d` `--project-directory` (removed on teardown), and reject `privileged: true`, `network_mode: host`, `pid: host`, `ipc: host`, `cap_add`, `devices`, and host bind mounts (`type: bind`, `bind:`, or non-named-volume sources) via POSIX `awk` unless `{"<owner/repo>": {"composePrivileged": true}}` is explicitly set in `privileged.json`. Verified by `tests/container-runtime.test.sh` and `tests/container-config.test.sh`. |
| Home and issue containers no longer share read-write `git` or `.gemini` volumes. | met | `templates/containers/.devcontainer/codeo-container.sh` (`ensure_container`) mounts `<codename>-home-git-<slug>` and `<codename>-home-gemini-<slug>` on the home container and `<codename>-git-<slug>` and `<codename>-gemini-<slug>` on issue containers; VS Code seed `.devcontainer/devcontainer.json` (template and checked-in copy) scopes named volumes by `${localEnv:USER:shared}`. Verified by `tests/container-runtime.test.sh`, `tests/cmd-mode.test.sh`, `tests/owner.test.sh`, and `tests/devcontainer.test.sh`. |
| `.devcontainer/Dockerfile` no longer grants `NOPASSWD:ALL`, and `proof_fetch` does not pass host `GH_TOKEN` into a running issue container. | met | Removed `sudo` and `/etc/sudoers.d/${USERNAME}` (`NOPASSWD:ALL`) from `templates/containers/.devcontainer/Dockerfile`, `.devcontainer/Dockerfile`, and `examples/csharp-angular/.devcontainer/Dockerfile`; `.devcontainer/scripts/devcontainer-start.sh` handles missing passwordless sudo non-fatally with a host `docker exec -u root` TODO. `templates/containers/.devcontainer/codeo` (`proof_fetch`, `container_read_host_refs`, `container_check`) never passes `-e GH_TOKEN` into `docker exec`, falling back to host-side `git ls-remote` verification via `gh_git_run`. Verified by `tests/devcontainer.test.sh`, `tests/example.test.sh`, `tests/codeo-command.test.sh`, and `tests/codeo-command-rm.test.sh`. |
| Starting an issue container or sandbox on an unmerged branch that modifies `.devcontainer/*` or `.sbx/claude-image` uses `origin/<base>` by default unless explicitly approved. | met | `templates/containers/.devcontainer/codeo-container.sh` (`ensure_container`, `choose_context`, `stage_base_scripts`, `run_start`, `devcontainer_metadata`) builds issue images from `origin/<base>`, stages `.devcontainer/scripts/*` from committed `origin/<base>` into root-owned read-only `/run/codeo-base-scripts` with `CODEO_CLONE_DIR`, and parses `devcontainer.json` with host `jq` (never `docker run --entrypoint jq`) unless `--allow-branch-container`, `CODEO_ALLOW_BRANCH_CONTAINER=1`, or `{"<owner/repo>": {"branchContainer": true}}` in `privileged.json` is set. `templates/containers/.sbx/codeo-sandbox.sh` (`read_pin`) reads `origin/<base>:.sbx/claude-image` (`origin/HEAD` fallback) by default unless `--allow-branch-container` or `CODEO_ALLOW_BRANCH_CONTAINER=1` is set. Verified by `tests/container-runtime.test.sh`, `tests/cmd-mode.test.sh`, `tests/devcontainer.test.sh`, and `tests/sandbox.test.sh`. |
| Non-loopback `container.ports` specs require `privileged.json` opt-in, and `codeo-serve.sh` refuses `start-worktree` unless explicitly enabled in `serve.conf`. | met | `templates/containers/.devcontainer/codeo-container.sh` (`valid_port_spec`, `port_spec_is_non_loopback`, `prepare_container_config`) and `lib/container-config.sh` require privileged opt-in for non-loopback 3-part `container.ports` specs while keeping `127.0.0.1` and `[::1]` unprivileged. `templates/containers/.devcontainer/codeo-serve.sh` (`do_start_worktree`, `write_conf`) refuses `start-worktree` (exit 2) unless `allow_start_worktree=1` is set in `serve.conf`. Verified by `tests/container-runtime.test.sh`, `tests/container-config.test.sh`, `tests/serve.test.sh`, and `tests/worktree-pool.test.sh`. |
| `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass. | met | All four checks ran cleanly against the final tree (`scripts/containers.sh --check` exit 0, `tools/shellcheck.sh` exit 0, `tests/mac-check.sh` 30/30 `all cases passed`, `tests/run.sh` 171/171 `all cases passed`). |

#### Verification Commands

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 (all container templates stamped and matched) |
| `bash tools/shellcheck.sh` | exit 0 (zero warnings) |
| `bash tests/mac-check.sh` | exit 0 (30/30 portability suites passed; `all cases passed`) |
| `bash tests/run.sh` | exit 0 (171/171 suites passed; `all cases passed`) |
| `bash scripts/dossier-check.sh .codeo/610` | exit 0 (zero FAIL findings) |
| `bash scripts/overlap.sh --outside 610 --base origin/main` | exit 0 (empty output — zero files outside plan footprint) |

#### Findings

Blocking findings: none.

Non-blocking notes:
- Verified Bash 3.2 and macOS/BSD portability (including `tests/mac-check.sh`, `tests/gnu-free.test.sh`, and `tests/cmd-mode.test.sh` minimal-PATH execution without `dirname`).
- Verified `tests/env-docs.test.sh`, `tests/codeo-help.test.sh`, `tests/manpage.test.sh`, `tests/completion.test.sh`, `tests/example.test.sh`, and `tests/pipefail-safe.test.sh`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — qc round 1: all acceptance criteria met, zero blocking findings, all 171 test suites and lint/portability/dossier/footprint checks pass · cost: unavailable · time: unavailable
