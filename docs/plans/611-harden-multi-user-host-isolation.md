# Plan: Harden Multi-User Host Isolation (#611)

## Goal

Close multi-user host, container, worktree, sandbox, GCP guard, and pool/serve SSH isolation gaps so distinct GitHub users cannot collide on ownership slugs, hijack another user's credentials via `--override`, bypass GCP project allowlists, poison host git operations in worktrees, or leak SSH agents/keys or credentials across shared and pool hosts.

## Design

### 1. Collision-Free `owner_slug`, Labeled Credential Volumes, and Credential-Safe `--override`

- **Hashed `owner_slug` (byte-identical across `codeo-container.sh`, `codeo`, `codeo-serve.sh`, `codeo-pool.sh`, `codeo-worktree.sh`, `codeo-sandbox.sh`, and `tests/serve-live.sh`):**
  - Compute `lower` via `LC_ALL=C tr '[:upper:]' '[:lower:]'`, sanitized prefix `s` via `LC_ALL=C tr -cs '[:lower:][:digit:]' '-'` (trimmed of leading/trailing `-`, non-empty check), and deterministic 8-hex-char SHA-256 of `$lower` using `sha256sum` with `shasum -a 256` fallback (bash 3.2 & macOS/Linux portable).
  - Format as `<prefix15>-<sha8>` (trimming trailing `-` on `<prefix15>`), capping total length at 24 characters so `<codename>-<slug>-<suffix>` stays within the 63-character hostname limit.
  - Provide `legacy_owner_slug` (the prior unhashed sanitization, up to 24 chars) for backward-compatible read/lookup fallback on existing single-developer hosts:
    - `resolve_name` in `codeo-container.sh` and `codeo` checks `<codename>-<hashed_slug>-<suffix>`, then `<codename>-<legacy_slug>-<suffix>` (only when `codeo.owner` matches caller via `owner_is_mine`), then bare `<codename>-<suffix>` (unowned or `owner_is_mine`).
    - `codeo-serve.sh` (`choose_image`, `do_status`, `cmd_holds`, `cmd_check`, `cmd_uninstall`), `codeo-pool.sh` (`choose_image`, `local_has`), and `codeo` (`cmd_list`, `upd_find_running_home`) perform the same owner-verified legacy fallback.
    - All newly created containers, images, volumes, worktrees, and sandboxes use the hashed `owner_slug`.
- **Labeled & verified credential volumes (`codeo-container.sh`):**
  - Add `ensure_cred_volume <vol_name> <owner>`:
    - If the volume does not exist (confirmed via `docker volume ls` to fail closed on daemon errors), create it with `--label codeo.owner=<owner> --label codeo.kind=credentials`.
    - If the volume exists, inspect `codeo.owner` via `volume_label` and refuse (fail closed) if unreadable, empty, or not matching `<owner>` (`owner_matches`).
  - Run `ensure_cred_volume` before `docker run` on `$proj_codename-gh-$cred_slug`, `$git_vol` (`codeo-home-git-*` or `codeo-git-*`), and `$gemini_vol` (`codeo-home-gemini-*` or `codeo-gemini-*`).
- **Credential-safe `--override` (`codeo-container.sh`):**
  - In `ensure_container`: ALWAYS resolve `cred_owner=$(owner_raw)` and `cred_slug=$(owner_slug "$cred_owner")` for the **caller**, never `$override_owner`. On `rebuild --override`, mount the caller's credential volumes and cache volumes, and label the rebuilt container `codeo.owner=$cred_owner` so the previous owner cannot silently re-enter a container holding the caller's credentials. Keep `check_volume` allowing `$override_owner` on the workspace volume so the caller can rebuild onto the overridden workspace.
  - In `ready_container` (covering `shell` and `open`): when `override_owner` is non-empty, inspect `.Mounts` on `$ready_name` BEFORE `commit_override` and BEFORE starting/entering the container. Fail closed if `.Mounts` cannot be inspected, or if any credential mount destination (`/home/dev/.config/gh`, `/home/dev/.config/git`, `/home/dev/.gemini`, `/home/dev/.config/codeo-serve`, `/home/dev/.config/gcloud`) is a bind mount or a volume whose `codeo.owner` does not match the caller (or is unlabelled/unreadable). Direct the caller to `codeo issue <N> <branch> --rebuild --override "<words>"`.
