# Issue #618 — plan

| | |
|---|---|
| Issue | [#618](https://github.com/kbajpai/codeo/issues/618) — SHA-pin GitHub Actions, enforce plugin.sha, pin superpowers, and fail closed on release checksums |
| Step | plan |
| Branch | `feat/618-sha-pin-github-actions-enforce` |
| Owner | `kbajpai` |
| Base | `main` at `64b870a537097ce99fa2894b10c565babdaa8282` |
| Started | 2026-12-26 |

## Where this stands

Plan complete and ready for implementation. Full design in [docs/plans/618-sha-pin-actions-plugin-sha-superpowers-checksums.md](../../docs/plans/618-sha-pin-actions-plugin-sha-superpowers-checksums.md).

## Questions

### Q1 — How should `templates/workflows/qc-verdict.yml` authenticate if an adopter hosts a private fork in `plugin.repo`?
**Answer:** Pass optional `CODEO_PLUGIN_TOKEN: ${{ secrets.CODEO_PLUGIN_TOKEN }}` via the step's `env:` block and, when non-empty, supply it to `git fetch` strictly via `GIT_CONFIG_COUNT=1` / `GIT_CONFIG_KEY_0="http.https://github.com/.extraheader"` / `GIT_CONFIG_VALUE_0="AUTHORIZATION: basic ..."` (never `git -c` and never interpolated into `run:`). Public repos leave the secret unset and fetch anonymously.

### Q2 — Should `tools/release.sh` stamp `plugin.sha` for the previous release or handle `plugin.ref` without circular SHA issues?
**Answer:** A release commit's SHA-1 cannot contain itself. `tools/release.sh prepare vX.Y.Z` keeps removing the stale `plugin.sha` when bumping `plugin.ref` to `vX.Y.Z`, while `tools/release.sh pin-sha vX.Y.Z` resolves `refs/tags/vX.Y.Z^{commit}` and writes `plugin.sha` atomically after `publish` tags the commit (and `publish` prints the exact SHA and `pin-sha` command). For the already-published `v1.10.0` release on `main`, `.codeo/config.json` now records `"sha": "d3ae541f47f47d43abcd70adfcf5de4c2513a3f4"`.

## Outcome

Approved plan written to `docs/plans/618-sha-pin-actions-plugin-sha-superpowers-checksums.md`:
1. Pin `actions/checkout` across `.github/workflows/{ci,qc-verdict}.yml` and `templates/workflows/{ci,qc-verdict}.yml` to `3d3c42e5aac5ba805825da76410c181273ba90b1 # v7`, checked by `tools/pins.sh check`.
2. Enforce required 40-char `plugin.sha` and strict `^v[0-9]+\.[0-9]+\.[0-9]+$` ref syntax in `templates/workflows/qc-verdict.yml`, `templates/workflows/ci.yml`, `scripts/doctor.sh` (`plugin-allow`), and `.devcontainer/scripts/plugins.sh`. Add `plugin.sha` to `.codeo/config.json` and add `tools/release.sh pin-sha`. Read `plugin.repo`/`ref`/`sha` strictly from `origin/<base>:.codeo/config.json` in `plugins.sh` and verify installed Claude marketplace `HEAD` commit SHA after `claude plugin marketplace add`.
3. Pin `obra/superpowers` to `v7.1.0` (`522986dabe61efd8bee711a6ffe30df679cf6195`) across `install.sh`, `.devcontainer/scripts/plugins.sh`, and `tools/pins.sh check` for both Claude Code and `agy`.
4. Fail closed on `SHA256SUMS` 404 for releases `>= v1.0.12` in `install.sh` and `codeo update`, fail closed when `install.sh` is omitted from `SHA256SUMS` during `upd_sync_plugin`, and verify `agy`'s installed binary SHA-512 after `agy install` in all three Dockerfiles.

### Footprint

```
files:      .codeo/config.json, .devcontainer/Dockerfile, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/scripts/plugins.sh, .github/workflows/ci.yml, .github/workflows/qc-verdict.yml, changelog.d/618.md, docs/container-templates.md, docs/installing.md, docs/release-checklist.md, docs/updating.md, examples/csharp-angular/.devcontainer/Dockerfile, install.sh, scripts/doctor.sh, templates/containers.manifest, templates/containers/.devcontainer/Dockerfile, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/workflows/ci.yml, templates/workflows/qc-verdict.yml, tests/ci-workflow.test.sh, tests/codeo-command-update-2.test.sh, tests/codeo-command-update.test.sh, tests/devcontainer.test.sh, tests/doctor-2.test.sh, tests/doctor-3.test.sh, tests/fixtures/codeo-command-lib.sh, tests/gate-suites.test.sh, tests/image-verify.test.sh, tests/install.test.sh, tests/pins.test.sh, tests/plugin-allow.tsv, tests/release.test.sh, tests/rulesets-portable.test.sh, tools/pins.sh, tools/release.sh
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-26 — plan written for #618 · cost: unavailable · time: unavailable
