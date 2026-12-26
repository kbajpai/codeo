# Plan: SHA-pin GitHub Actions, enforce `plugin.sha`, pin `superpowers`, and fail closed on release checksums (#618)

## Goal

Close remaining software supply-chain pinning gaps across workflows, plugin installation, third-party `obra/superpowers`, release checksum verification, and container `agy` installation:
1. Pin all GitHub Actions in repo and shipped workflows to verified 40-character commit SHAs, checked by `tools/pins.sh`.
2. Require `plugin.sha` (40 lowercase hex chars) and strict `^v[0-9]+\.[0-9]+\.[0-9]+$` ref syntax whenever plugin pinning is enabled (`templates/workflows/qc-verdict.yml`, `templates/workflows/ci.yml`, `scripts/doctor.sh`, `.devcontainer/scripts/plugins.sh`), read `plugin.repo`/`plugin.ref`/`plugin.sha` exclusively from `origin/<base>:.codeo/config.json` in `plugins.sh`, verify the installed Claude marketplace commit SHA after `claude plugin marketplace add`, add `plugin.sha` to `codeo`'s own `.codeo/config.json`, and provide `tools/release.sh pin-sha` + publish hand-off guidance without circular SHA issues.
3. Pin third-party `obra/superpowers` to an explicit release tag (`v7.1.0`) and verified commit SHA (`522986dabe61efd8bee711a6ffe30df679cf6195`) across `install.sh`, `.devcontainer/scripts/plugins.sh`, and `tools/pins.sh`.
4. Fail closed on `SHA256SUMS` HTTP 404 for releases `>= v1.0.12` in `install.sh` and `codeo update`, fail closed when `install.sh` is absent from `SHA256SUMS` during `upd_sync_plugin`, and verify the installed `agy` binary's SHA-512 after `agy install` in all three Dockerfiles.

## Decisions

1. **GitHub Actions SHA pins (`actions/checkout`):**
   - Pin every `uses: actions/checkout@v7` across `.github/workflows/ci.yml`, `.github/workflows/qc-verdict.yml`, `templates/workflows/ci.yml`, and `templates/workflows/qc-verdict.yml` to `actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7` (resolved from `git ls-remote https://github.com/actions/checkout refs/tags/v7`).
   - Extend `tools/pins.sh check` to validate that every non-comment `uses:` in `.github/workflows/*.yml` and `templates/workflows/*.yml` (when present under `PINS_ROOT`) uses a 40-character lowercase hex commit SHA (local `./...` actions exempt) and that all `actions/checkout@<sha>` references agree across workflows.

