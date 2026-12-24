# Issue #593 — Phase 3: Make codeo gate suite-driven (host/container/macos runners) and ship portable CI / qc-verdict scaffolding

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/593 |
| State | OPEN |
| Labels | `enhancement`, `priority: high` |
| Captured | 2026-12-24 |

## Description

Make `codeo gate` fully project-agnostic by driving trial-merge validation from `.codeo/config.json` `suites[]` (filtered by `scripts/scope.sh`) with pluggable suite execution runners (`host`, `container`, and `macos`), migrate `kbajpai/codeo` itself onto that generic engine, and ship portable `scripts/run-suites.sh` and `.github/workflows/qc-verdict.yml` scaffolding for adopted projects.

## Acceptance Criteria

- [ ] `scripts/gate.sh` contains no hardcoded `tools/shellcheck.sh`, `scripts/containers.sh --check`, `tests/run.sh`, or `tests/mac-check.sh` calls; all PR checks come from the plugin's `qc-verdict.sh` plus `.codeo/config.json` `suites[]`.
- [ ] A PR touching only a subset of paths runs only matching `suites[]` (via `scope.sh`); a PR that does not match a `macos` suite's `paths` skips SSH dispatch to `gate.macHost` and succeeds without touching the Mac.
- [ ] Suites configured with `runner: "container"` build and test inside the project's container image (and Compose sidecars if configured) on the Linux gatekeeper and report pass/fail, logs, and live progress cleanly.
- [ ] Suites configured with `runner: "macos"` run the suite's configured commands on `gate.macHost` over SSH, preserve configured cache paths across runs without leaking git working-tree state between PRs, and retain `gate-mac.sh` infrastructure vs test-failure exit classification.
- [ ] `kbajpai/codeo` itself passes its full local `codeo gate` (Linux + `studio.lan` macOS) using the generic suite-driven engine.
- [ ] The plugin ships a tested generic `scripts/run-suites.sh` and a portable `.github/workflows/qc-verdict.yml` template usable in adopted repositories without copying `scripts/qc-verdict.sh` into every repo.
- [ ] `/codeo:doctor` checks only the gatekeeper prerequisites required by the project's configured runners/suites.
