# Issue #420 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/420 |
| Branch | `fix/420-fix-flaky-8-second-timing` |
| Updated | 2026-12-15 |

## Where this stands

The plan (`docs/plans/2026-12-15-deterministic-fingerprint-walk-bound-420.md`) is committed and the branch already contains `origin/main`. `overlap.sh` found one overlap with #359 on `tests/wiki-fingerprint.test.sh`; Q1 is answered (proceed and coordinate). All three tasks are built and the `shell` suite's build (`true`) passes. Nothing is open; the next step is `/codeo:qc`.

## Questions

### Q1 — #359 also edits `tests/wiki-fingerprint.test.sh`: proceed, sequence or re-scope?

**Why it matters:** `overlap.sh` prints `359	glob:tests/wiki-fingerprint.test.sh`. #359 (`feat/359-record-agy-tokens-duration-review`, assignee kbajpai, at `init`, waiting on its plan.md Q4) lists `tests/wiki-fingerprint.test.sh` in its plan's footprint, among `scripts/review.sh`, `scripts/usage.sh`, `scripts/clock.sh` and its tests, with `exclusive: skill:init`. It has no changed paths on its branch yet. Our change rewrites two cases of that file (the helpers after `touch_list` and the two `fast` assertions), so a later edit of the same file by #359 conflicts if it touches the same lines, and git merges it cleanly if it touches other cases. Nothing here is an `exclusive` resource: `skill:init` is not ours.

**Options:**

- **(a) Proceed and coordinate** (recommended): our change is three small hunks in one file and is finished first (it starts now, #359 is still waiting on its plan); whichever merges second rebases, and the pull request body says so. Cost: a possible conflict for #359.
- **(b) Sequence after #359:** wait until #359 merges, then implement. Cost: this issue blocks for as long as #359 takes, with no gain unless #359 rewrites the same cases.
- **(c) Re-scope:** drop the sibling case's conversion (Task 2), halving the edit. Cost: criterion 3 then depends on the 15-second bound.

**Answer:**
(a) Proceed and coordinate. (The engineer's words, "Proceed & Coordinate"; recorded here by the skill.) Whichever of #359 and #420 merges second rebases; the pull request body says so.

## Notes

- 2026-12-15 — `sync-main.sh`: the branch already contains `origin/main`.

## Outcome

**Built (plan `docs/plans/2026-12-15-deterministic-fingerprint-walk-bound-420.md`, all three tasks, each task-reviewed by a fresh reviewer on the subagent model):**
- Task 1 (`ed7ef4c`): `tests/wiki-fingerprint.test.sh` gains `watch_calls`, `unwatch_calls` and `hashed_matching`; `fingerprint_bounds_the_walk_of_ignored_ignore_files` loses its 8-second assertion and asserts `watched`, `calls-bounded` (at most 4000 tool runs) and `hashed-ignored` (0). With `ignored_dir_files` temporarily changed to hash everything in batches the case fails with `hashed-ignored: want [0] got [8000]`; with one hash process per file it fails `calls-bounded`. `scripts/wiki.sh` restored each time.
- Task 2 (`989d730`): the sibling `fingerprint_with_thousands_of_ignored_files_is_fast_and_blind_to_them` loses its 15-second assertion for `watched` and `calls-bounded` (at most 1000); a temporary per-file regression in `tree_hash` fails it. `grep -c SECONDS tests/wiki-fingerprint.test.sh` prints 0.
- Task 3: `changelog.d/420.md`. Eight concurrent copies of `tests/wiki-fingerprint.test.sh` all ended `all cases passed`, and `bash tests/run.sh` exited 0 three times in a row, with no `fast: want` line (the label no longer exists in the file).

**Documentation pages changed:** none under `docs/`, as the plan says; the fragment `changelog.d/420.md`.

**Build result:** the `shell` suite's `build` is `true` and passed. No shared environment, no deployment. `origin/main` was already merged (`sync-main.sh`). Q1 (overlap with #359 on `tests/wiki-fingerprint.test.sh`) was answered: proceed and coordinate; whichever merges second rebases.

**Deviations:** none from the plan. Task 3 was run by the controller directly (commands and a fragment only, no code). The whole-branch review of the subagent-driven skill was left to `/codeo:qc`, which grades the branch independently.

**Minor findings parked by the task reviewer (Task 1), for `/codeo:qc` to weigh:** the wrapper writes its log lines with `echo` (a path containing a backslash would be mangled under dash) and embeds `$scratch` inside double quotes; the `hashed-ignored` regex is anchored on `$repo`, so a different spelling of the same path in the hasher's arguments (a symlink-resolved `/private/var` on macOS) would make that assertion pass without checking anything. `wiki-fingerprint` is not in the macOS job's list, so no run is affected today.

## Log

- 2026-12-15 — Q1 raised · cost: codeo 1.1.1 · 1m · sonnet-5-5 19k in + 610k cached / 3k out · time: model 0m06s · tools 0m24s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m30s · on linux-x86_64
- 2026-12-15 — built: 3 tasks, build ok · cost: codeo 1.1.1 · 55m · sonnet-5-5 210k in + 5.3M cached / 24k out · time: model 41m00s · tools 0m25s · network 0m00s · engineer 13m32s · idle 0m00s · wall 54m57s · on linux-x86_64
