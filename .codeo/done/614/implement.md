# Issue #614 — implement

| | |
|---|---|
| Issue | [#614](https://github.com/kbajpai/codeo/issues/614) — Make qc-verdict enforce dossier-check and optional fail-closed mode, read base config in run-suites, and harden CLI inputs |
| Branch | `feat/614-make-qc-verdict-enforce-dossier` |
| Updated | 2026-12-25 |

## Where this stands

Implementation complete on commit `54e39c06` following `docs/plans/2026-12-25-harden-qc-verdict-suites-cli-614.md`. All targeted test suites, BSD/GNU-free checks, `bash tools/shellcheck.sh`, and `bash scripts/containers.sh --check` pass. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

Implemented all planned tasks in commit `54e39c069caccc34cc3d330923212a0f1637b4b6`:

1. **Hardened `scripts/qc-verdict.sh`, `scripts/dossier-check.sh`, `scripts/overlap.sh`, and `scripts/gate.sh`:**
   - Made `## Outcome`, `### Round`, and decision-span parsing fence-aware and CRLF-safe in both `scripts/qc-verdict.sh` and `scripts/dossier-check.sh` (`decision_of`, `last_round_clear`).
   - Added git-extracted `scripts/dossier-check.sh` enforcement inside `scripts/qc-verdict.sh` for every judged (`qc.md` in diff) and delivered (`plan.md` added/renamed in diff) numeric archive under `.codeo/done/<N>/`, failing on `FAIL` findings (`blocking-to-close`, `open-question`, `verdict-route`, `finished-qc-clear`, `finished-pr`, etc.) while ignoring benign `drift` (such as intake `issue.md` drift).
   - Extended `scripts/overlap.sh --outside` footprint checks in `scripts/qc-verdict.sh` to all delivered plans (`round >= 1`, mapping an unheaded first round to round 1) and hardened empty-array expansions in `scripts/overlap.sh`.
   - Added base-branch config support for `qc.requireDossier`, `qc.exemptActors[]`, and `qc.exemptGlobs[]` (read strictly from `<base_ref>:.codeo/config.json`, never from `<head_ref>`), with PR author supplied via `--author <login>` or `CODEO_PR_AUTHOR` (wired in `scripts/gate.sh` and both `qc-verdict.yml` workflows).
2. **Base-branch config in `scripts/run-suites.sh`:**
   - Extracted `.codeo/config.json` from `--base <ref>` by default when `--base` is passed without `--config`, ignoring PR head tampering with `skipGlobs` or `suites[].test`, and added `--allow-head-config` for local testing of config edits.
3. **CLI input validation & workflow hardening:**
   - Replaced `$owner` filter splicing in `scripts/board.sh` with piped `jq -r --arg owner "$owner"` over `gh api graphql --paginate` JSON output.
   - Added `codeo_valid_slug` and `codeo_valid_label_type` helpers in `lib/env.sh`, validating `.repo.owner`, `.repo.name`, and `.board.owner` across `scripts/config.sh`, `scripts/board.sh`, and `scripts/github.sh`; validating numeric issue/PR IDs, workflow filenames, and commit SHAs in `scripts/github.sh`; validating numeric issue IDs and `.labelTypes` values in `scripts/branch-name.sh`; and validating `.labelTypes` values in `scripts/doctor.sh` (`ruleset-branches`, under both `github` and `local` modes) plus adding the optional `qc-config` doctor check.
   - Updated `.github/workflows/qc-verdict.yml` and `templates/workflows/qc-verdict.yml` to pass `GH_TOKEN` via `GIT_CONFIG_COUNT=1`/`GIT_CONFIG_KEY_0`/`GIT_CONFIG_VALUE_0` instead of `git -c`, and pass `CODEO_PR_AUTHOR` via `env:`.
4. **Docs, changelog, and tests:**
   - Updated `lib/config-keys.tsv`, `docs/configuration.md`, `docs/troubleshooting.md`, and added `changelog.d/614.md`.
   - Updated and expanded tests in `tests/qc-verdict.test.sh`, `tests/dossier-check.test.sh`, `tests/qc-skill.test.sh`, `tests/gate-suites.test.sh`, `tests/board.test.sh`, `tests/github.test.sh`, `tests/branch-name.test.sh`, `tests/doctor.test.sh`, `tests/env.test.sh`, `tests/readme.test.sh`, and `tests/rulesets.test.sh`.

## Log

- 2026-12-25 — implemented all tasks on commit 54e39c06; all 25 targeted test suites, shellcheck, and containers --check passed · cost: unavailable · time: unavailable
