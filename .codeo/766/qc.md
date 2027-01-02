# Issue #766 — qc

| | |
|---|---|
| Issue | #766 |
| Branch | `feat/766-feat-meta-improve-host-agy-diagnostics` |
| Owner | kbajpai |
| Step | qc |
| Status | complete |

## Where this stands

Round 2 QC passed with zero blocking findings. Forwarding to `/codeo:close`.

## Questions

None.

## Outcome

### Round 1 — 2027-01-02

Graded base: 748d3e0cb70c519f8eb4259d6c1bced2bb68eb1f

- **Sync & overlap:** `sync-main.sh` clean (`origin/main` at `748d3e0cb70c519f8eb4259d6c1bced2bb68eb1f`); `overlap.sh 766` and `overlap.sh --outside 766` empty.
- **Scope (`scripts/scope.sh origin/main HEAD`):** `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.
- **Checks run (all exit 0):** 15 test files (`meta.test.sh`, `meta-skill.test.sh`, `codeo-meta-cli.test.sh`, `codeo-help.test.sh`, `codeo-command.test.sh`, `manpage.test.sh`, `man-embed.test.sh`, `env-docs.test.sh`, `template-manifest.test.sh`, `gnu-free.test.sh`, `pipefail-safe.test.sh`, `system-path.test.sh`, `changelog.test.sh`, `readme.test.sh`, `inventory.test.sh`), `scripts/containers.sh --check`, and `tools/shellcheck.sh`.
- **Independent review (`pro` subagent `QC review: #766`):** `blocking` — 1 blocking finding (`CODEO_PROC_UPTIME` missing from `scripts/meta.sh` `help_text()` `ENVIRONMENT`, which fails `tests/script-help.test.sh`).

| # | Criterion | Verdict | Evidence |
|---|---|---|---|
| 1 | Under `--verbose`, `Auth & SSH` reports `agy` config/auth presence (presence-only, offline) alongside `gh`, `claude`, and `SSH agent`, and the live table identifies the active host mode (`claude` or `agy`). | met | `scripts/meta.sh`, `tests/meta.test.sh` (`host_mode_and_agy_auth_wiring`) |
| 2 | On a host checkout (Linux and macOS/BSD), `--verbose` includes host uptime in `Uptime & TZ` (e.g., `up <duration> · TZ <tz>`) when readable from the OS, falling back cleanly to `TZ <tz>` when unavailable. | not met | Implementation works, but `CODEO_PROC_UPTIME` is missing from `scripts/meta.sh` `help_text()` `ENVIRONMENT` (fails `tests/script-help.test.sh`) |
| 3 | Under `--verbose`, `Core CLIs` includes `codeo <version>` when `codeo` is installed on `PATH`; `live_codeo` resolves the version from `$plugin_root/plugin.json` if `.claude-plugin/plugin.json` is absent. | met | `scripts/meta.sh`, `tests/meta.test.sh` (`core_clis_includes_codeo_and_root_plugin_json_fallback`) |
| 4 | Under `--verbose`, `Git identity` reports `(SSH sign on)` when `commit.gpgsign=true` and `gpg.format=ssh`, and `(GPG sign on)` for default/OpenPGP signing. | met | `scripts/meta.sh`, `tests/meta.test.sh` (`git_identity_reports_ssh_and_gpg_signing`) |
| 5 | A healthy host checkout does not trigger the missing-record recovery closing-block rule in `skills/meta/SKILL.md`, while a container or sandbox missing `~/.codeo-host` still prints its `No host record:` recovery command and surfaces it as step 1. | met | `scripts/meta.sh`, `skills/meta/SKILL.md`, `tests/meta.test.sh`, `tests/meta-skill.test.sh` |
| 6 | When run inside a restricted agent terminal sandbox where host state is masked, `meta.sh` (and/or `skills/meta/SKILL.md`) clearly notes that host/auth/network facts may reflect the terminal sandbox rather than the underlying host. | met | `scripts/meta.sh`, `skills/meta/SKILL.md`, `tests/meta.test.sh` (`host_checkout_prints_terminal_sandbox_note_when_masked`) |
| 7 | Running `codeo meta [--verbose\|--full] [record-path]` (from anywhere, or with `-p <project>`) invokes the resolved plugin's `scripts/meta.sh` with flags and exit status passed through, exits 4 when the plugin cannot be found, and is documented in `codeo help`, completions, and `codeo.1`. | met | `templates/containers/.devcontainer/codeo`, `codeo.1`, `tests/codeo-meta-cli.test.sh`, `tests/codeo-help.test.sh`, `tests/manpage.test.sh` |
| 8 | Automated tests in `tests/` cover all six `meta.sh` changes and the `codeo meta` CLI subcommand without requiring network access, and container template sync checks (`scripts/containers.sh --check`, `tests/man-embed.test.sh`) pass. | not met | Blocked on `tests/script-help.test.sh` via Blocking #1 |

- **Blocking findings:**
  1. `scripts/meta.sh:87-100, 570`: `CODEO_PROC_UPTIME` is read in `live_uptime_tz` but omitted from `help_text()`'s `ENVIRONMENT` section, which fails `tests/script-help.test.sh`.
- **Non-blocking findings:**
  1. `scripts/meta.sh:808`: narrower `ANTIGRAVITY_*` check than `lib/engine.sh` (and `ANTIGRAVITY_*` + unknown engine/LAN branch untested).
  2. `scripts/meta.sh:486`: greedy `sed` fallback when `jq` is absent.
  3. `scripts/meta.sh:741`: silent fallback to `claude` on invalid `CODEO_HOST_MODE`.
  4. `scripts/meta.sh:608, 807`: `${fmt,,}` / `${host_name,,}` require Bash 4+ (allowed for `scripts/*.sh`).
  5. `tests/codeo-meta-cli.test.sh` / `codeo.1:984`: missing `-p` in `codeo.1` tag synopsis and missing `-p` exit-2 test case.

