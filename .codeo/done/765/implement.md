# Issue #765 — implement

| | |
|---|---|
| Issue | #765 |
| Branch | `feat/765-feat-doctor-add-host-readiness` |
| Owner | kbajpai |
| Step | implement |
| Status | complete |

## Where this stands

Implemented all three tasks from `docs/plans/2027-01-02-765-doctor-host-readiness-and-cli.md`: the four host readiness checks in `scripts/doctor.sh`, the `codeo doctor` host CLI subcommand (with global `-p` project alias, help, completions, man page, and synced container templates), documentation updates, changelog entry, and full automated test coverage. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

### Round 1 — 2027-01-02

- **Plan executed:** `docs/plans/2027-01-02-765-doctor-host-readiness-and-cli.md`
- **Task 1 — `scripts/doctor.sh` host readiness checks:**
  - `plugin-pin`: separates installed engine version (`codeo_agy_installed_version` / `codeo_installed_version`) from running-tree fallback (`codeo_version`); warns (`⚠️`, exit 0) with engine-specific install guidance when not installed in the active engine and running from a matching tree, while preserving `fail` on mismatches.
  - `commit-signing`: when `required_signatures` is active on `baseBranch` (and excludes `codeo-claim/**` and `codeo-live/**`), inspects `git config --bool commit.gpgsign` and `git config user.signingkey` offline, warning (`⚠️`, exit 0) if unconfigured and reporting `✅` when both are configured.
  - `tools`: evaluates `.tools` on host checkouts and sandboxes as well as dev containers (preserving dev-container `❌` Dockerfile message verbatim); reports `✅` when all resolve, `❌` (exit 1) if a `host`-runner suite references a missing tool in `build`/`test`/`preflight`, and `⚠️` (exit 0) otherwise.
  - `codeo-cli`: checks host `codeo` CLI on `PATH` against `plugin.ref` on host checkouts (skipped inside dev containers and sandboxes) when container scripts exist or `codeo` is on `PATH`, reporting `✅` on match/unpinned and `⚠️` (exit 0) with install/update guidance when missing, unrecognized, or out of sync.
- **Task 2 — `codeo doctor` CLI subcommand & template sync:**
  - Updated `templates/containers/.devcontainer/codeo` (`cmd_doctor`, `help_text doctor`, overview, completion wiring, global `-p` short alias for `--project`) and `templates/containers/.devcontainer/codeo.1`.
  - Ran `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` (zero drift).
- **Task 3 — Documentation, tests, and changelog:**
  - Updated `docs/skills.md`, `docs/troubleshooting.md`, `tests/readme.test.sh`, `tests/codeo-help.test.sh`, `tests/fixtures/doctor-lib.sh`, `tests/doctor.test.sh`, `tests/doctor-3.test.sh`; added `tests/codeo-doctor-cli.test.sh` and `changelog.d/765.md`.
- **Verification (all exit 0):**
  - `tests/doctor.test.sh`, `tests/doctor-2.test.sh`, `tests/doctor-3.test.sh`, `tests/doctor-cases.test.sh`
  - `tests/codeo-doctor-cli.test.sh`, `tests/codeo-help.test.sh`, `tests/codeo-command.test.sh`, `tests/readme.test.sh`
  - `tests/agy-host-mode.test.sh`, `tests/init.test.sh`, `tests/man-embed.test.sh`, `tests/env-docs.test.sh`, `tests/template-manifest.test.sh`, `tests/gnu-free.test.sh`, `tests/pipefail-safe.test.sh`, `tests/system-path.test.sh`, `tests/changelog.test.sh`
  - `tools/shellcheck.sh` and `scripts/containers.sh --check`

### Round 2 — 2027-01-02

(send-back from close.md round 2)

- Fixed all `tests/manpage.test.sh` gate failures:
  - Added `doctor` to `commands` and `case_commands_are_grouped` in `tests/manpage.test.sh` (and added `tests/manpage.test.sh` to `.codeo/765/plan.md`'s `### Footprint`).
  - Added `-p` to the `--project` tag line and added `--markdown`, `--run-probes`, and `--team` entries to `.SH OPTIONS` in `templates/containers/.devcontainer/codeo.1`.
  - Wrapped line 1304 (`CLAUDE_CONFIG_DIR`) in `templates/containers/.devcontainer/codeo.1` to <= 80 bytes.
  - Re-ran `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` (zero drift).
- Verification (all exit 0): `tests/manpage.test.sh`, `tests/man-embed.test.sh`, `tests/codeo-help.test.sh`, `tests/codeo-doctor-cli.test.sh`, `tools/shellcheck.sh`, `scripts/containers.sh --check`, `overlap.sh --outside 765`.

## Notes

None.

## Log

- 2027-01-02 — implemented all 3 plan tasks and passed verification suites · cost: codeo 1.15.0 · 9m · gemini-4-neon-high 19k in + 500k cached / 997 out · time: model 0m01s · tools 0m17s · network 0m00s · engineer 0m00s · idle 9m10s · wall 9m28s · on unrecorded
- 2027-01-02 — round 2: fixed codeo.1 options/line-length and tests/manpage.test.sh · cost: codeo 1.15.0 · 34m · gemini-4-neon-high 140k in + 6.8M cached / 19k out · gemini-helium-tiered-xhigh 136k in + 1.6M cached / 19k out · time: model 4m15s · tools 1m27s · network 1m09s · engineer 0m00s · idle 27m36s · wall 34m27s · on unrecorded
