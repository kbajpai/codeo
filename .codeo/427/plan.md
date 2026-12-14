# Issue #427 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/427 |
| Branch | `fix/427-fix-red-macos-ci-job` |
| Updated | 2026-12-14 |

## Where this stands

Explored; the cause of each failure is read from the four `macos` job logs on `main` (see `## Notes`). Nothing is drafted. Blocked on Q1-Q3; the plan is drafted once they are answered.

## Questions

### Q1 — How should the job get back under its timeout?

**Why it matters:** it decides whether the plan touches `tests/run.sh` (and `tests/run.test.sh`), only `tests/mac-check.sh`, or only the `timeout-minutes` line in `ci.yml`. Measured on `main`: the two runs that finished took 17m38s and 19m26s, the two cancelled ones were about twice as slow per suite (`gnu-free` alone 4m23s, 4m58s, 8m17s, 9m57s across the four runs), so the runner's speed varies by 2x and 30 minutes has no margin. Two things waste time today: the patterns `inflight`, `intake`, `qc-verdict`, `dossier-check` and `release` each also match the `gnu-free-<suite>.test.sh` file the `gnu-free` pattern already ran, so five files run twice; and each pattern is its own `tests/run.sh` call, so most files run alone on a three-core runner.
**Options:**
- (a) `mac-check.sh` names each test file once and passes them to one `tests/run.sh` call, which learns to take several patterns and runs them in parallel as it already does for a shard; the timeout stays 30 (recommended: removes the double runs and uses the three cores; I expect well under 10 minutes on a fast runner, to be measured on the pull request).
- (b) only remove the double runs in `mac-check.sh`, one `run.sh` call per file as now; `run.sh` untouched; saves roughly a quarter.
- (c) leave the script alone and raise `timeout-minutes` (to 60).
- (a) or (b) plus a higher timeout.

With (a) the per-pattern `mac-check: <pattern> ok` lines become one result plus `run.sh`'s own `=== FAIL: <file>` blocks. I would call "comfortably below" a slowest observed run at or under half the timeout; say so if you want another bar.

**Answer:**

### Q2 — Does #434 (`review.test.sh` in the macOS list, `review.sh`'s `$HOME` escape made BSD-safe) go into this plan or wait for it?

**Why it matters:** going with it adds `scripts/review.sh` and `tests/review.test.sh` to this plan and a product-code change to a fix that is otherwise tests and CI only; waiting keeps this pull request to the red job and leaves #434 to add its one list entry afterwards.
**Options:** wait, #434 follows this fix (recommended) · go with it here.

**Answer:**

### Q3 — How is the macOS result proved before the merge: your Mac, the pull request's `macos` job, or both?

**Why it matters:** nothing in this container can run macOS, and both failing files stopped at their first BSD failure, so what lies after `tests/serve.test.sh:1455` and `tests/cmd-mode.test.sh:655` on macOS is not yet known; the plan needs a loop that runs, reads the next failure and fixes it. With your Mac, the plan gets a task marked `Runs on: the engineer's host` (`bash tests/mac-check.sh`, as in #365) before the push; with the job only, the implementer pushes and reads the `macos` job through `gh`, one round per push at 10-20 minutes each. It also settles where criteria 1 and 3 are recorded: they speak of `main`, which only exists after the merge, so I propose the pull request's `macos` run (result and wall time) is the evidence `/codeo:qc` grades, the wall time is written into `CONTRIBUTING.md`'s macOS section, and `/codeo:close` notes the first `main` run after the merge.
**Options:** the pull request's job only (recommended: it is the runner the criteria name, and needs nobody at a Mac) · your Mac first, then the job · your Mac only.

**Answer:**

## Notes

- Evidence, from the `macos` job logs of CI runs 49220957513 (`35e07b3`, failed 17m38s), 49275722033 (`99749b5`, cancelled at 30m), 49308782576 (`80595bb`, failed 19m26s), 49323078286 (`421fced`, cancelled at 30m, still in `release`):
  - `serve-portable`: case `t_the_service_tests_pass_without_hostname_and_pgrep` runs `tests/serve.test.sh`, which is not in the list itself; its line 1455 is `sed -i "s#…#" file`, which BSD `sed` reads as a backup suffix followed by the file name as the script (`invalid command code f`). `set -e` ends the file there.
  - `cmd-mode`, at `35e07b3` and `99749b5`: eight cases fail because the export directory in the logged docker calls is `/var/folders/…/T/tmp.<x>`, not under the `TMPDIR="$cm_dir/tmp"` the test hands the script, so `cm_calls` does not rewrite it to `TMPDIR` and the exact-sequence comparison differs. The log shows macOS `mktemp -d` not using the `TMPDIR` it was given; the mechanism (it prefers the Darwin per-user temp directory) is my reading, not shown. The hash label in those calls equals the expected `def_sha`, so `sha256sum` worked: #366's `qc.md` N1 prediction is not the cause on this runner.
  - `cmd-mode`, from `80595bb` on: #379 added `sed -i` at `tests/cmd-mode.test.sh:655` in the first case of the list, so the file now dies there before the eight cases run. Both causes need a fix.
- Decided without a question: `sha256sum` in `tests/cmd-mode.test.sh` (lines 143, 188, 202) gets the `shasum -a 256` fallback anyway, because criterion 4 names it; the `mktemp` difference is fixed in the test, not in `.devcontainer/codeo-container.sh`, since the script's own use of the system temp directory is not a defect.
- The engineer has run `bash tests/mac-check.sh` on a Mac before (#365).

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-14 — Q1-Q3 raised · cost: codeo 1.1.1 · 3m · fable-5-2 129k in + 1.4M cached / 16k out · time: model 2m44s · tools 0m27s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m11s · on linux-x86_64
