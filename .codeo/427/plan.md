# Issue #427 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/427 |
| Branch | `fix/427-fix-red-macos-ci-job` |
| Updated | 2026-12-14 |

## Where this stands

Explored; the cause of each failure is read from the four `macos` job logs on `main` (see `## Notes`). Nothing is drafted. Q1-Q4 are answered and the plan is drafted (`.codeo/427/plan-draft.md`, uncommitted). The plan is approved and written (`docs/plans/2026-12-14-fix-red-macos-ci-job-427.md`, unstaged). Q6 is open: `overlap.sh` still prints #405 `glob:tests/cmd-mode.test.sh` because Q5 did not quote that token; it asks to confirm Q5's answer. Then the hand-off is written.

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
**(a)** Run each test file once via a single parallel `tests/run.sh` call (multi-pattern support); keep the 30-minute timeout (target ≤ 15 min).

### Q2 — Does #434 (`review.test.sh` in the macOS list, `review.sh`'s `$HOME` escape made BSD-safe) go into this plan or wait for it?

**Why it matters:** going with it adds `scripts/review.sh` and `tests/review.test.sh` to this plan and a product-code change to a fix that is otherwise tests and CI only; waiting keeps this pull request to the red job and leaves #434 to add its one list entry afterwards.
**Options:** wait, #434 follows this fix (recommended) · go with it here.

**Answer:**
**Wait** — let #434 follow separately.

### Q3 — How is the macOS result proved before the merge: your Mac, the pull request's `macos` job, or both?

