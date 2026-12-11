# Issue #338 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/338 |
| Branch | `fix/338-tests-home-launch-test-sh` |
| Owner | kbajpai |
| Updated | 2026-12-11 |

## Where this stands

Round 1. Exploration is done and the cause is confirmed; the plan is not drafted, because three choices change what it contains (Q1-Q3). Engine cue `agy & claude`: Claude drafts, agy reviews the draft at step 9 once the questions are answered.

**Cause (confirmed by sampling `ps` for 100 s while `bash tests/run.sh` ran).** `no_stragglers` (`tests/home-launch.test.sh:518`) runs `ps -eo args= | grep -cE '^sleep (59|1)$'`: it counts every `sleep 59` and `sleep 1` in the container's whole process table, not the ones the case started. `tests/run.sh` runs the test files in parallel (`xargs -P`, one worker per CPU, 8 here, 110 files), so during `t_a_hung_docker_host_is_abandoned_and_the_next_host_starts` (and the three cases at lines 534, 547, 558, and `t_bounded_never_runs_the_callers_exit_trap` at 628) another file's `sleep 1` is alive. Sampled owners of a live `sleep 1`: `tests/devcontainer.test.sh:1563,1574` (`( sleep 1; … ) &`), `tests/home-launch.test.sh:627` itself, and the 1 s watchdogs of `home-launch.sh`. Alone, nothing else is running, so it passes. The `sleep infinity` processes of other containers do not match `^sleep (59|1)$`; the issue's guess was wrong. `tests/codeo-pool.test.sh:640` carries the same check, and its hung-host stub and watchdog make the same `sleep 59` / `sleep 1`, so the two files can count each other's.

