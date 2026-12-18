# Issue #421 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/421 |
| Branch | `feat/421-speed-up-split-tests-doctor` |
| Updated | 2026-12-18 |

## Where this stands

Round 1 is graded: clear, with six non-blocking findings. Nothing is open; the next step is `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-18 — later work promised by non-blocking findings F1-F6 below (no issue number; `/codeo:triage` collects them once this dossier is archived): loosen `tests/doctor-cases.test.sh`'s function-definition regex, fix the stale comments in `tests/plugin-allow.tsv` and `tests/rulesets.test.sh`, narrow one `CONTRIBUTING.md` sentence, and give `doctor-3` more margin if CI shows it above the target.

## Outcome

### Round 1 — 2026-12-18

Graded base: 289d3e41192ae99e9655d57054401399a56269e4
Behind: merged 1 commit(s) from origin/main before grading

**Sync.** `bash scripts/sync-main.sh --abort-on-conflict` exited 0 with `sync-main: merged origin/main (1 commit(s))`; the merge commit is `469828a`. `also changed on origin/main`: none printed. `overlap.sh 421` printed nothing (exit 0); `overlap.sh --outside 421` printed nothing (exit 0): no file outside the plan's footprint.

**Scope.** `bash scripts/scope.sh origin/main HEAD` (exit 0):

```
scope: suite shell needed for unclassified paths:
  .codeo/421/implement.md
  .codeo/421/init.md
  .codeo/421/plan.md
  CONTRIBUTING.md
  changelog.d/421.md
suite.shell=true
```

No `deploy=` line: no environment is configured, so there is no environment block.

**Build.** Suite `shell`, `build` = `true`: exit 0.

**Tests.** Suite `shell`, `test` = `bash tests/run.sh`, run whole (`parallel` is false, no other suite): every file passed except one.

```
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
failed: review.test.sh
```

This is not this change's: the case's `rm` shim calls `command -v rm`, which in this session resolves to the harness's `rm-guard` wrapper; `implement.md` records the same failure on an untouched archive of the base commit `6d7dad7`, and no changed file is read by `tests/review.test.sh`. The new and changed files all ran in that run (`doctor`, `doctor-2`, `doctor-3`, `doctor-cases`, `intake-lease`, `intake-lease-steal`, `intake-lease-cases`, both `gnu-free-intake-lease*` wrappers, `gnu-free`, `pipefail-safe`, `sleep-ledger`, `system-path`) and none failed.

My own recount against `git show 289d3e4:<file>` (before) and the parts plus libraries (after): doctor `|| fail` 532 / 532 and 205 / 205 case names; intake-lease `case_desc=` 167 / 167, `^\s*assert_` 634 / 634, `run_full ` 330 / 330. Solo wall times measured in this pass (seconds; the shared host's load average was 1-16 from other tenants during the runs): `doctor` 70.6 (load 3.1), `doctor-2` 68.6 (load 2.3), `intake-lease` 82.6 (load 15 falling to 7.7), `intake-lease-steal` 74.0 (load 7.7 falling to 6.6); `doctor-3` 125.6, 140.6 and 150.9, each at load 14-16 (a quiet host could not be got for it; `implement.md` records 82.4 at load 2-4). The two `gnu-free-intake-lease*` wrappers were not re-timed here.

**Criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Every case in `doctor` and `intake-lease` preserved, no dropped assertions, per-case isolation | the recount above; `tests/doctor-cases.test.sh` and `tests/intake-lease-cases.test.sh` pass in the full run; the reviewer's multiset diff of moved lines; each part has its own scratch directory | met |
| 2 | Per-file wall-clock target met for `doctor`, `intake-lease`, `gnu-free-intake-lease`, with before/after recorded | timings above; before/after table in `.codeo/421/implement.md` `## Outcome` (213 to 76.3, 74.9, 82.4; 127 to 61.3, 71.1; 124 to 64.7, 79.2) | met — by `implement.md`'s idle measurements for all seven files; my own re-runs agree for four files (at or under 83s), disagree for `doctor-3` only under load 14-16, and the wrappers were not re-timed; see F6 |
| 3 | `tests/weights.tsv` reflects the new timings and files; `gnu-free`, `pipefail-safe`, `sleep-ledger` pass with no coverage regression | `tests/weights.tsv` rows for `doctor`, `doctor-2`, `doctor-3`, `intake-lease`, `intake-lease-steal`, `gnu-free-intake-lease`, `gnu-free-intake-lease-steal`; `tests/gnu-free.test.sh:32-33` (`covered` gains `intake-lease-steal`, new `libs`); `tests/pipefail-safe.test.sh:101` scans the new files and libraries by glob; all three pass in the full run | met |
| 4 | `bash tests/run.sh` passes locally and in CI | full run above: one environmental failure (`review.test.sh`, same on the base commit); no CI run exists for the branch yet | not yet checkable — CI only runs once `/codeo:close` opens the pull request; locally the only failure is the pre-existing environmental one |

