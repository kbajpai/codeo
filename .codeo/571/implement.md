# Issue #571 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/571 |
| Branch | `fix/571-timing-sensitive-codeo-go-tests` |
| Updated | 2026-12-23 |

## Where this stands

Round 2, after a send-back from `/codeo:qc`, is done: the conflict with #572 is resolved (merge `3577e23`) and the load proof passed again on it. Next is `/codeo:qc`.

- Merge `3577e23`: `sync-main.sh` conflicted only in `tests/codeo-command-go-done-serve.test.sh`. Resolved by keeping #572's `make_pty_run` with this branch's event waits and recorded-PID TERM.
- Outside the plan and the footprint: `make_pty_run` in `tests/portable-helpers.sh` now passes `-f` to util-linux `script`, so a test can wait on the transcript.
- Build (suite `shell`, `true`): exit 0. No shared environment.
- Proof on `3577e23`: the test file passed 20 of 20 runs (`taskset -c 0-3 env CODEO_TEST_JOBS=8`, 119-242 s each) with `bash tests/run.sh` looping beside it; then one full suite run alone exited 0 (896 s).

## Questions

### Q1 — Overlap with #568

**Why it matters:** `overlap.sh` printed `#568` and `tests/portable-helpers.sh`, the file this round changes by one flag. #568 (`feat/568-wire-single-engine-host-modes`, kbajpai, at qc (working), its round 1 sent back to implement) lists all of `tests/**` in its footprint; its branch does not change `tests/portable-helpers.sh` today.
**Options:** proceed and coordinate (recommended) · sequence after #568 · re-scope (drop the `-f`, which leaves the terminal tests unable to wait on the transcript with util-linux).

**Answer:**
Proceed and coordinate.
(Answered in the conversation, 2026-12-23; recorded here.)

## Notes

- Minor, left as is (final review): the decoy `cat` in `t_go_term_stops_spinner_and_removes_label_file` can outlive a run interrupted during that case; it sits idle on a FIFO.
- Minor, left as is (final review): the same case does not notice a wrong `hl.pid` path; the stub it would leave is `sleep 120` and ends by itself.
- `origin/main` gained `c23905d` (#577) during the round 2 proof. It changes none of this branch's files and a trial merge is clean; `/codeo:qc`'s sync takes it.
- macOS was not run here; CI's macOS job on the pull request covers it.

## Outcome

**Built** (plan `docs/plans/2026-12-23-event-driven-go-tests-571.md`):
- `0a8f306` — a `waitfor <file> <pattern>` helper with a 120 s ceiling and its own case; the spinner cases wait for frames instead of sleeping; every `script` call has `-f`.
- `e9396a7` — the typed answer waits for the `[y/N]` prompt; the TERM case signals the recorded PID of its own `codeo go`, with a decoy process that must survive, in place of `pkill -f`.
- `4300d57` — `changelog.d/571.md`.

**Documentation pages:** none; the change is to tests only.

**Build:** suite `shell`, build command `true`, exit 0. No shared environment, so no deployment.

**Proof under load** (on `4300d57`): the test file passed 20 of 20 runs (`taskset -c 0-3 env CODEO_TEST_JOBS=8`, 134-398 s each) with `bash tests/run.sh` looping beside it; then one full suite run alone exited 0 (2508 s).

**Final review:** ready to merge; no Critical or Important findings.

**Deviations from the plan:**
- `waitfor` runs `grep -qE` over `<(tr '\r' '\n' …)` instead of the plan's `tr | grep -qE`: `tests/pipefail-safe.test.sh` refuses that pipeline.
- The frame-extracting pipelines in the spinner cases got `|| true`, so a missing frame reaches the case's `FAIL` line instead of ending the file.

### Round 2

2026-12-23
(send-back from qc.md round 1)

**F1, the conflict with #572:** `origin/main` with #572 (PR #574) is merged in `3577e23`. `tests/codeo-command-go-done-serve.test.sh` was the only file in conflict, in three places. Each keeps #572's `make_pty_run` in place of a direct `script` call, with this branch's event waits and recorded-PID TERM; no fixed sleep, poll or `pkill` came back.

**Documentation pages:** none.

**Build:** suite `shell`, build command `true`, exit 0. No shared environment, so no deployment.

**Checks on `3577e23`:** `codeo-command-go-done-serve`, `codeo-command-update`, `gnu-free` and `pipefail-safe` each exit 0. The test file passed 20 of 20 runs (`taskset -c 0-3 env CODEO_TEST_JOBS=8`, 119-242 s each) with `bash tests/run.sh` looping beside it; then one full suite run alone exited 0 (896 s). macOS was not run here.

**Deviations from the plan:**
- `make_pty_run` in `tests/portable-helpers.sh`, a file outside the plan and the footprint, passes `-f` to util-linux `script`, so a test can wait on the transcript while the command runs. `overlap.sh --outside` prints this path. `tests/codeo-command-update.test.sh` uses the same helper and passes. Q1: proceed and coordinate with #568.

## Log

- 2026-12-23 — implemented: tasks 1-3, build ok, load proof 20/20 · cost: codeo 1.7.0 · 288m · sonnet-5-6 824k in + 10.2M cached / 64k out ·  · time: model 219m34s · tools 0m17s · network 0m04s · engineer 68m21s · idle 0m00s · wall 288m16s · on linux-x86_64
- 2026-12-23 — stopped: PR #574 (#572) not merged yet, nothing to resolve · cost: codeo 1.7.0 · 0m · sonnet-5-6 168k in + 212k cached / 1k out · time: model 0m09s · tools 0m00s · network 0m06s · engineer 0m00s · idle 0m00s · wall 0m15s · on linux-x86_64
- 2026-12-23 — Q1-Q1 raised: round 2 merge resolved (3577e23), load proof 20/20 · cost: codeo 1.7.0 · 141m · sonnet-5-6 313k in + 4.2M cached / 12k out · time: model 113m32s · tools 3m49s · network 0m14s · engineer 23m44s · idle 0m00s · wall 141m19s · on linux-x86_64
- 2026-12-23 — round 2: conflict with #572 resolved, Q1 answered, load proof 20/20 · cost: codeo 1.7.0 · 145m · sonnet-5-6 315k in + 4.5M cached / 14k out · time: model 113m43s · tools 3m49s · network 0m20s · engineer 26m43s · idle 0m00s · wall 144m35s · on linux-x86_64
- 2026-12-23 — no work: round 2 is done and qc.md has no newer round; nothing built or merged · cost: codeo 1.7.0 · 0m · sonnet-5-6 17k in + 314k cached / 2k out · time: model 0m11s · tools 0m00s · network 0m04s · engineer 0m00s · idle 0m00s · wall 0m15s · on linux-x86_64
