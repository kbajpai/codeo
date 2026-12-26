# Issue #614 — init

| | |
|---|---|
| Issue | [#614](https://github.com/kbajpai/codeo/issues/614) — Make qc-verdict enforce dossier-check and optional fail-closed mode, read base config in run-suites, and harden CLI inputs |
| Step | init |
| Branch | `feat/614-make-qc-verdict-enforce-dossier` |
| Owner | `kbajpai` |
| Base | `main` at `96940372533d57bf35ac916c3da266003f148415` |
| Started | 2026-12-25 |
| Board | In progress |

## Where this stands

Initialized on branch `feat/614-make-qc-verdict-enforce-dossier` off `main` at `96940372533d57bf35ac916c3da266003f148415`.

## Questions

None.

## Notes

- 2026-12-25 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** Strengthen server-side CI verification so `qc-verdict.sh` runs full dossier validation (`dossier-check.sh` and 1-round footprint checks) and supports fail-closed enforcement for missing dossiers, make `run-suites.sh` read `.codeo/config.json` from the base branch by default, and harden input validation in `board.sh`, `github.sh`, and `branch-name.sh`.
- **Acceptance Criteria:**
  - [ ] `qc-verdict.sh` fails on a PR whose `qc.md` has unresolved blocking findings, open questions, or a 1-round plan omitting changed files.
  - [ ] With `qc.requireDossier: true`, `qc-verdict.sh` fails closed on code-changing PRs lacking `.codeo/done/<N>/qc.md` while honoring `qc.exemptActors` and `qc.exemptGlobs`.
  - [ ] `run-suites.sh --base origin/main --head HEAD` ignores `skipGlobs`/`test` tampering in the PR's `.codeo/config.json` unless `--allow-head-config` is passed.
  - [ ] `board.sh` passes `.board.owner` safely via `jq --arg`, and `github.sh`/`branch-name.sh` reject malformed IDs and paths.
  - [ ] `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.
- **Out of Scope:** - Replacing PR-committed `qc.md` with a cryptographic server-side attestation (peer review + `CODEOWNERS` in S7 and GitHub App status in S8 provide the server-side trust boundary).
- **Unresolved Questions:** None.
- **Branch:** `feat/614-make-qc-verdict-enforce-dossier` off `origin/main` (`96940372533d57bf35ac916c3da266003f148415`).
- **Adopted Intake Dossier:** `.codeo/614/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-25 — initialized: branch feat/614-make-qc-verdict-enforce-dossier off main at 96940372533d57bf35ac916c3da266003f148415 · cost: unavailable · time: unavailable
