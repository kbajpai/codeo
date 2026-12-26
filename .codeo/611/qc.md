# Issue #611 — qc

| | |
|---|---|
| Issue | [#611](https://github.com/kbajpai/codeo/issues/611) — Harden multi-user host isolation: hash owner_slug, credential-safe --override, GCP guard, worktrees, and pool SSH hygiene |
| Branch | `feat/611-harden-multi-user-host-isolation` |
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
| Two distinct GitHub logins sharing a 24-char prefix produce distinct `owner_slug` values, and credential volumes verify `codeo.owner` labels before mounting. | met | `owner_slug()` in `templates/containers/.devcontainer/codeo-container.sh`, `codeo-worktree.sh`, `codeo-serve.sh`, `codeo-pool.sh`, `codeo`, `templates/containers/.sbx/codeo-sandbox.sh`, and `tests/serve-live.sh` appends an 8-hex-char SHA-256 of the full lowercased GitHub login (`<prefix15>-<sha8>`, max 24 chars, portable `sha256sum`/`shasum -a 256`), with owner-verified `legacy_owner_slug()` fallback. `ensure_cred_volume()` in `codeo-container.sh` labels (`codeo.owner`, `codeo.kind=credentials`) and verifies `codeo.owner` before mounting `gh`, `git`, `gemini`, `home-git`, and `home-gemini` volumes (refusing unlabeled or foreign-owned volumes). Verified by `tests/owner.test.sh` and `tests/cmd-mode.test.sh`. |
| `--override` never mounts another user's `gh`/`git`/`.gemini` credential volumes into a rebuilt container or allows `shell --override` into another user's credentialed container. | met | `templates/containers/.devcontainer/codeo-container.sh` always mounts the caller's credential/cache volumes and labels the rebuilt container for the caller on `rebuild --override`, and `check_override_cred_mounts()` fails closed on `shell --override` and `open --override` whenever the target container mounts foreign credential volumes or bind mounts at credential destinations. Verified by `tests/owner.test.sh`. |
| `codeo-worktree.sh` creates `0700` owner-scoped worktrees with sanitized git execution, and `.sbx/codeo-sandbox.sh` enforces owner namespacing. | met | `templates/containers/.devcontainer/codeo-worktree.sh` creates its root, bare mirror, and `<codename>-<slug>-<N>` worktrees under `umask 077` (`0700` dirs, `0600` `.meta-*`), enforces `owner_gate` on `check`, and hardens `git_run_auth` with `-c core.hooksPath=/dev/null -c core.fsmonitor=false -c http.proxy= -c http.sslVerify=true`. `templates/containers/.sbx/codeo-sandbox.sh` and `templates/containers/.devcontainer/codeo` enforce owner-scoped sandbox names (`<codename>-<slug>-<N>`), `0700`/`0600` permissions, and fail-closed `owner_gate` with `--override`. Verified by `tests/worktree-pool.test.sh`, `tests/sandbox.test.sh`, `tests/host-launch.test.sh`, and `tests/codeo-command-rm.test.sh`. |
| GCP guard tests cover last-wins `envFile`, nested symlink `envFile`, custom service-account JSON mounts, read-only GCP mounts, and unset `origin/HEAD` without trusting working-tree `baseBranch`. | met | `templates/containers/.devcontainer/codeo-container.sh` and `.devcontainer/scripts/gcp-guard.sh` implement last-wins `envFile` parsing with leading whitespace and `CLOUDSDK_ACTIVE_CONFIG_NAME`, canonicalized parent-directory symlink checks (`check_envfile_path`), service-account/ADC JSON `project_id` inspection, default `readonly: true` on GCP credential/config host mounts, and `git ls-remote --symref origin HEAD` fallback without trusting working-tree `baseBranch`. Verified by `tests/container-runtime.test.sh` and `tests/container-config.test.sh`. |
| Pool/serve SSH calls pass `ForwardAgent=no` and `ClearAllForwardings=yes`, `serve.*`/`pool.*` files are mode `0600`, and `codeo serve uninstall` cleans secondary project serve volumes and deauthorizes pool workers. | met | All pool/serve/doctor SSH calls in `codeo-serve.sh`, `codeo-pool.sh`, `codeo`, `.devcontainer/scripts/home-launch.sh` (plus `-F /dev/null` and `--`), and `scripts/doctor.sh` pass `-o ForwardAgent=no -o ClearAllForwardings=yes`, with `pool.conf` validation and `--` in `upd_drift_summary` and `doctor.sh`. `serve_home` (`0700`) and `serve.*`/`pool.*`/`docker-config/*` (`0600`) are created under `umask 077`, serve key volume operations use a digest-pinned minimal `ubuntu:26.04@sha256:...` utility image, `codeo serve uninstall` wipes/removes secondary project serve volumes from `serve-projects.conf` and deauthorizes reachable pool workers (warning clearly for unreachable workers), and `codeo-container.sh`/`codeo-serve.sh`/`codeo-sandbox.sh`/`codeo` apply `codeo-track.sh`'s broader credential redaction rules. Verified by `tests/serve.test.sh`, `tests/serve-multiproject.test.sh`, `tests/serve-portable.test.sh`, `tests/codeo-pool.test.sh`, `tests/home-launch.test.sh`, `tests/codeo-command.test.sh`, `tests/codeo-command-go-done-serve.test.sh`, `tests/codeo-command-update-2.test.sh`, and `tests/doctor-3.test.sh`. |
| `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass. | met | All four checks ran cleanly against the final tree (`scripts/containers.sh --check` exit 0, `tools/shellcheck.sh` exit 0, `tests/mac-check.sh` 30/30 `all cases passed`, `tests/run.sh` 171/171 `all cases passed`). |

#### Verification Commands

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 (all container templates stamped and matched) |
| `bash tools/shellcheck.sh` | exit 0 (zero warnings) |
| `bash tests/mac-check.sh` | exit 0 (30/30 portability suites passed; `all cases passed`) |
| `bash tests/run.sh` | exit 0 (171/171 suites passed; `all cases passed`) |
| `bash scripts/dossier-check.sh .codeo/611` | exit 0 (zero FAIL findings) |
| `bash scripts/overlap.sh --outside 611 --base origin/main` | exit 0 (empty output — zero files outside plan footprint) |

#### Findings

Blocking findings: none.

Non-blocking notes:
- Verified Bash 3.2 and macOS/BSD portability (including `tests/mac-check.sh`, `tests/gnu-free.test.sh`, `tests/serve-portable.test.sh`, and `tests/cmd-mode.test.sh`).
- Verified `tests/git-env.test.sh`, `tests/env-docs.test.sh`, `tests/pipefail-safe.test.sh`, and `scripts/qc-verdict.sh` archived simulation.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — qc round 1: all acceptance criteria met, zero blocking findings, all 171 test suites and lint/portability/dossier/footprint checks pass · cost: unavailable · time: unavailable