**Documentation.** The plan names one page, `CONTRIBUTING.md` (tests section). The diff adds one paragraph for the two splits and changes "five suites" to "six suites"; every file name in it exists, `covered` has six entries, and the guard descriptions match `tests/doctor-cases.test.sh` and `tests/intake-lease-cases.test.sh` except for the wording in F2. No page under `docs/` names the changed files; no wiki module. `changelog.d/421.md` is in the fragment shape. The plan said nothing else moves; confirmed by grep.

#### Review

Dispatched on `opus` (`QC review: issue #421 test split`), given the criteria verbatim and the diff range `289d3e4..469828a`, no dossier. It checked moved text mechanically and found no critical or important defect; its findings are F1-F5 below, and it noted criterion 4's CI is unshown (the table above).

**Findings** (all `non-blocking`)

- F1 — non-blocking, `/codeo:implement`'s: `tests/doctor-cases.test.sh:30` (`defined_names`) matches only `name() …`, so a new case written `name(){` or `function name {` and never listed would pass the guard and never run (shown by mutation on a copy). Every definition today uses `name() {`.
- F2 — non-blocking, `/codeo:implement`'s: `CONTRIBUTING.md:57` says the doctor guard fails a function "that two parts list"; `every_case_is_listed_once` compares only the `cases` arrays, so a helper in two parts' `helpers=( … )` passes. Narrow the sentence or extend the guard.
- F3 — non-blocking, `/codeo:implement`'s: `tests/plugin-allow.tsv:3` still says `tests/devcontainer.test.sh` and `tests/doctor.test.sh` both run every row; the verdicts case is now in `tests/doctor-3.test.sh`. A comment in a file outside the footprint; recorded in `implement.md` as a deferred minor.
- F4 — non-blocking, `/codeo:implement`'s: `tests/rulesets.test.sh:192-193` says `tests/doctor.test.sh`'s stub builds its rulesets from environment variables; that stub is now in `tests/fixtures/doctor-lib.sh`.
- F5 — non-blocking, `/codeo:implement`'s: `changelog.d/421.md:5` says `bash tests/run.sh` "finishes sooner"; no full-suite before/after wall time is recorded (the longest single file dropped from 209s to 141s by weight, so the claim is plausible).
- F6 — non-blocking, `/codeo:plan`'s only if it recurs: `doctor-3` is the longest part, 82.4s idle (`implement.md`) against the 90s target, and 125-151s under heavy host load in this pass; the margin is 8s. Not a defect today; if CI shows it above the target, move cases to `doctor-2` (its closure leaves room).

No finding is `blocking`: no code change is needed for the criteria, the build passes, and the one failing test fails identically on the base commit.

No `/codeo:issue` was filed for this pass (F1-F6 are recorded under `## Notes`).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-18 — round 1: clear · cost: codeo 1.3.0 · 46m · opus-5-5 451k in + 5.4M cached / 29k out · sonnet-5-5 42k in + 2.8M cached / 9k out · time: model 5m35s · tools 40m19s · network 0m01s · engineer 0m00s · idle 0m00s · wall 45m55s · on linux-x86_64
