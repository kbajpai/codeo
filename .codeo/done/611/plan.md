# Issue #611 — plan

| | |
|---|---|
| Issue | [#611](https://github.com/kbajpai/codeo/issues/611) — Harden multi-user host isolation: hash owner_slug, credential-safe --override, GCP guard, worktrees, and pool SSH hygiene |
| Branch | `feat/611-harden-multi-user-host-isolation` |
| Updated | 2026-12-26 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/611-harden-multi-user-host-isolation.md`. Next: `/codeo:implement`. No open questions.

## Questions

### Q1 — Backward compatibility for existing unhashed `<codename>-<old-slug>-home` containers and volumes

**Answer:** Lookup owner-verified legacy slugs (`legacy_owner_slug`) before falling back to bare legacy `<codename>-<suffix>` across `resolve_name`, `codeo-serve.sh`, `codeo-pool.sh`, `codeo`, `codeo-worktree.sh`, and `codeo-sandbox.sh`, while creating all new containers, images, volumes, worktrees, and sandboxes under the collision-free hashed `<prefix15>-<sha8>` `owner_slug`.

## Outcome

Plan: `docs/plans/611-harden-multi-user-host-isolation.md`.

Decisions:

- Hash `owner_slug` to `<prefix15>-<sha8>` (deterministic 8-hex-char SHA-256 of the full lowercased GitHub login, max 24 chars, portable `sha256sum`/`shasum -a 256`) identically across all host scripts, with owner-verified `legacy_owner_slug` fallback for existing hosts.
- Label (`codeo.owner`, `codeo.kind=credentials`) and verify `codeo.owner` on all credential volumes (`gh`, `git`, `gemini`, `home-git`, `home-gemini`) before mounting; mount the **caller's** credential volumes on `rebuild --override` (and label the rebuilt container for the caller) and refuse `shell --override` / `open --override` into containers holding another owner's credential volumes.
- Add owner namespacing (`<codename>-<slug>-<N>`), `0700`/`0600` creation under `umask 077`, and fail-closed `owner_gate` with `--override` to `codeo-sandbox.sh` and `codeo-worktree.sh`, and harden `codeo-worktree.sh` git execution with `-c core.hooksPath=/dev/null -c core.fsmonitor=false -c http.proxy= -c http.sslVerify=true`.
- Harden GCP guards (`codeo-container.sh` + `.devcontainer/scripts/gcp-guard.sh`): last-wins `envFile` parsing with leading whitespace and `CLOUDSDK_ACTIVE_CONFIG_NAME`, canonicalized parent-directory symlink checks on `envFile`, service-account JSON key detection and `project_id` validation, default `readonly: true` on GCP mounts, and `git ls-remote --symref origin HEAD` fallback instead of trusting working-tree `baseBranch`.
- Harden SSH, pool, serve, and logs: pass `-o ForwardAgent=no -o ClearAllForwardings=yes` on all pool/serve/doctor SSH calls, `-F /dev/null` and `--` in `home-launch.sh`, validate `pool.conf` fields and pass `--` in `upd_drift_summary` and `doctor.sh`; enforce `0700`/`0600` on `serve_home` and `serve.*`/`pool.*`/`docker-config/*`; operate on serve SSH key volumes with a minimal digest-pinned `ubuntu:26.04@sha256:...` utility image rather than `$home_image`; clean secondary project serve volumes and deauthorize reachable pool workers on `codeo serve uninstall`; and reuse `codeo-track.sh`'s full credential redaction rules in `codeo-container.sh`, `codeo-serve.sh`, and `codeo`.

Documentation pages changed under `docs/`: `docs/configuration.md`.

### Footprint

```
files:      templates/containers.manifest, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo-worktree.sh, templates/containers/.devcontainer/codeo-serve.sh, templates/containers/.devcontainer/codeo-pool.sh, templates/containers/.sbx/codeo-sandbox.sh, .devcontainer/codeo, .devcontainer/codeo-container.sh, .devcontainer/codeo-worktree.sh, .devcontainer/codeo-serve.sh, .devcontainer/codeo-pool.sh, .devcontainer/scripts/gcp-guard.sh, .devcontainer/scripts/home-launch.sh, .sbx/codeo-sandbox.sh, scripts/doctor.sh, docs/configuration.md, docs/plans/611-harden-multi-user-host-isolation.md, changelog.d/611.md, tests/cmd-mode.test.sh, tests/codeo-command.test.sh, tests/codeo-command-rm.test.sh, tests/codeo-command-go-done-serve.test.sh, tests/codeo-command-update-2.test.sh, tests/codeo-pool.test.sh, tests/container-config.test.sh, tests/container-runtime.test.sh, tests/doctor-3.test.sh, tests/fixtures/codeo-command-lib.sh, tests/home-launch.test.sh, tests/host-launch.test.sh, tests/owner.test.sh, tests/sandbox.test.sh, tests/serve.test.sh, tests/serve-live.sh, tests/serve-multiproject.test.sh, tests/serve-portable.test.sh, tests/worktree-pool.test.sh
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-26 — planned: docs/plans/611-harden-multi-user-host-isolation.md (autonomous `/goal` execution; resolved legacy slug migration question) · cost: unavailable · time: unavailable
