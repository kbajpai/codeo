# Fix `doctor.sh` SSH/Terminal Timeout Hang, Isolate Test SSH, and Enforce Per-File Timeout in `tests/run.sh` (#725)

> **REQUIRED SUB-SKILL:** Use `superpowers:executing-plans` (or `superpowers:subagent-driven-development`) to execute this plan task-by-task.

**Goal:** Eliminate the `SIGTTIN` hang when `doctor.sh` runs bounded commands (such as `git ls-remote --symref origin HEAD` over SSH) under uutils coreutils `timeout 0.10.0` on a terminal, report failed/timed-out remote default-branch lookups in `plugin-allow` as `unverified`, isolate all test runs from real SSH and host SSH config/keys (`tests/git-env.sh`, `tests/run.sh`, `tests/init.test.sh`), and enforce a per-file time limit in `tests/run.sh` (`CODEO_TEST_TIMEOUT`, default `600`s) that kills hung test files, names them, and exits non-zero.

**Architecture:**
- **`lib/env.sh` (`codeo_run_bounded`):** Ignore `SIGTTIN`/`SIGTTOU` (`trap '' TTIN TTOU`) inside the bounded subshell and wrap `timeout`/`gtimeout -k 5` with `setsid --wait` when available (detaching from `/dev/tty` so terminal reads fail immediately with `ENXIO` and `timeout` itself can never be stopped in state `T`), while keeping the pure-bash watchdog fallback for hosts without `timeout`/`gtimeout`.
- **`scripts/doctor.sh` (`fetch_start`, `lsremote`, `plugin-allow`):**
  - Ignore `SIGTTIN`/`SIGTTOU` in `fetch_start` subshells.
  - Only launch `lsremote` when `origin/HEAD` is unset AND a plugin pin (`allow_repo` and `allow_ref`) is configured; run it with `setsid --wait` (when available), `GIT_TERMINAL_PROMPT=0`, `SSH_ASKPASS_REQUIRE=never`, `GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=10"` (when neither `GIT_SSH` nor `GIT_SSH_COMMAND` is already set), and `timeout`/`gtimeout -k 5 "$allow_secs"` (default `20`s, test seam `CODEO_DOCTOR_LSREMOTE_TIMEOUT`, falling back to `codeo_run_bounded` when neither binary is installed).
  - In `plugin-allow`, when `origin/HEAD` was unset and `lsremote` timed out (`124`/`137`) or failed on a remote URL (SSH/HTTP/HTTPS/git, not a missing local path or absent `origin` remote), report `unverified` (`cannot verify, origin default branch lookup timed out` / `cannot verify, origin did not answer default branch lookup`) instead of hanging or failing.
- **Test SSH isolation (`tests/git-env.sh`, `tests/run.sh`, `tests/init.test.sh`):**
  - Export `GIT_SSH_COMMAND=false` and `GIT_TERMINAL_PROMPT=0` in `tests/git-env.sh` and `tests/run.sh` so tests never contact real SSH hosts or read the engineer's `~/.ssh` config/keys unless a test explicitly overrides `GIT_SSH_COMMAND`.
  - Verify `tests/init.test.sh` passes with a loud-failing `ssh` wrapper ahead of `PATH` (and add a regression check in `tests/init.test.sh`).
- **Per-file test timeout (`tests/run.sh`):**
  - Preserve and validate `CODEO_TEST_TIMEOUT` (positive integer seconds, default `600`, unset before running each test file), run each test file via `_run_with_timeout` (`trap '' TTIN TTOU`, `setsid --wait` when available, `timeout`/`gtimeout -k 5`, or pure-bash tree-killing watchdog), append `run.sh: <file> timed out after <secs>s` to its log on timeout, mark it failed, print it under `=== FAIL:` / `failed:`, and exit `1`.

**Tech Stack:** Bash (`set -euo pipefail` / `set -uo pipefail`), `setsid`, `timeout`/`gtimeout`, `git`, `jq`, `shellcheck`.

## Global Constraints

