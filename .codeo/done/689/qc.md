# Issue #689 — qc

| | |
|---|---|
| Issue | [#689](https://github.com/kbajpai/codeo/issues/689) — gate: post codeo/gate as a GitHub App so gate.appId can be pinned |
| Branch | `feat/689-gate-post-codeo-gate-github` |
| Updated | 2026-12-27 |

## Where this stands

Round 1 clear. Forward to `/codeo:close`.

## Questions

None.

## Notes

- Full 179/179 test suite (`tests/run.sh`) and 31/31 macOS portability suite (`tests/mac-check.sh`) passed in a clean detached environment (`env -i` + `setsid --wait`).
- `scripts/containers.sh --check` (22/22 ok), `tools/shellcheck.sh` (0 warnings), `scripts/dossier-check.sh .codeo/689` (0 FAIL), and `scripts/overlap.sh --outside 689 --base origin/main` (empty) all passed.

## Outcome

### Round 1

2026-12-27

#### Checks

- `bash scripts/containers.sh --check` — pass (all 22 files ok)
- `bash tools/shellcheck.sh` — pass (0 warnings)
- `bash scripts/dossier-check.sh .codeo/689` — pass (0 FAIL findings)
- `bash scripts/overlap.sh --outside 689 --base origin/main` — pass (empty; all changed paths inside footprint)
- `bash tests/mac-check.sh` — pass (31/31 test files, all syntax checks ok, 141s)
- `CODEO_TEST_PROGRESS=1 CODEO_TEST_JOBS=8 bash tests/run.sh` — pass (179/179 test files, `all cases passed`)
- Targeted suites: `tests/gate-app.test.sh`, `tests/gate-user.test.sh`, `tests/gate-mac.test.sh`, `tests/gate-linux.test.sh`, `tests/release-runner.test.sh`, `tests/doctor-3.test.sh`, `tests/rulesets.test.sh`, `tests/gnu-free.test.sh`, `tests/env-docs.test.sh`, `tests/links.test.sh`, `tests/readme.test.sh`, `tests/git-env.test.sh` — pass

#### Acceptance Criteria

| Criterion | Verdict | Evidence |
|---|---|---|
| With `gate.appId` set and a valid key, every `codeo/gate` status from `codeo gate` and `codeo release` is posted with the App's token, and no other call uses it. | met | `lib/gate-app.sh` signs an RS256 JWT with `openssl`, looks up `/repos/<owner>/<repo>/installation`, mints a repo-scoped `statuses: write` installation access token, and passes it strictly per-command (`GH_TOKEN="$_GATE_APP_TOKEN" gh api ...`, never exported) for `codeo/gate` status writes in `scripts/gate.sh` (`gate_status`) and `scripts/release.sh` (`post_gate_status`, covering both the release PR and the follow-up `chore/pin-sha-<tag>` PR). Verified cryptographically and end-to-end in `tests/gate-app.test.sh` (`t_gate_posts_every_status_with_app_token_and_other_calls_keep_operator_login`, `t_gate_app_key_from_per_user_gate_json_and_env_override`) and `tests/release-runner.test.sh` (`gate_appid_posts_release_and_pin_statuses_with_app_token_only`). |
| A run longer than the token's lifetime still posts its final status. | met | `lib/gate-app.sh` (`_gate_app_ensure_token` and `gate_app_post_status`) proactively re-validates the key and mints a fresh token within 300s of `expires_at`, and reactively refreshes once on HTTP 401. Verified end-to-end in `tests/gate-app.test.sh` (`t_gate_long_run_proactive_token_refresh`, `t_gate_reactive_401_token_refresh`) and `tests/release-runner.test.sh` (`gate_appid_refreshes_expired_token_on_pin_status`). |
| With `gate.appId` unset, no key is read and statuses are posted as before. | met | `gate_app_init` resets state and returns 0 without touching the filesystem when `app_id` is empty; `gate_status` and `post_gate_status` post with plain `gh api` (operator login). Verified in `tests/gate-app.test.sh` (`t_gate_unset_appid_reads_no_key_and_uses_operator_login`) and `tests/release-runner.test.sh` (`gate_appid_unset_reads_no_key_in_release`). |
| Each unusable-token case stops before any suite or merge, names the cause and posts nothing with the operator's login. | met | Both `scripts/gate.sh` (`run_pr`, `gate_reload_trusted_settings`) and `scripts/release.sh` (`init_release_gate_app` before suites/merge) fail closed upfront on missing key, unreadable key (`000`), group/other permissions (`0644`/`0640`/`0604`), symlink key, key inside repo or `.git/`, corrupt PEM, missing `openssl`, App not installed (HTTP 404), and missing `statuses: write` (HTTP 422 or granted != `write`), clearing `gate_status_sha=` so zero statuses are posted and never falling back to operator login. Verified in `tests/gate-app.test.sh` (`t_gate_unusable_token_cases_fail_closed_before_suites_or_merge`) and `tests/release-runner.test.sh` (`gate_appid_unusable_token_stops_before_suites_or_merge`). |
| A key file with group or other permissions is refused. | met | `_gate_app_validate_key` reads octal permissions portably (`stat -c %a` with `stat -f %Lp` BSD fallback) and refuses any key with `(8#$mode & 077) != 0`. Verified for `0644`, `0640`, and `0604` in `tests/gate-app.test.sh` and `tests/release-runner.test.sh`. |
| Host, container, Linux SSH and Mac SSH suites receive no key, key location or token. | met | `gate_host_env_strip` uses a strict `env -i` allowlist; `scripts/gate.sh` unsets `CODEO_GATE_APP_KEY_FILE` for preflight, `qc-verdict`, `review.sh`, `docker run`, `gate-mac.sh`, and `gate-linux.sh`; keys inside the repo are refused; `settings`, `status`, error messages, logs, comments, and status descriptions never expose the key, resolved key path, or token. Verified in `tests/gate-app.test.sh` (`t_gate_zero_leakage_across_host_container_linux_ssh_mac_ssh_and_logs`) and `tests/gate-user.test.sh` (`t_config_app_key_file_validation_and_round_trip`). |
| `codeo gate` and `/codeo:doctor` warn for `gate.appId` with a local host-runner suite, and not without one. | met | `scripts/gate.sh` (`run_gates`) and `scripts/doctor.sh` (`gate` row, host and container paths) emit a clear warning when `gate.appId` is set, `linuxMode != required`, and a `runner: "host"` suite is configured, and emit no warning when `gate.appId` is unset, all suites use `container`/`macos`, or `linuxMode == required`. Verified in `tests/gate-app.test.sh` (`t_gate_warns_for_appid_with_local_host_suite_and_not_without`) and `tests/doctor-3.test.sh` (`doctor_gate_warns_for_appid_with_local_host_suite_and_not_without`). |
| `docs/gate.md` and `docs/configuration.md` cover the items above. | met | `docs/gate.md` ("GitHub App pinning (`gate.appId`)", "Requirements", "Switching modes, per user") and `docs/configuration.md` (`gate.appId` row) document App creation, `Commit statuses: Read and write` permission, mode-`0600` key placement outside the repository (`gate-app-<appId>.pem`, `appKeyFile`, `CODEO_GATE_APP_KEY_FILE`), safe roll-out order, recovery from a blocked merge, and the local `runner: "host"` known limit. Verified by `tests/links.test.sh`, `tests/readme.test.sh`, and `tests/env-docs.test.sh`. |
| Tests cover these cases. | met | Added `tests/gate-app.test.sh` and extended `tests/gate-user.test.sh`, `tests/release-runner.test.sh`, `tests/doctor-3.test.sh`, `tests/rulesets.test.sh`, and `tests/gnu-free.test.sh`; all 179 test files in `tests/run.sh` and 31 test files in `tests/mac-check.sh` pass. |

#### Findings

- Blocking findings: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-27 — qc round 1 clear: full test suite (179/179), mac-check (31/31), shellcheck, containers, dossier-check, and overlap checks passed · cost: unavailable