2. **Enforce `plugin.sha`, strict semver tags, private-fork auth, and `origin/<base>` trust:**
   - **Workflow templates (`templates/workflows/qc-verdict.yml`, `templates/workflows/ci.yml`):**
     - Require `plugin.ref` to match `^v[0-9]+\.[0-9]+\.[0-9]+$`.
     - Require `plugin.sha` to be present and match `^[0-9a-f]{40}$` (failing closed when omitted or malformed).
     - Fetch `refs/tags/$ref` explicitly (preventing branch-name hijacking), peel `FETCH_HEAD^{commit}`, and fail closed on any mismatch against `plugin.sha`.
     - Support private forks in `plugin.repo` via optional secret `CODEO_PLUGIN_TOKEN: ${{ secrets.CODEO_PLUGIN_TOKEN }}` in step `env:` passed only through `GIT_CONFIG_COUNT`/`GIT_CONFIG_KEY_0`/`GIT_CONFIG_VALUE_0` (`http.https://github.com/.extraheader`), never interpolated into `run:` or `git -c`.
   - **`scripts/doctor.sh` (`plugin-allow`) and `tests/plugin-allow.tsv`:**
     - When pinning is enabled (`plugin.repo` and `plugin.ref` set), require `plugin.sha` to be present and 40 lowercase hex chars; fail closed when omitted (`plugin.sha is required when plugin.ref is set`) or malformed (`plugin.sha is not 40 hex characters`) or mismatched against the tag's peeled commit (remove advice to drop `plugin.sha`). Offline/unreachable tag lookup remains `unverified` so air-gapped `doctor.sh` does not spuriously fail.
   - **`.codeo/config.json` and `tools/release.sh` (non-circular SHA lifecycle):**
     - Add `"sha": "d3ae541f47f47d43abcd70adfcf5de4c2513a3f4"` to `kbajpai/codeo`'s `.codeo/config.json` matching tag `v1.10.0`.
     - Because a release commit's SHA-1 cannot contain its own SHA-1, `tools/release.sh prepare vX.Y.Z` continues removing the stale `plugin.sha` of the previous tag when bumping `plugin.ref` to `vX.Y.Z`.
     - Add `tools/release.sh pin-sha vX.Y.Z` to resolve `refs/tags/vX.Y.Z^{commit}` (locally or from `origin`), verify `.codeo/config.json` `plugin.ref == vX.Y.Z`, and write `.plugin.sha` atomically; `tools/release.sh publish vX.Y.Z` emits the resolved `plugin.sha` and `bash tools/release.sh pin-sha vX.Y.Z` hand-off step (and `docs/release-checklist.md` documents it).
   - **`.devcontainer/scripts/plugins.sh`:**
     - Read `plugin.repo`, `plugin.ref`, and `plugin.sha` strictly from `origin/<base>:.codeo/config.json` (never from the untrusted working tree `.codeo/config.json`).
     - Validate `repo`, `plugin.allow`, `ref` (`^v[0-9]+\.[0-9]+\.[0-9]+$`), required 40-char `sha`, and `git ls-remote` peeled tag SHA == `plugin.sha`.
     - After `claude plugin marketplace add "$repo@$ref"`, read `installLocation` from `known_marketplaces.json` (default `$config_dir/plugins/marketplaces/codeo`), verify `git -C "$mp_dir" rev-parse HEAD == "$sha"`, and immediately remove the marketplace and fail closed on any mismatch or unreadable HEAD before running `claude plugin install`. Also check existing installed marketplace HEAD on re-runs so a tampered or stale clone triggers reinstall.

3. **Pin `obra/superpowers` to verified release tag + commit SHA:**
   - Pin `SUPERPOWERS_TAG=v7.1.0` and `SUPERPOWERS_SHA=522986dabe61efd8bee711a6ffe30df679cf6195` (peeled commit of `refs/tags/v7.1.0` on `https://github.com/obra/superpowers`, which ships `.claude-plugin/marketplace.json` naming marketplace `superpowers-dev` with `"source": "./"`).
   - In both `install.sh` and `.devcontainer/scripts/plugins.sh`:
     - **Claude:** verify `git ls-remote https://github.com/obra/superpowers refs/tags/$SUPERPOWERS_TAG refs/tags/$SUPERPOWERS_TAG^{}` resolves to `$SUPERPOWERS_SHA`, add `obra/superpowers@$SUPERPOWERS_TAG`, verify the cloned marketplace HEAD (`$config_dir/plugins/marketplaces/superpowers-dev` / `installLocation`) matches `$SUPERPOWERS_SHA` (removing marketplace and failing closed on mismatch), then install `superpowers@superpowers-dev`. Existing `superpowers@*` installs remain detected and left alone.
     - **`agy`:** shallow-clone `https://github.com/obra/superpowers` at `--branch "$SUPERPOWERS_TAG"` into a temp dir, verify `HEAD == refs/tags/$SUPERPOWERS_TAG^{commit} == $SUPERPOWERS_SHA`, then run `agy plugin install "$tmp/superpowers"`.
   - Extend `tools/pins.sh check` to verify `SUPERPOWERS_TAG` and `SUPERPOWERS_SHA` are present once, well-formed, and identical in `install.sh` and `.devcontainer/scripts/plugins.sh`.

