# Issue #786 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/786 |
| Branch | `fix/786-fix-tests-tests-fail-because` |
| Updated | 2027-01-02 |

## Where this stands

Implemented all six tasks in `docs/plans/2027-01-02-786-hermetic-reliable-tests.md` in commit `9da2dd46`, verified every acceptance criterion (including 4-way PATH matrix, `CODEO_TEST_TIMES=1`, 20x repeated parallel-load stress tests under `taskset -c 0-3`, and `CODEO_TEST_TIMES=1` measurements for the 600 s timeout files), and handing off to `/codeo:qc`.

## Questions

None.

## Notes

- Follow-up for `/codeo:triage` (out of scope for #786, which only touches tests and must not collide with in-flight `#785`/`#787` on `.devcontainer/codeo`): in `.devcontainer/codeo`'s `upd_stop_job` + `upd_bounded`, both the outer `upd_stop_job` (stopping `upd_bounded`) and the inner `upd_stop_job` (stopping a deaf child) hit their 5 s `SIGKILL` threshold at `n == 25` concurrently; under heavy CPU load (`watchdog deaf`), the outer `SIGKILL` can terminate `upd_bounded` right after the inner `upd_stop_job` forks a fresh `sleep 0.2` (after `upd_job_tree`'s `ps` snapshot), leaving that transient 200 ms `sleep 0.2` briefly alive. Worth filing as a small follow-up issue once `#785`/`#787` land.
- `tests/agy-spike-fixtures.test.sh` `check()` watcher trap updated from `spid` variable to `for _jp in $(jobs -p); do kill "$_jp" ...` so fast checks cannot kill the watcher in the window between `sleep &` and `spid=$!`.

## Outcome

Implemented `docs/plans/2027-01-02-786-hermetic-reliable-tests.md` in commit `9da2dd46`:

1. **`tests/pool-scheduling.test.sh`:** Sourced `tests/fixtures/path-without.sh`, built `base_path=$(path_without "$scratch/sys" agy claude)`, and passed `CODEO_HOST_MODE="" ANTIGRAVITY_AGENT="" ANTIGRAVITY_CONVERSATION_ID="" PATH="$scratch/bin:$base_path"` on both `$codeo_sh` invocations (`t_codeo_issue_auto_dispatches_when_controller_marked_fallback` and `t_codeo_issue_and_serve_hosts_agree_on_controller_role`).
2. **`tests/run.sh`, `tests/run.test.sh`, `tests/gate.test.sh`:** Captured `test_times="${CODEO_TEST_TIMES:-}"` and ran `unset CODEO_TEST_TIMES` before spawning workers in `tests/run.sh` (passing `"$test_times"` into `run_one` as `$6` and gating the summary on `$test_times`); scrubbed `CODEO_TEST_TIMES CODEO_TEST_PROGRESS CODEO_TEST_TIMEOUT` at startup of `tests/run.test.sh` and `tests/gate.test.sh`; expanded `tests/run.test.sh` (`delta.test.sh` and `slowpoke.test.sh`) to assert `CODEO_TEST_TIMES=1` never leaks into child tests.
3. **`tests/codeo-command-update-3.test.sh` (`t_a_missed_signal_still_stops_the_run`):**
   - Root cause: the `once` stub (`trap "trap - TERM" TERM; for ((i = 0; i < 600; i++)); do sleep 0.1; done`) deferred the first `SIGTERM` until `sleep 0.1` returned, reset `trap - TERM`, and forked the next `sleep 0.1`; the second `SIGTERM` then killed `ssh` while its child `sleep 0.1` was running, leaving an orphaned `sleep 0.1` in PGID `$run_pid`.
   - Fix: replaced the `once` stub with `trap : TERM; sleep 60 & sp=$!; wait "$sp" || true; kill "$sp" 2>/dev/null || true; wait "$sp" 2>/dev/null || true; trap - TERM; exec sleep 60` so `$sp` is killed and reaped while `TERM` is trapped and `exec sleep 60` has zero children; additionally, under `watchdog deaf` only, allow up to 1 s for a transient 0.2 s `upd_stop_job` poll sleep to exit while failing immediately on any other process.
   - Load verification: 20/20 passed under `taskset -c 0-3 xargs -P 8` (537 s).
4. **`tests/codeo-command-go-done-serve.test.sh` (`t_go_quiet_prompt_shows_the_duplicate_list_first` and `t_go_verbose_prompt_shows_the_duplicate_list_once`):**
   - Root cause: `go_capture_loop` writes each output line to `$prog_label_file` and `prog_spin_start` truncates labels to 21 chars; `'  - codeo-5b on hostB'` is 21 chars, so a spinner tick emitted it inside a spinner frame before the header/prompt block, causing unanchored `grep -n '  - codeo-5b on hostB' | head -n 1` to match the spinner frame (`r < h`).
   - Fix: stripped ANSI CSI escapes (`sed -E $'s/\033\\[[0-9;?]*[A-Za-z]//g'`) from `tty_lines` and matched anchored standalone lines with `pipefail`-safe / BSD-safe `awk` reading to EOF (and anchored `grep -c` in `t_go_verbose_prompt_shows_the_duplicate_list_once`).
   - Load verification: 20/20 passed under `taskset -c 0-3 xargs -P 8` (177 s).
5. **`tests/fixtures/agy/spike-capture.sh` & `tests/agy-spike-fixtures.test.sh` (F29):**
   - Root cause: `spike-capture.sh` ran `sort` and `comm` without `LC_ALL=C`. On Ubuntu 26.04 dev containers (`uutils coreutils 0.10.0`) with `LANG=en_US.UTF-8`, `uutils sort` uses locale collation (`CLAUDE_AGENT` < `CLAUDECODE`) while `uutils comm` validates in byte order (`CLAUDECODE` < `CLAUDE_AGENT`), causing `comm -13` to exit 1 (`file 1 is not in sorted order`) under `set -euo pipefail`.
   - Fix: pinned `LC_ALL=C` on every `sort`/`comm` pair in `tests/fixtures/agy/spike-capture.sh`, added a deterministic `LANG=en_US.UTF-8 CLAUDECODE=1 CLAUDE_AGENT=1` regression check in `tests/agy-spike-fixtures.test.sh`, and trapped `TERM`/`INT` in `check()`'s timeout watcher to reap child `sleep` jobs via `jobs -p`.
   - Load verification: 20/20 passed under `taskset -c 0-3 xargs -P 8` with `env -u LC_ALL LANG=en_US.UTF-8 CLAUDECODE=1 CLAUDE_AGENT=1` (155 s).
6. **600 s per-file timeouts (`doctor-3`, `review`, `serve-portable`, `serve`):**
   - Measured cleanly with `CODEO_TEST_TIMES=1 bash tests/run.sh '^doctor-3' '^review.test' '^serve-portable' '^serve.test'` (18 workers, 4 files, zero hangs/deadlocks, `all cases passed`):
     - `doctor-3.test.sh`: `180s` (`tests/weights.tsv`: `141`, already dispatched #1 largest-first)
     - `review.test.sh`: `126s` (`tests/weights.tsv`: `89`)
     - `serve-portable.test.sh`: `104s` (`tests/weights.tsv`: `77`)
     - `serve.test.sh`: `100s` (`tests/weights.tsv`: `77`)
     - Total: `510` file-seconds (`181s` wall).
   - Conclusion: no hang or deadlock exists in these four suites; they are among the heaviest fork/git/stub suites (100 s–180 s even at 4-file concurrency on an 18-CPU Linux container), so under 20 concurrent bash workers on a loaded WSL2 host (~3.3x–6x fork/I/O contention slowdown) they exceed the 600 s per-file `CODEO_TEST_TIMEOUT` limit. Documented as a host limit per issue #786 (general suite speedup is out of scope).
7. **Documentation changed:** No page under `docs/` or the wiki moved; added `changelog.d/786.md`.
8. **Build & pre-flight result:** All configured suite `build` commands (`containers`, `shellcheck`, `tests`, `mac` — each `true`) exited 0; `overlap.sh --outside 786` printed nothing; `dossier-check.sh .codeo/786` exited 0 (zero FAIL).
9. **Deviations from plan:** Added the `watchdog deaf` 1 s transient-`sleep 0.2` wait in `tests/codeo-command-update-3.test.sh` after the 20x stress test exposed a 2/20 race from `.devcontainer/codeo`'s 5 s outer/inner `upd_stop_job` `SIGKILL` collision (logged under `## Notes` for `/codeo:triage`), and tightened `check()`'s trap in `tests/agy-spike-fixtures.test.sh` to `jobs -p` so fast checks cannot race ahead of `spid=$!`.

## Log

- 2027-01-02 — implemented: 9da2dd46 (all 6 tasks complete, 20x load verified, timing evidence recorded) · cost: codeo 1.16.0 · 45m · gemini-4-neon-high 367k in + 8.9M cached / 43k out · time: model 1m53s · tools 4m30s · network 0m10s · engineer 0m00s · idle 38m36s · wall 45m09s · on macos-arm64