**Why it matters:** nothing in this container can run macOS, and both failing files stopped at their first BSD failure, so what lies after `tests/serve.test.sh:1455` and `tests/cmd-mode.test.sh:655` on macOS is not yet known; the plan needs a loop that runs, reads the next failure and fixes it. With your Mac, the plan gets a task marked `Runs on: the engineer's host` (`bash tests/mac-check.sh`, as in #365) before the push; with the job only, the implementer pushes and reads the `macos` job through `gh`, one round per push at 10-20 minutes each. It also settles where criteria 1 and 3 are recorded: they speak of `main`, which only exists after the merge, so I propose the pull request's `macos` run (result and wall time) is the evidence `/codeo:qc` grades, the wall time is written into `CONTRIBUTING.md`'s macOS section, and `/codeo:close` notes the first `main` run after the merge.
**Options:** the pull request's job only (recommended: it is the runner the criteria name, and needs nobody at a Mac) · your Mac first, then the job · your Mac only.

**Answer:**
**PR `macos` job only** — use the PR run for `/codeo:qc` and `CONTRIBUTING.md`, and note the first post-merge `main` run in `/codeo:close`.

### Q4 — The `macos` job does not run on a branch push: how does the implementer get its first macOS result?

**Why it matters:** your Q3 answer (the pull request's `macos` job only) assumed a push starts it. `ci.yml` runs on `pull_request` and on pushes to `main`, nothing else, and `/codeo:close` opens the pull request only after `/codeo:qc` is clear. So with no pull request there is no macOS result to read while implementing, and the loop (fix the first BSD failure, read the next one that was hiding behind it) would only start after `qc`, one full implement-qc-close round per push. It decides whether the plan carries a first task that opens the pull request, and whether `/codeo:qc` can grade criteria 1 and 3 at all.
**Options:**
- (a) a draft pull request is opened before implementing (plan task 1, run by `/codeo:implement` with your yes at that moment, `gh pr create --draft`); every push re-runs `macos`, the implementer reads it with `gh run watch` and fixes the next failure, `qc` grades the real run, and `/codeo:close` finds the pull request already open (recommended; the dossier rules already allow a pull request opened before the archive).
- (b) no early pull request: `qc` marks criteria 1 and 3 `not yet checkable`, `/codeo:close` opens the pull request, and a red `macos` comes back as review feedback, one round per push.
- (c) your Mac for the loop, as in #365 (reverses Q3): a task `Runs on: the engineer's host` running `bash tests/mac-check.sh`, then the pull request job as the final proof.

**Answer:**
(a) — write it in. Open a draft PR (gh pr create --draft) as task 1 so every push triggers the macos job and /codeo:qc grades a real run; /codeo:close will pick it up on the "first open resumed" path (I'll mark it ready for review and refresh the PR body after /codeo:close archives the dossier).

### Q5 — #405 also changes `tests/cmd-mode.test.sh`: proceed beside it, wait for it, or give up that file?

**Why it matters:** the overlap is the file `tests/cmd-mode.test.sh`. #405 (`feat/405-make-codeo-home-single-home`, assignee kbajpai, at `init`, still planning, nothing changed on its branch yet) lists it with `.devcontainer/codeo-container.sh`, `home-launch.sh` and eight other test files in its footprint, and it rewrites what that script does, so it will edit many of the expected docker-call lines in the file. My edits there are small and local: the stub setup (`mktemp` wrapper, tool linking), `cm_calls`, the `sed -i` in `open_runs_a_codeo_code_path_with_spaces_quoted`, two hash lines and one scan-marker comment. Whichever pull request merges second rebases over the other; the cost is a handful of conflict hunks, not a logic clash. `tests/cmd-mode.test.sh` is not an `exclusive` resource in the config, so no lock applies. Waiting is expensive here because #405 is large and has nine open questions of its own while `main` stays red.
**Options:** *proceed and coordinate* (recommended: record `beside #405`; say in the draft pull request that #405 touches the same file, and whichever merges second rebases) · *sequence after #405* (this plan waits until #405 has merged) · *re-scope* (leave `cmd-mode` out of `mac-check.sh`'s list with the reason written beside it, and fix the file in a later issue once #405 has merged; criterion 2 allows this, and Tasks 4 and 5 shrink to `serve`).

**Answer:**
Proceed & Coordinate

### Q6 — Confirm Q5 for the overlap `overlap.sh` printed: #405, `glob:tests/cmd-mode.test.sh`

**Why it matters:** `overlap.sh` only counts an overlap as already raised when a question quotes both the other issue and the token it prints, and Q5 named the file without the `glob:` prefix, so the check still reports the pair. It is the same overlap as Q5: #405 (`feat/405-make-codeo-home-single-home`, assignee kbajpai, step `init`, working) lists `tests/cmd-mode.test.sh` in its footprint, and this plan edits that file. Your Q5 answer was *proceed and coordinate*; confirming it here lets the footprint's `sequenced:` line stand as written (`beside #405 — tests/cmd-mode.test.sh (Q5)`, to read `(Q5, Q6)`) and the hand-off be written, with no change to the plan.
**Options:** *proceed and coordinate* (recommended, as at Q5) · *sequence after #405* · *re-scope*.

**Answer:**
Proceed & Coordinate

## Notes

- Evidence, from the `macos` job logs of CI runs 49220957513 (`35e07b3`, failed 17m38s), 49275722033 (`99749b5`, cancelled at 30m), 49308782576 (`80595bb`, failed 19m26s), 49323078286 (`421fced`, cancelled at 30m, still in `release`):
  - `serve-portable`: case `t_the_service_tests_pass_without_hostname_and_pgrep` runs `tests/serve.test.sh`, which is not in the list itself; its line 1455 is `sed -i "s#…#" file`, which BSD `sed` reads as a backup suffix followed by the file name as the script (`invalid command code f`). `set -e` ends the file there.
  - `cmd-mode`, at `35e07b3` and `99749b5`: eight cases fail because the export directory in the logged docker calls is `/var/folders/…/T/tmp.<x>`, not under the `TMPDIR="$cm_dir/tmp"` the test hands the script, so `cm_calls` does not rewrite it to `TMPDIR` and the exact-sequence comparison differs. The log shows macOS `mktemp -d` not using the `TMPDIR` it was given; the mechanism (it prefers the Darwin per-user temp directory) is my reading, not shown. The hash label in those calls equals the expected `def_sha`, so `sha256sum` worked: #366's `qc.md` N1 prediction is not the cause on this runner.
  - `cmd-mode`, from `80595bb` on: #379 added `sed -i` at `tests/cmd-mode.test.sh:655` in the first case of the list, so the file now dies there before the eight cases run. Both causes need a fix.
- Decided without a question: `sha256sum` in `tests/cmd-mode.test.sh` (lines 143, 188, 202) gets the `shasum -a 256` fallback anyway, because criterion 4 names it; the `mktemp` difference is fixed in the test, not in `.devcontainer/codeo-container.sh`, since the script's own use of the system temp directory is not a defect.
- The engineer has run `bash tests/mac-check.sh` on a Mac before (#365).
- Other workflows in flight (#391, #405, #417) are at `init` with no footprint and no changed paths, so no overlap question arises yet; re-checked at the footprint step.
- Design settled for the draft, so a resumed pass need not redo it: (1) `tests/run.sh` takes several patterns, a file matching any runs once, a pattern matching nothing exits 1 naming it, covered by new cases in `tests/run.test.sh`; (2) `tests/mac-check.sh` keeps a `patterns=(...)` array, makes one `run.sh` call, prints the suites' seconds (`SECONDS`), and `tests/ci-workflow.test.sh` is updated to read the array and to require exactly one call; (3) `tests/cmd-mode.test.sh`: the `sed -i` at line 655 becomes `edit_in_place`, the hash and the stubbed tool list use `sha256_of` and whichever of `sha256sum`/`shasum` exists, and `cm_calls` also rewrites the directory the stubbed `mktemp` really used (probed once in `cm_setup`), reproduced on Linux by a `mktemp` stub that unsets `TMPDIR`; (4) `tests/serve.test.sh` line 46 and 1455 likewise; (5) `tests/gnu-free.test.sh` scans `cmd-mode`, `serve` and `serve-portable` tests for `sed -i`/`date -d` and for a piped `sha256sum`, written first so it fails until (3) and (4); (6) `CONTRIBUTING.md` macOS paragraph and `changelog.d/427.md`; `ci.yml` keeps `timeout-minutes: 30`. The GitHub runner may carry GNU tools a stock Mac lacks (its `sha256sum` ran), so a green job does not by itself prove stock macOS; the static scan is what holds criterion 4.
- A case that still fails after the fixes leaves `mac-check.sh`'s list with the reason beside the entry and an issue of its own (criterion 2), after at most three read-and-fix rounds.


## Outcome

**Plan:** `docs/plans/2026-12-14-fix-red-macos-ci-job-427.md` (a plan under `docs/plans`, nine tasks, left unstaged for the engineer's review). No separate reference doc: the decisions are small and go into `CONTRIBUTING.md`.

**Causes shown from the four `macos` job logs** (CI runs 49220957513, 49275722033, 49308782576, 49323078286): `sed -i` without a suffix in `tests/serve.test.sh` (reached through `serve-portable`) and in `tests/cmd-mode.test.sh`; eight `cmd-mode` cases that fail because macOS's `mktemp -d` did not use the `TMPDIR` the test hands the script (the mechanism is a reading of the log, reproduced on Linux by Task 5 before it is fixed); eleven separate `tests/run.sh` calls that run five files twice. #366's predicted `sha256sum` cause is not what failed.

**Decisions.** Q1: `tests/run.sh` takes several patterns and `mac-check.sh` makes one parallel call, `timeout-minutes` stays 30, the bar is a wall time of at most 900 s read from the pull request's run (rejected: only removing the double runs, only raising the timeout). Q2: #434 (`review.test.sh`) waits. Q3 and Q4: proof is the pull request's `macos` job, and a draft pull request is opened as Task 1 so every push runs it (rejected: no early pull request, with `qc` marking criteria 1 and 3 not yet checkable; the engineer's Mac for the loop); `/codeo:close` takes the pull request on its first-open-resumed path, and the engineer marks it ready and refreshes its body afterwards. Q5 and Q6: proceed beside #405, which also edits `tests/cmd-mode.test.sh`; whichever merges second rebases (rejected: sequencing after #405, leaving `cmd-mode` out of the list). Fixed in tests only, never in `codeo-container.sh` or `codeo-serve.sh`. A static scan in `tests/gnu-free.test.sh` holds criterion 4. A case still failing after three read-and-fix rounds leaves the list with its reason beside the entry and an issue of its own.

**Documentation pages the plan changes:** `CONTRIBUTING.md` (`## Shellcheck and the macOS job`) and the fragment `changelog.d/427.md`. No wiki module; no other page describes `mac-check.sh`.

**Intake questions resolved here:** init's open points ("choosing the fix for each failure") are answered above; nothing was left open.

### Footprint

```
files:      tests/run.sh, tests/run.test.sh, tests/mac-check.sh, tests/ci-workflow.test.sh, tests/portable-helpers.sh, tests/portable-time.test.sh, tests/gnu-free.test.sh, tests/cmd-mode.test.sh, tests/serve.test.sh, tests/serve-portable.test.sh, CONTRIBUTING.md, changelog.d/427.md, docs/plans/2026-12-14-fix-red-macos-ci-job-427.md
wiki:       none
exclusive:  none
sequenced:  beside #405 — tests/cmd-mode.test.sh (Q5, Q6)
```

## Log

- 2026-12-14 — Q1-Q3 raised · cost: codeo 1.1.1 · 3m · fable-5-2 129k in + 1.4M cached / 16k out · time: model 2m44s · tools 0m27s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m11s · on linux-x86_64
- 2026-12-14 — Q1-Q3 answered, Q4 raised · cost: codeo 1.1.1 · 7m · fable-5-2 133k in + 1.5M cached / 17k out · sonnet-5-5 140k in + 464k cached / 8k out · time: model 5m11s · tools 0m38s · network 0m00s · engineer 1m32s · idle 0m00s · wall 7m21s · on linux-x86_64
- 2026-12-14 — Q4 answered, draft written, Q5 raised · cost: codeo 1.1.1 · 103m · fable-5-2 133k in + 1.5M cached / 17k out · sonnet-5-5 331k in + 1.7M cached / 33k out · time: model 7m36s · tools 0m52s · network 0m00s · engineer 94m14s · idle 0m00s · wall 102m42s · on linux-x86_64
- 2026-12-14 — plan approved and written; Q6 raised (overlap #405 glob:tests/cmd-mode.test.sh) · cost: codeo 1.1.1 · 111m · fable-5-2 133k in + 1.5M cached / 17k out · sonnet-5-5 340k in + 2.7M cached / 40k out · time: model 8m17s · tools 1m02s · network 0m00s · engineer 101m50s · idle 0m00s · wall 111m09s · on linux-x86_64
- 2026-12-14 — planned: docs/plans/2026-12-14-fix-red-macos-ci-job-427.md · cost: codeo 1.1.1 · 112m · fable-5-2 133k in + 1.5M cached / 17k out · sonnet-5-5 344k in + 3.4M cached / 43k out · time: model 8m38s · tools 1m10s · network 0m00s · engineer 102m20s · idle 0m00s · wall 112m08s · on linux-x86_64
