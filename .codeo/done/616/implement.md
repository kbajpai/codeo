# Issue #616 — implement

| | |
|---|---|
| Issue | [#616](https://github.com/kbajpai/codeo/issues/616) — Harden codeo gate and gate-mac.sh isolation, PR approval checks, and GitHub App status pinning |
| Branch | `feat/616-harden-codeo-gate-gate-mac` |
| Updated | 2026-12-26 |

## Where this stands

Implementation complete following `docs/plans/616-harden-codeo-gate-gate-mac.md`. Full `bash tests/run.sh` (171 test files under the sanitized `env -i` host-runner allowlist), `bash tests/mac-check.sh` (30 suites), `bash tools/shellcheck.sh`, and `bash scripts/containers.sh --check` all passed. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

Implemented all planned tasks:

1. **Preserve rulesets & peer-review protections in `local` mode and add `gate.appId` pinning (`scripts/rulesets.sh`, `tools/rulesets.sh`, `scripts/doctor.sh`, `lib/config-keys.tsv`, `lib/env.sh`):**
   - Removed the `default-branch.json` zeroing transform in `local` mode from both `scripts/rulesets.sh` and `tools/rulesets.sh` so `required_approving_review_count` and `require_code_owner_review` are preserved.
   - Added optional `gate.appId` (positive integer) to pin `codeo/gate`'s `integration_id` in `codeo-gate.json` during both `check` and `apply`.
   - Updated `scripts/doctor.sh` to keep all ruleset rows (`ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags`, `ruleset-claims`) and `commit-signing` active under committed `gate.mode: "local"`, verifying `codeo/gate` (and optional `gate.appId`, or emitting an advisory warning when unpinned) and degrading gracefully to `unverified` (`ok` in plain text) only on GitHub Free private-repository HTTP 403 plan-unavailable responses.
   - Registered `gate.appId`, `gate.requireApproval`, and `gate.allowHostRunner` in `lib/config-keys.tsv`, `lib/env.sh`, and `tests/readme.test.sh`, and added multi-dev `runner: "host"` validation to `doctor.sh`'s `gate` row.
2. **PR approval, labeler verification, bot HTTP 404 handling, and authoritative `$main_wt` config (`scripts/gate.sh`):**
   - Added `gate.requireApproval` (boolean; defaults to `true` when `.github/rulesets/default-branch.json` requires >= 1 approval with empty `bypass_actors`, else `false` so solo repos like `kbajpai/codeo` continue working without friction), enforcing `reviewDecision == "APPROVED"` in `pr_trust` and re-verifying before merge in `recheck_moved`.
   - Added `pr_check_labeler` via `gh api --paginate repos/$gate_repo/issues/$pr/events?per_page=100` to verify the most recent `labeled` actor for `gate.queueLabel` holds `write`, `maintain`, or `admin` permission (rejecting `triage`-applied labels; failing closed on events API errors).
   - Added `gate_collaborator_perm` with URL-encoded logins distinguishing HTTP 404 (`EX_USAGE`, skipped cleanly by `next` so bot PRs like `dependabot[bot]` do not stall the queue) from 5xx/rate-limit/transport errors (`EX_INFRA`, failing closed).
   - Switched `gate_cfg` to `$gate_cfg_file` and added `gate_reload_trusted_settings` immediately after `wt_setup` so `gate.*` and `review.*` are read strictly from `$main_wt/.codeo/config.json` (never the invoking working tree).
3. **Hardened container, host, and macOS PR execution (`scripts/gate.sh`, `scripts/gate-mac.sh`):**
   - Hardened `gate_run_container_suite` to build `.devcontainer/Dockerfile` strictly from `$main_wt` by default (with explicit `--allow-pr-dockerfile` opt-in on `gate.sh run`), pass `--cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512` (and `--network=none` when no Compose stack is configured), mount a dedicated per-suite isolated worktree (`trial-<PR>-<suite>`), and prune stale `codeo-gate-<slug>:*` images.
   - Hardened `gate_run_host_suite` with a strict `env -i` allowlist stripping `GH_TOKEN`, `GITHUB_TOKEN`, `SSH_AUTH_SOCK`, cloud credentials, and non-allowlisted host/`CODEO_*` variables while preserving `CODEO_TEST_JOBS`, `CODEO_TEST_TIMES`, and `CODEO_TEST_PROGRESS=1`; added `gate.allowHostRunner` opt-in guard (with warning) for multi-dev repos and `$trial_wt` resets between multiple host suites and before `review_pr`.
   - Hardened `scripts/gate-mac.sh` with per-`$repo_slug/$sname` exclusive `flock` locking around shared `cacheDirs` and suite execution plus a strict `env -i` allowlist for suite commands.
4. **Docs, changelog, and tests:**
   - Updated `docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`, `docs/release-checklist.md`, and added `changelog.d/616.md`.
   - Updated and expanded `tests/fixtures/gate-lib.sh`, `tests/gate.test.sh`, `tests/gate-suites.test.sh`, `tests/gate-mac.test.sh`, `tests/rulesets.test.sh`, `tests/rulesets-portable.test.sh`, `tests/doctor-3.test.sh`, and `tests/readme.test.sh`.

## Log

- 2026-12-26 — implemented all tasks; full `tests/run.sh` (171 files under sanitized `env -i` host-runner env), `tests/mac-check.sh` (30 suites), `tools/shellcheck.sh`, and `scripts/containers.sh --check` passed · cost: unavailable · time: unavailable