**Proposed shape (Claude's, pending Q1-Q3).** The test counts only the sleeps its own run started: a `sleep` stub first on the script-under-test's `PATH` logs its pid and `exec`s the real `sleep` (same pid), and `no_stragglers` counts the logged pids that are still a live `sleep`. A deterministic regression case starts a decoy `sleep 1` and `sleep 59` outside the run and asserts the check ignores them and still catches a real leftover.

## Questions

### Q1 — How does the check tell its own sleeps from anyone else's?

**Why it matters:** decides whether the fix is one fixture shared by the tests that need it or a Linux-only change, and which files the plan edits.
**Options:**
- **(a) A `sleep` stub on the tested script's `PATH` that logs its pid, then `exec`s the real `sleep` (recommended).** Portable (macOS has no `/proc`; the project runs on Macs), exact (the same pid is the sleep), and the stub dir is already first on `PATH` in `hp_timed`. Cost: `t_bounded_never_runs_the_callers_exit_trap` runs `bash "$d/run.sh"` on the ambient `PATH`, so it gets a stub dir too.
- **(b) Tag the environment and read `/proc/<pid>/environ`.** Smaller edit, Linux only; macOS would need `ps eww`.
- **(c) A unique `sleep` duration.** Not possible for the watchdog: `pool_timeout` accepts integers only and the stub-side value would still collide with other files' integers.

**Answer:**
Go with your picks (the engineer, in the conversation, 2026-12-11, on Q1, Q2 and Q3): (a), the `sleep` stub that logs its pid and execs the real `sleep`.

### Q2 — Does `tests/codeo-pool.test.sh:640` (the same check, the same flaw) go in this plan?

**Why it matters:** the issue's *Out of Scope* says "Other tests", but its one acceptance criterion is `bash tests/run.sh` exiting 0. With only `home-launch.test.sh` fixed, `codeo-pool`'s `t_holder_gives_up_on_a_hung_host_with_exit_5` counts `home-launch`'s hung-host `sleep 59` (sampled: 41 live `sleep 59` owned by `home-launch.test.sh`) and can fail the suite the same way. Either answer changes the plan's file list and its footprint.
**Options:**
- **Fix both with one shared fixture, `tests/fixtures/` (recommended).** The two checks are the same defect, and the criterion is the whole suite.
- **`home-launch.test.sh` only; file `codeo-pool` as its own issue with `/codeo:issue`.** Keeps to the issue's literal scope; the suite can stay red until that issue lands.

**Answer:**
Go with your picks (the engineer, in the conversation, 2026-12-11, on Q1, Q2 and Q3): fix both files with one shared fixture in `tests/fixtures/`.

### Q3 — `home-guard.test.sh` "failed once" in #294. What does this plan do about it?

**Why it matters:** the criterion is a green full suite, but the failure is unreproduced and unrelated to `sleep` counting (`home-guard.test.sh` has no process counting; its only timing check is the 30 KB command bound, already loosened to 15 s by #220). A plan cannot fix a failure nobody has seen, but it can decide whether to look for it.
**Options:**
- **Out of scope; the plan's last task is a verification, not a fix (recommended).** It runs the CONTRIBUTING load recipe (`taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh <pattern>`, 20 times per touched file, plus a full-suite run) and, if `home-guard` fails in it, the failing output goes in `implement.md` and a new issue is filed with `/codeo:issue`.
- **Add a task that runs `home-guard.test.sh` 20 times under load first, and fixes what it finds.** Larger, and the plan would be drafted around a guess.
- **Drop the criterion's reading to "`home-launch.test.sh` passes in the full suite".** Needs the issue's wording changed by you.

**Answer:**
Go with your picks (the engineer, in the conversation, 2026-12-11, on Q1, Q2 and Q3): out of scope as a fix; the plan's last task is the load verification, and files an issue when `home-guard` fails.

## Notes

- 2026-12-11 — the shape of the output: a plan under `docs/plans/2026-12-11-home-launch-stragglers-338.md` (a scoped, executable change; no standing decision or subsystem reference, so no `docs/<slug>.md`). `engineering:system-design` and `engineering:architecture` do not apply: no component, data flow or technology choice is made; Q1's options are the Options Considered section of the plan.
- Documentation: `CONTRIBUTING.md`'s Tests section says how tests build their `PATH`; the plan adds one sentence there if Q1 (a) is chosen (a test that counts processes counts the ones it started, through a `sleep` stub), and a `changelog.d/338.md` fragment (the directory is empty at v1.1.1; the task creates it).
- Overlap check at this point: `inflight.sh --except 338` shows #344 and #336, both at `init` with no footprint and `changed: none`, so there is nothing to compare yet. Step 10 runs `overlap.sh 338` against their pushed branches once the footprint is written; the footprint then names `tests/home-launch.test.sh`, `tests/fixtures/*`, `CONTRIBUTING.md`, `changelog.d/338.md` and, with Q2, `tests/codeo-pool.test.sh`. None of these is under a `skill` resource glob (`skills/**`, `tests/*-skill.test.sh`), so `exclusive:` is `none`.
- No shared environment, no wiki module and no invariants document are configured, so no task carries a lease marker and none runs on the engineer's host.
- New evidence on Q3, 2026-12-11: full-suite run 1 of the three (440 s) failed with `=== FAIL: home-guard.test.sh` and an *empty* log — no `FAIL` line, no `assert` output, so the file exited non-zero without an assertion failing (a command dying under `set -euo pipefail`). `home-launch.test.sh` did not fail in that run. Three runs of `home-guard.test.sh` alone (during run 2) passed. The pick on Q3 stands; the plan's Task 5 captures the failure with `bash -x` under load and files it, and says plainly that criterion 1 may stay unmet until that issue lands.
- 2026-12-11 — agy not run: unusable output (exit 14, twice; the engineer chose retry once, then go on without agy). 16,160 bytes (the draft and the acceptance criterion; no repository tree) were sent each time; no findings came back.
- Reproduction, final: of three unmodified full-suite runs (431-461 s) only run 1 failed (`home-guard.test.sh`, empty log); runs 2 and 3 exited 0, so `home-launch.test.sh`'s failure did *not* recur in them. The cause rests on the `ps` sampling (other files' live `sleep 1`/`sleep 59` match the pattern) and on #294's two sightings; the plan's Task 2 and 3 decoy cases make the flaw deterministic, which the full runs could not.
- Reproduction (superseded by the line above): three full-suite runs were started in the background at 19:26 (output in the session scratchpad); the cause above rests on the `ps` sampling, which already shows the cross-file owners, not on those runs finishing.

### Footprint

```
files:      tests/fixtures/sleep-ledger.sh, tests/sleep-ledger.test.sh, tests/home-launch.test.sh, tests/codeo-pool.test.sh, CONTRIBUTING.md, changelog.d/338.md, docs/plans/2026-12-11-home-launch-stragglers-338.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-11 — Q1-Q3 raised · cost: codeo 1.1.1 · 7m · fable-5-2 82k in + 979k cached / 9k out · sonnet-5-5 84k in + 320k cached / 4k out · time: model 2m19s · tools 1m52s · network 0m00s · engineer 3m03s · idle 0m00s · wall 7m14s · on linux-x86_64
