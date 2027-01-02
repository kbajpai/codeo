# Issue #787 — Fix `doctor`, `meta`, and relative `CODEO_ROOT` edge cases

## Problem

Follow-up from the reviews of #765 and #766 identified six diagnostic accuracy edge cases across `scripts/doctor.sh`, `scripts/meta.sh`, and `templates/containers/.devcontainer/codeo`:

1. **`doctor` `tools` row (`scripts/doctor.sh`)**:
   - The host-runner token scan splits every word in `suites[].build`, `test`, and `preflight`, so an argument token matching a missing tool name (e.g. `bash tests/run.sh nosuchtool-a` or a quoted separator) is misclassified as a required tool failure.
   - When both host-runner-required missing tools and advisory-only missing tools exist, the failure message drops the advisory-only missing tools.
2. **`doctor` `codeo-cli` row (`scripts/doctor.sh`)**:
   - The version regex `([0-9]+\.[0-9]+\.[0-9]+)` strips prerelease suffixes (`1.15.0-dev` reads as `1.15.0` and falsely matches `plugin.ref: v1.15.0`).
   - `codeo --version || true` discards non-zero exit statuses, allowing a failing `codeo --version` that still printed a version string to report `ok` (`✅`).
3. **Relative `CODEO_ROOT` (`templates/containers/.devcontainer/codeo`)**:
   - `cmd_doctor`, `cmd_release`, `cmd_meta`, and `cmd_gate` `cd "$proj_path"` before calling `upd_plugin_root`, so a relative `CODEO_ROOT` resolves against the target project checkout instead of the caller's working directory.
4. **`meta` (`scripts/meta.sh`)**:
   - `render_host_checkout` checks only four `ANTIGRAVITY_*` variables instead of the full `lib/engine.sh` `ANTIGRAVITY_*` detection.
   - `live_codeo`'s `jq`-less `sed` fallback uses a greedy `.*` match that can pick a nested or later `"version"` field instead of the top-level `"version"` string.
   - `render_live` silently falls back to `claude` when `CODEO_HOST_MODE` is invalid instead of reporting the invalid value.

## Design

### Task 1: `scripts/doctor.sh` (`tools` and `codeo-cli`)

- **`tools` row**:
  - Extract only command-position tokens from `host_suite_cmds` via a single POSIX `awk` pass (no GNU extensions, no early exit in a pipe). Respect single/double quotes, backslash escapes, `#` comments, redirections (skipping redirection targets without altering command position), shell command separators (`;`, `&&`, `||`, `|`, `|&`, `&`, `(`, `$(`, `` ` ``, newlines), leading `KEY=VAL` assignments, and shell command wrappers (`{`, `!`, `if`, `then`, `elif`, `else`, `do`, `while`, `until`, `time`, `builtin`, `exec`, `nohup`, `env` with flags/`KEY=VAL`, and `command` when not querying with `-v`/`-V`).
  - Partition `missing` into `host_req_missing` (present in extracted command tokens) and `host_adv_missing` (all other missing tools).
  - When `host_req_missing` is non-empty:
    - If `host_adv_missing` is empty, keep the exact existing failure message.
    - If `host_adv_missing` is non-empty, include `; also missing (advisory): <list>` before the remediation guidance.
- **`codeo-cli` row**:
  - Capture `codeo --version` exit status (`cli_rc=0; cli_raw=$(codeo --version </dev/null 2>/dev/null) || cli_rc=$?`). When `cli_rc -ne 0`, report `unverified` (`⚠️`, never `✅` pass): `codeo --version exited $cli_rc${cli_raw:+ ($cli_raw)}; run codeo update`.
  - Match bounded semver including optional prerelease (`-...`) and build metadata (`+...`) suffixes:
    `(^|[[:space:]])v?([0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?(\+[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?)([[:space:]]|$)`
    so `1.15.0-dev` is preserved as `1.15.0-dev` (shown as such when unpinned, and treated as non-matching against `v1.15.0` via `codeo_version_cmp`).

### Task 2: `templates/containers/.devcontainer/codeo` (relative `CODEO_ROOT`)

- Add `abs_path_env CODEO_ROOT always` alongside the existing `abs_path_env` calls at the top of `main()`, before any `cd "$proj_path"` occurs. This resolves relative `CODEO_ROOT` against the invocation directory for `codeo doctor`, `codeo release`, `codeo meta`, `codeo gate`, and `codeo update`.
- Run `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` to sync `.devcontainer/codeo` and `templates/containers.manifest`.

### Task 3: `scripts/meta.sh` (`ANTIGRAVITY_*`, `jq`-less version parse, invalid `CODEO_HOST_MODE`)

- **Terminal sandbox `ANTIGRAVITY_*` detection**: replace the hardcoded 4-variable check in `render_host_checkout` with `[[ $(CODEO_HOST_MODE= codeo_host_mode 2>/dev/null) == agy ]]`, delegating directly to `lib/engine.sh` so every exported `ANTIGRAVITY_*` variable matches identically.
- **`jq`-less `plugin.json` version parse**: replace the greedy `sed` fallback in `live_codeo` with a POSIX `awk` JSON top-level string extractor that tracks brace/bracket depth and JSON string escapes, returning only the top-level `"version"` string value (ignoring nested `"version"` keys, escaped `"version"` text inside strings, and non-string values).
- **Invalid `CODEO_HOST_MODE`**: in `render_live`, if `codeo_host_mode` fails, set `host_mode="⚠️ invalid CODEO_HOST_MODE (${CODEO_HOST_MODE:-}; expected claude or agy)"` instead of silently falling back to `claude`.

### Task 4: Tests & Changelog

- `tests/doctor-3.test.sh`: add cases (and register in `cases=(...)`) covering:
  - `tools`: argument tokens matching a missing tool are advisory (`⚠️`), compound commands (`&&`, `|`, `KEY=VAL`, `env`) still detect command-position tools, and mixed required + advisory missing tools list both in the `❌` row.
  - `codeo-cli`: prerelease version (`1.15.0-dev`) shown verbatim (unpinned `✅` and mismatching `v1.15.0` pin `⚠️`), and non-zero `codeo --version` (even when printing a valid version) reported as `⚠️` (not `✅`).
- `tests/codeo-doctor-cli.test.sh`, `tests/release-runner.test.sh`, `tests/codeo-meta-cli.test.sh`: test relative `CODEO_ROOT` with `-p`/`--project` from outside the target checkout.
- `tests/meta.test.sh`: add cases (and register in `cases=(...)`) covering:
  - Arbitrary exported `ANTIGRAVITY_*` variable (e.g. `ANTIGRAVITY_CUSTOM_TEST=1`) triggering the terminal sandbox note when `engine` and `lan_ip` are `unknown:*`.
  - Invalid `CODEO_HOST_MODE` reported in `| Host mode |` instead of silently falling back to `claude`.
  - `live_codeo` without `jq` on `PATH` extracting top-level `"version"` cleanly when minified/nested `"version"` keys or escaped `"version"` strings appear before or after it.
- `changelog.d/787.md`: concise changelog fragment for #787.

## Verification

- `bash scripts/overlap.sh --outside 787` (must be empty)
- `bash scripts/containers.sh --check`
- `bash tools/shellcheck.sh`
- `bash tests/run.sh doctor meta codeo-doctor-cli codeo-meta-cli release-runner codeo-command template-manifest gnu-free pipefail-safe system-path changelog script-help env-docs`
