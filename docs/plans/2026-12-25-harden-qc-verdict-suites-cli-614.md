# Issue #614 Plan — Harden `qc-verdict.sh`, Base Config in `run-suites.sh`, and CLI Input Validation

**Issue:** [#614](https://github.com/kbajpai/codeo/issues/614) (`S6`, Phase 3 — Server-Side Git, CI, Rulesets & Merge Gate)  
**Branch:** `feat/614-make-qc-verdict-enforce-dossier`  
**Base:** `origin/main` at `96940372533d57bf35ac916c3da266003f148415`

## Goal

Close server-side CI verification and CLI input-hardening gaps:

1. Enforce `scripts/dossier-check.sh`, fence-aware verdict parsing, all-round (`round >= 1`) footprint checks, and optional fail-closed missing-dossier enforcement (`qc.requireDossier`, `qc.exemptActors[]`, `qc.exemptGlobs[]`) in `scripts/qc-verdict.sh`.
2. Make `scripts/run-suites.sh --base <ref> --head <ref>` read `.codeo/config.json` from `<ref>` by default (ignoring PR head tampering with `skipGlobs` or `suites[].test`) unless `--config` or `--allow-head-config` is explicitly supplied.
3. Eliminate `jq` filter splicing in `scripts/board.sh`, validate `.repo.owner`, `.repo.name`, `.board.owner`, numeric issue/PR IDs, workflow filenames, and `.labelTypes` values across `config.sh`, `board.sh`, `github.sh`, `branch-name.sh`, and `doctor.sh`, and pass `GH_TOKEN` via `GIT_CONFIG_COUNT`/`GIT_CONFIG_KEY_0`/`GIT_CONFIG_VALUE_0` plus `CODEO_PR_AUTHOR` via `env:` in `.github/workflows/qc-verdict.yml` and `templates/workflows/qc-verdict.yml`.

## Design Decisions

1. **Passing PR author login into `qc-verdict.sh`:**
   - Support `--author <login>` on the CLI and `CODEO_PR_AUTHOR` via environment variable (CLI flag takes precedence).
   - Both `.github/workflows/qc-verdict.yml` and `templates/workflows/qc-verdict.yml` bind `CODEO_PR_AUTHOR: ${{ github.event.pull_request.user.login }}` in the step's `env:` block (never interpolating `${{ ... }}` in `run:`), and `scripts/gate.sh` passes `CODEO_PR_AUTHOR="$PR_AUTHOR"` when invoking `qc-verdict.sh`.
   - `qc.exemptActors[]` matching is case-insensitive exact match using POSIX `tr` (Bash 3.2/BSD portable).
2. **`qc.requireDossier` in `codeo`'s own `.codeo/config.json`:**
   - Keep `.qc` omitted (defaulting `qc.requireDossier` to `false`) in `codeo`'s own `.codeo/config.json` for now so automated release PRs (`tools/release.sh`) and existing doctor/config tests remain unaffected; repos opting in set `qc.requireDossier: true` with explicit `qc.exemptActors` / `qc.exemptGlobs`.
3. **Trusted config source in `qc-verdict.sh`:**
   - Read `qc.*` strictly from `<base_ref>:.codeo/config.json` (never from `<head_ref>`), failing closed if `.qc` is malformed.
   - If `<base_ref>:.codeo/config.json` is absent (e.g., repos without config), default `qc.requireDossier` to `false`.
4. **`dossier-check.sh` integration & fence-aware parsing:**
   - Update `qc-verdict.sh` and `dossier-check.sh` (`decision_of` and `last_round_clear`) to strip `\r` and ignore fenced code blocks (` ``` ` / `~~~`) so fenced `### Round` headings or fenced `**Verdict: clear.**` spans cannot spoof verdicts in either script.
   - For each judged (`qc.md` in diff) or delivered (`plan.md` added/renamed in diff) numeric archive under `.codeo/done/<N>/`, extract the dossier files (`issue.md`, `init.md`, `plan.md`, `implement.md`, `qc.md`, `close.md`) from `<head_ref>` into a scratch directory and run `scripts/dossier-check.sh`. Only `FAIL` lines (exit 1) or usage errors (exit 2) fail `qc-verdict.sh`; benign `drift` findings (such as intake `issue.md` header/sections drift) exit 0 and do not fail.
5. **All-round footprint verification:**
   - Run `scripts/overlap.sh --outside <N> --base <base> --head <head_ref>` for every delivered archive with `plan.md` (`round >= 1`, mapping an unheaded first round to round `1`).
   - Guard empty `mine` / `my_globs` arrays in `scripts/overlap.sh` under `set -u`.
6. **Input validation helpers:**
   - Add `codeo_valid_slug` (`^[A-Za-z0-9._-]+$`, rejecting `.` and `..`) and `codeo_valid_label_type` (`^[a-z][a-z0-9-]*$`) in `lib/env.sh`.
   - Enforce `codeo_valid_slug` on `.repo.owner`, `.repo.name`, and `.board.owner` in `scripts/config.sh validate`, `scripts/board.sh`, and `scripts/github.sh`, and on workflow file arguments in `scripts/github.sh`.
   - Enforce numeric IDs (`^[0-9]+$`) on every issue/PR verb in `scripts/github.sh` and on `scripts/branch-name.sh`.
   - Enforce `codeo_valid_label_type` on `.labelTypes` values in `scripts/branch-name.sh` and `scripts/doctor.sh` (`ruleset-branches`, under both `github` and `local` gate modes).
   - Add an optional `qc-config` check in `scripts/doctor.sh` (printed only when `.qc` is present in `.codeo/config.json`) validating `qc.requireDossier`, `qc.exemptActors`, and `qc.exemptGlobs`.

## Implementation Tasks

1. **Config schema, helpers & docs:** Update `lib/env.sh`, `lib/config-keys.tsv`, `scripts/config.sh`, `docs/configuration.md`, `docs/troubleshooting.md`, and `tests/readme.test.sh`.
2. **Fence-aware `dossier-check.sh`, safe `overlap.sh`, and hardened `qc-verdict.sh` + `gate.sh`:**
   - Make `decision_of` and `last_round_clear` fence-aware in `scripts/dossier-check.sh`.
   - Fix empty-array expansion in `scripts/overlap.sh`.
   - Implement `--author` / `CODEO_PR_AUTHOR`, fence-aware verdict parsing, git-extracted `dossier-check.sh` execution, `round >= 1` footprint checking, and base-config `qc.requireDossier`/`qc.exemptActors`/`qc.exemptGlobs` in `scripts/qc-verdict.sh`.
   - Pass `CODEO_PR_AUTHOR="$PR_AUTHOR"` in `scripts/gate.sh`.
3. **Base-branch config in `scripts/run-suites.sh`:**
   - Extract `.codeo/config.json` from `--base <ref>` by default when `--config` and `--allow-head-config` are not passed; add `--allow-head-config`.
4. **CLI hardening & workflows:**
   - Pipe `gh api graphql --paginate` into `jq -r --arg owner "$owner"` and validate owners/repo in `scripts/board.sh`.
   - Validate repo owner/name, numeric issue/PR IDs, workflow files, and commit SHAs in `scripts/github.sh`.
   - Validate numeric issue ID and `.labelTypes` in `scripts/branch-name.sh`.
   - Validate `.labelTypes` and `.qc` (`qc-config`) in `scripts/doctor.sh`.
   - Switch `.github/workflows/qc-verdict.yml` and `templates/workflows/qc-verdict.yml` to `GIT_CONFIG_COUNT`/`GIT_CONFIG_KEY_0`/`GIT_CONFIG_VALUE_0` and `CODEO_PR_AUTHOR`.
5. **Tests & changelog:**
   - Add/update tests in `tests/qc-verdict.test.sh`, `tests/dossier-check.test.sh`, `tests/qc-skill.test.sh`, `tests/gate-suites.test.sh`, `tests/board.test.sh`, `tests/github.test.sh`, `tests/branch-name.test.sh`, `tests/doctor.test.sh`, `tests/env.test.sh`, `tests/readme.test.sh`, and `tests/rulesets.test.sh`.
   - Add `changelog.d/614.md`.

## Verification Plan

Run with `ANTIGRAVITY_*`/`AGY_*`/`JETSKI_*` stripped:
- `bash tools/shellcheck.sh`
- `bash scripts/containers.sh --check`
- `bash tests/qc-verdict.test.sh` and `bash tests/gnu-free-qc-verdict.test.sh`
- `bash tests/dossier-check.test.sh` and `bash tests/gnu-free-dossier-check.test.sh`
- `bash tests/gnu-free.test.sh`, `bash tests/outcome-heading.test.sh`, `bash tests/qc-skill.test.sh`, `bash tests/prune.test.sh`
- `bash tests/gate-suites.test.sh`, `bash tests/gate.test.sh`
- `bash tests/board.test.sh`, `bash tests/github.test.sh`, `bash tests/branch-name.test.sh`
- `bash tests/doctor.test.sh`, `bash tests/doctor-2.test.sh`, `bash tests/doctor-3.test.sh`, `bash tests/env.test.sh`, `bash tests/env-docs.test.sh`
- `bash tests/readme.test.sh`, `bash tests/rulesets.test.sh`, `bash tests/ci-workflow.test.sh`, `bash tests/git-env.test.sh`
- Self-check `.codeo/614` with `bash scripts/dossier-check.sh .codeo/614` and test the new `scripts/qc-verdict.sh` against a temporary archived copy of this branch.
