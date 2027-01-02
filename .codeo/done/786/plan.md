# Issue #786 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/786 |
| Branch | `fix/786-fix-tests-tests-fail-because` |
| Updated | 2027-01-02 |

## Where this stands

Planned in `docs/plans/2027-01-02-786-hermetic-reliable-tests.md`, footprint checked against in-flight workflows (`#785`, `#787`, `#788`), ready for `/codeo:implement`.

## Questions

### Q1 — Overlap with `#785` on `tests/codeo-command-update-3.test.sh` (`glob:tests/codeo-command-update-3.test.sh`)

**Why it matters:** `#785` (`fix/785-fix-pool-callers-worker-s`, owner `kbajpai`, step `plan (working)`) lists `tests/codeo-command-update-3.test.sh` in its footprint (`glob:tests/codeo-command-update-3.test.sh`), which overlaps with this issue's fix to `t_a_missed_signal_still_stops_the_run` in `tests/codeo-command-update-3.test.sh`.
**Options:** proceed and coordinate · sequence after #785 · re-scope.

**Answer:**
Proceed and coordinate (engineer instructed completing #786 end-to-end with the `once` stub fix in `t_a_missed_signal_still_stops_the_run`; `#785` touches worker lookup cases in an unrelated section of the file, so the two changes merge cleanly).

## Notes

- Deterministic root causes confirmed before planning:
  1. `tests/pool-scheduling.test.sh`: `PATH="$scratch/bin:$PATH"` lets `.devcontainer/codeo`'s `engine_resolve()` pick `agy` when host `PATH` has `agy` without `claude` or when `CODEO_HOST_MODE` / `ANTIGRAVITY_*` are set.
  2. `tests/run.sh`, `tests/run.test.sh`, `tests/gate.test.sh`: `tests/run.sh` leaves `CODEO_TEST_TIMES` exported in child test environments, and direct invocations of `run.test.sh` / `gate.test.sh` inherit caller `CODEO_TEST_TIMES`, `CODEO_TEST_PROGRESS`, and `CODEO_TEST_TIMEOUT`.
  3. `tests/codeo-command-update-3.test.sh` (`t_a_missed_signal_still_stops_the_run`): the `once` stub's `for ... do sleep 0.1; done` loop can be killed by the second `SIGTERM` while a child `sleep 0.1` is active, leaving an orphan in PGID `$run_pid`.
  4. `tests/codeo-command-go-done-serve.test.sh` (`t_go_quiet_prompt_shows_the_duplicate_list_first`): `'  - codeo-5b on hostB'` is 21 chars (matching `prog_spin_start`'s 21-char label truncation), so an unanchored `grep -n` can match an earlier spinner frame before the header/prompt block.
  5. `tests/fixtures/agy/spike-capture.sh` & `tests/agy-spike-fixtures.test.sh` (F29): `uutils coreutils 0.10.0` `sort` uses `LANG=en_US.UTF-8` collation (`CLAUDE_AGENT` < `CLAUDECODE`) while `uutils comm` validates in byte order (`CLAUDECODE` < `CLAUDE_AGENT`), failing `comm -13` with exit 1 under `set -euo pipefail`. Also `check()`'s timeout watcher leaves background `sleep 90` children behind on `TERM`.
  6. 600 s per-file timeouts (`doctor-3`, `review`, `serve-portable`, `serve`): measure actual wall times with `CODEO_TEST_TIMES=1` to confirm zero hangs/deadlocks and document the 20-worker WSL2 fork/I/O contention limit.
- Checked against in-flight workflows via `inflight.sh --except 786`: `#787` and `#788` have no file overlap; `#785` overlaps on `tests/codeo-command-update-3.test.sh` (settled in Q1).
- `engineering:system-design` and `engineering:architecture` optional skills are not installed; no new service boundary or architecture choice applies.

## Outcome

Plan file: `docs/plans/2027-01-02-786-hermetic-reliable-tests.md` (scoped, executable implementation plan under `docs/plans/`).

**Decisions:**
- Isolate `tests/pool-scheduling.test.sh`'s `$codeo_sh` calls using `tests/fixtures/path-without.sh` (`path_without "$scratch/sys" agy claude`) and explicit `CODEO_HOST_MODE="" ANTIGRAVITY_AGENT="" ANTIGRAVITY_CONVERSATION_ID=""`.
- Capture and `unset CODEO_TEST_TIMES` in `tests/run.sh` before spawning workers (passing `$test_times` to `run_one`), and `unset CODEO_TEST_TIMES CODEO_TEST_PROGRESS CODEO_TEST_TIMEOUT` at startup of `tests/run.test.sh` and `tests/gate.test.sh` with leak-prevention test coverage.
- Replace the `once` stub in `tests/codeo-command-update-3.test.sh` with a backgrounded `sleep 60` reaped while `TERM` is still trapped followed by `trap - TERM; exec sleep 60` (zero child processes).
- Strip ANSI CSI escapes and anchor standalone duplicate-list lines with `pipefail`-safe / BSD-safe `awk` (reading to EOF) in `tests/codeo-command-go-done-serve.test.sh` (`t_go_quiet_prompt_shows_the_duplicate_list_first` and `t_go_verbose_prompt_shows_the_duplicate_list_once`).
- Pin `LC_ALL=C` on every `sort`/`comm` pair in `tests/fixtures/agy/spike-capture.sh`, add a deterministic locale regression check in `tests/agy-spike-fixtures.test.sh`, and trap `TERM`/`INT` in `check()`'s timeout watcher to reap its child `sleep`.
- Measure and record concrete `CODEO_TEST_TIMES=1` wall times for `doctor-3`, `review`, `serve-portable`, and `serve` in `implement.md` and `qc.md` (not widening suite speed optimizations, which are out of scope).

**Options rejected:**
- Retrying or skipping intermittent tests (explicitly prohibited by issue #786 requirements).
- Raising `CODEO_TEST_TIMEOUT` globally or re-engineering suite speed (out of scope per issue #786).
- Hardcoding system directories in `PATH` (violates `tests/system-path.test.sh`).

**Documentation changed:** No page under `docs/` or the wiki moves; `changelog.d/786.md` records the bugfix.

**Intake questions resolved:** All three intermittent root causes identified and mapped to fixes; 600 s WSL timeout candidates scoped to measurement and evidence recording.

### Footprint

```
files:      tests/pool-scheduling.test.sh, tests/run.sh, tests/run.test.sh, tests/gate.test.sh, tests/codeo-command-update-3.test.sh, tests/codeo-command-go-done-serve.test.sh, tests/agy-spike-fixtures.test.sh, tests/fixtures/agy/spike-capture.sh, changelog.d/786.md, docs/plans/2027-01-02-786-hermetic-reliable-tests.md
wiki:       none
exclusive:  none
sequenced:  beside #785 — tests/codeo-command-update-3.test.sh (Q1)
```

## Log

- 2027-01-02 — planned: docs/plans/2027-01-02-786-hermetic-reliable-tests.md (engineering plugin unavailable) · cost: codeo 1.16.0 · 2m · gemini-4-neon-high 299k in + 2M cached / 17k out · time: model 0m23s · tools 2m00s · network 0m04s · engineer 0m00s · idle 0m00s · wall 2m27s · on macos-arm64
