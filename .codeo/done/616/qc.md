# Issue #616 — qc

| | |
|---|---|
| Issue | [#616](https://github.com/kbajpai/codeo/issues/616) — Harden codeo gate and gate-mac.sh isolation, PR approval checks, and GitHub App status pinning |
| Branch | `feat/616-harden-codeo-gate-gate-mac` |
| Updated | 2026-12-26 |

## Where this stands

Round 1 graded `1b032f20` against `origin/main` merge-base `1bfef9fc184cea8350295f3326a6c10765cf0bf1`: full `bash tests/run.sh` (171 test files under the sanitized `env -i` host-runner allowlist), `bash tests/mac-check.sh` (30 suites), `bash tools/shellcheck.sh`, `bash scripts/containers.sh --check`, `bash scripts/overlap.sh --outside 616 --base origin/main`, and `bash scripts/dossier-check.sh .codeo/616` all pass with zero blocking findings. Clear to `/codeo:close`.

## Questions

None.

## Notes

## Outcome

### Round 1 — 2026-12-26

Graded base: 1bfef9fc184cea8350295f3326a6c10765cf0bf1

HEAD `1b032f20` (implementation + plan + `implement.md`).

#### Commands

| Command | Result |
|---|---|
| `bash tools/shellcheck.sh` | exit 0 (0 warnings) |
| `bash scripts/containers.sh --check` | exit 0 (`ok` on all managed files) |
| `bash scripts/overlap.sh --outside 616 --base origin/main` | exit 0 (empty output — footprint covers all changed files) |
| `bash scripts/dossier-check.sh .codeo/616` | exit 0 (0 FAILs; only benign intake `issue.md` drift) |
| `bash tests/run.sh` (full 171 test files under sanitized `env -i` host-runner env, detached from `/dev/tty`, `SIGHUP=DEFAULT`) | exit 0, `all cases passed` |
| `bash tests/mac-check.sh` (under sanitized env) | exit 0, 30 files, `all cases passed` (`mac-check: suites ok`) |

#### Criteria

| Acceptance criterion | Verdict | Settled by |
|---|---|---|
| `local` mode preserves `required_approving_review_count` and `require_code_owner_review` in rulesets, and `doctor.sh` continues verifying rulesets when `gate.mode == "local"` | met | `scripts/rulesets.sh`, `tools/rulesets.sh` (removed `default-branch.json` zeroing, added `gate.appId` pinning), and `scripts/doctor.sh` (active ruleset verification in `local` mode checking `codeo/gate` + optional `gate.appId`, graceful GitHub Free 403 degradation); verified by `tests/rulesets.test.sh`, `tests/rulesets-portable.test.sh`, and `tests/doctor-3.test.sh` |
| `gate.sh` verifies who applied `gate.queueLabel` (refusing `triage`-applied labels), enforces `reviewDecision == "APPROVED"` when configured, and skips non-collaborator/bot PRs without stalling the queue | met | `scripts/gate.sh` (`pr_check_labeler` via GitHub issue events API, `gate.requireApproval` with multi-dev auto-default and pre-merge re-check, `gate_collaborator_perm` distinguishing HTTP 404 `EX_USAGE` from 5xx/transport `EX_INFRA`); verified by `tests/gate.test.sh` |
| `gate.sh` reads `gate.*`/`review.*` and builds `.devcontainer/Dockerfile` from `$main_wt`, runs container suites with dropped capabilities and `no-new-privileges`, and strips credentials from host-runner env | met | `scripts/gate.sh` (`gate_reload_trusted_settings`, base-branch Dockerfile default + `--allow-pr-dockerfile`, `--cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512`, `--network=none` without Compose, isolated per-suite worktrees + host `$trial_wt` resets, stale `codeo-gate-*` image pruning, strict `env -i` host allowlist + `gate.allowHostRunner` multi-dev guard); verified by `tests/gate.test.sh` and `tests/gate-suites.test.sh` |
| `gate-mac.sh` serializes concurrent runs per repo/suite via `flock` and sanitizes suite env | met | `scripts/gate-mac.sh` (per-`$repo_slug/$sname` exclusive `flock` on fd 8 around `cacheDirs` and suite execution, strict `env -i` allowlist preserving `CODEO_GATE_CACHE_DIR` and safe OS vars); verified by `tests/gate-mac.test.sh` |
| `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass | met | All three commands exited 0 with zero failures (`tools/shellcheck.sh` 0 warnings, `tests/mac-check.sh` 30 suites ok, full `tests/run.sh` 171 files `all cases passed` under sanitized `env -i` env) |

#### Documentation

`docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`, `docs/release-checklist.md`, `lib/env.sh`, `lib/config-keys.tsv`, and `changelog.d/616.md` accurately document all new config keys (`gate.appId`, `gate.requireApproval`, `gate.allowHostRunner`), `--allow-pr-dockerfile`, active `local`-mode ruleset verification, PR approval/labeler checks, `$main_wt` config/Dockerfile isolation, container/host/Mac hardening, and ephemeral VM isolation guidance for multi-dev Mac workers. Verified by `tests/readme.test.sh`, `tests/env-docs.test.sh`, `tests/changelog.test.sh`, `tests/skills-doc.test.sh`, and `tests/doctor-3.test.sh`.

#### Review

Inspected full `git diff origin/main...HEAD` (25 files changed, +1180 / -287):

- Zero GNU-only forms in portable scripts/tests (`tests/gnu-free.test.sh` and `tests/mac-check.sh` passed).
- `tests/git-env.test.sh`, `tests/env-docs.test.sh`, `tests/pipefail-safe.test.sh`, `tests/doctor-cases.test.sh`, `tests/readme.test.sh`, and `tools/shellcheck.sh` all passed with zero findings.
- `scripts/overlap.sh --outside 616 --base origin/main` exited 0 with empty output; `scripts/dossier-check.sh .codeo/616` exited 0 with 0 FAILs.
- Solo-repository compatibility verified: `kbajpai/codeo` (`bypass_actors` present on `.github/rulesets/default-branch.json`) defaults `gate.requireApproval` to `false` and passes all 171 test files under `gate_run_host_suite`'s exact `env -i` allowlist.
- Blocking findings: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — round 1: full `tests/run.sh` (171 files under sanitized `env -i` env), `tests/mac-check.sh` (30 suites), `tools/shellcheck.sh`, `scripts/containers.sh --check`, `scripts/overlap.sh --outside`, and `scripts/dossier-check.sh` passed with zero blocking findings; clear · cost: unavailable · time: unavailable
