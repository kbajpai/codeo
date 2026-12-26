# Issue #618 — implement

| | |
|---|---|
| Issue | [#618](https://github.com/kbajpai/codeo/issues/618) — SHA-pin GitHub Actions, enforce plugin.sha, pin superpowers, and fail closed on release checksums |
| Step | implement |
| Branch | `feat/618-sha-pin-github-actions-enforce` |
| Owner | `kbajpai` |
| Base | `main` at `64b870a537097ce99fa2894b10c565babdaa8282` |
| Started | 2026-12-26 |

## Where this stands

Implementation complete; running full verification suite and QC checks.

## Questions

None.

## Outcome

Implemented all supply-chain pinning and fail-closed verification requirements from the approved plan:
1. **GitHub Actions 40-char SHA pinning:**
   - Replaced all `actions/checkout@v7` uses in `.github/workflows/ci.yml`, `.github/workflows/qc-verdict.yml`, `templates/workflows/ci.yml`, and `templates/workflows/qc-verdict.yml` with `actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7`.
   - Extended `tools/pins.sh check` to validate 40-char SHA pinning and cross-workflow action SHA agreement for `.github/workflows/*.yml` and `templates/workflows/*.yml`, and `SUPERPOWERS_TAG`/`SUPERPOWERS_SHA` agreement across `install.sh` and `.devcontainer/scripts/plugins.sh`.
2. **`plugin.sha` enforcement and `origin/<base>` trust:**
   - Required 40-char `plugin.sha`, strict `^v[0-9]+\.[0-9]+\.[0-9]+$` `plugin.ref`, explicit `refs/tags/$ref` fetch, and optional `CODEO_PLUGIN_TOKEN` auth (via `env:` + `GIT_CONFIG_COUNT=1`) in `templates/workflows/qc-verdict.yml` and `templates/workflows/ci.yml`.
   - Required 40-char `plugin.sha` in `scripts/doctor.sh` (`plugin-allow`) and `.devcontainer/scripts/plugins.sh` (synchronized via `tests/plugin-allow.tsv`).
   - Added `"sha": "d3ae541f47f47d43abcd70adfcf5de4c2513a3f4"` for `v1.10.0` in `.codeo/config.json`, added `tools/release.sh pin-sha vX.Y.Z`, and emitted the `pin-sha` hand-off in `tools/release.sh publish`.
   - Updated `.devcontainer/scripts/plugins.sh` to read `plugin.repo`, `plugin.ref`, and `plugin.sha` exclusively from `origin/<base>:.codeo/config.json` and to verify the installed Claude marketplace `HEAD` commit SHA immediately after `claude plugin marketplace add` (removing the marketplace and failing closed on mismatch).
3. **`obra/superpowers` pinning, `SHA256SUMS` fail-closed, and `agy` post-install verification:**
   - Pinned `obra/superpowers` to `SUPERPOWERS_TAG=v7.1.0` and `SUPERPOWERS_SHA=522986dabe61efd8bee711a6ffe30df679cf6195` in `install.sh` and `.devcontainer/scripts/plugins.sh` (verified remotely + marketplace `HEAD` for Claude Code; verified tag + clone `HEAD` for `agy`).
   - Hardened `install.sh` and `templates/containers/.devcontainer/codeo` (`codeo update`) to fail closed on `SHA256SUMS` HTTP 404 for releases `>= v1.0.12`, and hardened `upd_sync_plugin` to fail closed if `install.sh` is unlisted or mismatched in `SHA256SUMS`.
   - Added post-install SHA-512 verification of the installed `agy` binary on `PATH` after `{ agy install || true; }` in `templates/containers/.devcontainer/Dockerfile`, `.devcontainer/Dockerfile`, and `examples/csharp-angular/.devcontainer/Dockerfile`.
   - Embedded updated `codeo.1` (`tools/man-embed.sh`), stamped and regenerated container files (`scripts/containers.sh --stamp && --force && --check`), updated documentation (`docs/installing.md`, `docs/updating.md`, `docs/container-templates.md`, `docs/release-checklist.md`), and added `changelog.d/618.md`.

## Log

- 2026-12-26 — implemented #618 and updated tests/docs · cost: unavailable · time: unavailable
