# Issue #787 — implement

| | |
|---|---|
| Issue | #787 |
| Branch | `fix/787-fix-doctor-codeo-doctor-codeo` |
| Owner | kbajpai |
| Step | implement |
| Status | complete |

## Where this stands

Implemented all four tasks from `docs/plans/2027-01-02-787-doctor-meta-edge-cases.md`, synced container templates, added tests covering every edge case, and added `changelog.d/787.md`. All verification suites, `shellcheck.sh`, `containers.sh --check`, and `mac-check.sh` passed. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

### Round 1 — 2027-01-02

- **Plan executed:** `docs/plans/2027-01-02-787-doctor-meta-edge-cases.md`
- **Task 1 — `scripts/doctor.sh` (`tools` and `codeo-cli`):**
  - `tools`: replaced the all-token split over `host_suite_cmds` with a single POSIX `awk` command-position scanner that respects quotes, escapes, `#` comments, redirections (without altering command position), shell separators (`;`, `&&`, `||`, `|`, `|&`, `&`, `(`, `$(`, `` ` ``), `KEY=VAL` assignments, and command wrappers (`env`, `command` when not `-v`/`-V`, shell keywords). Partitioned missing tools into `host_req_missing` and `host_adv_missing`, appending `; also missing (advisory): <list>` when both are present while keeping the existing message verbatim when only required tools are missing.
  - `codeo-cli`: captured `codeo --version` exit status and reported non-zero exits as `unverified` (`⚠️`, never `✅`); broadened bounded semver capture to preserve prerelease (`-...`) and build metadata (`+...`) suffixes verbatim.
- **Task 2 — `templates/containers/.devcontainer/codeo` (relative `CODEO_ROOT`) & template sync:**
  - Added `abs_path_env CODEO_ROOT always` at the start of `main()` before any `cd "$proj_path"` runs, fixing relative `CODEO_ROOT` resolution for `codeo doctor`, `codeo release`, `codeo meta`, `codeo gate`, and `codeo update`.
  - Ran `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` (stamped `.devcontainer/codeo` 347; zero drift).
- **Task 3 — `scripts/meta.sh` (`ANTIGRAVITY_*`, `jq`-less JSON parser, invalid `CODEO_HOST_MODE`):**
  - Replaced the hardcoded 4-variable `ANTIGRAVITY_*` check in `render_host_checkout` with `[[ $(CODEO_HOST_MODE= codeo_host_mode 2>/dev/null) == agy ]]` to match `lib/engine.sh` identically.
  - Replaced the greedy `sed` fallback in `live_codeo` with a POSIX `awk` JSON top-level string extractor tracking brace/bracket depth and string escapes.
  - Updated `render_live` to display `⚠️ invalid CODEO_HOST_MODE (<value>; expected claude or agy)` in the `Host mode` row instead of silently falling back to `claude`.
- **Task 4 — Tests & changelog:**
  - Added `doctor_tools_ignores_suite_argument_tokens_and_lists_advisory_with_required` and `doctor_codeo_cli_preserves_prerelease_and_rejects_failing_version` to `tests/doctor-3.test.sh` (registered in `cases=(...)`).
  - Added relative `CODEO_ROOT` cases to `tests/codeo-doctor-cli.test.sh`, `tests/codeo-meta-cli.test.sh`, and `tests/release-runner.test.sh`.
  - Added `host_checkout_antigravity_sandbox_note_matches_engine_vars`, `invalid_host_mode_is_reported_not_silently_claude`, and `live_codeo_reads_top_level_version_without_jq` to `tests/meta.test.sh` (registered in `cases=(...)`).
  - Added `changelog.d/787.md`.
- **Verification (all exit 0):**
  - `bash scripts/overlap.sh --outside 787` (empty)
  - `bash scripts/containers.sh --check` (zero drift)
  - `bash tools/shellcheck.sh` (clean)
  - `bash tests/mac-check.sh` (33/33 files passed)
  - `bash tests/run.sh doctor doctor-2 doctor-3 doctor-cases meta codeo-doctor-cli codeo-meta-cli release-runner codeo-command template-manifest gnu-free pipefail-safe system-path changelog script-help env-docs` (all cases passed)

### Round 2 — 2027-01-02

(send-back from QC round 1 blocking findings)

- **Blocking #1 (`tests/meta.test.sh`):** unset `CODEO_HOST_MODE` and all exported `ANTIGRAVITY_*` variables via `compgen -e` at the top of `tests/meta.test.sh` (matching `tests/fixtures/doctor-lib.sh`), so `host_checkout_antigravity_sandbox_note_matches_engine_vars` is isolated when run inside Antigravity. Verified with `ANTIGRAVITY_AMBIENT_TEST=1 bash tests/meta.test.sh`.
- **Blocking #2 (`tests/codeo-doctor-cli.test.sh`, `tests/codeo-meta-cli.test.sh`):** symlinked `$outside/rel-plugin -> $fake_plugin` and passed `CODEO_ROOT="./rel-plugin"` (matching `tests/release-runner.test.sh`) so both cases genuinely fail without `abs_path_env CODEO_ROOT always` instead of resolving a sibling `../fake-plugin` from `$proj`.
- **Non-blocking tokenizer polish (`scripts/doctor.sh`):** handled here-string `<<<` redirections and balanced closing backtick `` ` `` transitions in the `tools` command-position `awk` scanner.
- **Verification (all exit 0):** `scripts/overlap.sh --outside 787` (empty), `scripts/containers.sh --check`, `tools/shellcheck.sh`, `ANTIGRAVITY_AMBIENT_TEST=1 bash tests/meta.test.sh`, and `tests/run.sh doctor-3 doctor-cases codeo-doctor-cli codeo-meta-cli release-runner gnu-free pipefail-safe system-path changelog script-help env-docs`.

## Notes

None.

## Log

- 2027-01-02 — implemented all 4 tasks and passed verification suites · cost: codeo 1.16.0 · 18m · time: model 4m15s · tools 12m30s · network 0m45s · engineer 0m00s · idle 0m00s · wall 17m30s · on linux-x86_64
- 2027-01-02 — round 2: fixed QC blocking findings (meta.test.sh ANTIGRAVITY_* isolation, falsifiable relative CODEO_ROOT CLI tests) and tokenizer polish · cost: codeo 1.16.0 · 6m · time: model 1m00s · tools 4m30s · network 0m20s · engineer 0m00s · idle 0m00s · wall 5m50s · on linux-x86_64