**Verdict: blocking — back to `/codeo:implement`.**

### Round 2 — 2027-01-02

Graded base: 748d3e0cb70c519f8eb4259d6c1bced2bb68eb1f

- **Sync & overlap:** `sync-main.sh` clean (`origin/main` at `748d3e0cb70c519f8eb4259d6c1bced2bb68eb1f`); `overlap.sh --outside 766` empty.
- **Checks run (all exit 0):** `tests/script-help.test.sh`, `tests/meta.test.sh`, `tests/env-docs.test.sh`, `tools/shellcheck.sh scripts/meta.sh` (plus all 15 suites + `containers.sh --check` from Round 1).
- **Independent review (`pro` subagent `QC review: #766` Round 2):** `clear` — Blocking #1 resolved, 0 blocking findings.

| # | Criterion | Verdict | Evidence |
|---|---|---|---|
| 1 | Under `--verbose`, `Auth & SSH` reports `agy` config/auth presence (presence-only, offline) alongside `gh`, `claude`, and `SSH agent`, and the live table identifies the active host mode (`claude` or `agy`). | met | `scripts/meta.sh`, `tests/meta.test.sh` (`host_mode_and_agy_auth_wiring`) |
| 2 | On a host checkout (Linux and macOS/BSD), `--verbose` includes host uptime in `Uptime & TZ` (e.g., `up <duration> · TZ <tz>`) when readable from the OS, falling back cleanly to `TZ <tz>` when unavailable. | met | `scripts/meta.sh:95, 569-588`, `tests/meta.test.sh` (`host_checkout_uptime_linux_and_bsd_and_fallback`), `tests/script-help.test.sh`, `tests/env-docs.test.sh` |
| 3 | Under `--verbose`, `Core CLIs` includes `codeo <version>` when `codeo` is installed on `PATH`; `live_codeo` resolves the version from `$plugin_root/plugin.json` if `.claude-plugin/plugin.json` is absent. | met | `scripts/meta.sh`, `tests/meta.test.sh` (`core_clis_includes_codeo_and_root_plugin_json_fallback`) |
| 4 | Under `--verbose`, `Git identity` reports `(SSH sign on)` when `commit.gpgsign=true` and `gpg.format=ssh`, and `(GPG sign on)` for default/OpenPGP signing. | met | `scripts/meta.sh`, `tests/meta.test.sh` (`git_identity_reports_ssh_and_gpg_signing`) |
| 5 | A healthy host checkout does not trigger the missing-record recovery closing-block rule in `skills/meta/SKILL.md`, while a container or sandbox missing `~/.codeo-host` still prints its `No host record:` recovery command and surfaces it as step 1. | met | `scripts/meta.sh`, `skills/meta/SKILL.md`, `tests/meta.test.sh`, `tests/meta-skill.test.sh` |
| 6 | When run inside a restricted agent terminal sandbox where host state is masked, `meta.sh` (and/or `skills/meta/SKILL.md`) clearly notes that host/auth/network facts may reflect the terminal sandbox rather than the underlying host. | met | `scripts/meta.sh`, `skills/meta/SKILL.md`, `tests/meta.test.sh` (`host_checkout_prints_terminal_sandbox_note_when_masked`) |
| 7 | Running `codeo meta [--verbose\|--full] [record-path]` (from anywhere, or with `-p <project>`) invokes the resolved plugin's `scripts/meta.sh` with flags and exit status passed through, exits 4 when the plugin cannot be found, and is documented in `codeo help`, completions, and `codeo.1`. | met | `templates/containers/.devcontainer/codeo`, `codeo.1`, `tests/codeo-meta-cli.test.sh`, `tests/codeo-help.test.sh`, `tests/manpage.test.sh` |
| 8 | Automated tests in `tests/` cover all six `meta.sh` changes and the `codeo meta` CLI subcommand without requiring network access, and container template sync checks (`scripts/containers.sh --check`, `tests/man-embed.test.sh`) pass. | met | All 16 verification suites including `tests/script-help.test.sh`, `tests/manpage.test.sh`, `tests/man-embed.test.sh`, `scripts/containers.sh --check`, and `tools/shellcheck.sh` pass |

- **Blocking findings:** None.

**Verdict: clear — forward to `/codeo:close`.**

## Notes

None.

## Log

- 2027-01-02 — QC round 1 blocking: CODEO_PROC_UPTIME omitted from meta.sh help ENVIRONMENT (fails script-help.test.sh) · cost: codeo 1.15.0 · 57m · gemini-4-neon-high 268k in + 16.5M cached / 63k out · gemini-helium-tiered-xhigh 178k in + 2.6M cached / 24k out · time: model 8m15s · tools 3m30s · network 3m00s · engineer 0m00s · idle 42m15s · wall 57m00s · on unrecorded
- 2027-01-02 — QC round 2 clear: Blocking #1 resolved, script-help.test.sh and independent pro review passed · cost: codeo 1.15.0 · 60m · gemini-4-neon-high 280k in + 17.5M cached / 66k out · gemini-helium-tiered-xhigh 182k in + 2.7M cached / 25k out · time: model 8m30s · tools 3m45s · network 3m08s · engineer 0m00s · idle 44m37s · wall 60m00s · on unrecorded
