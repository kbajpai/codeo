# Issue #616 — init

| | |
|---|---|
| Issue | [#616](https://github.com/kbajpai/codeo/issues/616) — Harden codeo gate and gate-mac.sh isolation, PR approval checks, and GitHub App status pinning |
| Step | init |
| Branch | `feat/616-harden-codeo-gate-gate-mac` |
| Owner | `kbajpai` |
| Base | `main` at `1bfef9fc184cea8350295f3326a6c10765cf0bf1` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `feat/616-harden-codeo-gate-gate-mac` off `main` at `1bfef9fc184cea8350295f3326a6c10765cf0bf1`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** Harden `scripts/gate.sh` and `scripts/gate-mac.sh` so `gate.mode: "local"` never strips peer-review or `CODEOWNERS` protections, verifies PR approvals and labeler permissions, supports GitHub App `integration_id` pinning for `codeo/gate`, runs PR code in hardened base-branch containers instead of exposing gatekeeper host credentials, and locks shared macOS caches safely.
- **Acceptance Criteria:**
  - [ ] `local` mode preserves `required_approving_review_count` and `require_code_owner_review` in rulesets, and `doctor.sh` continues verifying rulesets when `gate.mode == "local"`.
  - [ ] `gate.sh` verifies who applied `gate.queueLabel` (refusing `triage`-applied labels), enforces `reviewDecision == "APPROVED"` when configured, and skips non-collaborator/bot PRs without stalling the queue.
  - [ ] `gate.sh` reads `gate.*`/`review.*` and builds `.devcontainer/Dockerfile` from `$main_wt`, runs container suites with dropped capabilities and `no-new-privileges`, and strips credentials from host-runner env.
  - [ ] `gate-mac.sh` serializes concurrent runs per repo/suite via `flock` and sanitizes suite env.
  - [ ] `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.
- **Out of Scope:** - Operating a hosted SaaS merge-queue service (multi-dev teams are steered to `gate.mode: "github"` + GitHub Actions + GitHub Merge Queue).
- **Unresolved Questions:** None.
- **Branch:** `feat/616-harden-codeo-gate-gate-mac` off `origin/main` (`1bfef9fc184cea8350295f3326a6c10765cf0bf1`).
- **Adopted Intake Dossier:** `.codeo/616/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch feat/616-harden-codeo-gate-gate-mac off main at 1bfef9fc184cea8350295f3326a6c10765cf0bf1 · cost: unavailable · time: unavailable
