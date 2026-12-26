# Issue #616 — plan

| | |
|---|---|
| Issue | [#616](https://github.com/kbajpai/codeo/issues/616) — Harden codeo gate and gate-mac.sh isolation, PR approval checks, and GitHub App status pinning |
| Branch | `feat/616-harden-codeo-gate-gate-mac` |
| Updated | 2026-12-26 |

## Where this stands

Planned. Plan saved at `docs/plans/616-harden-codeo-gate-gate-mac.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/616-harden-codeo-gate-gate-mac.md`.

Decisions:

- Stop zeroing `required_approving_review_count` and `require_code_owner_review` in `local` mode in both `scripts/rulesets.sh` and `tools/rulesets.sh`, and add optional `gate.appId` (positive integer) to pin `codeo/gate`'s `integration_id` in `codeo-gate.json`.
- Keep all base/branch/tag/review/bypass/claims ruleset checks and `commit-signing` active in `scripts/doctor.sh` under committed `gate.mode == "local"` (checking `codeo/gate` and optional `gate.appId` on the `ruleset` row, while gracefully degrading GitHub Free private-repo plan-unavailable HTTP 403 responses to `unverified`).
- Add `gate.requireApproval` (boolean; defaults to `true` when `.github/rulesets/default-branch.json` requires >= 1 approval with empty `bypass_actors`, else `false` so solo repos like `kbajpai/codeo` continue working seamlessly), enforce `reviewDecision == "APPROVED"` when active, verify who applied `gate.queueLabel` via GitHub issue events (rejecting `triage`/non-writer labelers), and distinguish HTTP 404 (`EX_USAGE`, skipped cleanly for bots like `dependabot[bot]`) from 5xx/transport errors (`EX_INFRA`) in collaborator permission lookups.
- Read `gate.*` and `review.*` strictly from `$main_wt/.codeo/config.json` once `wt_setup` creates `$main_wt` (never trusting dirty working-tree overrides during a run).
- Harden `gate_run_container_suite` to build `.devcontainer/Dockerfile` strictly from `$main_wt` by default (with explicit `--allow-pr-dockerfile` opt-in on `gate.sh run`), pass `--cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512` (and `--network=none` without Compose), isolate worktrees between suites, and prune stale `codeo-gate-<slug>:*` images.
- Harden `gate_run_host_suite` with a strict `env -i` allowlist stripping `GH_TOKEN`/`GITHUB_TOKEN`/`SSH_AUTH_SOCK`/cloud credentials while preserving `CODEO_TEST_JOBS`/`CODEO_TEST_TIMES`/`CODEO_TEST_PROGRESS=1`, and require explicit `gate.allowHostRunner: true` opt-in (with warning) for `runner: "host"` in multi-dev repos (`gate.requireApproval == true`).
- Harden `scripts/gate-mac.sh` with per-`$repo_slug/$sname` exclusive `flock` locking around `cacheDirs` and suite execution plus a strict `env -i` allowlist for suite commands, and document ephemeral VM isolation for multi-dev Mac workers.

Documentation pages changed under `docs/`: `docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`, `docs/release-checklist.md`.

### Footprint

```
files:      lib/config-keys.tsv, lib/env.sh, scripts/rulesets.sh, tools/rulesets.sh, scripts/doctor.sh, scripts/gate.sh, scripts/gate-mac.sh, docs/gate.md, docs/configuration.md, docs/troubleshooting.md, docs/setting-up.md, docs/skills.md, docs/release-checklist.md, docs/plans/616-harden-codeo-gate-gate-mac.md, changelog.d/616.md, tests/fixtures/gate-lib.sh, tests/gate.test.sh, tests/gate-suites.test.sh, tests/gate-mac.test.sh, tests/rulesets.test.sh, tests/rulesets-portable.test.sh, tests/doctor-3.test.sh, tests/readme.test.sh
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-26 — planned: docs/plans/616-harden-codeo-gate-gate-mac.md · cost: unavailable · time: unavailable