- **Owner namespacing & `owner_gate` in `codeo-sandbox.sh` and `codeo-worktree.sh`:**
  - `codeo-sandbox.sh`: namespace new sandboxes and host clones as `<codename>-<slug>-<N>` under `umask 077` (`0700`), record out-of-tree mode `0600` `.meta-<codename>-<slug>-<N>` (`owner`, `repo`, `issue`, `branch`), enforce `owner_gate` with fail-closed `--override <words>` via `codeo-track.sh override` (cross-repo always refused), fix `check_name` to compare `container-name.sh --docker` against `<codename>-<N>`, and support owner-verified legacy `<codename>-<N>` fallback. Update `codeo` (`detect_kind`, `cmd_list`, `cmd_issue`, `cmd_shell`, `cmd_open`, `cmd_rm`) to recognize owner-scoped sandboxes and forward `--override` to `codeo-sandbox.sh`.
  - `codeo-worktree.sh`: namespace mirrors (`.mirror-<codename>-<slug>.git`), locks (`.mirror-<codename>-<slug>.lock`), worktrees (`<codename>-<slug>-<N>`), and metadata (`.meta-<codename>-<slug>-<N>`) with `owner_slug`, with owner-verified legacy `<codename>-<N>` fallback; enforce `owner_gate` in `cmd_check` as well as `issue`/`shell`/`open`/`rm`.

### 2. Worktree & GCP Guard Hardening

- **Worktree hardening (`codeo-worktree.sh`):**
  - Run root creation (`chmod 700 "$root"`), bare mirror creation, worktree checkout, lock file writes, and metadata writes under `umask 077` (`0700` dirs, `0600` files).
  - Harden `git_run_auth` and host-side `git` calls on mirrors/worktrees with `-c core.hooksPath=/dev/null -c core.fsmonitor=false -c http.proxy= -c http.sslVerify=true`.
- **GCP guard hardening (`codeo-container.sh` + `.devcontainer/scripts/gcp-guard.sh`):**
  - `envFile` parsing (`codeo-container.sh`): replace first-match `envfile_gcp_project` with full last-wins parsing supporting leading whitespace, empty resets, bare host-pass-through keys, all three project vars (`CLOUDSDK_CORE_PROJECT`, `GOOGLE_CLOUD_PROJECT`, `GCLOUD_PROJECT`), and `CLOUDSDK_ACTIVE_CONFIG_NAME` (passed into `gcloud_dir_project`). Every non-empty active project variable must be in `cloud.gcp.allowedProjects`.
  - `envFile` canonicalized parent-directory symlink check: walk all path segments under `$top` rejecting any `-L` symlink AND verify canonical `pwd -P` of the parent directory is equal to or inside canonical `$top` in both `prepare_container_config` and `apply_container_runtime`.
  - Service-account JSON key detection + `project_id` inspection: inspect mounted files and directories (`-maxdepth 2 -name '*.json'`) in `container.mounts` (and `GOOGLE_APPLICATION_CREDENTIALS` / `CLOUDSDK_AUTH_CREDENTIAL_FILE_OVERRIDE` in `gcp-guard.sh`) for GCP credential JSON (`service_account`, `authorized_user`, `external_account`, `impersonated_service_account`, or `private_key`+`client_email`), extracting `project_id` / `quota_project_id` and failing closed if any discovered project is outside `cloud.gcp.allowedProjects` or unset with no allowed active project.
  - Default `readonly: true` on GCP mounts in `apply_container_runtime`: whenever a mount is detected as a GCP mount (gcloud dir or GCP credential JSON) and `.readonly` is omitted, default to `:ro`.
  - Unset `origin/HEAD` fallback in `.devcontainer/scripts/gcp-guard.sh`: remove working-tree `.codeo/config.json` `baseBranch` lookup; when `refs/remotes/origin/HEAD` is unset, query `GIT_TERMINAL_PROMPT=0 git -C "$root" ls-remote --symref origin HEAD` to resolve the remote default branch (defaulting to `main` only if `ls-remote` cannot answer, and failing closed instead of reading untrusted working-tree config when an `origin` remote exists).

