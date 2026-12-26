# Preserve Legacy Serve Volume Compatibility and Safe Migration (#667)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Preserve seamless `v1.10.x → v1.11+` controller upgrades after `#611` hashed `owner_slug()` by adding ownership-verified legacy serve volume fallback (`<codename>-serve-<legacy_slug><sfx>`) across `codeo-serve.sh`, `codeo-pool.sh`, and `codeo-container.sh`, plus non-destructive migration on `codeo serve install` that preserves the existing SSH keypair and pool worker authorizations.

**Architecture:**
- Every legacy unhashed serve volume lookup is guarded by cryptographic ownership verification (`legacy_volume_owned`):
  1. `docker volume inspect "$vol"` succeeds.
  2. If the volume carries a non-empty `codeo.owner` label, it must match the caller's owner login (case-insensitive).
  3. The volume's public key (`/d/id_ed25519.pub` via the digest-pinned `serve_util_image`, or `ssh-keygen -y -f /d/id_ed25519` via `$home_image` for older volumes) must appear on a matching `codeo-serve` forced-command line in `${CODEO_SSH_DIR:-$HOME/.ssh}/authorized_keys`.
  4. In `codeo-serve.sh`, `serve.conf`'s `owner=` (when present) must also match the caller's owner login (case-insensitive).
- Fast path: whenever the hashed serve volume `<codename>-serve-<slug><sfx>` exists, zero extra legacy lookup or `authorized_keys` checks run.
- Safe migration: in `codeo-serve.sh cmd_install`, when `has_line` is true and the hashed volume lacks files (`! has_volume`), if a verified legacy volume exists with files (`client.conf` + `id_ed25519`), copy `/src/.` to `/dst/` via `serve_util_image` (`cp -a`, preserving permissions, UID, keypair, `known_hosts`, `client.conf`, and `pool.conf`) instead of dropping `authorized_keys` and generating a new keypair.
- Home container mount safety: in `codeo-container.sh ensure_container` (`kind == home`), if `${CODEO_SSH_DIR:-$HOME/.ssh}/authorized_keys` contains a `codeo-serve` key and the hashed serve volume is missing while a verified legacy serve volume exists, mount the legacy volume rather than letting Docker auto-create an empty hashed volume that would shadow the real key.
- Secondary project serve volumes: in `codeo-pool.sh sync_pool`, when `<project>-serve-<slug><sfx>` is absent, check `<project>-serve-<legacy_slug><sfx>` via `legacy_volume_owned` before syncing it.

**Global Constraints:**
- Maintain Bash 3.2 + BSD/macOS portability (`tests/mac-check.sh`, `tests/gnu-free*.test.sh`) and zero `shellcheck` warnings (`tools/shellcheck.sh`).
- Edit `templates/containers/.devcontainer/*` first, then run `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
- No documentation pages move: `docs/setting-up.md`, `docs/container-templates.md`, `docs/troubleshooting.md`, and `docs/uninstalling.md` already refer generically to `<codename>-serve-<owner>`.
- Multi-user isolation invariant from `#611`: a colliding unhashed legacy volume belonging to another user (not matching the caller's `authorized_keys` key or carrying a different `codeo.owner` label) must never be adopted, synced, mounted, or migrated.

## Tasks

- [ ] **Task 1: `codeo-serve.sh` legacy serve volume verification, fallback, and safe migration**
  - Update `templates/containers/.devcontainer/codeo-serve.sh`:
    - Track `legacy_serve_volume` in `init_names()`.
    - Add `volume_has_files`, `volume_pubkey`, `legacy_volume_owned`, and `choose_serve_volume`.
    - In `cmd_install`, preserve the existing keypair by migrating a verified legacy volume (`cp -a /src/. /dst/`) into `$serve_volume` instead of rotating the SSH key; also allow a lost-`serve.conf` controller check to recognize a verified legacy volume.
    - Use `choose_serve_volume` in `cmd_sync`, `controller_pubkey`, and `cmd_check` (printing `(legacy; run @CODENAME@ serve install to migrate)` when `check` resolves a legacy volume).
  - Add regression tests in `tests/serve.test.sh` covering verified fallback in `check`, safe migration without key rotation in `install`, multi-user collision refusal in `check` and `install`, and `sync` reading from a verified legacy volume.
  - Proof: `bash tests/serve.test.sh` passes with 0 failures.

- [ ] **Task 2: `codeo-pool.sh` legacy serve volume fallback for primary and secondary volumes**
  - Update `templates/containers/.devcontainer/codeo-pool.sh`:
    - Track `legacy_serve_volume` in `init_names()` and `probe_ready_check()`.
    - Add `ssh_dir`, `volume_pubkey`, `legacy_volume_owned`, and `choose_serve_volume`.
    - Call `choose_serve_volume` in `probe_ready_check()`, `sync_pool()`, and `public_key()`.
    - In `sync_pool()`, fall back to verified legacy secondary project volumes (`$pcn-serve-$plslug$psfx`) when `$pcn-serve-$pslug$psfx` is absent, skipping foreign/unverified legacy volumes.
  - Add regression tests in `tests/codeo-pool.test.sh` and `tests/serve-multiproject.test.sh`.
  - Proof: `bash tests/codeo-pool.test.sh && bash tests/serve-multiproject.test.sh` pass with 0 failures.

- [ ] **Task 3: `codeo-container.sh` home container legacy serve volume fallback**
  - Update `templates/containers/.devcontainer/codeo-container.sh`:
    - Add `serve_util_image`, `has_serve_authorized_key`, `legacy_serve_volume_owned`, and `resolve_home_serve_volume`.
    - In `ensure_container` (`kind == home`), resolve the serve volume via `resolve_home_serve_volume` so upgrading without running `codeo serve install` first does not auto-create an empty hashed volume shadowing the legacy serve volume, while refusing foreign/unverified colliding volumes and adding zero extra Docker calls when no `codeo-serve` key exists in `authorized_keys`.
  - Add regression tests in `tests/container-runtime.test.sh`.
  - Proof: `bash tests/container-runtime.test.sh && bash tests/cmd-mode.test.sh` pass with 0 failures.

- [ ] **Task 4: Stamp templates, add changelog fragment, and verify full checks**
  - Run `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
  - Add `changelog.d/667.md`.
  - Proof: `bash scripts/containers.sh --check && bash tools/shellcheck.sh && bash tests/env-docs.test.sh && bash tests/git-env.test.sh` all exit 0.
