# Issue #593 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/593 |
| Updated | 2026-12-24 |

## Where this stands

Round 1 Q&A for Phase 3 (suite-driven `codeo gate` and portable CI / `qc-verdict` scaffolding). Filed as https://github.com/kbajpai/codeo/issues/593. Ready for `/codeo:triage` (to mark Ready) and `/codeo:init #593`.

## Questions

### Q1 — Should `kbajpai/codeo` itself migrate to the generic suite-driven `gate.sh` (removing hardcoded `containers`/`shellcheck`/`tests/run.sh`)?

**Why it matters:** Today `scripts/gate.sh` hardcodes `gate_gates=(qc-verdict containers shellcheck tests)` and calls `$main_wt/scripts/qc-verdict.sh`, `scripts/containers.sh --check`, `tools/shellcheck.sh`, and `tests/run.sh`. Making `codeo` dogfood the generic config-driven gate proves the abstraction works and eliminates dead code paths.
**Options:**
- (a) (Recommended) Yes — drive `gate.sh` from `.codeo/config.json` `suites[]` (path-scoped via `scope.sh`) plus the plugin's own `scripts/qc-verdict.sh`, and migrate `kbajpai/codeo`'s own `.codeo/config.json` onto that generic format with zero repo-specific hardcoding left in `gate.sh`.
- (b) Keep `codeo`'s legacy hardcoded gates as a fallback when no gate suites are configured.

**Answer:**
(a) Yes — drive `gate.sh` from `.codeo/config.json` `suites[]` (via `scope.sh`) plus the plugin's own `scripts/qc-verdict.sh`, and migrate `kbajpai/codeo` onto the generic engine with zero repo-specific hardcoding.

### Q2 — Which suite execution runners should `codeo gate` support in Phase 3?

**Why it matters:** A Linux gatekeeper host should not need `.NET`, `Python`, `JDK`, and `Android SDK` installed globally to gate a backend/Android repo, and iOS suites must dispatch to a macOS worker (`studio.lan`) only when `ios/**` changed — ideally reusing Xcode/SwiftPM caches across runs.
**Options:**
- (a) (Recommended) Support `host` (default), `container` (run inside the project's dev container image / Compose stack), and `macos` (SSH dispatch to `gate.macHost` only when the suite's `paths` match, with an optional persistent cache directory on the Mac).
- (b) Support `host` and `macos` only in Phase 3; add `container` runner in a follow-up.

**Answer:**
(a) Support `host`, `container`, and `macos` (path-filtered SSH dispatch to `gate.macHost` with optional persistent cache directory) runners.

### Q3 — How much CI / ruleset scaffolding should Phase 3 include for adopted repos?