### 3. SSH, Pool, and Log Hygiene

- **SSH hygiene:**
  - Add `-o ForwardAgent=no -o ClearAllForwardings=yes` to every SSH call in `.devcontainer/scripts/home-launch.sh`, `codeo-serve.sh`, `codeo-pool.sh`, `codeo` (`upd_drift_summary`), and `scripts/doctor.sh`.
  - Add `-F /dev/null` and `--` to every SSH call in `.devcontainer/scripts/home-launch.sh`.
  - Validate `pool.conf` fields (`wname`, `wuser`, `waddr`, `wport`) and pass `--` in `upd_drift_summary` (`codeo`), and pass `--` in `scripts/doctor.sh` SSH probe.
- **Directory/file permissions (`0700` / `0600`) & digest-pinned utility image:**
  - Create `serve_home` (`0700`) and all `serve.conf`, `serve.known_hosts`, `serve-projects.conf`, `pool.conf`, `pool.known_hosts`, `docker-config` (`0700`) / `docker-config/config.json` (`0600`) files under `umask 077`.
  - Use a minimal digest-pinned utility image (`ubuntu:26.04@sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd`, matching `Dockerfile` `UBUNTU_DIGEST`) in `codeo-serve.sh` and `codeo-pool.sh` for all serve SSH key volume operations (`install`, `has_volume`, `sync`, `uninstall`, pool `sync`, and `public_key` reading `/d/id_ed25519.pub` with fallback to `ssh-keygen -y` for older volumes), so the project's `$home_image` never mounts the private key during volume writes/wipes.
- **`codeo serve uninstall` cleanup (`codeo-serve.sh`):**
  - Read `pool.conf` and `serve-projects.conf` before deleting local files.
  - Extract the controller's public key (from `authorized_keys` / serve volume) and deauthorize it on every reachable pool worker over SSH (`-o ForwardAgent=no -o ClearAllForwardings=yes`), emitting a clear warning with manual `codeo serve deauthorize` instructions for unreachable workers.
  - Remove or wipe (via the digest-pinned utility image when in use) the primary serve volume, any legacy unhashed primary serve volume, and every `<project>-serve-<slug>` volume registered in `serve-projects.conf` (and clean up `pool.conf`, `pool.known_hosts`, `serve-projects.conf`).
- **Broader credential redaction in logs:**
  - Upgrade `redact_stream` in `codeo-container.sh`, `codeo-serve.sh`, and `codeo` (and `redact_line` / `go_capture_loop` in `codeo`, plus `do_start` / `do_start_worktree` log streaming in `codeo-serve.sh`) to apply `codeo-track.sh`'s full `redact_credentials` rules (PEM private key blocks, GitHub/AWS/Stripe/Anthropic/OpenAI/Slack/npm/PyPI tokens, JWTs, `Bearer`/`Authorization`, `Cookie`/`Set-Cookie`, key-value secret assignments, URL query/fragment tokens, URL userinfo, and 40+ hex secrets).

## Verification Plan

- Stamp and verify container templates: `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`
- Lint: `bash tools/shellcheck.sh`
- Dossier & footprint checks: `bash scripts/dossier-check.sh .codeo/611` and `bash scripts/overlap.sh --outside 611 --base origin/main`
- Portability & full test suite (clean detached env): `bash tests/mac-check.sh` and `bash tests/run.sh`
