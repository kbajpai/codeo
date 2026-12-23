# Issue #571 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/571 |
| Branch | `fix/571-timing-sensitive-codeo-go-tests` |
| Updated | 2026-12-23 |

## Where this stands

Round 1 stopped at step 2: #571 now goes after #572 (Q1), whose branch conflicts with this one. Nothing was built, run or reviewed in this pass. Once #572's PR #574 is merged, `/codeo:implement` resolves the conflict and repeats the load proof, then `/codeo:qc` runs a full pass.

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

## Log

- 2026-12-23 — round 1: stopped at step 2, back to implement after #572 · cost: codeo 1.7.0 · 2m · opus-5-6 151k in + 993k cached / 7k out · time: model 0m52s · tools 0m22s · network 0m03s · engineer 0m57s · idle 0m00s · wall 2m14s · on linux-x86_64
