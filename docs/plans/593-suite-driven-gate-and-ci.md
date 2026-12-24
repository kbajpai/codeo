# Plan: Phase 3 — Suite-Driven `codeo gate` (host/container/macos) & Portable CI / `qc-verdict` Scaffolding (#593)

## Goal

Make `codeo gate` completely project-agnostic by driving trial-merge validation from `.codeo/config.json` `suites[]` (scoped via `scripts/scope.sh`) with pluggable execution runners (`host`, `container`, `macos`), migrate `kbajpai/codeo` itself onto that generic engine, ship a generic `scripts/run-suites.sh` and portable `templates/workflows/qc-verdict.yml` for adopted repositories, and align `/codeo:doctor` gatekeeper checks with the configured runners and suites.

## Architecture

```mermaid
flowchart TD
    A["gate.sh run N"] --> B["fetch + trial merge (main_wt + trial_wt)"]
    B --> C["qc-verdict (plugin's GATE_ROOT/scripts/qc-verdict.sh)"]
    C --> D["scope.sh --config <trusted base config> BASE_SHA PR_HEAD"]
    D --> E{"Matched suites[] by runner"}
    E --> F["host suites (preflight in main_wt -> build+test in trial_wt)"]
    E --> G["container suites (docker build/run + optional Compose sidecars)"]
    E --> H["macos suites (SSH bundle + suites.tsv -> gate-mac.sh + persistent cacheDirs)"]
    F --> I["mac_wait + mac_verdict (if macos matched & macMode != off)"]
    G --> I
    H --> I
    I --> J["optional prReview -> recheck -> squash merge"]
```

## Components

1. **Config keys & suite runner schema (`lib/config-keys.tsv`, `lib/env.sh`, `scripts/scope.sh`):**
   - Register `suites.[].runner` (`"host"` default, `"container"`, `"macos"`), `suites.[].preflight` (optional host prerequisite command whose non-zero exit is treated as infrastructure exit 4 by `gate.sh` and fails `/codeo:doctor`), and `suites.[].cacheDirs` / `suites.[].cacheDirs.[]` (optional safe relative cache dirs persisted across PR runs on `macos` workers).
   - Add `--config <file>` to `scripts/scope.sh` so callers like `gate.sh` always read `suites[]` and `skipGlobs` from the gatekeeper's trusted base-branch config while diffing `$BASE_SHA...$PR_HEAD` in `$trial_wt` (a PR cannot edit `.codeo/config.json` to skip its own suites).
2. **Generic `scripts/gate.sh` (zero hardcoded repo checks):**
   - Remove all hardcoded `tools/shellcheck.sh`, `scripts/containers.sh --check`, `tests/run.sh`, and `tests/mac-check.sh` calls and hardcoded `gate_gates=(qc-verdict containers shellcheck tests)`.
   - Always run `qc-verdict` first using the installed plugin's `"$GATE_ROOT/scripts/qc-verdict.sh"` inside `$trial_wt`.
   - Load `suites[]` from trusted base-branch `.codeo/config.json` (`$main_wt/.codeo/config.json`, falling back to `$gate_cfg_file` if absent), validate `runner` (`host|container|macos`) and `cacheDirs` shapes, and filter with `$GATE_ROOT/scripts/scope.sh --config ... "$BASE_SHA" "$PR_HEAD"`.
   - Skip unmatched suites cleanly (recording `skip`); if no `macos` suite matched, never SSH to `gate.macHost`.
   - Execute matched local suites (`host` and `container`) in config order (stopping on first failure):
     - `host`: run optional `preflight` from `$main_wt` (non-zero -> `EX_INFRA` exit 4, label kept); run `build` then `test` in `$trial_wt` with stripped `CODEO_*` env (keeping `CODEO_TEST_JOBS`, `CODEO_TEST_TIMES`, `CODEO_TEST_PROGRESS=1`).
     - `container`: require `docker` (`EX_INFRA` if missing); build/reuse image `codeo-gate-<slug>:<sha12>` from `.devcontainer/Dockerfile`; apply non-privileged `container.{memory,cpus,shmSize}` from trusted base-branch config; if trusted base-branch `container.composeFile` is set, launch isolated Compose stack `codeo-gate-<pr>-<suite>` and attach `--network codeo-gate-<pr>-<suite>_default`; run `build` then `test` mounted at `/workspaces/<repo>` via `gate_exec`; always clean up container and Compose stack on exit or `gate_cleanup` (TERM/cancel).
   - Overlap matched `macos` suites (when `g_mac_mode != off`) with the final matched local suite (or run directly after `qc-verdict` when zero local suites matched), cancelling remote Mac execution if a local suite fails.
