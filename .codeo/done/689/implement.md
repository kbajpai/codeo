# Issue #689 — implement

| | |
|---|---|
| Issue | [#689](https://github.com/kbajpai/codeo/issues/689) — gate: post codeo/gate as a GitHub App so gate.appId can be pinned |
| Branch | `feat/689-gate-post-codeo-gate-github` |
| Updated | 2026-12-27 |

## Where this stands

Implementation complete and verified; ready for `/codeo:qc`.

## Questions

None.

## Notes

- `CODEO_GATE_APP_KEY_FILE` is documented in `docs/gate.md` and `docs/configuration.md` (`tests/env-docs.test.sh` passes with zero allowlist additions).
- Base64url translation uses `tr '/+' '_-'` (neither argument starts with `-`), ensuring portability across GNU coreutils, BSD/macOS, and Rust uutils `tr`.
- Octal permission inspection uses `stat -c %a "$p" 2>/dev/null || stat -f %Lp "$p" 2>/dev/null` (GNU first because GNU `stat -f` queries filesystem state), matching `tests/portable-helpers.sh` and passing `tests/gnu-free.test.sh`.

## Outcome

Plan implemented: `docs/plans/689-gate-post-codeo-gate-github.md`.

**Implemented.**
- `lib/gate-app.sh`: created Bash 3.2 + BSD/macOS + GNU Linux portable GitHub App authentication and commit-status posting library (`gate_app_reset`, `gate_app_init`, `gate_app_post_status`). Resolves the private key (`CODEO_GATE_APP_KEY_FILE` -> per-user `gate.json` `appKeyFile` -> `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate-app-<appId>.pem`), enforces regular non-symlink file outside the repository working tree/worktree/git-common-dir with no group/other permission bits (`mode & 077 == 0`), owner readability, and valid RSA key signing via `openssl`. Signs short-lived RS256 JWTs (`iat=now-60`, `exp=now+540`, `iss=appId`), resolves repository installation, mints repo-scoped `statuses: write` installation access tokens upfront, posts `codeo/gate` commit statuses strictly via per-command `GH_TOKEN="$_GATE_APP_TOKEN" gh api ...` (never exported, never falling back to operator login), refreshes proactively within 300s of `expires_at` and reactively once on HTTP 401, and redacts any token/JWT/PEM from error messages without leaking the resolved key path.
- `lib/gate-user.sh`, `lib/env.sh`: added per-user `appKeyFile` key (absolute path without `..` segments, never in `.codeo/config.json`, omitted from `gate.sh settings` and `gate.sh status`).
- `scripts/gate.sh`: wired `gate_app_init` upfront in `run_pr` (before `pending` status, suites, and merge) and in `gate_reload_trusted_settings` (for trusted base-branch `gate.appId`), routed `gate_status` exclusively through `gate_app_post_status` when `g_app_id` is set, stripped `CODEO_GATE_APP_KEY_FILE` from preflight, `qc-verdict`, `review.sh`, `docker run`, `gate-mac.sh`, and `gate-linux.sh` invocations (alongside `gate_host_env_strip`'s `env -i`), and emitted a clear stderr warning in `run_gates` when `gate.appId` is combined with a local `runner: "host"` suite (`g_linux_mode != required`).
- `scripts/release.sh`: added `read_gate_app_id` and `init_release_gate_app` (invoked before suites/merge in `main` and `run_pin_only_resume`, and refreshed before post-approval merge and `merge_verified_pin_pr`), and routed `post_gate_status` exclusively through `gate_app_post_status` when `gate.appId` is set in `local` mode (keeping all other `gh` calls on the operator's login and failing closed with zero fallback).
- `scripts/doctor.sh`: added the `gate.appId` + local `runner: "host"` suite warning (`unverified` / `⚠️` in markdown, skipped when `gate.appId` is unset, no host suite is configured, or `linuxMode == required`) on both host and container paths, and checked `openssl` on `PATH` on the host when `gate.appId` is set.
- `.github/CODEOWNERS`, `tools/rulesets.sh`, `tests/rulesets.test.sh`, `tests/gnu-free.test.sh`: registered `/lib/gate-app.sh` in code-owner enforcement and GNU-free portability scanning.
- `docs/gate.md`, `docs/configuration.md`, `changelog.d/689.md`: documented GitHub App creation, minimal `Commit statuses: Read and write` permission, mode-`0600` key placement outside the repository (`gate-app-<appId>.pem`, `appKeyFile`, `CODEO_GATE_APP_KEY_FILE`), safe roll-out order, recovery from a blocked merge, and the local `runner: "host"` known limit.
- `tests/gate-app.test.sh`, `tests/gate-user.test.sh`, `tests/release-runner.test.sh`, `tests/doctor-3.test.sh`: added full end-to-end and unit test coverage for all 9 acceptance criteria.

**Deviations.** None.

## Log

- 2026-12-27 — implemented #689 per `docs/plans/689-gate-post-codeo-gate-github.md` · cost: unavailable