- Preserve `doctor_plugin_allow_fails_when_the_base_config_is_unreadable` (no `origin` remote) and `doctor_plugin_allow_fails_when_origin_cannot_say` (missing local bare path) reporting `fail plugin-allow: cannot read origin/HEAD:.codeo/config.json`.
- Keep `tests/run.sh` progress line format `[done/total] <name> (ok|FAIL) (<secs>s)` intact for `scripts/gate.sh`'s `gate_parse_progress`.
- Register `CODEO_DOCTOR_LSREMOTE_TIMEOUT` in `tests/env-allow.tsv` (sorted `LC_ALL=C`) and document `CODEO_TEST_TIMEOUT` in `CONTRIBUTING.md` so `tests/env-docs.test.sh` passes.
- Keep everything POSIX/macOS-compatible (`tests/gnu-free.test.sh`, `tests/pipefail-safe.test.sh`, `tests/system-path.test.sh`).

## File Structure

- `lib/env.sh`
- `scripts/doctor.sh`
- `tests/git-env.sh`
- `tests/run.sh`
- `tests/doctor-3.test.sh`
- `tests/init.test.sh`
- `tests/run.test.sh`
- `tests/env-allow.tsv`
- `CONTRIBUTING.md`
- `docs/skills.md`
- `changelog.d/725.md`

## Tasks

- [ ] **Task 1: Harden `codeo_run_bounded` and `doctor.sh` `lsremote` timeout/unverified handling (TDD)**
  - Add failing test(s) in `tests/doctor-3.test.sh` simulating a terminal-reading `GIT_SSH` script (both immediate `/dev/tty` read and `/dev/tty` read + sleep under a pty when `script` is available) with `origin = git@example.invalid:acme/repo.git` and `origin_head_unset=1`, asserting `doctor.sh` finishes within the limit and reports `plugin-allow` as `unverified` (`⚠️` in `--markdown`).
  - Update `lib/env.sh` (`codeo_run_bounded`), `scripts/doctor.sh` (`fetch_start`, `lsremote`, `plugin-allow`), and `tests/env-allow.tsv` (`CODEO_DOCTOR_LSREMOTE_TIMEOUT`).
  - **Proof of done:** `bash tests/doctor-2.test.sh`, `bash tests/doctor-3.test.sh`, and `bash tests/env-docs.test.sh` exit `0` and print `all cases passed`.

- [ ] **Task 2: Isolate test SSH in `tests/git-env.sh`, `tests/run.sh`, and verify `tests/init.test.sh` (TDD)**
  - Export `GIT_SSH_COMMAND=false` and `GIT_TERMINAL_PROMPT=0` in `tests/git-env.sh` and `tests/run.sh`.
  - Add a loud-failing `ssh` guard/test verifying `tests/init.test.sh` passes without ever invoking real `ssh`.
  - **Proof of done:** `bash tests/init.test.sh` exits `0` (both normally and with a loud-failing `ssh` stub first on `PATH`).

- [ ] **Task 3: Add per-file timeout (`CODEO_TEST_TIMEOUT`) to `tests/run.sh` (TDD)**
  - Add failing tests in `tests/run.test.sh` verifying a hung test file (including child processes) is ended after `CODEO_TEST_TIMEOUT`, named in output with a timeout message, causes non-zero exit, and does not leak `CODEO_TEST_TIMEOUT` into test files.
  - Implement `_run_with_timeout` and `CODEO_TEST_TIMEOUT` in `tests/run.sh`.
  - **Proof of done:** `bash tests/run.test.sh` exits `0` and prints `all cases passed`.

- [ ] **Task 4: Update docs and changelog**
  - Document `CODEO_TEST_TIMEOUT` in `CONTRIBUTING.md` (`## Tests`), update `plugin-allow` `⚠️` note in `docs/skills.md`, and add `changelog.d/725.md`.
  - **Proof of done:** `bash tools/shellcheck.sh`, `bash scripts/containers.sh --check`, `bash tests/links.test.sh`, `bash tests/pipefail-safe.test.sh`, `bash tests/system-path.test.sh`, `bash tests/gnu-free.test.sh`, and `bash tests/env-docs.test.sh` all exit `0`.
