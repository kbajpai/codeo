# Fix Host-, Environment-, and Load-Dependent Test Failures (#786) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans or superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Eliminate six classes of false-red test failures caused by host CLI availability, caller `CODEO_TEST_TIMES` leakage, three intermittent race/locale bugs, and document timing evidence for the 600 s WSL host timeouts.

**Architecture:** Isolate each test harness from host engine CLIs (`path_without` + clearing engine env vars) and from runner timing knobs (unsetting `CODEO_TEST_TIMES` in `tests/run.sh` before spawning workers and at startup of `tests/run.test.sh` and `tests/gate.test.sh`). Fix the three intermittent defects at their root causes — reaping the stub's child sleep before `exec sleep 60` in `codeo-command-update-3.test.sh`, stripping ANSI CSI escapes and anchoring standalone duplicate-list assertions in `codeo-command-go-done-serve.test.sh`, and pinning `LC_ALL=C` on every `sort`/`comm` pair in `tests/fixtures/agy/spike-capture.sh` while reaping the `check()` timeout watcher's child `sleep` in `tests/agy-spike-fixtures.test.sh`. Measure and record wall times for `doctor-3`, `review`, `serve-portable`, and `serve` under `CODEO_TEST_TIMES=1` as host-limit evidence.

**Tech Stack:** Plain Bash (Bash 3.2+ and BSD/macOS safe), `awk`, `sed`, `grep`, `sort`, `comm`, `script(1)`, `shellcheck` 0.11.0.

**Spec:** GitHub issue #786 (`.codeo/786/init.md` and `.codeo/786/issue.md`).

## Global Constraints

- Committed code under `tests/`, `scripts/`, `lib/`, `hooks/`, `tools/`, `templates/`, `.devcontainer/`, `.sbx/`, and `install.sh` stays plain Bash (no Python).
- All test code remains Bash 3.2 and macOS/BSD safe (`tests/gnu-free.test.sh` and `tests/mac-check.sh` rules: no `sed -i`, `date -d`, `stat -c`, `readlink -f`, `xargs -r`, `grep -P`, `find -printf`, bare `sha256sum`, `declare -A`, `mapfile`, `$BASHPID` in 3.2 files, or GNU `awk`/`sed` extensions).
- Every pipeline stays `set -euo pipefail` safe (`tests/pipefail-safe.test.sh`: no producer piped into early-exiting `grep -q`, `awk '... exit ...'`, or `sed '...q'`).
- No hardcoded system directories (`/usr/bin`, `/bin`, `/usr/sbin`, `/sbin`, `/usr/local/bin`, `/opt/homebrew/bin`) in test `PATH` assignments (`tests/system-path.test.sh`).
- Keep `cases=(...)` arrays in sync (`tests/codeo-command-cases.test.sh`).
- Out of scope: making the test suite faster in general.
- Documentation impact: no page under `docs/` or the wiki moves; record the bugfix in `changelog.d/786.md` (never edit `CHANGELOG.md` by hand).

## Review Focus

- `tests/pool-scheduling.test.sh` must pass regardless of whether caller `PATH` has only `agy`, only `claude`, both, or neither, AND when `CODEO_HOST_MODE=agy` or `ANTIGRAVITY_AGENT=1` / `ANTIGRAVITY_CONVERSATION_ID=x` are exported by the caller.
- `tests/run.sh` must still emit `run.sh: slowest files:` and totals when `CODEO_TEST_TIMES=1` is set by the caller while keeping `CODEO_TEST_TIMES` unset inside child test processes; direct runs of `tests/run.test.sh` and `tests/gate.test.sh` with `CODEO_TEST_TIMES=1` must pass without disturbing `gate.sh`'s own `CODEO_TEST_TIMES` pass-through assertion (`t_host_suite_env_i_strips_credentials`).
- `tests/codeo-command-update-3.test.sh` (`t_a_missed_signal_still_stops_the_run`) must leave zero orphaned `sleep` processes in PGID `$run_pid` across 20x repeated runs under parallel load for both `watchdog` and `timeout` limiters.
- `tests/codeo-command-go-done-serve.test.sh` (`t_go_quiet_prompt_shows_the_duplicate_list_first` and `t_go_verbose_prompt_shows_the_duplicate_list_once`) must never match a 21-char spinner frame as the duplicate list row across 20x repeated runs under parallel load.
- `tests/fixtures/agy/spike-capture.sh` must never fail `comm -13` under UTF-8 locales on uutils/GNU/BSD coreutils when inherited environment variables contain both underscore and letter names (`CLAUDE_AGENT` + `CLAUDECODE`), and `tests/agy-spike-fixtures.test.sh`'s `check()` watcher must never leak background `sleep` children.

