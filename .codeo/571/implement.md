# Issue #571 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/571 |
| Branch | `fix/571-timing-sensitive-codeo-go-tests` |
| Updated | 2026-12-23 |

## Where this stands

Round 1 (tasks 1-3) is built. `/codeo:qc` round 1 sent it back to resolve a conflict with #572, which lands first. Waiting for PR #574 to be merged; no code has changed since round 1.

## Questions

None.

## Notes

- Minor, left as is (final review): the decoy `cat` in `t_go_term_stops_spinner_and_removes_label_file` can outlive a run interrupted during that case; it sits idle on a FIFO.
- Minor, left as is (final review): the same case does not notice a wrong `hl.pid` path; the stub it would leave is `sleep 120` and ends by itself.
- `origin/main` gained `e51765d` (#570) that this branch does not contain yet. It changes none of this branch's files.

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

## Log

- 2026-12-23 — implemented: tasks 1-3, build ok, load proof 20/20 · cost: codeo 1.7.0 · 288m · sonnet-5-6 824k in + 10.2M cached / 64k out ·  · time: model 219m34s · tools 0m17s · network 0m04s · engineer 68m21s · idle 0m00s · wall 288m16s · on linux-x86_64
- 2026-12-23 — stopped: PR #574 (#572) not merged yet, nothing to resolve · cost: codeo 1.7.0 · 0m · sonnet-5-6 168k in + 212k cached / 1k out · time: model 0m09s · tools 0m00s · network 0m06s · engineer 0m00s · idle 0m00s · wall 0m15s · on linux-x86_64
