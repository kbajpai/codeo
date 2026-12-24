# Issue #571 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/571 |
| Branch | `fix/571-timing-sensitive-codeo-go-tests` |
| Updated | 2026-12-23 |

## Where this stands

Round 2 ran the full pass on `01af3ad` and is clear: build ok, 20 of 20 loaded runs, full suite exit 0, both criteria met, no blocking finding. Next is `/codeo:close`.

## Questions

### Q1 — Overlap with #572

**Why it matters:** `overlap.sh` printed `#572` and `changelog.d/571.md`; the fragments are separate files. The larger overlap is `tests/codeo-command-go-done-serve.test.sh`: #572 (`feat/572-mac-check-runs-no-codeo`, kbajpai, at close, cleared by its QC, PR #574 open) edits the same `script` lines, and a trial `git merge-tree` of the two branches conflicts there. Whichever lands second resolves it and goes through QC again.
**Options:** proceed and coordinate · sequence after #572 (recommended) · re-scope.

**Answer:**
Sequence after #572.
(Answered in the conversation, 2026-12-23; recorded here. It replaces `plan.md` Q3's "proceed and coordinate".)

### Q2 — Overlap with #568

**Why it matters:** `overlap.sh` printed `#568` and `docs/plans/2026-12-23-event-driven-go-tests-571.md`. #568 (`feat/568-wire-single-engine-host-modes`, kbajpai, at plan) lists all of `docs/**`; only #571 writes that file, and a trial merge of the two branches is clean.
**Options:** proceed and coordinate (recommended) · sequence after #568 · re-scope.

**Answer:**
Proceed and coordinate.
(Answered in the conversation, 2026-12-23; recorded here.)

## Notes

- `plan.md`'s footprint still reads `beside #572`; after Q1 it is `after #572`. That file is `/codeo:plan`'s, so it is left as it is.

## Outcome

### Round 1 — 2026-12-23

Graded base: e51765d7847d23296fa8f4710a00510e33da8195
Behind: merged 1 commit(s) from origin/main before grading

**Stopped at step 2.** No build, suite or code review ran in this pass.

**Commands run:**
- `sync-main.sh --abort-on-conflict`: `sync-main: merged origin/main (1 commit(s))`, exit 0. No `also changed` lines.
- `overlap.sh 571`: `568 docs/plans/2026-12-23-event-driven-go-tests-571.md`, `572 changelog.d/571.md`, exit 0 (Q1, Q2).
- `overlap.sh --outside 571`: nothing printed, exit 0.
- `scope.sh origin/main HEAD`: `suite.shell=true`, exit 0.
- `git merge-tree --write-tree --name-only HEAD origin/feat/572-mac-check-runs-no-codeo`: `CONFLICT (content): Merge conflict in tests/codeo-command-go-done-serve.test.sh`, exit 1.
- The same against `origin/feat/568-wire-single-engine-host-modes`: exit 0.

| Criterion | Verdict | Settled by |
|---|---|---|
| Each of the five tests passes 20 consecutive runs while the machine is under load (for example a second `bash tests/run.sh`). | not yet checkable — pass stopped at step 2 | — |
| No assertion depends on an event landing inside a fixed short window. | not yet checkable — pass stopped at step 2 | — |

**Documentation check:** not reached.

**Findings:**
- F1 (blocking, `/codeo:implement`'s) — conflict with #572, which lands first (Q1). `tests/codeo-command-go-done-serve.test.sh` conflicts in three places: the `script` line of `go_pty_setup`, the wrapper of `t_go_term_stops_spinner_and_removes_label_file`, and `go_tty_run`. To resolve, after PR #574 is merged:
  - keep #572's `make_pty_run` calls and this branch's event waits and recorded-PID TERM; `sleep 3`, the 40-step poll and `pkill` must not come back;
  - `make_pty_run` in `tests/portable-helpers.sh` calls util-linux `script` with `-qec`, without `-f`. The waits read the transcript while `script` runs, so without `-f` they reach the 120 s ceiling. The flag has to be added there, in a file outside the plan's two and its footprint: record that as a deviation;
  - #572 puts this file under its macOS and `gnu-free` checks, so the lines this branch adds must pass them;
  - repeat the plan's Task 3 load proof on the merged code: the 20 of 20 on `4300d57` does not cover it.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-23

Graded base: c23905dfc8388706837f301bb1a8d936204aa206
Behind: merged 1 commit(s) from origin/main before grading

**Commands run** (on `01af3ad`):
- `sync-main.sh --abort-on-conflict`: `sync-main: merged origin/main (1 commit(s))`, exit 0. No `also changed` lines.
- `overlap.sh 571`: nothing printed, exit 0.
- `overlap.sh --outside 571`: `tests/portable-helpers.sh`, exit 0 (F2).
- `scope.sh origin/main HEAD`: `scope: suite shell needed for unclassified paths:` (the dossier files and `changelog.d/571.md`), `suite.shell=true`, exit 0.
- Build, suite `shell`: `true`, exit 0.
- Load proof: 20 runs of `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh codeo-command-go-done-serve` with `bash tests/run.sh` looping beside them: `passed 20/20`, 100-233 s each, no `skip` line in any run's log.
- Test, suite `shell`: the whole `bash tests/run.sh` alone afterwards, under the same `taskset` and `CODEO_TEST_JOBS=8`: `all cases passed`, exit 0, 1164 s, `head=01af3ad`, no `skip` line.

| Criterion | Verdict | Settled by |
|---|---|---|
| Each of the five tests passes 20 consecutive runs while the machine is under load (for example a second `bash tests/run.sh`). | met | The load proof above: all five are in `codeo-command-go-done-serve`, which passed 20 of 20 with none skipped. |
| No assertion depends on an event landing inside a fixed short window. | met | The two plain-pipe cases (`t_go_and_done_emit_plain_progress_without_ansi_on_pipe`, `t_go_creates_a_missing_home`) check output after the command exits. `t_go_tty_quiet_spinner_shows_live_activity`, `t_go_term_stops_spinner_and_removes_label_file` and `t_go_quiet_prompt_is_not_held_back` advance on `waitfor` matches in the transcript. The 120 s ceiling and the `sleep`s that only hold a process open order no event. |

**Documentation check:** the plan moves no page, and none is needed: the diff changes tests and a changelog fragment. `CONTRIBUTING.md` names `make_pty_run` and the suite, and says nothing the change makes untrue. The fragment's statement matches the diff.

**Not checked:** macOS. Nothing ran there; CI's macOS job runs this file on the pull request.

**Review** (Claude, opus): no Critical or Important findings; "Ready to merge? Yes". It ran the five tests in an isolated copy, also with added delays, and saw the three terminal cases fail when their behaviour was broken. It set aside, with reasons: no direct assertion that the spinner process stopped (none before either); a late but visible prompt now passes; `sleep 5 &` after `kill -TERM $$`; `kill -0` on a decoy that has not reached `exec` only weakens the guard; the plan's claim about `tests/agy-boundary-real.test.sh` under overlapping runs, not checked. Its five minor points are F3-F7.

**Findings:**
- F1 (blocking in round 1) — conflict with #572: fixed by `3577e23`.
- F2 (non-blocking, `/codeo:plan`'s) — `tests/portable-helpers.sh` is outside the footprint. The event waits need `-f` in `make_pty_run`, so reverting it is not an option. Its other caller, `tests/codeo-command-update.test.sh`, passes in the full suite.
- F3 (non-blocking, `/codeo:implement`'s) — `t_go_term_stops_spinner_and_removes_label_file` can signal a process that has already exited: the final `kill` of `hl.pid` on the normal path, and the `kill -TERM` of `go.pid` when the wait times out. A reused PID would be hit; the chance is very low. Seen by the reviewer in an isolated copy.
- F4 (non-blocking, `/codeo:implement`'s) — the same case's stub prints `#6 CACHED` before it writes `hl.pid`, so cleanup can find no PID file. From reading.
- F5 (non-blocking, `/codeo:implement`'s) — the decoy `cat` outlives a run interrupted during that case. The reviewer reproduced it with an equivalent script.
- F6 (non-blocking, `/codeo:plan`'s) — a terminal case whose launcher exits early waits the full 120 s before it fails; neither wait checks that the launcher is alive. It fails correctly, only slowly.
- F7 (non-blocking, `/codeo:plan`'s) — the plan document no longer matches the change: it says only two files change (line 30), shows a `tr | grep` pipeline (line 73) and names a direct `script -qefc` edit (line 85).

No finding blocks the change.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-23 — round 1: stopped at step 2, back to implement after #572 · cost: codeo 1.7.0 · 2m · opus-5-6 151k in + 993k cached / 7k out · time: model 0m52s · tools 0m22s · network 0m03s · engineer 0m57s · idle 0m00s · wall 2m14s · on linux-x86_64
- 2026-12-23 — round 2: clear, forward to close; load proof 20/20, full suite exit 0 · cost: codeo 1.7.0 · 75m · opus-5-6 335k in + 1.6M cached / 25k out · sonnet-5-6 59k in + 1.5M cached / 6k out · time: model 12m49s · tools 0m06s · network 0m01s · engineer 62m06s · idle 0m00s · wall 75m02s · on linux-x86_64
