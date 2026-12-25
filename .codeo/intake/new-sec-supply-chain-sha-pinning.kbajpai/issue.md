# Issue — issue

## Status

Drafted for Review Gate (Phase 4 — LLM Data Boundary & Supply Chain, plan item `S10`). Approved in principle via `multi-dev-security-implementation-plan.md`; awaiting explicit per-issue Review Gate approval before GitHub creation.

- **Title:** SHA-pin GitHub Actions, enforce plugin.sha, pin superpowers, and fail closed on release checksums
- **Issue Type:** none (user-owned repository)
- **Labels:** `enhancement`
- **Priority:** `priority: medium` — Important supply-chain hardening across GitHub Actions, third-party superpowers, and plugin.sha; existing tag and binary checks provide a partial workaround until fully pinned.

## Draft Body

### Description

Close remaining software supply-chain pinning gaps by pinning all GitHub Actions to 40-character commit SHAs, enforcing `plugin.sha` and strict semver tags in `qc-verdict.yml` and `plugins.sh`, pinning third-party `obra/superpowers` by tag and commit SHA, verifying `agy` post-install binary checksums in `Dockerfile`, and failing closed when `SHA256SUMS` is missing on release installs.

### Motivation / Context

Several upstream dependencies are still resolved via mutable tags or optional hashes:
- `.github/workflows/ci.yml`, `.github/workflows/qc-verdict.yml`, and `templates/workflows/qc-verdict.yml` use mutable `actions/checkout@v7` tags (including under `pull_request_target`).
- `templates/workflows/qc-verdict.yml`, `.devcontainer/scripts/plugins.sh`, and `scripts/doctor.sh` treat `plugin.sha` as optional (and `codeo-home`'s own `.codeo/config.json` omits `plugin.sha`), while `plugins.sh` reads `plugin.ref`/`plugin.sha` from the working tree rather than `origin/<base>` and does not verify the commit SHA installed by `claude plugin marketplace add`.
- Both `install.sh` and `plugins.sh` install third-party `obra/superpowers` with zero tag, commit SHA, or checksum pin.
- `install.sh` and `codeo update` fall back to unverified installation on `SHA256SUMS` 404 (and skip `install.sh` hash verification if unlisted in `SHA256SUMS`).
- `.devcontainer/Dockerfile` re-verifies `claude`'s binary hash after `claude install` but has no post-install hash verification after `agy install`.

### Key Requirements

1. **Pin GitHub Actions to 40-character commit SHAs:**
   - Replace `actions/checkout@v7` with full commit SHA pins (`# v7`) across `.github/workflows/*.yml` and `templates/workflows/*.yml`, tracked by `tools/pins.sh`.
2. **Enforce `plugin.sha` and base-branch pin integrity:**
   - Require `plugin.sha` and strict `^v[0-9]+\.[0-9]+\.[0-9]+$` ref syntax in `templates/workflows/qc-verdict.yml` and `doctor.sh` `plugin-allow` (failing closed on mismatch or omission when pinning is enabled), and add `plugin.sha` to `codeo-home`'s `.codeo/config.json` (auto-updated by `tools/release.sh`).
   - Read `plugin.ref` and `plugin.sha` from `origin/<base>:.codeo/config.json` in `plugins.sh`, and verify the installed commit SHA after `claude plugin marketplace add`.
3. **Pin third-party `superpowers` & harden install checksums:**
   - Pin `obra/superpowers` to an explicit release tag and verified commit SHA in `install.sh`, `plugins.sh`, and `tools/pins.sh`.
   - Fail closed on `SHA256SUMS` 404 for releases `>= v1.0.12` in `install.sh` and `codeo update`, and fail closed if `install.sh` is missing from `SHA256SUMS` during `upd_sync_plugin`.
   - Add post-install SHA verification for the installed `agy` binary in `.devcontainer/Dockerfile`.

### Acceptance Criteria

- [ ] All shipped and repo workflows pin `actions/checkout` by 40-char commit SHA.
- [ ] `templates/workflows/qc-verdict.yml` and `plugins.sh` verify `plugin.sha` against `origin/<base>` (including after Claude plugin install) and reject non-semver refs.
- [ ] `obra/superpowers` is pinned to a verified tag + commit SHA in `install.sh` and `plugins.sh`.
- [ ] `install.sh` and `codeo update` fail closed on missing `SHA256SUMS` or unlisted `install.sh` in release mode, and `Dockerfile` verifies `agy` post-install.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Pinning every Ubuntu APT leaf package version or disabling runtime `claude`/`agy` auto-updates unless opted in (optional follow-up).

### Open Questions

For `/codeo:plan`:
- How should `templates/workflows/qc-verdict.yml` authenticate if an adopter hosts a private fork in `plugin.repo` (e.g., optional secret token input)?
- Should `tools/release.sh` stamp `plugin.sha` for the *previous* release or commit `plugin.ref` without circular SHA issues (since a tag commit's SHA cannot contain its own SHA)?

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `.github/workflows/ci.yml`, `.github/workflows/qc-verdict.yml`, `templates/workflows/qc-verdict.yml`
- `.devcontainer/scripts/plugins.sh`, `.devcontainer/Dockerfile`, `.devcontainer/codeo`, `install.sh`
- `tools/pins.sh`, `tools/release.sh`, `scripts/doctor.sh`, `.codeo/config.json`
