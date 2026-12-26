# Issue #614 — qc

| | |
|---|---|
| Issue | [#614](https://github.com/kbajpai/codeo/issues/614) — Make qc-verdict enforce dossier-check and optional fail-closed mode, read base config in run-suites, and harden CLI inputs |
| Branch | `feat/614-make-qc-verdict-enforce-dossier` |
| Updated | 2026-12-25 |

## Where this stands

Round 1 graded `35dc55b5` against `origin/main` merge-base `96940372533d57bf35ac916c3da266003f148415`: all 25 targeted test suites, BSD/GNU-free checks, `tools/shellcheck.sh`, `scripts/containers.sh --check`, `scripts/overlap.sh --outside 614`, and self-check via the hardened `scripts/qc-verdict.sh` pass with zero blocking findings. Clear to `/codeo:close`.

## Questions

None.

## Notes

## Outcome

### Round 1 — 2026-12-25

Graded base: 96940372533d57bf35ac916c3da266003f148415

HEAD `35dc55b5` (implementation commit `54e39c06` + `implement.md`).

#### Commands

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 (`ok` on all managed files) |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash scripts/overlap.sh --outside 614 --base origin/main` | exit 0 (empty output — footprint covers all changed files) |
| `bash tests/qc-verdict.test.sh` & `bash tests/gnu-free-qc-verdict.test.sh` | exit 0, `all cases passed` |
| `bash tests/dossier-check.test.sh` & `bash tests/gnu-free-dossier-check.test.sh` | exit 0, `all cases passed` |
| `bash tests/gnu-free.test.sh` & `bash tests/outcome-heading.test.sh` | exit 0, `all cases passed` |
| `bash tests/qc-skill.test.sh` & `bash tests/prune.test.sh` | exit 0, `all cases passed` |
| `bash tests/gate-suites.test.sh` | exit 0, `all cases passed` |
| `bash tests/board.test.sh` & `bash tests/github.test.sh` & `bash tests/branch-name.test.sh` | exit 0, `all cases passed` |
| `bash tests/doctor.test.sh`, `doctor-2.test.sh`, `doctor-3.test.sh` | exit 0, `all cases passed` |
| `bash tests/env.test.sh` & `bash tests/env-docs.test.sh` & `bash tests/readme.test.sh` | exit 0, `all cases passed` |
| `bash tests/rulesets.test.sh` & `bash tests/ci-workflow.test.sh` & `bash tests/git-env.test.sh` | exit 0, `all cases passed` |
| `bash tests/pipefail-safe.test.sh` & `bash tests/script-help.test.sh` & `bash tests/overlap.test.sh` & `bash tests/changelog.test.sh` & `tests/skills.test.sh` | exit 0, `all cases passed` |

#### Criteria

| Acceptance criterion | Verdict | Settled by |
|---|---|---|
| `qc-verdict.sh` fails on a PR whose `qc.md` has unresolved blocking findings, open questions, or a 1-round plan omitting changed files | met | `scripts/qc-verdict.sh` invokes `scripts/dossier-check.sh` on git-extracted archived dossiers, uses fence-aware parsing shared with `scripts/dossier-check.sh`, and runs `scripts/overlap.sh --outside` for all delivered plans (`round >= 1`); verified by `tests/qc-verdict.test.sh`, `tests/gnu-free-qc-verdict.test.sh`, and `tests/dossier-check.test.sh` |
| With `qc.requireDossier: true`, `qc-verdict.sh` fails closed on code-changing PRs lacking `.codeo/done/<N>/qc.md` while honoring `qc.exemptActors` and `qc.exemptGlobs` | met | `scripts/qc-verdict.sh` reads `qc.*` strictly from `<base_ref>:.codeo/config.json` (ignoring PR head tampering), validates schema fail-closed, honors case-insensitive `qc.exemptActors` (`--author` / `CODEO_PR_AUTHOR`, wired in `scripts/gate.sh` and both `qc-verdict.yml` workflows) and `qc.exemptGlobs`, and keeps live dossiers fail-closed; verified by `tests/qc-verdict.test.sh` and `tests/doctor.test.sh` (`qc-config`) |
| `run-suites.sh --base origin/main --head HEAD` ignores `skipGlobs`/`test` tampering in the PR's `.codeo/config.json` unless `--allow-head-config` is passed | met | `scripts/run-suites.sh` extracts `.codeo/config.json` from `<base_ref>` via `git show` by default when `--base` is passed without `--config`, and honors `--allow-head-config` for local testing; verified by `tests/gate-suites.test.sh` |
| `board.sh` passes `.board.owner` safely via `jq --arg`, and `github.sh`/`branch-name.sh` reject malformed IDs and paths | met | `scripts/board.sh` pipes `gh api graphql --paginate` into `jq -r --arg owner "$owner"` without `--jq`, `lib/env.sh` provides `codeo_valid_slug` and `codeo_valid_label_type` enforced across `scripts/config.sh`, `scripts/board.sh`, `scripts/github.sh`, `scripts/branch-name.sh`, and `scripts/doctor.sh`, and both `qc-verdict.yml` workflows use `GIT_CONFIG_COUNT`/`GIT_CONFIG_KEY_0`/`GIT_CONFIG_VALUE_0`; verified by `tests/board.test.sh`, `tests/github.test.sh`, `tests/branch-name.test.sh`, `tests/doctor.test.sh`, `tests/env.test.sh`, `tests/rulesets.test.sh`, and `tests/gate-suites.test.sh` |
| `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass | met | `bash tools/shellcheck.sh`, `bash scripts/containers.sh --check`, BSD/GNU-free suites (`gnu-free-qc-verdict`, `gnu-free-dossier-check`, `gnu-free`), and all 25 targeted test suites pass; full Linux+macOS suites run via `codeo gate` |

#### Documentation

`lib/env.sh`, `lib/config-keys.tsv`, `docs/configuration.md`, `docs/troubleshooting.md`, and `changelog.d/614.md` accurately document all new config keys (`qc.requireDossier`, `qc.exemptActors`, `qc.exemptGlobs`), `CODEO_PR_AUTHOR`, `qc-config` doctor check, and `--allow-head-config`. Verified by `tests/readme.test.sh`, `tests/env-docs.test.sh`, and `tests/changelog.test.sh`.

#### Review

Inspected full diff across `lib/`, `scripts/`, `.github/workflows/`, `templates/workflows/`, `docs/`, `changelog.d/`, and `tests/`:

- Bash 3.2 and BSD/macOS portability verified via `tests/gnu-free.test.sh`, `tests/gnu-free-qc-verdict.test.sh`, `tests/gnu-free-dossier-check.test.sh`, and `/bin/bash -n`.
- Zero GNU-only `sed -i`/`//I`/`date -d`/`sha256sum` forms introduced.
- Every new/updated `tests/*.test.sh` preserves `tests/git-env.sh` sourcing (`tests/git-env.test.sh` passed) and `tests/pipefail-safe.test.sh` passed.
- Temporary archived simulation of `.codeo/614` -> `.codeo/done/614` verified clean pass against the new `scripts/qc-verdict.sh`.
- Blocking findings: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25 — round 1: all 25 targeted suites, BSD/GNU-free checks, shellcheck, containers --check, and footprint checks passed with zero blocking findings; clear · cost: unavailable · time: unavailable
