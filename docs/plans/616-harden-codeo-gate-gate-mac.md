# Plan: Harden `codeo gate` and `gate-mac.sh` isolation, PR approval checks, and GitHub App status pinning (#616)

## Goal

Harden `scripts/gate.sh`, `scripts/gate-mac.sh`, `scripts/rulesets.sh`, `tools/rulesets.sh`, and `scripts/doctor.sh` so `gate.mode: "local"` preserves peer-review and `CODEOWNERS` ruleset protections, supports GitHub App `integration_id` pinning for `codeo/gate`, enforces PR approval and labeler permissions, skips non-collaborator/bot PRs without head-of-line blocking, isolates PR execution in hardened base-branch containers and credential-stripped environments, and serializes macOS suite caches via `flock`.

## Decisions

1. **Preserve `default-branch.json` peer-review rules in `local` mode & support `gate.appId` pinning:**
   - Remove the `default-branch.json` zeroing transform (`required_approving_review_count = 0`, `require_code_owner_review = false`) from both `scripts/rulesets.sh` and `tools/rulesets.sh`.
   - Add optional repository-wide config key `gate.appId` (positive integer). When set, `scripts/rulesets.sh` and `tools/rulesets.sh` inject `integration_id: <appId>` onto the `codeo/gate` entry of `codeo-gate.json` for both `check` and `apply`.
   - Update `scripts/doctor.sh` so committed `gate.mode == "local"` continues fetching `repos/$repo/rules/branches/$base_enc` and verifying all ruleset rows (`ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags`, `ruleset-claims`) plus `commit-signing`. Under `local`, `ruleset` checks for `codeo/gate` (enforcing `integration_id == gate.appId` when configured, or emitting an advisory `unverified` warning when unpinned). On private GitHub Free repos where GitHub returns the exact HTTP 403 plan-unavailable error (`Upgrade to GitHub Pro or make this repository public to enable this feature`), `local` mode degrades ruleset rows to `unverified` (`ok` in plain text) while `github` mode continues to fail.
2. **PR approval (`gate.requireApproval`), labeler permission checks, and HTTP 404 bot handling:**
   - Add optional boolean config key `gate.requireApproval`. When explicitly set (`true`/`false`), that value wins. When omitted, default to `true` if `$main_wt/.github/rulesets/default-branch.json` requires `required_approving_review_count >= 1` with empty `bypass_actors` (multi-dev repo), and `false` otherwise (preserving solo repos such as `kbajpai/codeo`).
   - Include `reviewDecision` in `pr_load` and enforce `reviewDecision == "APPROVED"` in `pr_trust` (and re-verify before merge in `recheck_moved`) whenever `gate.requireApproval` is active.
   - Verify who applied `gate.queueLabel` via `gh api --paginate "repos/$gate_repo/issues/$pr/events?per_page=100"` whenever the PR carries `gate.queueLabel` (or is selected from the queue in `queued_pr`/`cmd_next`). Reject labels applied by `triage`/`read`/non-collaborator users (requiring `write`, `maintain`, or `admin`). Fail closed (`EX_INFRA`) on events API errors.
   - In collaborator permission lookup (`gate_collaborator_perm`), URL-encode the login and distinguish HTTP 404 (`not a collaborator` / bot account such as `dependabot[bot]`, exiting `EX_USAGE` so `gate next` skips cleanly without stalling) from 5xx/rate-limit/transport errors (`EX_INFRA`, failing closed).
3. **Authoritative `$main_wt/.codeo/config.json` loading:**
   - Update `gate_cfg` to read from `$gate_cfg_file`. Immediately after `wt_setup` checks out `$main_wt`, verify `$main_wt/.codeo/config.json` is a regular JSON file, switch `gate_cfg_file="$main_wt/.codeo/config.json"`, reload `gate.*` settings (merged with per-user overrides and env), re-verify `gate_require_local` (when merging) and `pr_trust`, and ensure `review_prepare` and `gate_comment_author_trusted` read strictly from `$main_wt/.codeo/config.json`.
