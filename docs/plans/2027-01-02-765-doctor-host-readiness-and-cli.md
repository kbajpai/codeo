> **REQUIRED SUB-SKILL:** Use `superpowers:subagent-driven-development` (or `superpowers:executing-plans`) to execute this plan task-by-task.

# Issue #765 — Doctor Host Readiness Checks and `codeo doctor` CLI Command

## Goal

Add four host readiness checks to `scripts/doctor.sh` (installed vs running-tree `plugin-pin`, host-checkout `.tools`, local git `commit-signing` readiness, and host `codeo` CLI freshness), expose `codeo doctor` on the host CLI (`templates/containers/.devcontainer/codeo`, `codeo help`, completions, `codeo.1`), update doctor docs, and add comprehensive automated tests.

## Architecture

```mermaid
flowchart TD
    A["codeo doctor [-p <proj>] [flags]"] --> B["project_resolve + upd_plugin_root"]
    B -->|missing| C["exit 4 (actionable error)"]
    B -->|found| D["exec bash $root/scripts/doctor.sh flags"]
    D --> E["plugin-pin: installed vs tree fallback -> ⚠️ when uninstalled"]
    D --> F["commit-signing: required_signatures + local gpgsign/signingkey -> ⚠️ when unconfigured"]
    D --> G["tools: container (unchanged) + host/sandbox (✅ all, ⚠️ non-host, ❌ host-runner missing)"]
    D --> H["codeo-cli (host only): codeo on PATH vs plugin.ref -> ✅ match, ⚠️ missing/skew"]
```

1. **`plugin-pin` (`scripts/doctor.sh`):** Resolve the installed version for the active engine (`codeo_agy_installed_version` in `agy` mode; `codeo_installed_version` in `claude` mode) separately from `codeo_version`. When the plugin is not installed in the active engine's plugin directory and the running-tree version matches `plugin.ref`, report `unverified` (`⚠️`, exit 0) naming the missing engine installation and install command instead of reporting `✅` as if installed. Version mismatches keep existing `fail` behavior.
2. **Host-checkout `tools` (`scripts/doctor.sh`):** Evaluate `.tools` on host checkouts and sandboxes as well as dev containers. Preserve dev-container `❌` Dockerfile guidance verbatim. On host checkouts and sandboxes, report `✅` when all declared tools resolve, `❌` (non-zero exit) when a configured `host`-runner suite references a missing tool in its `build`/`test`/`preflight` commands, and `⚠️` (exit 0) otherwise when declared tools are missing.
3. **Local `commit-signing` readiness (`scripts/doctor.sh`):** When `required_signatures` is active on `baseBranch` (and excludes `codeo-claim/**` and `codeo-live/**`), inspect `git config --bool commit.gpgsign` and `git config user.signingkey` (strictly read-only, never invoking GPG/SSH). If signing is disabled/unset or `user.signingkey` is empty, report `⚠️` (exit 0) explaining remote enforcement vs unconfigured local git signing; if both are set, report `✅`.
4. **Host `codeo-cli` freshness (`scripts/doctor.sh`):** On host checkouts (skipped inside dev containers and sandboxes) when `config_ok == 1` and either the project has container files or `codeo` is on `PATH`, check `command -v codeo` and `codeo --version` against `plugin.ref` (when `vX.Y.Z`): `✅` when installed and matching (or installed when unpinned), `⚠️` (exit 0) with install/update guidance when missing, unreadable, or out of sync.
5. **`codeo doctor` CLI subcommand (`templates/containers/.devcontainer/codeo` and `codeo.1`):** Add `cmd_doctor` mirroring `cmd_release` (supporting `-p`/`--project`, locating `$root/scripts/doctor.sh` via `upd_plugin_root`, exiting 4 if absent, passing through flags and exit status), wire into `main`, `help_text overview`, `help_text doctor`, `comp_single_value` (auto-populating bash/zsh completions), and `codeo.1`; run `tools/man-embed.sh` and `scripts/containers.sh --stamp && --force && --check`.
6. **Docs and tests:** Update `docs/skills.md`, `docs/troubleshooting.md`, `tests/readme.test.sh`, `tests/codeo-help.test.sh`, `tests/fixtures/doctor-lib.sh`, `tests/doctor.test.sh`, `tests/doctor-3.test.sh`, add `tests/codeo-doctor-cli.test.sh`, and write `changelog.d/765.md`.

