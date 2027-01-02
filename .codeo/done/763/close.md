# Issue #763 — close

| | |
|---|---|
| Issue | #763 |
| Branch | `fix/763-fix-install-single-engine-agy` |
| Step | close |
| Status | waiting |

## Where this stands

Pull request #778 updated after gate failure fix; waiting on merge via `codeo gate`.

## Questions

None.

## Outcome

### Round 1 — pull request opened

2027-01-02
#778 https://github.com/kbajpai/codeo/pull/778
- QC verdict: Round 2 — **Verdict: clear — forward to `/codeo:close`.**

### Round 2 — gate failure

2027-01-02
- Failed gate: `tests` (https://github.com/kbajpai/codeo/pull/778#issuecomment-8299606250)
- Log tail:
  - `spinner-stops.test.sh`: `t_install_subshell_say_run_step_no_orphan` and all 5 modes of `t_install_agy_single_engine_tty_lifecycle` reported `<pid>:sh` in `survivors` because `script -c` keeps `/bin/sh` alive as `$PPID` in the same process group.
  - `codeo-command-go-done-serve.test.sh`: `t_go_quiet_prompt_shows_the_duplicate_list_first` (unrelated pre-existing flake).
- qc round at review: 2

### Round 3 — pull request updated

2027-01-02
(send-back from close.md round 2)
- QC verdict: Round 3 — **Verdict: clear — forward to `/codeo:close`.**

## Log

- 2027-01-02 — archived dossier, opened PR #778 · board: In review on #3 · cost: codeo 1.15.0 · 24m · gemini-4-neon-high 220k in + 7.2M cached / 46k out · gemini-helium-tiered-xhigh 133k in + 1.7M cached / 45k out · time: model 4m56s · tools 3m45s · network 1m30s · engineer 0m00s · idle 14m01s · wall 24m12s · on unrecorded
- 2027-01-02 — gate failure send-back (tests: spinner-stops.test.sh sh PPID in PGID) · board: In progress on #3 · cost: codeo 1.15.0 · 35m · gemini-4-neon-high 296k in + 11.3M cached / 59k out · gemini-helium-tiered-xhigh 133k in + 1.7M cached / 45k out · time: model 5m27s · tools 5m28s · network 1m47s · engineer 0m00s · idle 21m52s · wall 34m34s · on unrecorded
- 2027-01-02 — re-archived dossier, updated PR #778 (round 3) · board: In review on #3 · cost: codeo 1.15.0 · 37m · gemini-4-neon-high 320k in + 13.8M cached / 65k out · gemini-helium-tiered-xhigh 144k in + 2.2M cached / 49k out ·  · time: model 6m56s · tools 6m02s · network 2m03s · engineer 0m00s · idle 21m52s · wall 36m53s · on unrecorded
