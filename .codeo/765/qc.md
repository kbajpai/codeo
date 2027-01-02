# Issue #765 — qc

| | |
|---|---|
| Issue | #765 |
| Branch | `feat/765-feat-doctor-add-host-readiness` |
| Owner | kbajpai |
| Step | qc |
| Status | complete |

## Where this stands

Round 2 QC passed with zero blocking findings after fixing `tests/manpage.test.sh` and `codeo.1`. Forwarding to `/codeo:close`.

## Questions

None.

## Outcome

### Round 1 — 2027-01-02

Graded base: a623c1680957ce2b1d564884f743da1bd84fec49

- **Sync & overlap:** `sync-main.sh --abort-on-conflict` reported branch already contains `origin/main`; `overlap.sh 765` and `overlap.sh --outside 765` printed no overlaps and no files outside footprint.
- **Scope (`scripts/scope.sh origin/main HEAD`):** `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.
- **Checks run (all exit 0):**
  - `bash scripts/containers.sh --check` — all managed files ok, zero drift
  - `bash tools/shellcheck.sh` — clean
  - `bash tests/mac-check.sh` — 33/33 files passed (`all cases passed`)
  - Targeted unit/integration suites (17 files, all `all cases passed`): `doctor.test.sh`, `doctor-2.test.sh`, `doctor-3.test.sh`, `doctor-cases.test.sh`, `codeo-doctor-cli.test.sh`, `codeo-help.test.sh`, `codeo-command.test.sh`, `readme.test.sh`, `agy-host-mode.test.sh`, `init.test.sh`, `man-embed.test.sh`, `env-docs.test.sh`, `template-manifest.test.sh`, `gnu-free.test.sh`, `pipefail-safe.test.sh`, `system-path.test.sh`, `changelog.test.sh`.
- **Independent review (`pro` subagent `QC review: #765`):** `clear` — 0 blocking findings; 8 minor non-blocking notes recorded below.

| Criterion | Status | Evidence |
|---|---|---|
| When `codeo` is not installed in the active engine's plugin directory (e.g., `~/.gemini/config/plugins/codeo` absent in `agy` mode), `doctor.sh --markdown` reports `plugin-pin` as `⚠️` noting that the plugin is not installed in that engine (with install guidance) and exits 0 rather than reporting `✅` via a silent tree fallback. | met | `scripts/doctor.sh:520-564`; verified in `tests/doctor-3.test.sh` (`doctor_markdown_has_a_plugin_pin_row`) for both `claude` and `agy` modes and `tests/agy-host-mode.test.sh` |
| On a host checkout where `.codeo/config.json` lists `.tools`, `doctor.sh --markdown` reports a `tools` row: `✅` when all resolve, `⚠️` (exit 0) when a declared tool is missing and only non-host suites are configured, and `❌` (non-zero exit) when a `host`-runner suite requires a missing tool; existing dev-container `tools` behavior is unchanged. | met | `scripts/doctor.sh:1718-1767`; verified in `tests/doctor-3.test.sh` (`doctor_tools_checks_host_checkout_with_advisory_and_host_suite_severity`, `doctor_tools_checks_sandbox_like_host`, and existing dev-container `doctor_tools_*` cases) |
| When `baseBranch` requires `required_signatures` and local git does not have commit signing configured (`commit.gpgsign` disabled/unset or `user.signingkey` unset), `doctor.sh --markdown` reports `commit-signing` as `⚠️` (exit 0) explaining that remote signing is required while local git signing is not configured; when both remote and local signing are configured, it reports `✅`. | met | `scripts/doctor.sh:1325-1341`; verified in `tests/doctor.test.sh` (`doctor_commit_signing_and_secret_scanning_advisory_checks`) |
| On a host checkout, `doctor.sh --markdown` checks the `codeo` host CLI on `PATH`, reporting `✅` when installed and matching `plugin.ref`, and `⚠️` (exit 0) with install/update guidance when missing or out of sync; the check is skipped inside dev containers and sandboxes. | met | `scripts/doctor.sh:2052-2079`; verified in `tests/doctor-3.test.sh` (`doctor_codeo_cli_checks_host_freshness_and_skips_containers`) |
| Running `codeo doctor [flags]` from a project checkout (or with `-p <project>`) invokes the resolved plugin's `scripts/doctor.sh` with flags and exit status passed through, exits 4 when the plugin cannot be found, and is documented in `codeo help`, completions, and `codeo.1`. | met | `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `.devcontainer/codeo`, `.devcontainer/codeo.1`; verified in `tests/codeo-doctor-cli.test.sh`, `tests/codeo-help.test.sh`, `tests/codeo-command.test.sh`, `tests/man-embed.test.sh` |
| Automated tests in `tests/` cover all four `doctor.sh` checks (across `claude` and `agy` modes) and the `codeo doctor` CLI subcommand, container template sync checks (`scripts/containers.sh --check`, `tests/man-embed.test.sh`) pass, and doctor documentation is updated. | met | Updated `docs/skills.md`, `docs/troubleshooting.md`, `tests/readme.test.sh`, `tests/doctor.test.sh`, `tests/doctor-3.test.sh`, `tests/codeo-help.test.sh`, `tests/fixtures/doctor-lib.sh`, added `tests/codeo-doctor-cli.test.sh`; `containers.sh --check` and `tests/man-embed.test.sh` pass |

