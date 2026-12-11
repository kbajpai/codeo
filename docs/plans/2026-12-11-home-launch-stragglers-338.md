# Count only the sleeps a test started (#338) — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `no_stragglers` in `tests/home-launch.test.sh` and the same check in `tests/codeo-pool.test.sh` count only the `sleep` processes their own run started, so `bash tests/run.sh` no longer fails when other test files run in parallel (#338).

**Architecture:** Both checks run `ps -eo args= | grep -cE '^sleep (59|1)$'`, which counts every `sleep 59` and `sleep 1` in the container's process table; `tests/run.sh` runs files in parallel, so another file's `sleep 1` (`tests/devcontainer.test.sh:1563,1574`) or the other bounded-call test's watchdog is counted. A shared fixture, `tests/fixtures/sleep-ledger.sh`, installs a `sleep` stub first on the PATH the script under test runs with: it appends its pid to a per-file ledger, then `exec`s the real `sleep` (same pid). The check counts ledger pids that are still a live `sleep`. Nothing outside the ledger can be counted, and nothing the run started can be missed; it needs no `/proc`, so it holds on macOS.

```mermaid
flowchart LR
    S[script under test<br/>bounded watchdog, ssh stub] -->|sleep N via PATH| T[stub sleep]
    T -->|1 append pid| L[(ledger)]
    T -->|2 exec real sleep, same pid| R[real sleep]
    C[no_stragglers / holder check] -->|read pids| L
    C -->|ps -o args= -p pid: still a sleep?| R
    D[other test files' sleeps] -. never in the ledger .-> C
```

**Tech Stack:** bash, the repository's `tests/*.test.sh` pattern, `tests/run.sh`.

**Spec:** none; issue #338 (`.codeo/338/init.md` restates it) and the answers to Q1-Q3 in `.codeo/338/plan.md` are the design.

## Global Constraints