**Why it matters:** Adopted repos currently have no shipped `scripts/run-suites.sh` or portable `.github/workflows/qc-verdict.yml` (codeo's own workflow calls `bash scripts/qc-verdict.sh`, which doesn't exist in adopted repos).
**Options:**
- (a) (Recommended) Ship a generic `scripts/run-suites.sh` in the plugin (shared by `gate.sh` and CI) plus a portable `.github/workflows/qc-verdict.yml` template (fetching/running the pinned plugin's `qc-verdict.sh`); leave starter GitHub rulesets (`rulesets.sh` templating) to a follow-up.
- (b) Strictly `codeo gate` only; track CI workflow and ruleset scaffolding separately.
- (c) Include `run-suites.sh`, portable `qc-verdict.yml`, and starter GitHub ruleset templates all in Phase 3.

**Answer:**
(a) Ship generic plugin `scripts/run-suites.sh` and a portable `.github/workflows/qc-verdict.yml` template in Phase 3; leave starter GitHub rulesets templating to a follow-up.

## Notes

- Phase 3 of 4 so `codeo gate` and CI work natively for `backend` (.NET/Python) and `frontend` (iOS/Android) monorepos, not just `kbajpai/codeo`.
- Related code: `scripts/gate.sh`, `scripts/gate-mac.sh`, `scripts/scope.sh`, `scripts/qc-verdict.sh`, `.github/workflows/qc-verdict.yml`, `examples/csharp-angular/scripts/run-suites.sh`.

### Draft for review gate

- **Title:** Phase 3: Make `codeo gate` suite-driven (`host`/`container`/`macos` runners) and ship portable CI / `qc-verdict` scaffolding
- **Issue Type:** _(none — user-owned repository)_
- **Labels:** `enhancement`
- **Priority:** `priority: high` — Gap preventing `codeo gate` and `qc-verdict` CI from working on adopted backend and frontend repositories without hardcoding `kbajpai/codeo`.

```markdown
### Description

Make `codeo gate` fully project-agnostic by driving trial-merge validation from `.codeo/config.json` `suites[]` (filtered by `scripts/scope.sh`) with pluggable suite execution runners (`host`, `container`, and `macos`), migrate `kbajpai/codeo` itself onto that generic engine, and ship portable `scripts/run-suites.sh` and `.github/workflows/qc-verdict.yml` scaffolding for adopted projects.

### Motivation / Context

`scripts/gate.sh` currently hardcodes `gate_gates=(qc-verdict containers shellcheck tests)` and executes `bash "$main_wt/scripts/qc-verdict.sh"`, `scripts/containers.sh --check`, `tools/shellcheck.sh`, `tests/run.sh`, and `tests/mac-check.sh` directly on the Linux gatekeeper host. That makes `codeo gate` unusable on external projects such as a `.NET`/`Python` backend monorepo or an `iOS`/`Android` frontend monorepo, forces host-level installation of every stack's toolchain, runs `mac-check.sh` cold on every PR regardless of changed paths, and leaves adopted projects without a portable `qc-verdict.yml` workflow or generic suite runner.

### Key Requirements

- Replace hardcoded gate steps in `scripts/gate.sh` with generic, config-driven validation:
  - Always run `qc-verdict` using the installed codeo plugin's own `scripts/qc-verdict.sh` (not assuming the target repository commits its own copy).
  - Select applicable `suites[]` from the gatekeeper's trusted base-branch `.codeo/config.json` using `scripts/scope.sh` against the PR's changed files (respecting `skipGlobs` and `parallel`).
  - Support three per-suite execution runners (`suites[].runner`, defaulting to `host`):
    - `host`: execute the suite's `build` and `test` commands on the gatekeeper host (with existing process-group cancellation and progress reporting).
    - `container`: execute the suite inside the project's dev container image (and Compose sidecar stack when configured in Phase 2) so the gatekeeper host needs no project language runtimes installed.
    - `macos`: dispatch the trial-merge bundle over SSH to `gate.macHost` only when the suite's `paths` match the PR's changed files, executing the suite's configured `build`/`test` commands and supporting an optional persistent cache directory on the Mac worker (e.g., for Xcode DerivedData / SwiftPM / CocoaPods).
- Migrate `kbajpai/codeo`'s own `.codeo/config.json` to express its checks (`containers --check`, `shellcheck`, Linux tests, macOS tests) through the generic suite/gate mechanism so `scripts/gate.sh` contains zero `codeo`-repo-specific hardcoding.
- Ship a generic `scripts/run-suites.sh` in the codeo plugin (reused by both `gate.sh` and CI workflows) and a portable `.github/workflows/qc-verdict.yml` template for adopted repositories that verifies the PR against the pinned codeo plugin release.
- Update `/codeo:doctor` so `gate` prerequisites match what the project's configured runners actually need (for example, do not fail a non-shell project for missing `shellcheck`).

### Acceptance Criteria

- [ ] `scripts/gate.sh` contains no hardcoded `tools/shellcheck.sh`, `scripts/containers.sh --check`, `tests/run.sh`, or `tests/mac-check.sh` calls; all PR checks come from the plugin's `qc-verdict.sh` plus `.codeo/config.json` `suites[]`.
- [ ] A PR touching only a subset of paths runs only matching `suites[]` (via `scope.sh`); a PR that does not match a `macos` suite's `paths` skips SSH dispatch to `gate.macHost` and succeeds without touching the Mac.
- [ ] Suites configured with `runner: "container"` build and test inside the project's container image (and Compose sidecars if configured) on the Linux gatekeeper and report pass/fail, logs, and live progress cleanly.
- [ ] Suites configured with `runner: "macos"` run the suite's configured commands on `gate.macHost` over SSH, preserve configured cache paths across runs without leaking git working-tree state between PRs, and retain `gate-mac.sh` infrastructure vs test-failure exit classification.
- [ ] `kbajpai/codeo` itself passes its full local `codeo gate` (Linux + `studio.lan` macOS) using the generic suite-driven engine.
- [ ] The plugin ships a tested generic `scripts/run-suites.sh` and a portable `.github/workflows/qc-verdict.yml` template usable in adopted repositories without copying `scripts/qc-verdict.sh` into every repo.
- [ ] `/codeo:doctor` checks only the gatekeeper prerequisites required by the project's configured runners/suites.

### Out of Scope

- Starter GitHub ruleset JSON / `rulesets.sh` templating for adopted repositories (follow-up if needed).
- Unified multi-repo single-process `codeo gate watch --all` daemon.
- Native macOS interactive issue workspaces (Phase 4).

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `scripts/gate.sh`
- `scripts/gate-mac.sh`
- `scripts/scope.sh`
- `scripts/qc-verdict.sh`
- `.github/workflows/qc-verdict.yml`
- `examples/csharp-angular/scripts/run-suites.sh`
- `scripts/doctor.sh`
```

## Outcome

- **Issue:** https://github.com/kbajpai/codeo/issues/593
- **Title:** Phase 3: Make codeo gate suite-driven (host/container/macos runners) and ship portable CI / qc-verdict scaffolding
- **Labels:** `enhancement`, `priority: high`

## Log

- 2026-12-24 — Q1-Q3 raised · cost: codeo 1.8.0 · 1m · gemini-4-neon-high 19k in + 922k cached / 2k out
- 2026-12-24 — Q1-Q3 answered and draft prepared for Step 6 review gate · cost: codeo 1.8.0
- 2026-12-24 — filed as #593 (https://github.com/kbajpai/codeo/issues/593) · cost: codeo 1.8.0