- **Documentation & invariants:** `docs/skills.md`, `docs/troubleshooting.md`, and `codeo.1` updated cleanly; plain bash only, BSD/macOS portable, `pipefail`-safe, comment length <= 120 cols.
- **Blocking findings:** None.
- **Non-blocking findings (from independent `pro` review):**
  1. `docs/troubleshooting.md:362`: summary says `(41 entries)` vs 42 `**<name>.**` entries.
  2. `scripts/doctor.sh:23-25, 57`: top file header comment can be refreshed for `tools`, `codeo-cli`, and `plugin-pin`.
  3. `scripts/doctor.sh:1742-1763`: `tools` host-runner token scan matches argument tokens too and omits advisory-only missing tools when failing on host-runner-required tools.
  4. `scripts/doctor.sh:2060-2065`: `codeo-cli` version regex strips prerelease suffixes (`1.15.0-dev`) and ignores `codeo --version` exit status.
  5. `scripts/doctor.sh:542-563`: `plugin-pin` tree-fallback warning omits private-repo `gh api` form.
  6. `.devcontainer/codeo.1:8, 974` & `.devcontainer/codeo:1212`: overview/man synopses can also list `-p` alongside `--project`.
  7. `.devcontainer/codeo:3788, 3800`: relative `CODEO_ROOT` resolves after `cd "$proj_path"` (shared pattern with `cmd_release`).
  8. Minor test edge cases: `-p` assertion in `codeo-doctor-cli.test.sh` case 5, partial signing states, unrecognized `codeo --version` output, and `GIT_CONFIG_NOSYSTEM=1` in `doctor-lib.sh`.

**Verdict: clear — forward to `/codeo:close`.**

### Round 2 — 2027-01-02

Graded base: a623c1680957ce2b1d564884f743da1bd84fec49

- **Sync & overlap:** `sync-main.sh` clean (`origin/main` at `a623c1680957ce2b1d564884f743da1bd84fec49`); `overlap.sh --outside 765` empty after adding `tests/manpage.test.sh` to `plan.md` footprint.
- **Checks run (all exit 0):** `tests/manpage.test.sh`, `tests/man-embed.test.sh`, `tests/codeo-help.test.sh`, `tests/codeo-doctor-cli.test.sh`, `scripts/containers.sh --check`, `tools/shellcheck.sh`.
- **Independent review (`pro` subagent `QC review: #765` Round 2):** `clear` — 0 blocking findings; all added/edited `codeo.1` lines <= 80 bytes, valid roff syntax, alphabetical `.SH OPTIONS`, template sync verified.

