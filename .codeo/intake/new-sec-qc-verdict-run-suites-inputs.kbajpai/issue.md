# Issue — issue

## Status

Drafted for Review Gate (Phase 3 — Server-Side Git, CI, Rulesets & Merge Gate, plan item `S6`). Approved in principle via `multi-dev-security-implementation-plan.md`; awaiting explicit per-issue Review Gate approval before GitHub creation.

- **Title:** Make qc-verdict enforce dossier-check and optional fail-closed mode, read base config in run-suites, and harden CLI inputs
- **Issue Type:** none (user-owned repository)
- **Labels:** `enhancement`
- **Priority:** `priority: high` — Closes server-side CI bypasses where missing dossiers, unresolved blocking findings, or PR-modified skipGlobs pass checks green, plus fixes jq filter injection in board.sh.

## Draft Body

### Description

Strengthen server-side CI verification so `qc-verdict.sh` runs full dossier validation (`dossier-check.sh` and 1-round footprint checks) and supports fail-closed enforcement for missing dossiers, make `run-suites.sh` read `.codeo/config.json` from the base branch by default, and harden input validation in `board.sh`, `github.sh`, and `branch-name.sh`.

### Motivation / Context

Today, several CI and CLI gaps let broken or unreviewed PRs pass checks:
- `scripts/qc-verdict.sh` exits `0` on PRs with **no dossier** or **no `qc.md`**, never runs `scripts/dossier-check.sh` (so unresolved blocking findings or open questions pass), and skips `overlap.sh --outside` on all 1-round plans (`plan_round >= 2` only).
- `scripts/run-suites.sh --base <ref> --head <ref>` defaults to reading `.codeo/config.json` from the **PR head**, allowing a PR to broaden `skipGlobs` to `"**"` (`exit 0`) or replace `suites[].test` with `"true"`.
- `scripts/board.sh` splices `.board.owner` directly into a `gh api --jq` expression (allowing `jq` filter injection), `scripts/github.sh` interpolates issue/PR/workflow arguments into REST URLs without validation, and `scripts/branch-name.sh` does not validate `.labelTypes` characters.

### Key Requirements

1. **Harden `scripts/qc-verdict.sh`:**
   - Invoke `scripts/dossier-check.sh` inside `qc-verdict.sh` (enforcing `blocking-to-close`, `open-question`, `verdict-route`, `finished-qc-clear`, `finished-pr`, and fence-aware parsing).
   - Run `overlap.sh --outside` footprint verification for **all** delivered plans (`round >= 1`), not just `plan_round >= 2`.
   - Add config keys `qc.requireDossier` (boolean, default `false` when omitted for backward compatibility; `true` in new team setups), `qc.exemptActors[]` (e.g., `dependabot[bot]`), and `qc.exemptGlobs[]` (e.g., docs/release exemptions) so enabled repos **fail closed** when a code-changing PR lacks an archived `.codeo/done/<N>/qc.md`.
2. **Read base-branch config in `scripts/run-suites.sh`:**
   - When `--base <ref>` is passed without `--config`, extract `.codeo/config.json` from `<ref>` by default (adding an explicit `--allow-head-config` flag for local testing of config edits).
3. **Fix `board.sh` `jq` injection and CLI argument validation:**
   - In `scripts/board.sh`, pipe `gh api` JSON to `jq --arg owner "$owner"` rather than splicing `$owner` into `--jq`.
   - Validate `.repo.owner`, `.repo.name`, and `.board.owner` against `^[A-Za-z0-9._-]+$` (rejecting `.`/`..`), validate numeric issue/PR IDs in `scripts/github.sh`, and validate `.labelTypes` values in `scripts/branch-name.sh` and `scripts/doctor.sh` against `^[a-z][a-z0-9-]*$`.
   - In `qc-verdict.yml` and `templates/workflows/qc-verdict.yml`, pass `GH_TOKEN` via `GIT_CONFIG_COUNT`/`GIT_CONFIG_KEY_0`/`GIT_CONFIG_VALUE_0` instead of `git -c` CLI args.

### Acceptance Criteria

- [ ] `qc-verdict.sh` fails on a PR whose `qc.md` has unresolved blocking findings, open questions, or a 1-round plan omitting changed files.
- [ ] With `qc.requireDossier: true`, `qc-verdict.sh` fails closed on code-changing PRs lacking `.codeo/done/<N>/qc.md` while honoring `qc.exemptActors` and `qc.exemptGlobs`.
- [ ] `run-suites.sh --base origin/main --head HEAD` ignores `skipGlobs`/`test` tampering in the PR's `.codeo/config.json` unless `--allow-head-config` is passed.
- [ ] `board.sh` passes `.board.owner` safely via `jq --arg`, and `github.sh`/`branch-name.sh` reject malformed IDs and paths.
- [ ] `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Replacing PR-committed `qc.md` with a cryptographic server-side attestation (peer review + `CODEOWNERS` in S7 and GitHub App status in S8 provide the server-side trust boundary).

### Open Questions

For `/codeo:plan`:
- How should `qc-verdict.yml` pass the PR author login into `qc-verdict.sh` for `qc.exemptActors` evaluation safely via `env:`?
- Should `qc.requireDossier` also be enabled in `codeo-home`'s own `.codeo/config.json` (with `release/**` / docs exemptions)?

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

- `scripts/qc-verdict.sh`, `scripts/dossier-check.sh`, `scripts/run-suites.sh`
- `scripts/board.sh`, `scripts/github.sh`, `scripts/branch-name.sh`
- `lib/config-keys.tsv`, `lib/env.sh`
- `.github/workflows/qc-verdict.yml`, `templates/workflows/qc-verdict.yml`