---

### Task 1: Isolate `tests/pool-scheduling.test.sh` from host engine CLIs and env vars

**Files:**
- Modify: `tests/pool-scheduling.test.sh`

**Root Cause:** `t_codeo_issue_auto_dispatches_when_controller_marked_fallback` and `t_codeo_issue_and_serve_hosts_agree_on_controller_role` invoke `.devcontainer/codeo issue 42 feat/42-test` with `PATH="$scratch/bin:$PATH"`. When the host has `agy` without `claude` (or exports `CODEO_HOST_MODE=agy` / `ANTIGRAVITY_*`), `engine_resolve()` selects `--engine agy` instead of `--engine claude`.

- [ ] **Step 1: Reproduce the failure with an `agy`-only PATH**
  Run `tests/pool-scheduling.test.sh` with a scratch `PATH` containing a stub `agy` and no `claude` to confirm the expected failure (`--engine agy` instead of `--engine claude`).
- [ ] **Step 2: Isolate `PATH` and engine environment variables in `tests/pool-scheduling.test.sh`**
  Source `tests/fixtures/path-without.sh`, compute `base_path=$(path_without "$scratch/sys" agy claude)`, and pass `CODEO_HOST_MODE="" ANTIGRAVITY_AGENT="" ANTIGRAVITY_CONVERSATION_ID="" PATH="$scratch/bin:$base_path"` to both `$codeo_sh` invocations (`t_codeo_issue_auto_dispatches_when_controller_marked_fallback` and `t_codeo_issue_and_serve_hosts_agree_on_controller_role`).
- [ ] **Step 3: Proof of done**
  Run `tests/pool-scheduling.test.sh` under four PATH matrices (only `agy`, only `claude`, both, neither) plus `CODEO_HOST_MODE=agy ANTIGRAVITY_AGENT=1 ANTIGRAVITY_CONVERSATION_ID=c1`; every run prints `all cases passed` and exits 0.

---

### Task 2: Stop `CODEO_TEST_TIMES` from leaking into child tests and scrub caller test-runner knobs in `run.test.sh` and `gate.test.sh`

**Files:**
- Modify: `tests/run.sh`
- Modify: `tests/run.test.sh`
- Modify: `tests/gate.test.sh`

**Root Cause:** `tests/run.sh` captures and unsets `CODEO_TEST_PROGRESS` and `CODEO_TEST_TIMEOUT`, but leaves `CODEO_TEST_TIMES` exported in the environment so child tests (`delta.test.sh`, `gate.test.sh`) observe it. Direct invocations of `tests/run.test.sh` and `tests/gate.test.sh` also inherit caller `CODEO_TEST_TIMES`, `CODEO_TEST_PROGRESS`, and `CODEO_TEST_TIMEOUT`.

- [ ] **Step 1: Reproduce the failure with `CODEO_TEST_TIMES=1`**
  Run `CODEO_TEST_TIMES=1 bash tests/run.sh '^gate.test' '^run.test'`, `CODEO_TEST_TIMES=1 bash tests/gate.test.sh`, and `CODEO_TEST_TIMES=1 bash tests/run.test.sh` to confirm the leakage failures.
- [ ] **Step 2: Capture and unset `CODEO_TEST_TIMES` in `tests/run.sh`**
  Capture `test_times="${CODEO_TEST_TIMES:-}"` and `unset CODEO_TEST_TIMES` beside `progress` and `test_timeout`; update the header comment to document all three unset knobs; pass `"$test_times"` as `$6` to `run_one` and check `[[ -n "${6:-}" ]]` in `run_one` and `[[ -n "$test_times" ]]` in the summary block.
- [ ] **Step 3: Scrub caller runner knobs and add leak test in `tests/run.test.sh` and `tests/gate.test.sh`**
  In `tests/run.test.sh`, `unset CODEO_TEST_TIMES CODEO_TEST_PROGRESS CODEO_TEST_TIMEOUT` at startup after sourcing `git-env.sh`; update the `delta.test.sh` / `CODEO_TEST_TIMES` coverage to verify `CODEO_TEST_TIMES=1` does not leak into child tests while still printing the slowest-files summary.
  In `tests/gate.test.sh`, `unset CODEO_TEST_TIMES CODEO_TEST_PROGRESS CODEO_TEST_TIMEOUT` at startup after sourcing `git-env.sh` (keeping `t_tests_gate_runs_without_host_codeo_variables` and `t_host_suite_env_i_strips_credentials` intact and passing).