4. **Hardened container and host suite isolation:**
   - In `gate_run_container_suite`:
     - Build `.devcontainer/Dockerfile` strictly from `$main_wt` by default. Add an explicit `--allow-pr-dockerfile` flag on `gate.sh run` for PRs legitimately updating `.devcontainer/Dockerfile` (still rejecting symlinks).
     - Harden `docker run` with `--cap-drop=ALL`, `--security-opt=no-new-privileges`, `--pids-limit=512`, and `--network=none` when no Compose stack is configured.
     - Run each container suite against its own dedicated worktree `$gate_state/trial-${pr}-${key_low}` at `$TRIAL_SHA` (cleaned in `gate_container_teardown` and `wt_cleanup`), and reset `$trial_wt` between multiple local host suites so suites cannot tamper with each other's working tree.
     - Prune stale `codeo-gate-<slug>:*` images (all tags for this repo other than the active `$img`) after building.
   - In `gate_run_host_suite`:
     - Replace `env -u CODEO_*` with a strict `env -i` allowlist (`PATH`, `HOME`, `LANG`, `LC_*`, `TERM`, `TMPDIR`, `USER`, `LOGNAME`, `XDG_*`, `TZ`, `SHELL`, `NO_COLOR`, `CI`, `CODEO_TEST_JOBS`, `CODEO_TEST_TIMES`, plus `CODEO_TEST_PROGRESS=1`), stripping `GH_TOKEN`, `GITHUB_TOKEN`, `SSH_AUTH_SOCK`, cloud credentials, and host secrets.
     - Add optional boolean config key `gate.allowHostRunner` (default `false`). When `gate.requireApproval` is active (multi-dev repo), refuse `runner: "host"` unless `gate.allowHostRunner: true` is explicitly set (and emit a warning recommending `runner: "container"` or `gate.mode: "github"`). Solo repos (`gate.requireApproval == false`) continue running host suites with sanitized env.
5. **Hardened `scripts/gate-mac.sh`:**
   - Acquire a per-`$repo_slug/$sname` exclusive `flock` (`$cache_base/$sname.lock` on fd 8, waited interruptibly so `TERM`/`INT`/`HUP` cancels immediately, closed with `8>&-` in suite children) before creating/symlinking shared `cacheDirs` and running suite commands, releasing after each suite.
   - Sanitize the environment passed to suite commands via an `env -i` allowlist (`PATH`, `HOME`, `LANG`, `LC_*`, `TERM`, `TMPDIR`, `USER`, `LOGNAME`, `XDG_*`, `TZ`, `SHELL`, `NO_COLOR`, `CI`, `CODEO_TEST_JOBS`, `CODEO_TEST_TIMES`, `CODEO_GATE_CACHE_DIR`).
   - Document ephemeral VM isolation (e.g. Tart / Parallels / dedicated ephemeral Mac VMs) for multi-dev Mac workers and recommend `gate.mode: "github"` for multi-dev teams.

## Tasks

1. **Config schema & rulesets (`lib/config-keys.tsv`, `lib/env.sh`, `scripts/rulesets.sh`, `tools/rulesets.sh`):**
   - Register `gate.appId`, `gate.requireApproval`, and `gate.allowHostRunner`.
   - Preserve `default-branch.json` review counts and `require_code_owner_review` in `local` mode and support `gate.appId` pinning on `codeo-gate.json`.
   - Update `tests/rulesets.test.sh` and `tests/rulesets-portable.test.sh`.
2. **Doctor ruleset & gate checks (`scripts/doctor.sh`, `tests/doctor-3.test.sh`):**
   - Keep ruleset checks active under committed `gate.mode == "local"`, checking `codeo/gate` (+ optional `gate.appId`) on `ruleset` and handling GitHub Free HTTP 403 gracefully as `unverified`.
   - Validate multi-dev `runner: "host"` opt-in on the `gate` row.
   - Update and expand `tests/doctor-3.test.sh`.
3. **Gate hardening (`scripts/gate.sh`, `tests/fixtures/gate-lib.sh`, `tests/gate.test.sh`, `tests/gate-suites.test.sh`):**
   - Switch `gate_cfg` to `$main_wt/.codeo/config.json` after `wt_setup`, add `gate.requireApproval`, labeler verification via issue events API, HTTP 404 vs 5xx collaborator lookup, strict `env -i` host allowlist, multi-dev `allowHostRunner` guard, base-branch Dockerfile default + `--allow-pr-dockerfile`, hardened `docker run` flags, per-suite worktree isolation, and stale image pruning.
   - Update fixtures and add comprehensive tests in `tests/gate.test.sh` and `tests/gate-suites.test.sh`.
4. **Mac worker hardening (`scripts/gate-mac.sh`, `tests/gate-mac.test.sh`):**
   - Add per-`$repo_slug/$sname` `flock` locking around cacheDirs + suite execution and strict `env -i` allowlist for suite commands.
   - Add concurrency locking and env-stripping tests to `tests/gate-mac.test.sh`.
5. **Documentation & changelog:**
   - Update `docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`, `docs/release-checklist.md`, and add `changelog.d/616.md`.
6. **Verification:**
   - Run `bash tools/shellcheck.sh`, `bash scripts/containers.sh --check`, `bash tests/mac-check.sh`, `bash scripts/dossier-check.sh .codeo/616`, `bash scripts/overlap.sh --outside 616 --base origin/main`, and full `bash tests/run.sh` in a clean detached environment.
