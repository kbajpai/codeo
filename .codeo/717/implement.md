# Issue #717 — implement

| | |
|---|---|
| Issue | [#717](https://github.com/kbajpai/codeo/issues/717) |
| Branch | `docs/717-docs-correct-doctor-gate-row` |
| Plan | `docs/plans/2026-12-29-717-doctor-gate-and-release-checklist-docs.md` |
| Updated | 2026-12-29 |

## Where this stands

Both documentation tasks implemented, verified against `scripts/containers.sh --check` and `tests/links.test.sh`, and handed off to `/codeo:qc`.

## Questions

None.

## Outcome

- **Task 1 (`docs/skills.md`):** Updated the `## doctor` `gate` row description and ⚠️ list to match `scripts/doctor.sh` (removed stale built-in `shellcheck` / `tools/shellcheck.sh --pin` probe claim; documented `flock`, `setsid --wait`, `git`, `gh`, `jq`, `openssl` for `gate.appId`, `docker` for container suites when `linuxMode != required`, `tar` when `macMode` or `linuxMode` is active, optional host-suite `preflight` under `--run-probes`, `timeout`/`gtimeout` warning, `gate.appId` + local host-runner warning, and `linuxHost`/`macHost` probes).
- **Task 2 (`docs/release-checklist.md` & `changelog.d/717.md`):** Removed the `jq` override in step 4's bootstrap command that cleared approvals and code-owner review on `default-branch.json`, aligned step 4's bullet and preamble prose with `.github/rulesets/default-branch.json` (1 approving review and code-owner review in both `github` and `local` modes, with admin bypass in `pull_request` mode), and added `changelog.d/717.md`.
- **Checks:** `bash scripts/containers.sh --check` and `bash tests/links.test.sh` passed.
- **Deviations from plan:** None.

## Log

- 2026-12-29 — implemented #717 tasks 1–2 (docs/skills.md, docs/release-checklist.md, changelog.d/717.md) · cost: unavailable · time: unavailable
