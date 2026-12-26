# Issue #611 — implement

| | |
|---|---|
| Issue | [#611](https://github.com/kbajpai/codeo/issues/611) — Harden multi-user host isolation: hash owner_slug, credential-safe --override, GCP guard, worktrees, and pool SSH hygiene |
| Branch | `feat/611-harden-multi-user-host-isolation` |
| Updated | 2026-12-26 |

## Where this stands

Implementation complete across all container templates, managed host scripts, GCP guard, doctor SSH probes, documentation, changelog, and regression tests. Proceeding to `/codeo:qc`.

## Questions

None.

## Outcome

### Implemented Changes

1. **Collision-free `owner_slug`, labeled credential volumes, and credential-safe `--override`:**
   - Updated `owner_slug()` across `templates/containers/.devcontainer/codeo-container.sh`, `codeo-worktree.sh`, `codeo-serve.sh`, `codeo-pool.sh`, `codeo`, `templates/containers/.sbx/codeo-sandbox.sh`, and `tests/serve-live.sh` to `<prefix15>-<sha8>` (deterministic 8-hex-char SHA-256 of the full lowercased GitHub login, portable across `sha256sum` and `shasum -a 256`, max 24 chars), with `legacy_owner_slug()` owner-verified fallback for existing unhashed containers/volumes/worktrees/sandboxes.
   - Added `ensure_cred_volume()` in `templates/containers/.devcontainer/codeo-container.sh` to create credential volumes (`gh`, `git`, `gemini`, `home-git`, `home-gemini`) with `codeo.owner=<login>` and `codeo.kind=credentials` labels and verify `codeo.owner` before mounting (refusing unlabeled or foreign-owned volumes).
   - Hardened `--override` in `codeo-container.sh`: `rebuild --override` always mounts the **caller's** credential and cache volumes and labels the rebuilt container for the caller; `shell --override` and `open --override` (`check_override_cred_mounts`) inspect mounts and refuse entry into containers holding another owner's credential volumes or bind mounts at credential paths (failing closed if mounts cannot be inspected).
   - Added owner namespacing (`<codename>-<slug>-<N>`), `0700`/`0600` metadata/clones under `umask 077`, and fail-closed `owner_gate` with `--override` to `templates/containers/.sbx/codeo-sandbox.sh` and `templates/containers/.devcontainer/codeo` (`rm` / `shell` / `open` sandbox handling).

2. **Worktree & GCP guard hardening:**
   - Updated `templates/containers/.devcontainer/codeo-worktree.sh` to create the worktree root, bare mirror, and owner-scoped `<codename>-<slug>-<N>` worktrees under `umask 077` (`0700` dirs, `0600` `.meta-*`), enforce `owner_gate` on `check`, support owner-verified legacy fallback, and harden `git_run_auth` with `-c core.hooksPath=/dev/null -c core.fsmonitor=false -c http.proxy= -c http.sslVerify=true`.
   - Hardened GCP guard in `templates/containers/.devcontainer/codeo-container.sh` and `.devcontainer/scripts/gcp-guard.sh`: last-wins `envFile` parsing with leading whitespace support and `CLOUDSDK_ACTIVE_CONFIG_NAME`, canonicalized parent-directory symlink checks (`check_envfile_path`) so nested symlinks cannot escape the checkout, service-account/ADC JSON key detection and `project_id` inspection, default `readonly: true` on GCP credential/config host mounts when `readonly` is omitted, and `git ls-remote --symref origin HEAD` fallback in `gcp-guard.sh` (never reading working-tree `baseBranch`).

3. **SSH, pool, serve, and log hygiene:**
   - Passed `-o ForwardAgent=no -o ClearAllForwardings=yes` on all SSH invocations across `codeo-serve.sh`, `codeo-pool.sh`, `codeo`, `.devcontainer/scripts/home-launch.sh`, and `scripts/doctor.sh`; added `-F /dev/null` and `--` in `home-launch.sh`; validated `pool.conf` fields and added `--` in `upd_drift_summary` (`codeo`) and `gate_host` (`scripts/doctor.sh`).
   - Enforced `umask 077` (`0700` dirs, `0600` files) for `serve_home`, `serve.*`, `pool.*`, and `docker-config/*` in `codeo-serve.sh` and `codeo-pool.sh`.
   - Replaced `$home_image` in `codeo-serve.sh` and `codeo-pool.sh` serve-key volume helpers (`volume_check`, `write_volume`, `sync`, `public_key`, `wipe_volume`) with a minimal digest-pinned utility image (`ubuntu:26.04@sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd`), and stored `id_ed25519.pub` in the volume for pool worker deauthorization.
   - Updated `codeo serve uninstall` (`cmd_uninstall`) to wipe and remove all `<project>-serve-<slug>` volumes tracked in `serve-projects.conf` and deauthorize the controller key on reachable pool workers (warning clearly for unreachable workers).
   - Inlined `codeo-track.sh`'s broader credential redaction rules (`redact_stream` / `redact_line`) into `codeo-container.sh`, `codeo-serve.sh`, `codeo-sandbox.sh`, and `codeo` build/start/command logs (Bash 3.2 and BSD `sed` portable).
   - Stamped and synced all container templates (`scripts/containers.sh --stamp && scripts/containers.sh --force && scripts/containers.sh --check`), updated `docs/configuration.md` and `changelog.d/611.md`, and added/updated regression tests across all affected suites.

## Log

- 2026-12-26 — implemented all multi-user host isolation hardening requirements, synced container templates, updated docs, changelog, and regression test suites · cost: unavailable · time: unavailable