## Tech Stack

- Plain Bash 4.3+ (`scripts/doctor.sh`, `.devcontainer/codeo`) and BSD-portable tools
- `tools/man-embed.sh` and `scripts/containers.sh`
- `tests/doctor*.test.sh`, `tests/codeo-doctor-cli.test.sh`, `tests/codeo-help.test.sh`, `tests/codeo-command.test.sh`, `tests/readme.test.sh`

## Global Constraints

- Plain bash only; no Python in committed files.
- Keep all comment lines in `templates/containers/.devcontainer/codeo` <= 120 columns (`tests/codeo-command.test.sh`).
- Keep `doctor.sh` strictly read-only/diagnostic (never invoke interactive signing or auto-install).
- Every top-level function in `tests/doctor*.test.sh` must be listed in `cases=()` or `helpers=()` (`tests/doctor-cases.test.sh`).
- Run `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` after editing `codeo` or `codeo.1`.
- Update `docs/skills.md` and `docs/troubleshooting.md` for all new checks and `codeo doctor`.

## File Structure

- `scripts/doctor.sh` — implement all four host readiness checks.
- `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `templates/containers.manifest`, `.devcontainer/codeo`, `.devcontainer/codeo.1` — add `codeo doctor` CLI subcommand, help, completions, man page, and synced copies.
- `docs/skills.md`, `docs/troubleshooting.md` — document the four new/updated doctor checks and `codeo doctor`.
- `tests/fixtures/doctor-lib.sh`, `tests/doctor.test.sh`, `tests/doctor-3.test.sh`, `tests/codeo-doctor-cli.test.sh`, `tests/codeo-help.test.sh`, `tests/readme.test.sh` — update existing fixtures/tests and add full coverage for all four `doctor.sh` checks (`claude` + `agy`) and `codeo doctor`.
- `changelog.d/765.md` — single-line changelog entry.

## Tasks

- [ ] **Task 1 — Implement the four host readiness checks in `scripts/doctor.sh`**
  - Update `plugin-pin`, `commit-signing`, `tools`, and add `codeo-cli` row.
  - Proof of done: `bash tools/shellcheck.sh scripts/doctor.sh` exits 0.

- [ ] **Task 2 — Add `codeo doctor` CLI subcommand, help, completions, and `codeo.1`, then sync templates**
  - Implement `cmd_doctor`, `help_text doctor`, overview entry, completion wiring, main dispatch, and `codeo.1` entries (keeping comments <= 120 cols).
  - Run `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
  - Proof of done: `bash scripts/containers.sh --check && bash tests/man-embed.test.sh && bash tests/env-docs.test.sh && bash tools/shellcheck.sh .devcontainer/codeo` exits 0.

- [ ] **Task 3 — Update docs, tests, and add `changelog.d/765.md`**
  - Update `docs/skills.md`, `docs/troubleshooting.md`, `tests/readme.test.sh`, `tests/codeo-help.test.sh`, `tests/fixtures/doctor-lib.sh`, `tests/doctor.test.sh`, `tests/doctor-3.test.sh`.
  - Create `tests/codeo-doctor-cli.test.sh` testing `codeo doctor` in a checkout, with `-p <project>`, exit-status/flag passthrough (`--markdown`, `--run-probes`, `--team`, `--help`), and exit 4 when plugin is missing.
  - Write `changelog.d/765.md`.
  - Proof of done: `bash tests/doctor.test.sh && bash tests/doctor-2.test.sh && bash tests/doctor-3.test.sh && bash tests/doctor-cases.test.sh && bash tests/codeo-doctor-cli.test.sh && bash tests/codeo-help.test.sh && bash tests/codeo-command.test.sh && bash tests/readme.test.sh && bash tests/agy-host-mode.test.sh && bash tests/init.test.sh && bash tests/man-embed.test.sh && bash tests/env-docs.test.sh && bash tests/template-manifest.test.sh && bash tests/gnu-free.test.sh && bash tests/pipefail-safe.test.sh && bash tests/system-path.test.sh && bash tests/changelog.test.sh && bash tools/shellcheck.sh` all exit 0.
