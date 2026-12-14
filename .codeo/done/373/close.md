# Issue #373 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/373 |
| Branch | `feat/373-review-sh-surface-cause-exit` |
| Updated | 2026-12-14 |

## Where this stands

Pull request #426 is open and its CI failed. The dossier is back under `.codeo/373/` for a send-back to `/codeo:implement` (round 2 below). Next: `/codeo:implement`, then `/codeo:qc`, then `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-14 — before opening, `base-moved.sh 373` printed `docs/troubleshooting.md`: #381 (#425) merged to `main` after QC graded it. `git merge-tree` was clean; this branch adds no troubleshooting entry, so the `(N entries)` count #381 raised to 44 stays right. Step 9 will run the check again; a `— base moved` send-back is the route if the engineer wants QC to grade the merged tree.

## Outcome

### Round 1 — pull request opened

2026-12-14

#426 https://github.com/kbajpai/codeo/pull/426

Went out on `qc.md` round 1: **clear — forward to `/codeo:close`.** (quoted from that round). No override.

### Round 2 — review feedback

2026-12-14

Engineer: "PR Failed - https://github.com/kbajpai/codeo/pull/426". CI run https://github.com/kbajpai/codeo/actions/runs/49276289586 on the merge of this branch into `99749b5` (the `tests` roll-up, `shard 4/6` and `macos` failed; `shellcheck`, `containers`, shards 1-3, 5, 6 and `qc-verdict` passed).

1. **Ours, blocking — `shard 4/6`.** https://github.com/kbajpai/codeo/actions/runs/49276289586/job/151607426502

   ```
   === FAIL: review.test.sh
   FAIL: run_unusable_output_bounds_the_log — one-log: want [1] got [0]
   tests/review.test.sh: line 1968: : No such file or directory
   ```

   Cause found while reproducing (not a patch): `scripts/review.sh` `log_stream` writes the stream with `printf '%s' "$red" | head -c 65536` and accepts `${PIPESTATUS[0]}` of 0 or 141 only. When the process runs with SIGPIPE ignored (a GitHub Actions step started by the runner does), `printf` gets EPIPE after `head` exits and returns 1, not 141, so `log_stream` returns non-zero, `write_unusable_log` removes the log and the line says `log: not kept (…)`. Reproduced here as `printf` status `1` under `trap '' PIPE` against `141` by default (a 400000-byte stream, `head -c 65536`); whether it bites depends on a race between the writer and `head`, which is why the test passed locally and in QC's full run and failed on the runner. The exit code stays 14, but the log the criteria require is lost for any stream longer than the bound. QC's round 1 did not catch it; its full suite ran with default SIGPIPE. A test that ignores SIGPIPE for the run (`trap '' PIPE` in a subshell around `run_split`, with a stream well over the bound) would pin it.
2. **Not ours — `macos`.** https://github.com/kbajpai/codeo/actions/runs/49276289586/job/151607425652 fails `serve-portable.test.sh` (`t_the_service_tests_pass_without_hostname_and_pgrep: … sed: 1: "/var/folders/…": invalid command code f`) and `cmd-mode.test.sh` (`home_creates_builds_clones_and_starts` and 7 more: `calls were: info`). The same two files fail the same way on `main` at `35e07b3` (https://github.com/kbajpai/codeo/actions/runs/49220957513), and this branch changes neither file. Not part of this send-back; whoever owns #366's macOS job should see it.
3. **Not a finding — `tests`** is the roll-up of the shards and fails only because of 1 and 2.

Base moved under graded files:
docs/troubleshooting.md

(#381, #425, merged after QC graded this branch. `git merge-tree` is clean and this branch adds no troubleshooting entry, so the `(44 entries)` count #381 set stays right; `/codeo:implement` merges `origin/main` at its step 2a and re-checks the file.)

qc round at review: 1

### Round 3 — pull request updated

2026-12-14

(send-back from close.md round 2)

PR #426 https://github.com/kbajpai/codeo/pull/426 updated. Cleared by `qc.md` round 2: `**Verdict: clear — forward to `/codeo:close`.**` (round 2 is newer than `qc round at review: 1`). Graded base `80595bbcbd5116682f97887c9a71d3a03d960b38`; `base-moved.sh` exit 0, nothing moved under a graded file. The branch merges cleanly with `origin/main` (`git merge-tree` exit 0). `overlap.sh` printed nothing.

Fixes carried: `c2cfafa` (the exit-14 log no longer depends on SIGPIPE; shard 4/6 failure) and the merges of #425 and #424.

Not ours: the `macos` job fails on `main` too (`serve-portable`, `cmd-mode`); it is not a required check and is tracked as #427. QC finding F8 (`tests/mac-check.sh` does not run `tests/review.test.sh`) is not covered by #427 and is left for `/codeo:triage`.

## Log

- 2026-12-14 — archived the dossier and opened #426; board: In review on #373 · cost: codeo 1.1.1 · 1m · sonnet-5-5 231k in + 1.2M cached / 6k out · time: model 1m04s · tools 0m15s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m19s · on linux-x86_64
- 2026-12-14 — send-back: PR #426 CI failed (shard 4/6, ours; macos, not ours); un-archived, board: In progress on #373 · cost: codeo 1.1.1 · 111m · sonnet-5-5 483k in + 4.9M cached / 18k out · time: model 2m49s · tools 0m45s · network 0m00s · engineer 107m28s · idle 0m00s · wall 111m02s · on linux-x86_64
- 2026-12-14 — return from review: QC round 2 clear; archived and updated #426; board: board.sh: #373 In progress → In review on #3 Codeo  · cost: codeo 1.1.1 · 1m · sonnet-5-5 36k in + 1.1M cached / 3k out · time: model 0m20s · tools 0m17s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m37s · on linux-x86_64
