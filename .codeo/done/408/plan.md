# Issue #408 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/408 |
| Branch | `feat/408-shard-ci-test-runs-schedule` |
| Updated | 2026-12-13 |

## Where this stands

Finished. Q1-Q5 are answered, the plan is approved and written at `docs/plans/2026-12-13-shard-ci-test-runs-408.md`, unstaged. The footprint check prints nothing and no exclusive resource is named. Next: commit the plan, then `/codeo:implement`. The earlier text of this section, from the question rounds, is superseded.

## Questions

### Q1 — Should largest-first scheduling and sharding weigh files by size, or by a checked-in table of measured times?

**Why it matters:** the issue says "by size or timing weight". Size puts `codeo-command` first (right) but places `gnu-free` (519 s), `serve-portable` (77 s) and `dossier-check` (111 s) near the end, which is the stranded-core problem the issue exists to fix. The choice decides whether `tests/run.sh` reads a new file and whether shards balance.

**Options:**
- *A checked-in `tests/weights.tsv` (`<file>` TAB `<seconds>`), with file size as the fallback for any file not listed* (recommended): the heavy dozen are listed from this measurement, so a new or renamed file still schedules sensibly, and a stale entry for a deleted file is ignored. #409 will change the numbers; the table is the one place to update, and a test checks that no entry names a missing file.
- *File size only:* nothing new to maintain, but the three files above start last and a shard can end up with two of the slowest files.