| Criterion | Status | Evidence |
|---|---|---|
| When `codeo` is not installed in the active engine's plugin directory (e.g., `~/.gemini/config/plugins/codeo` absent in `agy` mode), `doctor.sh --markdown` reports `plugin-pin` as `⚠️` noting that the plugin is not installed in that engine (with install guidance) and exits 0 rather than reporting `✅` via a silent tree fallback. | met | Unchanged from Round 1 (`scripts/doctor.sh:520-564`, `tests/doctor-3.test.sh`) |
| On a host checkout where `.codeo/config.json` lists `.tools`, `doctor.sh --markdown` reports a `tools` row: `✅` when all resolve, `⚠️` (exit 0) when a declared tool is missing and only non-host suites are configured, and `❌` (non-zero exit) when a `host`-runner suite requires a missing tool; existing dev-container `tools` behavior is unchanged. | met | Unchanged from Round 1 (`scripts/doctor.sh:1718-1767`, `tests/doctor-3.test.sh`) |
| When `baseBranch` requires `required_signatures` and local git does not have commit signing configured (`commit.gpgsign` disabled/unset or `user.signingkey` unset), `doctor.sh --markdown` reports `commit-signing` as `⚠️` (exit 0) explaining that remote signing is required while local git signing is not configured; when both remote and local signing are configured, it reports `✅`. | met | Unchanged from Round 1 (`scripts/doctor.sh:1325-1341`, `tests/doctor.test.sh`) |
| On a host checkout, `doctor.sh --markdown` checks the `codeo` host CLI on `PATH`, reporting `✅` when installed and matching `plugin.ref`, and `⚠️` (exit 0) with install/update guidance when missing or out of sync; the check is skipped inside dev containers and sandboxes. | met | Unchanged from Round 1 (`scripts/doctor.sh:2052-2079`, `tests/doctor-3.test.sh`) |
| Running `codeo doctor [flags]` from a project checkout (or with `-p <project>`) invokes the resolved plugin's `scripts/doctor.sh` with flags and exit status passed through, exits 4 when the plugin cannot be found, and is documented in `codeo help`, completions, and `codeo.1`. | met | `templates/containers/.devcontainer/codeo`, `codeo.1` (OPTIONS + line-length <= 80 bytes fixed in Round 2); `tests/codeo-doctor-cli.test.sh`, `tests/codeo-help.test.sh`, `tests/manpage.test.sh`, `tests/man-embed.test.sh` all pass |
| Automated tests in `tests/` cover all four `doctor.sh` checks (across `claude` and `agy` modes) and the `codeo doctor` CLI subcommand, container template sync checks (`scripts/containers.sh --check`, `tests/man-embed.test.sh`) pass, and doctor documentation is updated. | met | All tests including `tests/manpage.test.sh` pass; `containers.sh --check` and `tests/man-embed.test.sh` pass |

- **Blocking findings:** None.

**Verdict: clear — forward to `/codeo:close`.**

## Notes

None.

## Log

- 2027-01-02 — QC round 1 clear: all checks and independent pro review passed · cost: codeo 1.15.0 · 20m · gemini-4-neon-high 47k in + 2.3M cached / 6k out · gemini-helium-tiered-xhigh 136k in + 1.6M cached / 19k out · time: model 0m56s · tools 0m37s · network 0m13s · engineer 0m00s · idle 18m08s · wall 19m54s · on unrecorded
- 2027-01-02 — QC round 2 clear: manpage.test.sh fix and independent pro review passed · cost: codeo 1.15.0 · 35m · gemini-4-neon-high 145k in + 7.1M cached / 20k out · gemini-helium-tiered-xhigh 140k in + 1.7M cached / 20k out · time: model 4m20s · tools 1m29s · network 1m10s · engineer 0m00s · idle 28m01s · wall 35m00s · on unrecorded
