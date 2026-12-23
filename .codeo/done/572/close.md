# Issue #572 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/572 |
| Branch | `feat/572-mac-check-runs-no-codeo` |
| Updated | 2026-12-23 |

## Where this stands

Pull request #574 is updated with the gate fix. Next is the engineer's: queue it, then `/codeo:close`.

## Questions

None.

## Notes

## Outcome

### Round 1 — pull request opened

2026-12-23

#574 https://github.com/kbajpai/codeo/pull/574

Went out on `qc.md` round 1: **Verdict: clear — forward to `/codeo:close`.** No override.

### Round 2 — gate failure

2026-12-23

Failed gate: `mac` (https://github.com/kbajpai/codeo/pull/574#issuecomment-8003217440)

`gate mac failed: tests/mac-check.sh exited 1 on studio.lan`

PR head `925ecf67068acb8bbcbec367493f65962e724267`. Log tail:

```
94s codeo-command.test.sh
84s codeo-command-update-2.test.sh
run.sh: files 22, workers 18, total file seconds 1804
=== FAIL: codeo-command-rm.test.sh
FAIL t_rm_sandbox_interrupt_replays_stderr: exit 1, want 130
=== FAIL: codeo-command-update-2.test.sh
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 1: exit 0, want 130: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 1: stderr: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 1: stderr is not one line
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 1: installed files changed
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 2: exit 0, want 130: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 2: stderr: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 2: stderr is not one line
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 2: installed files changed
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 3: exit 0, want 130: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 3: stderr: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 3: stderr is not one line
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 3: installed files changed
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 4: exit 0, want 130: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 4: stderr: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 4: stderr is not one line
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 4: installed files changed
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 5: exit 0, want 130: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 5: stderr: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 5: stderr is not one line
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 5: installed files changed
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 6: exit 0, want 130: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 6: stderr: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 6: stderr is not one line
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 6: installed files changed
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 7: exit 0, want 130: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 7: stderr: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 7: stderr is not one line
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 7: installed files changed
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 8: exit 0, want 130: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 8: stderr: 
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 8: stderr is not one line
FAIL t_update_signal_during_swap_changes_nothing: INT after mv 8: installed files changed
failed: codeo-command-rm.test.sh codeo-command-update-2.test.sh
mac-check: suites FAILED (196s)
```

What must change: `tests/mac-check.sh` must pass when it is started with `SIGINT` ignored, as the gate
starts it (`scripts/gate.sh:674` runs `gate-mac.sh` as a background job of a non-interactive shell).
Running the two failing suites on Linux under `trap "" INT` gave the same two failing cases, with 1 and
32 `FAIL` lines.

qc round at review: 1

### Round 3 — pull request updated

2026-12-23
(send-back from close.md round 2)

#574 https://github.com/kbajpai/codeo/pull/574

Went out on `qc.md` round 2: **Verdict: clear — forward to `/codeo:close`.** No override.

## Log
- 2026-12-23 — opened pull request #574 · board: In review on #3 · cost: codeo 1.7.0 · 1m · sonnet-5-6 38k in + 1.4M cached / 4k out · time: model 0m19s · tools 0m00s · network 0m18s · engineer 0m00s · idle 0m00s · wall 0m37s · on linux-x86_64
- 2026-12-23 — sent back to implement: mac gate failed on #574 · board: In progress on #3 · cost: codeo 1.7.0 · 0m · sonnet-5-6 36k in + 477k cached / 3k out · time: model 0m16s · tools 0m00s · network 0m17s · engineer 0m00s · idle 0m00s · wall 0m33s · on linux-x86_64
- 2026-12-23 — updated pull request #574 after the gate failure · board: In review on #3 · cost: codeo 1.7.0 · 1m · sonnet-5-6 185k in + 225k cached / 3k out · time: model 0m17s · tools 0m06s · network 0m11s · engineer 0m00s · idle 0m00s · wall 0m34s · on linux-x86_64
