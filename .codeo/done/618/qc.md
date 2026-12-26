# Issue #618 — qc

| | |
|---|---|
| Issue | [#618](https://github.com/kbajpai/codeo/issues/618) — SHA-pin GitHub Actions, enforce plugin.sha, pin superpowers, and fail closed on release checksums |
| Step | qc |
| Branch | `feat/618-sha-pin-github-actions-enforce` |
| Owner | `kbajpai` |
| Base | `main` at `64b870a537097ce99fa2894b10c565babdaa8282` |
| Updated | 2026-12-26 |

## Where this stands

Round 1 QC clear. Diff reviewed against `origin/main` (`64b870a537097ce99fa2894b10c565babdaa8282`), Bash 3.2 + BSD/macOS portability verified, `containers.sh --check`, `tools/pins.sh check`, `tools/shellcheck.sh`, `tests/mac-check.sh`, and the full 171-file `tests/run.sh` suite all pass. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

2026-12-26

- Graded base: `64b870a537097ce99fa2894b10c565babdaa8282`
- Diff reviewed: `git diff origin/main...HEAD` — matches `.codeo/618/plan.md` `### Footprint` with zero unintended edits outside footprint.
- Portability check: all new/changed shell constructs are Bash 3.2 and BSD/macOS portable (`tests/gnu-free.test.sh`, `tests/gnu-free-release.test.sh`, and `tests/mac-check.sh` all pass).
- Suites verified:
  - `bash scripts/containers.sh --check` — pass (all 20 managed container files `ok`)
  - `bash tools/pins.sh check` — pass (exit 0, 0 findings; verifies Dockerfile pins, workflow SHA pins, and `obra/superpowers` pins)
  - `bash tools/shellcheck.sh` — pass (exit 0, 0 warnings)
  - `bash tests/mac-check.sh` — pass (30/30 suites, `all cases passed`)
  - `bash tests/run.sh` — pass (full 171-file suite, `all cases passed`)
  - `bash scripts/dossier-check.sh .codeo/618` — pass (0 FAILs)
  - `bash scripts/overlap.sh --outside 618 --base origin/main` — pass (0 files outside footprint)
  - `bash scripts/qc-verdict.sh` (archived simulation) — pass (`round 1 clear`)

| Criterion | Verdict | Evidence |
|---|---|---|
| All shipped and repo workflows pin `actions/checkout` by 40-char commit SHA. | met | `.github/workflows/{ci,qc-verdict}.yml` and `templates/workflows/{ci,qc-verdict}.yml` pin `actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7`; enforced by `tools/pins.sh check` (`check_workflows`) and verified in `tests/ci-workflow.test.sh`, `tests/gate-suites.test.sh`, `tests/rulesets-portable.test.sh`, and `tests/pins.test.sh`. |
| `templates/workflows/qc-verdict.yml` and `plugins.sh` verify `plugin.sha` against `origin/<base>` (including after Claude plugin install) and reject non-semver refs. | met | `templates/workflows/qc-verdict.yml`, `templates/workflows/ci.yml`, `scripts/doctor.sh` (`plugin-allow`), and `.devcontainer/scripts/plugins.sh` require a 40-char `plugin.sha` and strict `^v[0-9]+\.[0-9]+\.[0-9]+$` ref; `.codeo/config.json` pins `v1.10.0` to `d3ae541f47f47d43abcd70adfcf5de4c2513a3f4`; `tools/release.sh pin-sha` updates `plugin.sha` post-tag; `plugins.sh` reads `origin/<base>:.codeo/config.json` and verifies Claude marketplace `HEAD` SHA after `marketplace add`. Verified by `tests/devcontainer.test.sh`, `tests/doctor-2.test.sh`, `tests/doctor-3.test.sh`, `tests/release.test.sh`, `tests/ci-workflow.test.sh`, and `tests/gate-suites.test.sh`. |
| `obra/superpowers` is pinned to a verified tag + commit SHA in `install.sh` and `plugins.sh`. | met | `install.sh` and `.devcontainer/scripts/plugins.sh` pin `obra/superpowers` to `v7.1.0` (`522986dabe61efd8bee711a6ffe30df679cf6195`) for both Claude Code (`obra/superpowers@v7.1.0` / `superpowers@superpowers-dev` + marketplace `HEAD` verification) and `agy` (shallow tag clone + `rev-parse HEAD` verification), tracked by `tools/pins.sh check` (`check_superpowers`). Verified in `tests/install.test.sh`, `tests/devcontainer.test.sh`, and `tests/pins.test.sh`. |
| `install.sh` and `codeo update` fail closed on missing `SHA256SUMS` or unlisted `install.sh` in release mode, and `Dockerfile` verifies `agy` post-install. | met | `install.sh` fails closed on `SHA256SUMS` HTTP 404 for CLI installs (`>= v1.0.12`); `templates/containers/.devcontainer/codeo` (`upd_tag_requires_sums`, `upd_sync_plugin`) fails closed on `SHA256SUMS` HTTP 404 for tags `>= v1.0.12` and when `install.sh` is missing/mismatched in `SHA256SUMS` during release-mode sync; `templates/containers/.devcontainer/Dockerfile`, `.devcontainer/Dockerfile`, and `examples/csharp-angular/.devcontainer/Dockerfile` verify `agy`'s post-install binary SHA-512 against the unpacked verified archive binary. Verified in `tests/install.test.sh`, `tests/codeo-command-update.test.sh`, `tests/codeo-command-update-2.test.sh`, and `tests/image-verify.test.sh`. |
| `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass. | met | All four commands ran in a clean detached environment (`SIGHUP=DEFAULT`, `setsid --wait ... </dev/null`) and exited 0 with zero failures or warnings (`containers.sh --check`: all ok; `shellcheck.sh`: 0 warnings; `mac-check.sh`: 30/30 suites passed; `run.sh`: all 171 suites passed). |

- Blocking findings: none.
- Non-blocking findings: none.
- Documentation pages changed under `docs/`: `docs/installing.md`, `docs/updating.md`, `docs/container-templates.md`, `docs/release-checklist.md` (and `templates/containers/.devcontainer/codeo.1` / `.devcontainer/codeo.1`).
- **Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — QC round 1: clear (diff inspection, Bash 3.2 portability, pins check, shellcheck, containers --check, mac-check 30/30, and full run.sh 171/171 verified); forwarded to `/codeo:close` · cost: unavailable · time: unavailable
