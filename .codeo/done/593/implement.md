# Issue #593 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/593 |
| Branch | `feat/593-suite-driven-gate-and-ci` |
| Updated | 2026-12-24 |

## Where this stands

Implemented and verified after addressing all 9 QC Round 1 blocking findings and non-blocking findings #1–#6 and #8. Ready for QC Round 2 verification.

## Questions

None.

## Notes

- Verified `scripts/gate.sh` and `scripts/gate-mac.sh` contain zero hardcoded references to `tools/shellcheck.sh`, `scripts/containers.sh`, `tests/run.sh`, or `tests/mac-check.sh`.

## Outcome

**Built.**
- `lib/config-keys.tsv`, `lib/env.sh`, `scripts/scope.sh`:
  - Added `suites.[].runner` (`host|container|macos`), `suites.[].preflight`, and `suites.[].cacheDirs[]`.
  - Added `--config <file>` to `scripts/scope.sh` so callers evaluate `suites[]` and `skipGlobs` from a trusted base-branch config while diffing inside a trial merge worktree.
- `scripts/gate.sh`, `scripts/gate-mac.sh`:
  - Replaced hardcoded gate array and repo-specific checks with generic suite-driven execution: always runs the installed plugin's `$GATE_ROOT/scripts/qc-verdict.sh`, filters suites from trusted base-branch `.codeo/config.json` via `scope.sh --config`, skips unmatched suites (skipping SSH dispatch to `gate.macHost` when no `macos` suite matches), and supports `host` (with trusted base-branch `preflight`), `container` (Docker image build/reuse, non-privileged `container.*` resource limits, per-gate Compose sidecars from base-branch `container.composeFile`, teardown on exit/TERM), and `macos` (tar stream with `suites.tsv`, persistent `cacheDirs` under `XDG_CACHE_HOME/codeo-gate/<repo>/<suite>/` with fresh git checkouts per PR, and preserved exit classification).
- `.codeo/config.json`, `tools/shellcheck.sh`:
  - Added `--check-host` to `tools/shellcheck.sh` and migrated `kbajpai/codeo` onto the 4 generic suites (`containers`, `shellcheck`, `tests`, `mac`).
- `scripts/run-suites.sh`, `templates/workflows/qc-verdict.yml`:
  - Shipped generic `scripts/run-suites.sh` (`--base/--head`, `--suite`, `--runner`, `--config`, `--dry-run`) and portable `templates/workflows/qc-verdict.yml` fetching the pinned plugin from `.codeo/config.json` (`plugin.repo`, `plugin.ref`, optional `plugin.sha`).
- `scripts/doctor.sh`:
  - Updated `gate` and `suites` rows to check only the prerequisites required by the project's configured runners and suites (`docker` only for `container` suites, `tar`/`ssh` when `macMode != off`, `preflight` for `host` suites that declare one, skipping host `PATH` checks for `container`/`macos` suite commands).
- `tests/gate-suites.test.sh`, `tests/fixtures/gate-lib.sh`, `tests/{gate,gate-mac,doctor-3,codeo-command}.test.sh`, `docs/{gate,configuration}.md`, `changelog.d/593.md`.

**Build.** Suite `tests`, build command `true`: exit 0.

**Test evidence.** `bash scripts/containers.sh --check` exit 0, `bash tools/shellcheck.sh` exit 0, `bash tests/scope.test.sh` exit 0, `bash tests/gate-suites.test.sh` exit 0, `bash tests/review-docs.test.sh` exit 0, `bash tests/env-docs.test.sh` exit 0, `bash tests/script-help.test.sh` exit 0, `bash tests/doctor.test.sh` exit 0, `bash tests/doctor-3.test.sh` exit 0, `bash tests/gate-mac.test.sh` exit 0, `bash tests/codeo-command.test.sh` exit 0, `bash tests/gate.test.sh` exit 0.

## Log

- 2026-12-24 — implemented #593 (`2a142177`), 10 targeted suites + shellcheck + containers --check green · cost: unavailable · time: unavailable
- 2026-12-24 — addressed all 9 QC Round 1 blocking findings and non-blocking #1–#6/#8 (`devcontainer.test.sh`, fail-closed `jq` suite parsing in `gate.sh`/`doctor.sh`, symlink ancestor + case-insensitive `.git`/`.codeo` + `.`/`..` hardening in `gate-mac.sh`/`gate.sh`/`doctor.sh`, Compose `--project-directory` + lowercase project/network names, separate `build`/`test` invocations via `GATE_STEP_WRAPPER`, background `SIGTERM`-interruptible `docker build`/`compose up` + `docker info` infra check + full `.devcontainer/` context hash, `FETCH_HEAD^{commit}` annotated-tag peeling in `templates/workflows/qc-verdict.yml`, `3<&-` + unknown `--suite` validation in `run-suites.sh`, `install.sh` in `mac.paths`, runner-aligned `doctor.sh` `tar`/`ssh` checks, expanded `gate-suites.test.sh`, updated docs), all 8 suites + `shellcheck` + `containers --check` green · cost: unavailable · time: unavailable
