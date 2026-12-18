# Fix real-hardware defects in `codeo gate` Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `codeo gate` prints UTC times, runs the tests it launches with default `SIGINT`/`SIGQUIT` and without the host's `CODEO_*` variables, reports a `shellcheck` that differs from the pin as infrastructure, and headless `agy` reviews never inherit `ANTIGRAVITY_*` or `*TOKEN*` variables.

**Architecture:** Five small, independent fixes in `scripts/gate.sh`, `scripts/review.sh`, `scripts/doctor.sh` and `tests/run.sh`, each with a test that fails first, plus two test fixtures made hermetic against host `CODEO_*` variables. A hardware task last, because only the engineer's Linux host and Mac can show defect 1 and the end-to-end dry-run.

**Tech Stack:** bash (gate needs 4.3 or later; verified on 5.3.9), util-linux `setsid`, the repository's shell suite (`bash tests/run.sh`) and `tools/shellcheck.sh` (pin 0.11.0).

**Spec:** issue #473 (https://github.com/kbajpai/codeo/issues/473), its acceptance criteria verbatim; `docs/gate.md` for how the gate runs its gates.

## Global Constraints

- **Invariants:** none configured for this project; nothing to check against.
- **Out of scope (issue):** the GitHub Actions runner or CI environment; the gate installing or upgrading `shellcheck` (it reports a mismatch only).
- **Timestamps** the gate prints are UTC whatever the host's zone and whether `TZ` is exported, set or unset. Cause (engineer-verified on the gatekeeper host, bash 5.3.9, `TZ` unset over a `/etc/localtime` of `America/New_York`): `local TZ=UTC` is not exported when `TZ` was not, so `printf '%(…)T'` prints local time.
- **Signals:** commands run through `gate_exec` start with `SIGINT` and `SIGQUIT` at their default. The Mac pipeline (`mac_start`) is left as it is: its suites passed on the live run.
- **Environment:** the `tests/run.sh` gate runs without any host `CODEO_*` variable except `CODEO_TEST_JOBS` and `CODEO_TEST_TIMES` (the runner's own knobs); `tests/run.sh` does the same for itself; `cm_run()` and `doctor.test.sh` no longer take host `CODEO_*` values. No new setting and no config schema change.
- **agy strip:** `ANTIGRAVITY_*` and any variable whose name contains `TOKEN` are added to the named strip in `agy_env_strip`. It stays a named strip, not an allow-list. Headless agy does not need either (signed in with none of them set, checked 2026-12-18).
- **shellcheck pin:** any difference between `shellcheck --version` and the trial tree's `tools/shellcheck.sh --pin` is infrastructure: gate exit 4, label kept, no comment (as a missing `shellcheck` is today); `doctor`'s `gate` row fails when `gate.mode` is `local`. A tree with no `tools/shellcheck.sh`, or one printing no pin, is not checked.
- **Documentation:** pages that move are `docs/gate.md`, `docs/troubleshooting.md` (the `gate` row) and `docs/review-engine.md` (the agy-environment bullet under Limits), plus `changelog.d/473.md`. No wiki module. Each has its own task (Task 5 for `review-engine.md` with its pinning test, Task 8 for the rest).
- **Order:** every task the suite can prove comes first; the one task on the engineer's host is last. No shared environment is configured, so no `Needs lease:` task.
- **Overlaps (proceed and coordinate):** #421 splits `tests/doctor.test.sh`: if it has merged when work starts, the `doctor_gate_*` cases and the `unset` of Task 4 go to `tests/doctor-3.test.sh` and `tests/fixtures/doctor-lib.sh`. #433 edits `scripts/review.sh`, `docs/review-engine.md`, `tests/review-docs.test.sh`, `docs/troubleshooting.md` elsewhere, and #403 edits `tests/fixtures/codeo-command-lib.sh` and `docs/troubleshooting.md`: merge `main` in before touching those files and edit only the named functions and paragraphs.

## Review Focus

- `TZ` unset, set but unexported, and exported to a non-UTC zone all give `…Z` UTC (Task 1).
- A test that traps `INT` and is killed with `INT` exits 130 under `gate_exec`, for every gate and for the review (Task 2).
- A host with `CODEO_TEST_JOBS` set still gets its job count (the runner's knobs survive the strip) (Task 3).
- A host `shellcheck` newer than the pin is reported as infrastructure just as an older one is (Task 6).
- A PR tree whose `tools/shellcheck.sh` has no `--pin` (the gate suite's stub) keeps running unchanged (Task 6).

```mermaid
flowchart LR
  H[host env: CODEO_*, TZ, SIGINT ignored in a background job] --> X[gate_exec]
  X -->|trap - INT QUIT, then setsid| T[tests/run.sh]
  H -->|env -u CODEO_* except TEST_JOBS, TEST_TIMES| X
  T -->|run.sh unsets CODEO_* itself| S[test files]
```

---

### Task 1: `gate_when` prints UTC whatever `TZ` is

**Files:**
- Modify: `scripts/gate.sh` (`gate_when`, line ~1115)
- Test: `tests/gate.test.sh`

**Interfaces:**
- Produces: `gate_when <epoch>` prints `YYYY-MM-DDTHH:MM:SSZ` in UTC (unchanged signature).

- [ ] **Step 1: Write the failing test** `t_gate_when_exports_utc_to_the_formatter` in `tests/gate.test.sh` (add to the list at the bottom, near `t_status_reports_a_busy_lock…`). It sources `scripts/gate.sh` the way `t_lock_info_written_after_the_lock_and_removed_on_exit` does, shadows `printf` with a function that prints `$(command env | grep '^TZ=')`, and calls `gate_when 1` in a shell started with `env -u TZ`, and again with `TZ=America/New_York` exported. Assertions: both outputs equal `TZ=UTC`. This fails on any machine because `local TZ=UTC` is not exported when `TZ` was unset. Add a second case, `t_status_prints_the_criterions_timestamp_under_a_new_york_zone`, running `TZ=America/New_York gate_run status` against `start_holder` and asserting `since 1970-01-01T00:00:01Z` (the criterion's case; it passes before the fix on a UTC machine, and is the check on the engineer's host).
- [ ] **Step 2: Run to verify it fails**

Run: `bash tests/gate.test.sh`
Expected: FAIL naming `t_gate_when_exports_utc_to_the_formatter`, got an empty string where `TZ=UTC` was wanted.

- [ ] **Step 3: Implement** in `gate_when`: `local -x TZ=UTC` instead of `local TZ=UTC`, so the variable is exported to whatever formats the time.
- [ ] **Step 4: Run to verify it passes**

Run: `bash tests/gate.test.sh`
Expected: PASS, ends `all cases passed`.

- [ ] **Step 5: Commit** — `git add scripts/gate.sh tests/gate.test.sh && git commit -m "fix(gate): print UTC timestamps whatever TZ is (#473)"`

### Task 2: `gate_exec` starts commands with default `SIGINT` and `SIGQUIT`

**Files:**
- Modify: `scripts/gate.sh` (`gate_exec`, line ~459)
- Test: `tests/gate.test.sh`

**Interfaces:**
- Produces: `gate_exec <name> <dir> <cmd...>` unchanged, except the command's `SIGINT`/`SIGQUIT` disposition is default.

- [ ] **Step 1: Write the failing test** `t_gate_exec_gives_the_tests_default_sigint` in `tests/gate.test.sh`: a PR whose stub `tests/run.sh` body (via `gate_pr 7 "tests/run.sh=…"`) runs `bash -c 'trap "exit 130" INT; kill -INT $$; sleep 1; exit 0'`, saves its exit status to `$scratch/int.rc`, and exits 0. Assertion: `$scratch/int.rc` holds `130`.
- [ ] **Step 2: Run to verify it fails**

Run: `bash tests/gate.test.sh`
Expected: FAIL naming `t_gate_exec_gives_the_tests_default_sigint`, `int.rc` holds `0` (reproduces the issue's exit-0-for-130 failure on any host).

- [ ] **Step 3: Implement** in `gate_exec`: the background subshell becomes `(cd "$dir" && trap - INT QUIT && exec setsid --wait "$@") > "$log" 2>&1 9>&- &`. Keep the comment above the function and add one line saying why (a background job of a non-interactive shell starts with both ignored).
- [ ] **Step 4: Run to verify it passes**

Run: `bash tests/gate.test.sh`
Expected: PASS, ends `all cases passed`; the four SIGINT suites are proved under the gate in Task 10.

- [ ] **Step 5: Commit** — `git add scripts/gate.sh tests/gate.test.sh && git commit -m "fix(gate): run gate commands with default SIGINT and SIGQUIT (#473)"`

### Task 3: the tests gate and `tests/run.sh` drop host `CODEO_*` variables

**Files:**
- Modify: `scripts/gate.sh` (`run_gates`, the `tests)` case; new helper beside `gate_exec`), `tests/run.sh` (line 20)
- Test: `tests/gate.test.sh`, `tests/run.test.sh`

**Interfaces:**
- Produces: `gate_codeo_strip` fills the global array `gate_strip` with `env` arguments `-u <NAME>` for every exported `CODEO_*` variable except `CODEO_TEST_JOBS` and `CODEO_TEST_TIMES` (the same loop shape as `agy_env_strip` in `scripts/review.sh`).
- Consumes: `gate_exec` (Task 2).

- [ ] **Step 1: Write the failing tests.** (a) In `tests/gate.test.sh`, `t_tests_gate_runs_without_host_codeo_variables`: the PR's stub `tests/run.sh` writes `env | grep '^CODEO_' | sort` to `$scratch/env.seen`; run the gate with `CODEO_GATE_MAC_HOST=nowhere.invalid`, `CODEO_SBX=true` and `CODEO_TEST_JOBS=3` added to the environment of the `gate_run` call (exclusive of the variables `gate_setup` itself needs: the implementer keeps whatever the harness sets to find the config). Assert `env.seen` contains `CODEO_TEST_JOBS=3` and no other line. (b) In `tests/run.test.sh`, after the `CODEO_GOLDEN_DIR` case: a stub `delta.test.sh` that fails if any `CODEO_*` other than `CODEO_TEST_JOBS` is set; run `CODEO_SBX=true CODEO_GATE_MAC_HOST=nowhere.invalid CODEO_TEST_JOBS=1 bash "$runner" delta` and require exit 0.
- [ ] **Step 2: Run to verify they fail**

Run: `bash tests/gate.test.sh && bash tests/run.test.sh`
Expected: FAIL in `t_tests_gate_runs_without_host_codeo_variables` (`env.seen` lists `CODEO_GATE_MAC_HOST`, `CODEO_SBX`), and in `run.test.sh` for `delta` with the same leak.

- [ ] **Step 3: Implement.** `gate_codeo_strip` in `scripts/gate.sh`; the `tests)` case runs `gate_codeo_strip; gate_exec "$name" "$trial_wt" env ${gate_strip[@]+"${gate_strip[@]}"} bash tests/run.sh`. In `tests/run.sh` replace `unset CODEO_GOLDEN_DIR` with a loop that unsets every `CODEO_*` name from `compgen -e` except the two knobs; keep the header comment's golden-dir paragraph true (`CODEO_GOLDEN_DIR` is still among those unset) and say the rule in one sentence.
- [ ] **Step 4: Run to verify they pass**

Run: `bash tests/gate.test.sh && bash tests/run.test.sh`
Expected: PASS, each ends `all cases passed`.

- [ ] **Step 5: Commit** — `git add scripts/gate.sh tests/run.sh tests/gate.test.sh tests/run.test.sh && git commit -m "fix(gate): run tests without the host's CODEO_* variables (#473)"`

### Task 4: the fixtures stop reading host `CODEO_*` values

**Files:**
- Modify: `tests/fixtures/codeo-command-lib.sh` (top level, before `cm_run`), `tests/doctor.test.sh` (top, after `set -euo pipefail`)
- Test: the existing `tests/codeo-command-rm.test.sh`, `tests/codeo-command.test.sh`, `tests/doctor.test.sh`, run with the host variables set (no new test file: the failing run is the test)

- [ ] **Step 1: Show the failure** with the host variables set.

Run: `CODEO_SBX=true bash tests/codeo-command-rm.test.sh; CODEO_SBX=true bash tests/codeo-command.test.sh; CODEO_GATE_MAC_HOST=nowhere.invalid bash tests/doctor.test.sh`
Expected: each FAILS (`codeo` ran `true ls`; `doctor` reports `macMode required` or an ssh failure).

- [ ] **Step 2: Implement.** In `codeo-command-lib.sh`, when the fixture is sourced, unset the names `cm_run` forwards: `CODEO_REPO_URL CODEO_RAW_URL CODEO_SBX CODEO_SBX_IMAGE CODEO_CHECKOUT CODEO_CONTEXT CODEO_HOME_CLONE CODEO_SERVE_HOME CODEO_ROOT CODEO_NO_GH_AUTH`; per-call prefixes (`CODEO_SBX=true cm_run …`) still reach `cm_run` because they are set after the source. In `doctor.test.sh`, `unset CODEO_GATE_MAC_HOST` once at the top (its cases that need it set it per call, e.g. `CODEO_GATE_MAC_HOST=env-mac … gate_run`). If any test file exported one of these names before sourcing the fixture, set it after the source instead.
- [ ] **Step 3: Run to verify it passes**

Run: `CODEO_SBX=true bash tests/codeo-command-rm.test.sh && CODEO_SBX=true bash tests/codeo-command.test.sh && CODEO_GATE_MAC_HOST=nowhere.invalid bash tests/doctor.test.sh`
Expected: each ends `all cases passed`.

- [ ] **Step 4: Commit** — `git add tests/fixtures/codeo-command-lib.sh tests/doctor.test.sh && git commit -m "test: stop the fixtures taking host CODEO_* values (#473)"`

### Task 5: `agy_env_strip` removes `ANTIGRAVITY_*` and `*TOKEN*`

**Files:**
- Modify: `scripts/review.sh` (`agy_env_strip`, its header comment), `docs/review-engine.md` (the "agy's environment is the session's, minus named variables" bullet under Limits)
- Test: `tests/review-pr.test.sh` (`pr_strips_the_environment`), `tests/review-docs.test.sh` (its `want` list, line ~109)

**Interfaces:**
- Produces: `agy_strip` (global array) also holds `-u NAME` for every exported variable matching `ANTIGRAVITY_*` or `*TOKEN*`.

- [ ] **Step 1: Write the failing test.** In `pr_strips_the_environment`, add `ANTIGRAVITY_CSRF_TOKEN=c ANTIGRAVITY_OTHER=o SOME_SERVICE_TOKEN=s` to the run's environment and assert `no-antigravity` (`grep -c '^ANTIGRAVITY_' "$dump"` is 0) beside the existing `no-token`. In `review-docs.test.sh` add `` '`ANTIGRAVITY_*`' `` and `` '`*TOKEN*`' `` to the phrases the page must hold.
- [ ] **Step 2: Run to verify it fails**

Run: `bash tests/review-pr.test.sh; bash tests/review-docs.test.sh`
Expected: FAIL: `pr_strips_the_environment — no-antigravity: want [0] got [2]` (or `no-token`), and the docs test names the missing phrase.

- [ ] **Step 3: Implement.** Add `ANTIGRAVITY_* | *TOKEN*` to the `case` in `agy_env_strip` and update its comment. In the Limits bullet name them: "without every `CODEO_*`, `CLAUDE_*`, `ANTHROPIC_*` and `ANTIGRAVITY_*` variable, and without any variable whose name contains `TOKEN` (`GH_TOKEN`, … included)"; keep the bullet's "named strip, not an allow-list" sentence, and say a credential under a name with neither still reaches agy.
- [ ] **Step 4: Run to verify it passes**

Run: `bash tests/review-pr.test.sh && bash tests/review-docs.test.sh && bash tests/review.test.sh`
Expected: each ends `all cases passed`.

- [ ] **Step 5: Commit** — `git add scripts/review.sh docs/review-engine.md tests/review-pr.test.sh tests/review-docs.test.sh && git commit -m "fix(review): strip ANTIGRAVITY_* and *TOKEN* from agy's environment (#473)"`

### Task 6: the gate reports a `shellcheck` that differs from the pin as infrastructure

**Files:**
- Modify: `scripts/gate.sh` (`run_gates`, `shellcheck)` case), `tests/fixtures/gate-lib.sh` (the stub `tools/shellcheck.sh`)
- Test: `tests/gate.test.sh`

**Interfaces:**
- Produces: `gate_shellcheck_mismatch <tree>`: prints `<installed> <pinned>` and returns 0 when `shellcheck --version` (the `version:` line) differs from `bash <tree>/tools/shellcheck.sh --pin`; returns 1 and prints nothing when equal, when the script is missing, or when it prints no pin.
- Stub: `tools/shellcheck.sh --pin` in the gate fixture prints `${GATE_PIN:-}` and exits 0 **before** it logs to `$GATE_LOG` (existing tests count log lines).

- [ ] **Step 1: Write the failing tests** in `tests/gate.test.sh`, each with a stub `$stubs/shellcheck` that prints `ShellCheck - shell script analysis tool` and `version: <V>` (V from `$SC_VERSION`): `t_a_shellcheck_older_than_the_pin_is_infra_exit_4` (`SC_VERSION=0.10.0 GATE_PIN=0.11.0` → rc 4, `$err` names `0.10.0` and `0.11.0`, `gh_writes` empty, `gate_log_names` is `QC_VERDICT CONTAINERS `, `assert_clean`); `t_a_shellcheck_newer_than_the_pin_is_infra_exit_4` (`0.12.0` vs `0.11.0`, same); `t_a_matching_shellcheck_runs_the_gate` (`0.11.0` both → rc 0, log names include `SHELLCHECK`); `t_no_pin_means_the_version_is_not_checked` (`GATE_PIN` empty, `SC_VERSION=0.1.0` → rc 0).
- [ ] **Step 2: Run to verify it fails**

Run: `bash tests/gate.test.sh`
Expected: FAIL in the two mismatch tests (rc 0 where 4 was wanted).

- [ ] **Step 3: Implement.** The helper beside the other `gate_*` functions; in `run_gates`, after the existing `command -v shellcheck` check, `if mm=$(gate_shellcheck_mismatch "$trial_wt")`: print `codeo gate: shellcheck <installed> is installed but tools/shellcheck.sh pins <pinned>; install <pinned> on this host; nothing was reported on PR #<pr>` to stderr and `exit "$EX_INFRA"`. Update the stub in `gate-lib.sh` as specified above.
- [ ] **Step 4: Run to verify it passes**

Run: `bash tests/gate.test.sh && bash tests/gate-mac.test.sh`
Expected: PASS, each ends `all cases passed`.

- [ ] **Step 5: Commit** — `git add scripts/gate.sh tests/fixtures/gate-lib.sh tests/gate.test.sh && git commit -m "fix(gate): report a shellcheck that differs from the pin as infrastructure (#473)"`

### Task 7: `doctor` fails the `gate` row on a `shellcheck` that differs from the pin

**Files:**
- Modify: `scripts/doctor.sh` (the gate block, line ~877-915; a new branch after the `setsid --wait` check), `scripts/doctor.sh`'s header text for `gate` (line ~24)
- Test: `tests/doctor.test.sh` (`doctor_gate_*` cases, near line 2168)

**Interfaces:**
- Consumes: the project's `tools/shellcheck.sh --pin`, read from the project root `doctor.sh` already uses; absent file or empty output means no check.
- Produces: `fail gate: shellcheck <installed> is installed but tools/shellcheck.sh pins <pinned>` (one line, same wording as Task 6 up to the first `;`).

- [ ] **Step 1: Write the failing test** `doctor_gate_fails_on_a_shellcheck_that_differs_from_the_pin`: `gate_cfg '{"mode":"local"}'`, a stub `shellcheck` printing `version: 0.10.0` first on `PATH` in `gate_run`, and a `tools/shellcheck.sh` in the project printing `0.11.0` for `--pin`. Assert exit 1 and the exact `fail gate:` row. A second case, `doctor_gate_ignores_the_pin_when_there_is_none`, with no `tools/shellcheck.sh`: the `ok gate: local; …` row as today.
- [ ] **Step 2: Run to verify it fails**

Run: `bash tests/doctor.test.sh`
Expected: FAIL in the first new case: the row is `ok gate: local; …`.

- [ ] **Step 3: Implement** the branch and add `shellcheck at tools/shellcheck.sh's pin` to the header text.
- [ ] **Step 4: Run to verify it passes**

Run: `bash tests/doctor.test.sh`
Expected: PASS, ends `all cases passed`.

- [ ] **Step 5: Commit** — `git add scripts/doctor.sh tests/doctor.test.sh && git commit -m "fix(doctor): fail the gate row on a shellcheck that differs from the pin (#473)"`

### Task 8: documentation and changelog

**Files:**
- Modify: `docs/gate.md`, `docs/troubleshooting.md`
- Create: `changelog.d/473.md`

Content, each page describing what the system does (the why stays in this plan):
- `docs/gate.md`, Requirements: the `shellcheck` bullet says a version other than `tools/shellcheck.sh --pin` is infrastructure too (exit 4, label kept, no comment); exit-code row 4 lists it; "What runs from where" gains one paragraph: gates start with default `SIGINT`/`SIGQUIT`, the tests gate runs without the host's `CODEO_*` variables (except `CODEO_TEST_JOBS` and `CODEO_TEST_TIMES`), and timestamps are UTC. "First run" says the dry-run is run with `TZ` unset.
- `docs/troubleshooting.md`, the **gate** row (line ~420): add `shellcheck <installed> is installed but tools/shellcheck.sh pins <pinned>` with the fix (install the pinned version).
- `changelog.d/473.md`: same three header lines as `changelog.d/451.md`, then one bullet per fixed defect ending `(#473)`.

- [ ] **Step 1: Write the three edits above.**
- [ ] **Step 2: Prove it**

Run: `bash tests/changelog.test.sh && bash tests/env-docs.test.sh && bash tests/review-docs.test.sh`
Expected: each ends `all cases passed`.

- [ ] **Step 3: Commit** — `git add docs/gate.md docs/troubleshooting.md changelog.d/473.md && git commit -m "docs: the gate's UTC, signals, environment and shellcheck pin (#473)"`

### Task 9: the whole suite and the lint pass in this checkout

**Files:** none.

- [ ] **Step 1: Whole suite and lint**

Run: `bash tests/run.sh`
Expected: ends `all cases passed`, exit 0.

Run: `bash tools/shellcheck.sh`
Expected: exit 0, no output.

### Task 10: the dry-run on real hardware

Runs on: the engineer's host
Shell: bash

**Files:** none. Last, because only the engineer's host can run it.

- [ ] **Step 1: Dry-run twice**

From a checkout of this branch (pushed after Step 1) on the Linux host with `TZ` unset and shellcheck 0.11.0 installed, with `studio.lan` reachable, and `<PR#>` an open pull request (`472` if it is still open):

Run: `CODEO_GATE_MAC_HOST=studio.lan CODEO_SBX=true ANTIGRAVITY_CSRF_TOKEN=dummy bash scripts/gate.sh run <PR#> --dry-run`
Expected: exit 0; the four SIGINT suites (`intake-lease`, `gnu-free-intake-lease`, `codeo-command-update-2`, `codeo-command-rm`), `doctor.test.sh`, `codeo-command.test.sh` and `review-pr.test.sh` pass.

Then the same with the criterion's zone set (it passes before the fix too on bash 5.3.9, so the first run, with `TZ` unset, is the one that proves defect 1):

Run: `TZ=America/New_York CODEO_GATE_MAC_HOST=studio.lan CODEO_SBX=true bash scripts/gate.sh run <PR#> --dry-run`
Expected: exit 0.

And, with another run holding the lock (or any time the lock is held), `bash scripts/gate.sh status` prints `since …Z` in UTC, not local time. - [ ] **Step 2: Record** the results, including the bash and `/etc/localtime` of the host, in `implement.md`.