**Answer:**
Weights table plus size fallback (engineer, in the conversation, 2026-12-13: accepted the recommendation, and asked that a stale or missing file name in `tests/weights.tsv` is silently ignored, so #409's split of `codeo-command.test.sh` breaks nothing). So the plan carries no test that a table entry names an existing file.

### Q2 — How should `gnu-free.test.sh` stop running five suites one after another?

**Why it matters:** it is 519 s of the 3,345 s in one slot, and the criterion allows two shapes. Note that each covered suite (`inflight`, `intake-lease`, `qc-verdict`, `dossier-check`, `release`) already builds BSD stubs and runs its own BSD cases (`make_bsd_stubs` appears in all five), so the second pass under stubs repeats work; the file's distinct job is that the whole suite file runs under BSD tools.

**Options:**
- *Five thin tests, `tests/gnu-free-<suite>.test.sh`, each running one suite under `bsd_path`; `gnu-free.test.sh` keeps only the static scan* (recommended): `run.sh` then schedules and shards the five like any file, no new parallelism code in bash, and the 519 s is spread over shards. The `release` wrapper sets `CODEO_RELEASE_TEST_NESTED=1`, so its nested self-run (about a minute, already run by the plain `release.test.sh`) is not repeated under stubs. Cost: `bash tests/run.sh release` and `inflight` also match their wrapper by name; `tests/mac-check.sh` still works, since its `gnu-free` pattern matches the wrappers.
- *Run the five suites in parallel inside `gnu-free.test.sh`:* one file, but it still occupies several cores in one shard for about 3 minutes (`release` alone is 337 s), it needs its own job-control code, and it keeps the nested self-run unless that is skipped too.
- *Static scan only, relying on each suite's own BSD cases:* fastest, but it drops the "BSD-stub execution of all 5 covered suites" the third criterion keeps, so it needs your say-so.

**Answer:**
Five thin `tests/gnu-free-<suite>.test.sh` wrappers, `CODEO_RELEASE_TEST_NESTED=1` for `release`, static scan kept in `gnu-free.test.sh` (engineer, in the conversation, 2026-12-13: accepted the recommendation).

### Q3 — How many CI shards, and how are jobs arranged so the required check stays named `tests`?

**Why it matters:** the target is under 8 minutes. The 3,345 s total splits into 4 shards of about 210 s of work each on 4-vCPU runners, but the floor is the slowest single file: `codeo-command` at 377 s (about 6.3 minutes) plus checkout and setup, until #409 splits it. More than 4-5 shards therefore buys nothing yet and costs runner minutes and queue time.

**Options:**
- *4 matrix shards named `shard`, a separate `containers` job running `scripts/containers.sh --check`, and a final job with id and name `tests` that `needs:` both and runs `if: always()`, failing unless every needed result is `success` (so a failed or cancelled shard fails it)* (recommended): the ruleset (`.github/rulesets/main-checks.json`) and `tests/rulesets.test.sh` (which looks for a `tests:` job and no `qc-verdict` in ci.yml) need no change. `fail-fast` is off so every shard reports.
- *6 shards, same structure:* shaves little now; becomes useful after #409.
- *Keep `containers.sh --check` inside the `tests` aggregator instead of its own job:* one job fewer, but the aggregator then does real work and a runner cancelled mid-check looks like a test failure.

**Answer:**
Six shards, not four, plus a separate `containers` job and a `tests` aggregator with `if: always()` (engineer, in the conversation, 2026-12-13: #409 is splitting `codeo-command.test.sh` into six files of about 60 s, so six shards pay off once it lands).

### Q4 — #409 is at `init` and will change the same test files. How do we coordinate?

**Why it matters:** #409 (`feat/409-speed-up-split-slowest-monolithic`, assignee kbajpai, step `init`, no footprint and no changed files yet) will split `codeo-command`, `release` and `wiki`, which this plan lists in `tests/weights.tsv` and whose sizes it uses for the shard count. It touches no file of ours yet, so there is nothing to merge, but its new files will arrive without weights.

**Options:**
- *Proceed and coordinate* (recommended): with Q1's size fallback, a split-off file schedules sensibly without an entry, and #409 refreshes the table; the plan says so under Global Constraints.
- *Sequence after #409:* this change then measures the split files, but waits on an issue that has not planned yet.
- *Re-scope:* drop the weights table and use size only.

**Answer:**
Proceed and coordinate beside #409 (engineer, in the conversation, 2026-12-13).

### Q5 — Both #408 and #409 edit `CONTRIBUTING.md`. Proceed beside it, sequence after #409, or re-scope?

**Why it matters:** `overlap.sh` found `glob:CONTRIBUTING.md` in the footprints of #408 (this plan, Task 6) and #409 (`feat/409-speed-up-split-slowest-monolithic`, assignee kbajpai, step `plan`, plan at `docs/plans/2026-12-13-speed-up-slow-test-files-409.md`, waiting on `/codeo:implement`). Both edit the Tests section: ours adds `--shard`, `--list`, the weights table and the `gnu-free-<suite>` files; #409 will describe its split files. Two edits to nearby lines of one file usually merge, but they conflict if both touch the same paragraph, and whoever lands second must resolve it. #409's footprint also lists `tests/release.test.sh`, `tests/wiki.test.sh` and `tests/codeo-command.test.sh` by name: our plan reads their names only in `tests/weights.tsv`, and `tests/gnu-free-release.test.sh` runs `release.test.sh` without editing it, so no test file overlaps. Both also add a `changelog.d/<issue>.md` of their own, which cannot conflict.

**Options:**
- *Proceed and coordinate* (recommended): our Task 6 adds its text as a new paragraph after the `bash tests/run.sh [pattern]` block and touches no existing line; whoever lands second rebases the one file. It matches Q4's answer.
- *Sequence after #409:* our edit lands on #409's final text, but this change waits for #409 to merge.
- *Re-scope:* drop the `CONTRIBUTING.md` task and document the new flags in `tests/run.sh`'s header only; the page stays stale until a later issue.

**Answer:**
Proceed and coordinate beside #409 (engineer, in the conversation, 2026-12-13).

## Notes

Decided from the issue and the code, not asked:

- **`--shard <k>/<N>`** is parsed before the optional pattern (`run.sh [--shard k/N] [pattern]`). The shard is taken from the pattern-filtered list, ordered largest-first by weight, then dealt greedily to the lightest shard (ties go to the lower shard number), so the result is deterministic and every file lands in exactly one shard. Invalid values (`0/4`, `5/4`, `a/b`, a missing value) print a usage line on stderr and exit 2. A shard that gets no file exits 0 with `all cases passed`, unlike an empty pattern match, which stays an error.
- **Unit tests** go in `tests/run.test.sh` against its scratch directory: disjoint union equals the full list for several N, the dispatch order is by weight, invalid arguments fail, and a pattern without `--shard` behaves as before. Dispatch order is checked with a stub `xargs` that records its input, as the file already does for `-P`.
- **Timing caveat:** the numbers were taken with 8 files running at once on 8 cores; CI runners have 4, so absolute times differ. The criterion "under 8 minutes" can only be read from a real pull request run, so it is proved by the first CI run on this branch's pull request, and `/codeo:qc` should take it from there; no task can prove it in the container.
- **Documentation:** `CONTRIBUTING.md` (the Tests section) gains `--shard`, the largest-first order and the weights table; `changelog.d/408.md` is added. No page under `docs/` describes the CI layout.
- **Out of scope, as in the issue:** #409's file splits and #366's `shellcheck` and `macos-latest` jobs (both touch `ci.yml`; whoever lands second rebases).


## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-13-shard-ci-test-runs-408.md` (unstaged, awaiting the engineer's commit) |
| Shape | an executable plan under `docs/plans/`, eight TDD tasks, one pull request; no reference doc, since no standing decision outlives the work |

**Decisions.**
- `tests/run.sh` gains `--shard <k>/<N>` and `--list`. A file's weight is the seconds in the new `tests/weights.tsv`, else size in bytes / 1000; files are dispatched largest-first, ties by name. A shard is a greedy deal of the weighted list to the lightest of N bins, so shards are disjoint and cover every file. A stale, malformed or missing table entry is silently ignored (Q1), so #409's splits break nothing. An invalid shard exits 2; an empty shard passes.
- `gnu-free.test.sh` keeps the static scan and gains a check that each covered suite has a wrapper; the BSD-stub pass becomes five `tests/gnu-free-<suite>.test.sh` files over a sourced helper `tests/gnu-free-run.sh`, and the `release` wrapper sets `CODEO_RELEASE_TEST_NESTED=1` (Q2).
- `ci.yml` becomes `containers`, a six-way `shard` matrix (`fail-fast: false`) and `tests` (`needs: [containers, shard]`, `if: always()`, passes only when both results are `success`), so the required check name and the ruleset are unchanged (Q3, six shards because #409 splits `codeo-command`).
- Proceed beside #409 for the `tests/weights.tsv` names (Q4) and for `CONTRIBUTING.md`, where Task 6 adds a new paragraph and edits no existing line (Q5).

**Options rejected.** File size alone as the weight (starts `gnu-free`, `serve-portable` and `dossier-check` last); parallelising the five suites inside `gnu-free.test.sh`, and dropping its BSD-stub pass (it would drop a stated criterion); four shards; the container check inside the aggregator; sequencing after #409; dropping the `CONTRIBUTING.md` task.

**Added beyond the issue (the engineer approved the plan):** the `--list` flag, which makes the partition tests cheap and lets them check the real tree without running it.

**Documentation pages the plan changes.** `CONTRIBUTING.md` (Tests section); `changelog.d/408.md`. No page under `docs/` and no wiki page describes the CI layout.

**Intake questions resolved.** None were open (`init.md`'s "Open at intake" resolved `gnu-free.test.sh`'s approach: Q2).

**Not provable in the container.** The "under 8 minutes" criterion is read from the first CI run on the pull request; the plan hands it to `/codeo:qc`. The weights of the five wrappers are estimates that Task 8 re-measures.

### Footprint

```
files:      .github/workflows/ci.yml, tests/run.sh, tests/run.test.sh, tests/weights.tsv, tests/gnu-free.test.sh, tests/gnu-free-run.sh, tests/gnu-free-inflight.test.sh, tests/gnu-free-intake-lease.test.sh, tests/gnu-free-qc-verdict.test.sh, tests/gnu-free-dossier-check.test.sh, tests/gnu-free-release.test.sh, tests/ci-workflow.test.sh, CONTRIBUTING.md, changelog.d/408.md, docs/plans/2026-12-13-shard-ci-test-runs-408.md
wiki:       none
exclusive:  none
sequenced:  beside #409 — its split of codeo-command, release and wiki tests changes the files tests/weights.tsv names (Q4); beside #409 — both edit the Tests section of CONTRIBUTING.md, ours as a new paragraph (Q5)
```

## Log

- 2026-12-13 — Q1-Q4 raised · cost: codeo 1.1.1 · 32m · fable-5-2 87k in + 661k cached / 7k out · sonnet-5-5 104k in + 708k cached / 8k out · time: model 24m28s · tools 0m07s · network 0m00s · engineer 6m58s · idle 0m00s · wall 31m33s · on linux-x86_64
- 2026-12-13 — plan approved, written to docs/plans/2026-12-13-shard-ci-test-runs-408.md; footprint overlap Q5 raised · cost: codeo 1.1.1 · 41m · fable-5-2 87k in + 661k cached / 7k out · sonnet-5-5 147k in + 2.5M cached / 45k out · time: model 28m24s · tools 0m32s · network 0m00s · engineer 11m56s · idle 0m00s · wall 40m52s · on linux-x86_64
- 2026-12-13 — planned: docs/plans/2026-12-13-shard-ci-test-runs-408.md · cost: codeo 1.1.1 · 0m · sonnet-5-5 2k in + 519k cached / 3k out · time: model 0m06s · tools 0m19s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m25s · on linux-x86_64