- **Options considered (Q1).** (a) PATH `sleep` stub that logs its pid, then `exec`s the real one — chosen: portable, exact. (b) Tag the environment and read `/proc/<pid>/environ` — rejected: Linux only, and the project runs on Macs. (c) A unique `sleep` duration — rejected: the watchdog's duration comes from `pool_timeout`, which accepts integers only, so it cannot be made unique.
- **Scope (Q2).** `tests/home-launch.test.sh` and `tests/codeo-pool.test.sh` both change, with one shared fixture; each has the identical flaw and each counts the other's `sleep 59` / `sleep 1`. No script under `.devcontainer/` or `scripts/` changes; the code under test is correct.
- **`home-guard.test.sh` (Q3)** is out of scope as a fix. Evidence found while planning: in one of the first full-suite runs here `home-guard.test.sh` failed with an empty log (`=== FAIL: home-guard.test.sh` and nothing under it), i.e. the file exited non-zero without printing a `FAIL` line, which under `set -euo pipefail` is a command dying silently, not an assertion. Alone it passed three times. Task 5 captures that failure under load and files it; this plan does not guess a fix.
- Tests run under `set -euo pipefail`; no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`). No `tests/*.sh` or `tests/fixtures/*.sh` line writes a system directory into a `PATH` (`tests/system-path.test.sh`); the stub's real `sleep` is found with `command -v`.
- A test that bounds elapsed time keeps a bound well above idle time and well below the stall it catches (CONTRIBUTING.md); the existing `hp_secs < 10` bounds stay.
- **Proof form.** The configured suite `shell` (`paths` cover every file below) has no `filter`, so a task's proof is its `test` command, `bash tests/run.sh`, in the runner's documented narrowed form `bash tests/run.sh <pattern>` (CONTRIBUTING.md → Tests), which runs the files whose name contains the pattern. The one whole-suite proof is Task 5. `build` is `true`.
- **Documentation:** `CONTRIBUTING.md` (Tests section) gains one paragraph and `changelog.d/338.md` is created (Task 4). No page under `docs/` other than this plan moves; no wiki module is configured.
- No shared environment, so no task carries a lease marker and none runs on the engineer's host. Footprint `exclusive:` is `none`: no file matches the `skill` resource globs.
- Overlap: #344 and #336 were at `init` with no footprint and no changed files when this was drafted; step 10 re-checks with `overlap.sh 338`.

## Review Focus

- A decoy `sleep 59` and `sleep 1` started outside the run: the check must stay at 0 (Task 1 test 1; Task 2 and 3 decoy cases fail on the old check first).
- A real leftover (a run's sleep that was not killed) must still be caught: Task 1 test 2.
- A recycled pid that is now some other program must not count: Task 1 test 4.
- The stub must never exec itself when its directory is already on `PATH`: Task 1 test 6.
- `t_bounded_never_runs_the_callers_exit_trap` runs its script on the ambient `PATH`; without the stub dir its watchdogs would be invisible to the check and the case would pass vacuously (Task 2 step 4); the decoy case asserts the ledger is non-empty for the same reason (Task 2 step 1).

## File Structure

| File | Change | Responsibility |
|---|---|---|
| `tests/fixtures/sleep-ledger.sh` | create | `sleep_ledger_install`, `sleep_ledger_left`: the stub and the count. Sourced, never run. |
| `tests/sleep-ledger.test.sh` | create | Pins the fixture (Task 1). |
| `tests/home-launch.test.sh` | modify | Install the stub, put it on `hp_timed`'s `PATH` and on the trap case's, `no_stragglers` reads the ledger, one decoy case. |
| `tests/codeo-pool.test.sh` | modify | Install the stub in `$scratch/bin`, the holder check reads the ledger, one decoy case. |
| `CONTRIBUTING.md` | modify | One paragraph in *Tests*. |
| `changelog.d/338.md` | create | Changelog fragment. |

---

### Task 1: The sleep-ledger fixture and its test

**Files:**
- Create: `tests/fixtures/sleep-ledger.sh`, `tests/sleep-ledger.test.sh`

**Interfaces:**
- Produces: `sleep_ledger_install <bin-dir> <ledger>` — creates `<bin-dir>/sleep` (executable) that appends `$$` to `<ledger>` and then `exec`s the real `sleep` with all its arguments; the real `sleep` is `command -v sleep` at install time, written into the stub. Returns 1 and prints one line to stderr, installing nothing, when no `sleep` is found or the one found is `<bin-dir>/sleep`. Creates `<bin-dir>` and an empty `<ledger>`.
- Produces: `sleep_ledger_left <ledger>` — prints the number of pids in `<ledger>` that are alive and whose command (`ps -o args= -p <pid>`) has the basename `sleep` as its first word. Prints `0` for an absent or empty ledger. Never fails under `set -e`.

- [ ] **Step 1: Write the failing test.** `tests/sleep-ledger.test.sh` follows the house shape (`set -euo pipefail`, `fail`, `scratch=$(mktemp -d)` with an EXIT trap that kills the decoys it started, a `cases=( … )` array, `all cases passed`). It sources `tests/fixtures/sleep-ledger.sh` and installs into `$scratch/bin` with ledger `$scratch/ledger`. Cases, each asserting `sleep_ledger_left "$scratch/ledger"`:
  1. `t_a_sleep_it_did_not_start_is_not_counted` — start `sleep 59 &` and `sleep 1 &` on the ambient PATH (decoys), expect `0`.
  2. `t_a_sleep_started_through_the_stub_is_counted` — `PATH="$scratch/bin:$PATH" sleep 30 &`, expect `1`; kill and `wait` it, expect `0`.
  3. `t_a_finished_sleep_is_not_counted` — `PATH="$scratch/bin:$PATH" sleep 1`, expect `0`.
  4. `t_a_recycled_pid_is_not_counted` — append `$$` (a live bash, not a sleep) to the ledger, expect `0`.
  5. `t_the_stub_keeps_the_pid_of_the_sleep` — `PATH="$scratch/bin:$PATH" sleep 30 &`, `p=$!`; the ledger holds `$p` and `ps -o args= -p "$p"` ends in `sleep 30`.
  6. `t_install_refuses_to_exec_itself` — with `PATH="$scratch/bin:$PATH"` already set and `$scratch/bin/sleep` present, `sleep_ledger_install "$scratch/bin" "$scratch/l2"` returns 1 and does not rewrite the stub.
  7. `t_an_absent_ledger_counts_zero` — `sleep_ledger_left "$scratch/none"` prints `0`.
- [ ] **Step 2: Run it to see it fail.** Run: `bash tests/run.sh sleep-ledger`. Expected: exit 1, `tests/fixtures/sleep-ledger.sh: No such file or directory`.
- [ ] **Step 3: Write `tests/fixtures/sleep-ledger.sh`** with the two functions above. The header comment names the use (`PATH="$bin:…"` for the script under test; the stub's directory goes first), why (the check must count what its run started, not the machine's `sleep`s, #338) and that it is sourced.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh sleep-ledger`. Expected: `all cases passed`, exit 0. Then `bash tests/run.sh pipefail-safe` and `bash tests/run.sh system-path`: each `all cases passed`.
- [ ] **Step 5: Commit** `tests/fixtures/sleep-ledger.sh` and `tests/sleep-ledger.test.sh` with `test: a ledger of the sleeps a test started (#338)`.

**Proof of done:** `bash tests/run.sh sleep-ledger` ends `all cases passed`; `bash tests/run.sh pipefail-safe` and `bash tests/run.sh system-path` likewise.

### Task 2: `tests/home-launch.test.sh` counts only its own sleeps

**Files:**
- Modify: `tests/home-launch.test.sh` (source and install near the `system_mirror` lines, about line 33; `hp_timed`, about line 506; `no_stragglers`, line 518; `t_bounded_never_runs_the_callers_exit_trap`, line 628; the `cases=( … )` array)

**Interfaces:**
- Consumes: `sleep_ledger_install`, `sleep_ledger_left` (Task 1).
- Produces: `$sleepbin` (the stub directory) and `$scratch/sleeps` (the ledger), used by `hp_timed`, `no_stragglers` and the trap case.

- [ ] **Step 1: Write the failing case.** Add `t_the_straggler_check_ignores_sleeps_it_did_not_start` after `t_bounded_never_runs_the_callers_exit_trap` and list it in `cases=`: start `sleep 59 &` (decoy, `d=$!`), run the body of `t_a_hung_docker_host_is_abandoned_and_the_next_host_starts` (`hp_setup`, the answers, `hp_hang`, `hp_timed start 1 feat/1-x`, `expect_rc 0`), then `[[ -s "$scratch/sleeps" ]] || fail "the run's sleeps never went through the stub"` (so the case cannot pass by counting nothing), then `no_stragglers`, then `kill "$d"; wait "$d" 2>/dev/null || true`.
- [ ] **Step 2: Run it to see it fail.** Run: `bash tests/run.sh home-launch`. Expected: exit 1 and `FAIL t_the_straggler_check_ignores_sleeps_it_did_not_start: 1 sleep process(es) left behind` (the decoy), on an unmodified `no_stragglers`.
- [ ] **Step 3: Wire the ledger.** Source `tests/fixtures/sleep-ledger.sh`; `sleepbin="$scratch/sleepbin"`; `sleep_ledger_install "$sleepbin" "$scratch/sleeps"` (fail the file with a message when it returns 1). In `hp_timed` the `env -i … PATH=` becomes `PATH="$hl_dir/bin:$sleepbin:$mirror"`. `no_stragglers` becomes `left=$(sleep_ledger_left "$scratch/sleeps")` with the same message and a comment saying it counts the run's own sleeps, with `#338`.
- [ ] **Step 4: Put the stub on the trap case's PATH.** In `t_bounded_never_runs_the_callers_exit_trap` the run is `PATH="$sleepbin:$PATH" bash "$d/run.sh"`, so its watchdogs go through the stub; the case's own `sleep 1` before `no_stragglers` stays on the ambient PATH.
- [ ] **Step 5: Run to see it pass.** Run: `bash tests/run.sh home-launch`. Expected: `all cases passed`, exit 0; `git diff` shows only this task's hunks.
- [ ] **Step 6: Commit** `tests/home-launch.test.sh` with `fix: tests/home-launch.test.sh counts only the sleeps its own run started (#338)`.

**Proof of done:** `bash tests/run.sh home-launch` ends `all cases passed`.

### Task 3: `tests/codeo-pool.test.sh` counts only its own sleeps

**Files:**
- Modify: `tests/codeo-pool.test.sh` (install after `mkdir -p "$scratch/bin" "$scratch/ctl"`, line 31; `t_holder_gives_up_on_a_hung_host_with_exit_5`, lines 629-642; the `cases=( … )` array)

**Interfaces:**
- Consumes: `sleep_ledger_install`, `sleep_ledger_left` (Task 1). `run_pool` already runs the script with `PATH="$scratch/bin:$PATH"`, and `t_holder_bound_needs_no_pkill` with `PATH="$scratch/bin:$mirror"`, so a stub in `$scratch/bin` is first on both.

- [ ] **Step 1: Write the failing case.** Add `t_holder_hung_host_check_ignores_sleeps_it_did_not_start`, listed in `cases=`, with the body of `t_holder_gives_up_on_a_hung_host_with_exit_5` preceded by a decoy `sleep 59 &` killed and waited at the end, and ending in the same `left=…` count and `fail "$left sleep process(es) left behind"`.
- [ ] **Step 2: Run it to see it fail.** Run: `bash tests/run.sh codeo-pool`. Expected: exit 1 and `FAIL t_holder_hung_host_check_ignores_sleeps_it_did_not_start: 1 sleep process(es) left behind`.
- [ ] **Step 3: Wire the ledger.** Source the fixture; `sleep_ledger_install "$scratch/bin" "$scratch/sleeps"`; in both holder cases replace the `ps … grep -cE` line with `left=$(sleep_ledger_left "$scratch/sleeps")`.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh codeo-pool`. Expected: `all cases passed`, exit 0.
- [ ] **Step 5: Commit** `tests/codeo-pool.test.sh` with `fix: tests/codeo-pool.test.sh counts only the sleeps its own run started (#338)`.

**Proof of done:** `bash tests/run.sh codeo-pool` ends `all cases passed`.

### Task 4: Documentation and changelog

**Files:**
- Modify: `CONTRIBUTING.md` (*Tests*, after the paragraph that ends "so load cannot trip it.")
- Create: `changelog.d/338.md`

- [ ] **Step 1: Write the paragraph.** One paragraph: a test that checks a run left no process behind counts the processes it started, never the machine's (`tests/run.sh` runs files in parallel, so another file's `sleep` is always in the table); it puts the stub from `tests/fixtures/sleep-ledger.sh` first on the PATH of the script under test and reads the ledger with `sleep_ledger_left`. Name `tests/home-launch.test.sh` as the example.
- [ ] **Step 2: Write `changelog.d/338.md`:** header line `Safe to bump mid-workflow: yes`, a blank line, then `- tests/home-launch.test.sh and tests/codeo-pool.test.sh count only the sleep processes their own run started, so the full suite no longer fails there when other test files run in parallel (#338).`
- [ ] **Step 3: Prove it assembles.** Run: `bash tools/changelog.sh cat`. Expected: exit 0, output contains `(#338)`. Then `bash tests/run.sh readme` and `bash tests/run.sh changelog`: each `all cases passed`.
- [ ] **Step 4: Commit** with `docs: the sleep ledger and a changelog entry for #338`.

**Proof of done:** `bash tools/changelog.sh cat | grep -F '(#338)'` prints the bullet.

### Task 5: Prove it under load, and capture `home-guard`

**Files:** none modified (records go in `.codeo/338/implement.md`).

- [ ] **Step 1: Loaded runs of each touched file.** For each of `home-launch`, `codeo-pool`, `sleep-ledger`, run `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh <file>` 20 times (CONTRIBUTING.md). Expected: every run ends `all cases passed`.
- [ ] **Step 2: The full suite, loaded.** Run: `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh`. Expected: exit 0 and `all cases passed`. If it ends in `failed: home-guard.test.sh` (and only that), go to step 3; any other failed file is a finding to record and stop on.
- [ ] **Step 3: Capture `home-guard.test.sh`'s failure.** Run `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh` until it fails, or run `bash -x tests/home-guard.test.sh 2>"$TMPDIR/hg.trace"` in a loop of 30 alongside a loaded suite run, keeping the trace of a failing run; the last 40 lines of the trace name the command that died. File it with `/codeo:issue` (the trace excerpt, `bash tests/run.sh` loaded, "exits non-zero with no FAIL line"), and record its number in `implement.md`. This plan does not fix it (Q3).
- [ ] **Step 4: Record.** `implement.md` records each command, its result, and the filed issue number when step 3 ran. Acceptance criterion 1 of #338 is met when step 2 ends green; when only `home-guard` fails, say so plainly and name the new issue as what remains.

**Proof of done:** `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh` exits 0 and prints `all cases passed`; or exits 1 with `failed: home-guard.test.sh` as the only failed file and its issue number recorded.
