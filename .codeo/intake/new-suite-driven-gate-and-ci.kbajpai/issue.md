# Issue #draft — issue

| | |
|---|---|
| Draft | `new-suite-driven-gate-and-ci.kbajpai` |
| Updated | 2026-12-24 |

## Where this stands

Round 1 Q&A for Phase 3 (suite-driven `codeo gate` and portable CI / `qc-verdict` scaffolding). Waiting on engineer answers to Q1–Q3 before drafting the issue body.

## Questions

### Q1 — Should `kbajpai/codeo` itself migrate to the generic suite-driven `gate.sh` (removing hardcoded `containers`/`shellcheck`/`tests/run.sh`)?

**Why it matters:** Today `scripts/gate.sh` hardcodes `gate_gates=(qc-verdict containers shellcheck tests)` and calls `$main_wt/scripts/qc-verdict.sh`, `scripts/containers.sh --check`, `tools/shellcheck.sh`, and `tests/run.sh`. Making `codeo` dogfood the generic config-driven gate proves the abstraction works and eliminates dead code paths.
**Options:**
- (a) (Recommended) Yes — drive `gate.sh` from `.codeo/config.json` `suites[]` (path-scoped via `scope.sh`) plus the plugin's own `scripts/qc-verdict.sh`, and migrate `kbajpai/codeo`'s own `.codeo/config.json` onto that generic format with zero repo-specific hardcoding left in `gate.sh`.
- (b) Keep `codeo`'s legacy hardcoded gates as a fallback when no gate suites are configured.

**Answer:**

### Q2 — Which suite execution runners should `codeo gate` support in Phase 3?

**Why it matters:** A Linux gatekeeper host should not need `.NET`, `Python`, `JDK`, and `Android SDK` installed globally to gate a backend/Android repo, and iOS suites must dispatch to a macOS worker (`studio.lan`) only when `ios/**` changed — ideally reusing Xcode/SwiftPM caches across runs.
**Options:**
- (a) (Recommended) Support `host` (default), `container` (run inside the project's dev container image / Compose stack), and `macos` (SSH dispatch to `gate.macHost` only when the suite's `paths` match, with an optional persistent cache directory on the Mac).
- (b) Support `host` and `macos` only in Phase 3; add `container` runner in a follow-up.

**Answer:**

### Q3 — How much CI / ruleset scaffolding should Phase 3 include for adopted repos?

**Why it matters:** Adopted repos currently have no shipped `scripts/run-suites.sh` or portable `.github/workflows/qc-verdict.yml` (codeo's own workflow calls `bash scripts/qc-verdict.sh`, which doesn't exist in adopted repos).
**Options:**
- (a) (Recommended) Ship a generic `scripts/run-suites.sh` in the plugin (shared by `gate.sh` and CI) plus a portable `.github/workflows/qc-verdict.yml` template (fetching/running the pinned plugin's `qc-verdict.sh`); leave starter GitHub rulesets (`rulesets.sh` templating) to a follow-up.
- (b) Strictly `codeo gate` only; track CI workflow and ruleset scaffolding separately.
- (c) Include `run-suites.sh`, portable `qc-verdict.yml`, and starter GitHub ruleset templates all in Phase 3.

**Answer:**

## Notes

- Phase 3 of 4 so `codeo gate` and CI work natively for `backend` (.NET/Python) and `frontend` (iOS/Android) monorepos, not just `kbajpai/codeo`.
- Related code: `scripts/gate.sh`, `scripts/gate-mac.sh`, `scripts/scope.sh`, `scripts/qc-verdict.sh`, `.github/workflows/qc-verdict.yml`, `examples/csharp-angular/scripts/run-suites.sh`.

## Outcome

_Pending — written at filing._

## Log

- 2026-12-24 — Q1-Q3 raised · cost: codeo 1.8.0 · 1m · gemini-4-neon-high 19k in + 922k cached / 2k out
