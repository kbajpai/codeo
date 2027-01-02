# Issue #787 — qc

| | |
|---|---|
| Issue | #787 |
| Branch | `fix/787-fix-doctor-codeo-doctor-codeo` |
| Owner | kbajpai |
| Step | qc |
| Status | complete |

## Where this stands

Round 2 QC passed with zero blocking findings after resolving both Round 1 test findings and polishing two `awk` tokenizer edge cases. Forwarding to `/codeo:close`.

## Questions

None.

## Outcome

### Round 1 — 2027-01-02

Graded base: 5b5d2b819ee8413cbdfe953999395581780851eb

- **Sync & overlap:** `sync-main.sh --abort-on-conflict` reported branch already contains `origin/main`; `overlap.sh --outside 787` empty.
- **Scope (`scripts/scope.sh origin/main HEAD`):** `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.
- **Checks run (all exit 0):** `scripts/containers.sh --check`, `tools/shellcheck.sh`, `tests/mac-check.sh` (33/33 files passed), and `tests/run.sh doctor doctor-2 doctor-3 doctor-cases meta codeo-doctor-cli codeo-meta-cli release-runner codeo-command template-manifest gnu-free pipefail-safe system-path changelog script-help env-docs`.
- **Independent review (`pro` subagent `QC Reviewer #787`):** `blocking` — 2 blocking test findings.

| # | Criterion | Verdict | Evidence |
|---|---|---|---|
| 1 | The `tools` row does not flag a suite command's argument as a missing tool, and lists advisory-only missing tools when it also fails on a required one. | met | `scripts/doctor.sh`, `tests/doctor-3.test.sh` (`doctor_tools_ignores_suite_argument_tokens_and_lists_advisory_with_required`) |
| 2 | A prerelease version is shown as such, and a failing `codeo --version` is not reported as a pass. | met | `scripts/doctor.sh`, `tests/doctor-3.test.sh` (`doctor_codeo_cli_preserves_prerelease_and_rejects_failing_version`) |
| 3 | A relative `CODEO_ROOT` resolves against the directory the command was run in, for `codeo doctor` and `codeo release`. | met | `templates/containers/.devcontainer/codeo` (`abs_path_env CODEO_ROOT always`), `.devcontainer/codeo`, `templates/containers.manifest` |
| 4 | meta detects `agy` from the same variables as `lib/engine.sh`, reports an invalid `CODEO_HOST_MODE`, and reads the right version without `jq`. | met | `scripts/meta.sh` (`render_host_checkout`, `render_live`, `live_codeo`) |
| 5 | Tests cover each case. | not met | Blocked on two test findings below |

- **Blocking findings:**
  1. `tests/meta.test.sh`: did not unset all ambient `ANTIGRAVITY_*` variables via `compgen -e`, so `host_checkout_antigravity_sandbox_note_matches_engine_vars` fails inside Antigravity.
  2. `tests/codeo-doctor-cli.test.sh` and `tests/codeo-meta-cli.test.sh`: `CODEO_ROOT="../fake-plugin"` resolved from sibling `$proj` too, making case 6 non-falsifiable for `abs_path_env CODEO_ROOT always`.

**Verdict: blocking — back to `/codeo:implement`.**

### Round 2 — 2027-01-02

Graded base: 5b5d2b819ee8413cbdfe953999395581780851eb

- **Sync & overlap:** `sync-main.sh --abort-on-conflict` clean (`origin/main` at `5b5d2b819ee8413cbdfe953999395581780851eb`); `overlap.sh --outside 787` empty.
- **Checks run (all exit 0):** `scripts/containers.sh --check`, `tools/shellcheck.sh`, `ANTIGRAVITY_AMBIENT_TEST=1 bash tests/meta.test.sh`, and `tests/run.sh doctor-3 doctor-cases codeo-doctor-cli codeo-meta-cli release-runner gnu-free pipefail-safe system-path changelog script-help env-docs` (plus Round 1 `tests/mac-check.sh` 33/33, `doctor`, `doctor-2`, `codeo-command`, `template-manifest`).
- **Independent review (`pro` subagent `QC Reviewer #787` Round 2):** `clear` — both blocking findings and two tokenizer notes (`<<<` and closing backticks) resolved; 0 blocking findings.

| # | Criterion | Verdict | Evidence |
|---|---|---|---|
| 1 | The `tools` row does not flag a suite command's argument as a missing tool, and lists advisory-only missing tools when it also fails on a required one. | met | `scripts/doctor.sh`, `tests/doctor-3.test.sh` (`doctor_tools_ignores_suite_argument_tokens_and_lists_advisory_with_required`) |
| 2 | A prerelease version is shown as such, and a failing `codeo --version` is not reported as a pass. | met | `scripts/doctor.sh`, `tests/doctor-3.test.sh` (`doctor_codeo_cli_preserves_prerelease_and_rejects_failing_version`) |
| 3 | A relative `CODEO_ROOT` resolves against the directory the command was run in, for `codeo doctor` and `codeo release`. | met | `templates/containers/.devcontainer/codeo`, `.devcontainer/codeo`, `templates/containers.manifest`, `tests/codeo-doctor-cli.test.sh`, `tests/codeo-meta-cli.test.sh`, `tests/release-runner.test.sh` |
| 4 | meta detects `agy` from the same variables as `lib/engine.sh`, reports an invalid `CODEO_HOST_MODE`, and reads the right version without `jq`. | met | `scripts/meta.sh`, `tests/meta.test.sh` (`host_checkout_antigravity_sandbox_note_matches_engine_vars`, `invalid_host_mode_is_reported_not_silently_claude`, `live_codeo_reads_top_level_version_without_jq`) |
| 5 | Tests cover each case. | met | All new tests pass under `tests/run.sh`, `tests/mac-check.sh`, and `ANTIGRAVITY_AMBIENT_TEST=1 bash tests/meta.test.sh`; `doctor-cases.test.sh`, `gnu-free.test.sh`, `pipefail-safe.test.sh`, and `system-path.test.sh` pass |

- **Blocking findings:** None.
- **Non-blocking notes:** Minor lower-probability lexer simplifications in `doctor.sh` (`"$(...)"` inside double quotes, `case ...)` at depth 0, flags on `time`/`exec`/`builtin`/`nohup`, `env -S "..."`, `\` line continuations) and `meta.sh` `jq`-less JSON parser (truncated JSON without closing `}`, duplicate `"version"` key order, literal `\uXXXX` escapes).

**Verdict: clear — forward to `/codeo:close`.**

## Notes

None.

## Log

- 2027-01-02 — QC round 1 blocking: meta.test.sh ANTIGRAVITY_* isolation and non-falsifiable relative CODEO_ROOT CLI tests · cost: codeo 1.16.0 · 4m · time: model 1m30s · tools 0m45s · network 0m15s · engineer 0m00s · idle 0m00s · wall 2m30s · on linux-x86_64
- 2027-01-02 — QC round 2 clear: both blocking findings resolved, all suites and independent pro review passed · cost: codeo 1.16.0 · 3m · time: model 1m00s · tools 0m30s · network 0m15s · engineer 0m00s · idle 0m00s · wall 1m45s · on linux-x86_64