- [ ] **Step 4: Proof of done**
  `CODEO_TEST_TIMES=1 bash tests/run.sh '^gate.test' '^run.test'`, `CODEO_TEST_TIMES=1 bash tests/gate.test.sh`, and `CODEO_TEST_TIMES=1 bash tests/run.test.sh` all exit 0 and print `all cases passed` (with `run.sh: slowest files:` printed by `run.sh`).

---

### Task 3: Fix `t_a_missed_signal_still_stops_the_run` orphan `sleep 0.1` race in `tests/codeo-command-update-3.test.sh`

**Files:**
- Modify: `tests/codeo-command-update-3.test.sh`

**Root Cause:** In `t_a_missed_signal_still_stops_the_run`, the `once` stub runs `trap "trap - TERM" TERM; for ((i = 0; i < 600; i++)); do sleep 0.1; done`. Under load, when the first `SIGTERM` arrives while `sleep 0.1` is running, bash defers the trap until `sleep 0.1` finishes, resets `trap - TERM`, and forks the next `sleep 0.1`. The second `SIGTERM` kills `ssh` immediately while its child `sleep 0.1` is still running, leaving an orphaned `sleep 0.1` in PGID `$run_pid`.

- [ ] **Step 1: Replace the `once` stub in `tests/codeo-command-update-3.test.sh`**
  Replace the `once` `sed` replacement body with:
  `trap : TERM; sleep 60 & sp=$!; wait "$sp" || true; kill "$sp" 2>/dev/null || true; wait "$sp" 2>/dev/null || true; trap - TERM; exec sleep 60`
  so the first `SIGTERM` wakes `wait "$sp"` while `TERM` is still trapped, `$sp` is killed and reaped cleanly before `trap - TERM`, and `exec sleep 60` replaces the shell with zero child processes for the second `SIGTERM`.
- [ ] **Step 2: Proof of done**
  Run `bash tests/codeo-command-update-3.test.sh` and `tests/codeo-command-cases.test.sh`, plus 20x repeated runs under parallel load (`taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh '^codeo-command-update-3'`); all 20 runs exit 0 with `all cases passed`.

---

### Task 4: Fix spinner-frame collision in `tests/codeo-command-go-done-serve.test.sh`

**Files:**
- Modify: `tests/codeo-command-go-done-serve.test.sh`

**Root Cause:** In `t_go_quiet_prompt_shows_the_duplicate_list_first`, `go_capture_loop` writes each line to `$prog_label_file` and `prog_spin_start` truncates labels to 21 chars. Because `'  - codeo-5b on hostB'` is exactly 21 characters, a spinner tick arriving right after it is written emits a spinner frame containing `'  - codeo-5b on hostB'` before the header/prompt block. The test's unanchored `grep -n '  - codeo-5b on hostB' | head -n 1` matches that earlier spinner frame, making `$r < $h`.

- [ ] **Step 1: Strip ANSI CSI escapes and anchor standalone lines in `t_go_quiet_prompt_shows_the_duplicate_list_first` and `t_go_verbose_prompt_shows_the_duplicate_list_once`**
  Normalize `tty_lines` with `tr '\r' '\n' <"$cm_dir/tty" | sed -E $'s/\033\\[[0-9;?]*[A-Za-z]//g'`.
  In `t_go_quiet_prompt_shows_the_duplicate_list_first`, find `p`, `h`, `r`, `a` using `pipefail`-safe and BSD-safe `awk` reading to EOF (no `exit`) anchored to standalone lines (`^Create another\? \[y\/N\]`, `^Issue #5 already has containers on record:$`, `^  - codeo-5b on hostB$`, `^A row on another host is not proof`).
  In `t_go_verbose_prompt_shows_the_duplicate_list_once`, strip ANSI CSI escapes the same way and anchor `grep -c` with `^Issue #5 already has containers on record:$` and `^  - codeo-5b on hostB$`.
- [ ] **Step 2: Proof of done**
  Run `bash tests/codeo-command-go-done-serve.test.sh`, `bash tests/gnu-free.test.sh`, `bash tests/pipefail-safe.test.sh`, and 20x repeated runs under parallel load (`taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh '^codeo-command-go-done-serve'`); all 20 runs exit 0 with `all cases passed`.

