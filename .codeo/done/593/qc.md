# Issue #593 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/593 |
| Branch | `feat/593-suite-driven-gate-and-ci` |
| Updated | 2026-12-24 |

## Where this stands

Round 2 is clear on `4f780626`. Next is `/codeo:close` / `codeo gate`.

## Questions

None.

## Notes

- Independent adversarial review (`research` subagent) ran 2 passes (`2a142177` -> `df8134fb`). All 9 Round 1 blocking findings (`tests/devcontainer.test.sh` suite selector, fail-closed `jq` suite parsing in `gate.sh`/`doctor.sh`, symlink ancestor & case-insensitive `.git`/`.codeo` & `.`/`..` hardening in `gate-mac.sh`/`gate.sh`/`doctor.sh`, lowercase Compose project/network + `--project-directory` in `$main_wt`, separate `build`/`test` invocations via `GATE_STEP_WRAPPER`, `docker info` infra check + non-symlink Dockerfile + `SIGTERM`-interruptible `docker build`/`compose up` + `.devcontainer/` context hash, annotated-tag `FETCH_HEAD^{commit}` peeling in `templates/workflows/qc-verdict.yml`, `3<&-` + unknown `--suite` validation in `scripts/run-suites.sh`, and `install.sh` in `mac.paths`) and Non-Blocking #1–#6/#8 were resolved and verified clear.
- Full Linux (`tests/run.sh`) and macOS (`tests/mac-check.sh` on `studio.lan`) suites run in `codeo gate` before merge.

## Outcome

### Round 1 — 2026-12-24

Graded base: 50d22f51a1c862ec3b298c4a84901bdad209b440

Graded commit: `df8134fb`.

#### Commands

- `bash scripts/containers.sh --check`: all 21 managed files `ok`, exit 0.
- `bash tools/shellcheck.sh`: exit 0.
- `bash tests/gate-suites.test.sh`: `all cases passed`, exit 0.
- `bash tests/scope.test.sh`: `all cases passed`, exit 0.
- `bash tests/devcontainer.test.sh`: `all cases passed`, exit 0.
- `bash tests/doctor-3.test.sh`: `all cases passed`, exit 0.
- `bash tests/gate-mac.test.sh`: `all cases passed`, exit 0.
- `bash tests/gate.test.sh`: `all cases passed`, exit 0.
- `bash tests/review-docs.test.sh`: `all cases passed`, exit 0.
- `bash tests/env-docs.test.sh`: `all cases passed`, exit 0.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| `scripts/gate.sh` contains no hardcoded `tools/shellcheck.sh`, `scripts/containers.sh --check`, `tests/run.sh`, or `tests/mac-check.sh` calls; all PR checks come from the plugin's `qc-verdict.sh` plus `.codeo/config.json` `suites[]` | met | `scripts/gate.sh`, `scripts/gate-mac.sh`, `t_gate_has_no_hardcoded_codeo_checks`, `t_adopted_repo_uses_plugin_qc_verdict_without_repo_copy` |
| A PR touching only a subset of paths runs only matching `suites[]` (via `scope.sh`); a PR that does not match a `macos` suite's `paths` skips SSH dispatch to `gate.macHost` and succeeds without touching the Mac | met | `scripts/scope.sh --config`, `run_gates` in `scripts/gate.sh`, `t_path_scoping_skips_unmatched_suites_and_skips_macos_ssh` |
| Suites configured with `runner: "container"` build and test inside the project's container image (and Compose sidecars if configured) on the Linux gatekeeper and report pass/fail, logs, and live progress cleanly | met | `gate_run_container_suite`, `gate_run_bg`, `gate_container_teardown` in `scripts/gate.sh`, `t_container_runner_builds_runs_compose_and_cleans_up` |
| Suites configured with `runner: "macos"` run the suite's configured commands on `gate.macHost` over SSH, preserve configured cache paths across runs without leaking git working-tree state between PRs, and retain `gate-mac.sh` infrastructure vs test-failure exit classification | met | `scripts/gate-mac.sh` (`ancestors_safe`, `valid_cache_rel`, persistent `XDG_CACHE_HOME/codeo-gate/<repo>/<suite>/`, exit mapping), `tests/gate-mac.test.sh`, `t_macos_runner_custom_commands_persistent_cache_and_zero_git_leak` |
| `kbajpai/codeo` itself passes its full local `codeo gate` (Linux + `studio.lan` macOS) using the generic suite-driven engine | met | `.codeo/config.json` (`containers`, `shellcheck`, `tests`, `mac`), `tools/shellcheck.sh --check-host`, `tests/devcontainer.test.sh`, `tests/codeo-command.test.sh`, plus full local `codeo gate` |
| The plugin ships a tested generic `scripts/run-suites.sh` and a portable `.github/workflows/qc-verdict.yml` template usable in adopted repositories without copying `scripts/qc-verdict.sh` into every repo | met | `scripts/run-suites.sh`, `templates/workflows/qc-verdict.yml`, `t_run_suites_generic_scoping_filtering_and_dry_run`, `t_portable_qc_verdict_workflow_template` |
| `/codeo:doctor` checks only the gatekeeper prerequisites required by the project's configured runners/suites | met | `scripts/doctor.sh` (`gate` and `suites` rows), `tests/doctor-3.test.sh`, `t_doctor_checks_only_configured_runner_prerequisites` |

#### Findings

None (all Round 1 review findings resolved on `df8134fb`).

#### Non-blocking notes

- `scripts/gate.sh`: pre-seeding `seen_keys=([qc_verdict]=qc-verdict [mac]=mac [review]=review)` would also reject an underscore-spelled local suite named `qc_verdict` (trivial follow-up).

**Verdict: clear — forward to `/codeo:close`.**

### Round 2 — 2026-12-24

Graded base: 50d22f51a1c862ec3b298c4a84901bdad209b440

Graded commit: `4f780626`.

#### Commands

- `bash tests/doctor-cases.test.sh`: `all cases passed`, exit 0.
- `bash tests/pipefail-safe.test.sh`: `all cases passed`, exit 0.
- `bash tests/readme.test.sh`: `all cases passed`, exit 0.

#### Findings

None (fixed 3 test-harness checks caught by `codeo gate`: `gate_cfg_mac` in `doctor-3.test.sh` `helpers`, pipefail-safe `awk` in `tests/fixtures/gate-lib.sh`, and `suites[].{runner,preflight,cacheDirs}` in `tests/readme.test.sh` `known_keys`).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-24 — round 1: clear on df8134fb (after 2 independent review passes) · cost: unavailable · time: unavailable
- 2026-12-24 — round 2: clear on 4f780626 (gate fixes for `doctor-cases`, `pipefail-safe`, `readme`) · cost: unavailable · time: unavailable