4. **Fail closed on `SHA256SUMS` 404 (`>= v1.0.12`) and unlisted `install.sh`, plus `agy` post-install binary verification:**
   - **`install.sh`:** Since CLI installs already reject `< v1.0.12` via `cli_tag_predates_host`, any `SHA256SUMS` HTTP 404 on a CLI install now fails closed (`exit 1`, nothing changed) rather than falling back to unverified installation.
   - **`templates/containers/.devcontainer/codeo` (`codeo update`):**
     - Add `upd_tag_requires_sums` returning 0 for any release tag `>= v1.0.12` (and non-semver tags in `releases` mode).
     - In `upd_fetch_sums`, in `releases` mode (no `CODEO_RAW_URL`), fail closed on HTTP 404 when `upd_tag_requires_sums "$upd_tag"` holds (keeping branch mode for adopted repos and explicit `< v1.0.12` tags compatible).
     - In `upd_sync_plugin`, fail closed (`upd_plugin_failed=1`, refuse to execute `install.sh`) when `upd_have_sums` is set and `install.sh` is missing from `SHA256SUMS`, or when `upd_have_sums` is empty in releases mode for a `>= v1.0.12` tag (without `CODEO_RAW_URL`), or on hash mismatch.
   - **Dockerfiles (`templates/containers/.devcontainer/Dockerfile`, `.devcontainer/Dockerfile`, `examples/csharp-angular/.devcontainer/Dockerfile`):**
     - After verifying `/tmp/agy.tar.gz` with `sha512sum -c -` and unpacking `/tmp/antigravity`, record `bin_sum="$(sha512sum /tmp/antigravity | awk '{print $1}')"`, install it, run `{ agy install || true; }`, and immediately verify `echo "${bin_sum}  $(readlink -f "$(command -v agy)")" | sha512sum -c -` before cleaning `~/.gemini` and running `agy --version`.
     - Extend `tests/image-verify.test.sh` to enforce `agy`'s post-install binary check with mutation tests mirroring Claude's.

## Tasks

1. **Workflows & `tools/pins.sh`:**
   - Pin `actions/checkout` to `3d3c42e5aac5ba805825da76410c181273ba90b1 # v7` in `.github/workflows/{ci,qc-verdict}.yml` and `templates/workflows/{ci,qc-verdict}.yml`.
   - Harden `templates/workflows/qc-verdict.yml` and `templates/workflows/ci.yml` (`plugin.ref` semver check, required 40-char `plugin.sha`, `refs/tags/$ref`, optional `CODEO_PLUGIN_TOKEN`).
   - Extend `tools/pins.sh check` to validate workflow action SHA pins and `SUPERPOWERS_TAG`/`SUPERPOWERS_SHA` agreement across `install.sh` and `.devcontainer/scripts/plugins.sh`.
2. **`plugin.sha`, `doctor.sh`, `plugins.sh`, `tools/release.sh`:**
   - Add `plugin.sha` to `.codeo/config.json`.
   - Require `plugin.sha` in `scripts/doctor.sh` `plugin-allow` and update `tests/plugin-allow.tsv`.
   - Refactor `.devcontainer/scripts/plugins.sh` to read `plugin.repo`/`ref`/`sha` from `origin/<base>:.codeo/config.json`, require `plugin.sha`, verify Claude marketplace `HEAD` commit after `marketplace add`, and pin `obra/superpowers` for both Claude and `agy`.
   - Add `tools/release.sh pin-sha` and post-publish hand-off output.
3. **`install.sh`, `codeo update`, and Dockerfiles:**
   - Pin `obra/superpowers` (`SUPERPOWERS_TAG` + `SUPERPOWERS_SHA`) in `install.sh` for both Claude and `agy`.
   - Fail closed on `SHA256SUMS` 404 (`>= v1.0.12`) in `install.sh` and `templates/containers/.devcontainer/codeo`, and fail closed on missing/mismatched `install.sh` in `upd_sync_plugin`.
   - Add post-install `sha512sum -c -` verification for `agy` in all three Dockerfiles.
   - Update `templates/containers/.devcontainer/codeo.1`, run `bash tools/man-embed.sh`, and run `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
4. **Tests, docs, and changelog:**
   - Update and add comprehensive tests across `tests/ci-workflow.test.sh`, `tests/gate-suites.test.sh`, `tests/rulesets-portable.test.sh`, `tests/pins.test.sh`, `tests/image-verify.test.sh`, `tests/agy-image.test.sh`, `tests/devcontainer.test.sh`, `tests/doctor-2.test.sh`, `tests/doctor-3.test.sh`, `tests/install.test.sh`, `tests/fixtures/codeo-command-lib.sh`, `tests/codeo-command-update-2.test.sh`, and `tests/release.test.sh`.
   - Update `docs/installing.md`, `docs/updating.md`, `docs/container-templates.md`, `docs/release-checklist.md`, and add `changelog.d/618.md`.
5. **Verification & QC:**
   - Run `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash scripts/dossier-check.sh .codeo/618`, `bash scripts/overlap.sh --outside 618 --base origin/main`, `bash tests/mac-check.sh`, and full `bash tests/run.sh` in a clean detached environment.