---

### Task 5: Pin `LC_ALL=C` on `sort`/`comm` pairs in `spike-capture.sh` and reap watcher `sleep` in `agy-spike-fixtures.test.sh`

**Files:**
- Modify: `tests/fixtures/agy/spike-capture.sh`
- Modify: `tests/agy-spike-fixtures.test.sh`

**Root Cause:** `tests/fixtures/agy/spike-capture.sh` runs `sort` and `comm` without `LC_ALL=C`. On Ubuntu 26.04 dev containers (`uutils coreutils 0.10.0`) with `LANG=en_US.UTF-8`, `uutils sort` uses locale collation (`CLAUDE_AGENT` < `CLAUDECODE`) while `uutils comm` validates in byte order (`CLAUDECODE` < `CLAUDE_AGENT`), causing `comm -13` to fail with `file 1 is not in sorted order` (exit 1) under `set -euo pipefail` in `stub_env_ws_cleans_agents` (F29). Additionally, `check()`'s timeout watcher in `tests/agy-spike-fixtures.test.sh` spawns `(sleep "${CHECK_SECS:-90}"; kill -9 "$p")` without trapping `TERM` to kill its child `sleep`, leaking background sleeps.

- [ ] **Step 1: Reproduce F29 deterministically under `LANG=en_US.UTF-8 CLAUDECODE=1 CLAUDE_AGENT=1`**
  Confirm `LANG=en_US.UTF-8 CLAUDECODE=1 CLAUDE_AGENT=1 bash tests/agy-spike-fixtures.test.sh` fails on F29 (`comm: file 1 is not in sorted order`).
- [ ] **Step 2: Pin `LC_ALL=C` on every `sort`/`comm` pair in `tests/fixtures/agy/spike-capture.sh`**
  Add `LC_ALL=C` to all `sort` and `comm` calls feeding or comparing `comm` inputs (`cleanup`, `mk_work`, `env_names`, `item_env`, `item_transcripts`, `item_transcripts_interactive`).
- [ ] **Step 3: Add deterministic regression check and reap watcher `sleep` in `tests/agy-spike-fixtures.test.sh`**
  Update `check()`'s watcher subshell to run `sleep "${CHECK_SECS:-90}" & spid=$!; wait "$spid"` with a `TERM INT` trap that kills `$spid` before exiting.
  Add a regression `check` exercising `stub_env_ws_cleans_agents` (or `item_env` workspace fallback) with `LANG=en_US.UTF-8 CLAUDECODE=1 CLAUDE_AGENT=1` (unset `LC_ALL`) so locale collation mismatch can never regress silently.
- [ ] **Step 4: Proof of done**
  Run `LANG=en_US.UTF-8 CLAUDECODE=1 CLAUDE_AGENT=1 bash tests/agy-spike-fixtures.test.sh` and 20x repeated runs under parallel load (`taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh '^agy-spike-fixtures'`); all 20 runs exit 0 with `all cases passed` and zero lingering `sleep 90` processes.

---

### Task 6: Measure 600 s timeout candidates and add `changelog.d/786.md`

**Files:**
- Create: `changelog.d/786.md`

- [ ] **Step 1: Measure wall times of `doctor-3`, `review`, `serve-portable`, and `serve` under `CODEO_TEST_TIMES=1`**
  Run `CODEO_TEST_TIMES=1 bash tests/run.sh '^doctor-3' '^review.test' '^serve-portable' '^serve.test'` and record exact per-file seconds, worker count, total file-seconds, and `tests/weights.tsv` weights for `implement.md` and `qc.md` (proving zero hangs/deadlocks and quantifying the 20-worker WSL2 fork/I/O contention limit).
- [ ] **Step 2: Write `changelog.d/786.md`**
  Add standard header lines (`Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`) and concise bullet summarizing the #786 test reliability fixes.
- [ ] **Step 3: Proof of done**
  Run `bash tools/changelog.sh cat` (exits 0), `bash tools/shellcheck.sh` (exits 0), `bash scripts/containers.sh --check` (exits 0), `bash tests/gnu-free.test.sh`, `bash tests/pipefail-safe.test.sh`, `bash tests/system-path.test.sh`, `bash tests/codeo-command-cases.test.sh`, and `bash scripts/overlap.sh --outside 786` (prints nothing).
