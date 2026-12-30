# Issue #725 — implement

| | |
|---|---|
| Issue | #725 |
| Branch | fix/725-release-dry-run-hangs-doctor |
| Plan | docs/plans/2026-12-29-725-doctor-timeout-ssh-and-test-timeout.md |

## Where this stands

All four tasks of the approved plan are implemented and committed; build checks pass. Ready for `/codeo:qc`.

## Questions

_None._

## Notes

_None._

## Outcome

2026-12-29

- **Task 1 (doctor.sh & lib/env.sh timeout/SIGTTIN hardening):** Updated `codeo_run_bounded` in `lib/env.sh` to ignore `SIGTTIN`/`SIGTTOU` and wrap `timeout`/`gtimeout -k 5` (and the pure-bash fallback) with `setsid --wait` when available. Updated `scripts/doctor.sh` (`fetch_start`, `lsremote`, `plugin-allow`) to ignore `SIGTTIN`/`SIGTTOU`, only run `lsremote` when `origin/HEAD` is unset and `plugin.repo`+`plugin.ref` are set, pass `GIT_TERMINAL_PROMPT=0`, `SSH_ASKPASS_REQUIRE=never`, and non-interactive `GIT_SSH_COMMAND` when unset, bound with `setsid --wait` + `timeout`/`gtimeout -k 5` (or `codeo_run_bounded` fallback, test seam `CODEO_DOCTOR_LSREMOTE_TIMEOUT`), and report timed-out or unanswered remote lookups as `unverified` (`⚠️`) while preserving `fail` for missing local paths and absent `origin` remotes. Registered `CODEO_DOCTOR_LSREMOTE_TIMEOUT` in `tests/env-allow.tsv`. Added PTY/SSH hang and failure tests in `tests/doctor-3.test.sh`.
- **Task 2 (test SSH isolation):** Exported `GIT_SSH_COMMAND=false` and `GIT_TERMINAL_PROMPT=0` in `tests/git-env.sh` and `tests/run.sh`, and added a loud-failing `ssh` guard in `tests/init.test.sh`.
- **Task 3 (per-file test timeout):** Added `CODEO_TEST_TIMEOUT` (default `600`, validated positive integer, scrubbed before test files run) and `_run_with_timeout` / `_kill_tree` in `tests/run.sh` (with both `timeout`/`gtimeout` and pure-bash fallback paths), logging `run.sh: <name> timed out after <secs>s` and exiting non-zero on timeout. Added tests in `tests/run.test.sh`.
- **Task 4 (docs & changelog):** Updated `CONTRIBUTING.md` (`## Tests`), `docs/skills.md` (`plugin-allow` `⚠️` row detail), and added `changelog.d/725.md`.
- **Build result:** `bash scripts/containers.sh --check` (all 21 managed files ok), `bash tools/shellcheck.sh` (clean), and targeted tests (`doctor-cases`, `doctor-2`, `doctor-3`, `run.test`, `init.test`, `env-docs`, `links`, `pipefail-safe`, `system-path`, `gnu-free.test`, `env.test`) all exited `0` (`all cases passed`).
- **Deviations:** None.

## Log

- 2026-12-29 — implemented Tasks 1–4 of #725 plan and confirmed build · cost: codeo 1.13.2 · 9m · gemini-4-neon-high 220k in + 4M cached / 30k out · time: model 2m53s · tools 3m28s · network 0m00s · engineer 0m24s · idle 2m00s · wall 8m45s · on unrecorded