3. **Suite-driven `scripts/gate-mac.sh` with persistent caches:**
   - Receive `gate-mac.sh`, `repo.bundle`, and `suites.tsv` (`name`, `build`, `test`, `cacheDirs`) in the tar stream (plus `<repo-slug>` argument).
   - Unpack fresh `$dir/repo` at `$sha` every run (zero git working-tree leakage between PRs).
   - For each suite, set `CODEO_GATE_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/codeo-gate/<repo-slug>/<suite>"` and for each validated relative `cacheDir`, create the persistent cache dir and symlink into `$dir/repo/<entry>` only when absent/untracked in git.
   - Execute each suite's `build` then `test`, preserving job-control process-group termination (TERM + grace -> KILL), preserving exit `3` for machine/bundle infra failures, and mapping suite exit codes `3|124|137|255` -> `1`.
4. **Migrate `kbajpai/codeo` onto the generic engine:**
   - Add `--check-host` to `tools/shellcheck.sh` (verifies `shellcheck` is on `PATH` and matches the pinned version, printing the exact diagnostic message on mismatch).
   - Update `.codeo/config.json` `suites[]` to declare `containers`, `shellcheck` (with `preflight: "bash tools/shellcheck.sh --check-host"`), `tests`, and `mac` (`runner: "macos"`).
5. **Generic `scripts/run-suites.sh` & portable `templates/workflows/qc-verdict.yml`:**
   - Ship `scripts/run-suites.sh` supporting `--base <ref> --head <ref>` (via `scope.sh`), repeatable `--suite <name>`, `--runner <host|container|macos|all>`, `--config <file>`, and `--dry-run`.
   - Ship `templates/workflows/qc-verdict.yml` using `pull_request_target`, reading `plugin.repo`, `plugin.ref`, and optional `plugin.sha` from the base branch's `.codeo/config.json`, fetching the pinned plugin into a temp directory, fetching the PR head SHA as data, and running `$PLUGIN_DIR/scripts/qc-verdict.sh` without requiring repositories to copy `scripts/qc-verdict.sh`.
6. **Runner-aware `/codeo:doctor` (`scripts/doctor.sh`):**
   - `gate` row checks core tools (`flock`, `setsid --wait`, `git`, `gh`, `jq`), `docker` only when a `container` suite is configured, `tar` + `ssh` only when `gate.macMode != off` and a `macos` suite is configured, and `suites[].preflight` for `host` suites that declare one (never requiring `shellcheck` on non-shell repositories).
   - `suites` row validates `runner` (`host|container|macos`) and `cacheDirs` shapes, and only checks local `PATH` binary resolution for `host` suites (since `container` and `macos` suite binaries live in the container or on the Mac).
7. **Tests & docs:**
   - Update `tests/fixtures/gate-lib.sh`, `tests/gate.test.sh`, `tests/gate-mac.test.sh`, `tests/doctor-3.test.sh`, `tests/codeo-command.test.sh`.
   - Add `tests/gate-suites.test.sh` covering: zero hardcoded repo paths in `gate.sh`, path-scoped skipping (including skipping `macos` SSH on non-matching paths), `runner: "container"` (image + Compose sidecars + cleanup on fail/TERM), `runner: "macos"` (custom commands + persistent `cacheDirs` without git leakage + exit classification), generic `scripts/run-suites.sh`, portable `templates/workflows/qc-verdict.yml`, and runner-aware `/codeo:doctor` (non-shell repo without `shellcheck`, container repo requiring `docker`).
   - Update `docs/gate.md`, `docs/configuration.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, and add `changelog.d/593.md`.
