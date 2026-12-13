# Issue #409 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/409 |
| Branch | `feat/409-speed-up-split-slowest-monolithic` |
| Updated | 2026-12-13 |

## Where this stands

Round 1 is built, reviewed task by task and as a whole branch, and the build (`true`, the `shell` suite's) passes. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-13 — the engineer chose, at the wiki target miss, to split `tests/wiki.test.sh` (Task 2b below); the plan kept wiki as one file, so the plan file and its footprint do not name `tests/wiki-fingerprint.test.sh` or `tests/fixtures/wiki-lib.sh`. `/codeo:qc` should read both as intended.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-13-speed-up-slow-test-files-409.md`, tasks 1-6 plus Task 2b |
| Build | `true` (the `shell` suite's build): exit 0 |
| Environment | none configured; no lease, no deploy |

**Built** (all under `tests/`, plus `CONTRIBUTING.md` and `changelog.d/409.md`; no production code):
- Task 1, `tests/release.test.sh`: `new_release_repo` copies a template repository (the two `seed_hook` cases keep the from-scratch path); the nested run of `release_tests_survive_a_release` stops before `# ---- publish` and prints `nested: stopped before publish`.
- Task 2, `tests/wiki.test.sh`: `new_repo` and `new_wiki` copy templates, `plugin_copy` builds one pristine plugin copy (without `docs/` and `tests/`), the bulk files of the ignored-walk case are created in bulk; the new case `new_repo_copies_a_template_and_repoints_origin` pins the isolation.
- Task 2b (added during implementation, see below): `tests/wiki.test.sh` split into `tests/wiki.test.sh` (112 cases) and `tests/wiki-fingerprint.test.sh` (17 `fingerprint_*` cases) over `tests/fixtures/wiki-lib.sh`.
- Task 3 and 4: `tests/codeo-command.test.sh` (364 cases) split into six files over `tests/fixtures/codeo-command-lib.sh`, which builds the tool mirror once and every `cm_setup` copies with `cp -a`; the guard `tests/codeo-command-cases.test.sh` fails a case listed nowhere, twice, or in two files, a missing expected file, an empty array, or no file found.
- Task 5: `CONTRIBUTING.md` (the split files, the library, the guard, the template copies, the nested run) and `changelog.d/409.md`.
- Fix wave after the whole-branch review: the two bulk `touch` calls go through `printf` and `xargs -0` (macOS exec argument limit), and the nested-run comment is rewritten.

**Measured solo, idle machine** (issue's figure before → after): `release` 303s → 96s; `wiki` 138s → 37s (`wiki.test.sh`) and 66s (`wiki-fingerprint.test.sh`); `codeo-command` 376s → 33s, 32s, 29s, 20s, 32s and 32s for its six files (the monolith took 179s on this machine after the shared mirror alone). Full `bash tests/run.sh`: `all cases passed`, 537s wall on 8 CPUs; under `taskset -c 0-3 CODEO_TEST_JOBS=8` it passed in 625s.
**Load check**, `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh <pattern>`: `wiki-fingerprint` 6 runs, `wiki` 2, `codeo-command` 2, `release` 2, all `all cases passed`.
**Preserved:** every `t_*` and helper body in `codeo-command` is byte-identical to the original (432 functions, 364 cases, union of the six arrays equals the original); `wiki.test.sh` 146 functions byte-identical, 129 cases partitioned 112 + 17; no `release.test.sh` case removed.

**Deviations from the plan, and why**
1. **Task 2b, the wiki split (engineer's decision).** Template copies and one plugin copy brought `wiki.test.sh` from 138s to only about 109s: the rest is inside `scripts/wiki.sh` (about 250ms per `stage` or `fingerprint` call, out of scope). The engineer chose to split the file rather than accept 109s or cut `wiki.sh` calls in the 35-iteration case. Result: 37s and 66s per file, each over the 2x target taken per file, 103s for the two together (1.3x of total work).
2. The load check ran fewer repetitions than CONTRIBUTING.md asks (20 per touched file): 6, 2, 2 and 2 as above plus the full run, for wall time. The one timing bound in a changed case (`fingerprint_bounds_the_walk_of_ignored_ignore_files`, 8s) got the most repetitions.
3. Baselines were the issue's solo figures; the implementers skipped the roughly 7-minute baseline re-runs.
4. The pristine plugin copy of `fingerprint_check_names_what_agy_changed` leaves out `docs/` and `tests/` (the case's detection classes need `scripts/`, `hooks/`, `templates/` and top-level files only).

**Judgement for QC.** The nested run of `release_tests_survive_a_release` no longer covers the 22 `publish_*` cases and four others after the publish marker (Q1a). The only real loss is "publish works when the seed already carries a prior release's CHANGELOG"; the release pull request's own CI runs the whole file in that state.
**Deferred minors.** The guard's `case_files` glob with no match; seed logic duplicated between `new_release_repo_scratch` and the template builder (plan-mandated); a blank line after `new_release_repo`; shellcheck notes (SC2154 for variables now defined in the libraries, SC1091 for the `source` path) with no shellcheck gate in the suite.
**Documentation changed.** `CONTRIBUTING.md` (tests section) and `changelog.d/409.md`. No page under `docs/` moved. The plan's footprint does not list `tests/wiki-fingerprint.test.sh` and `tests/fixtures/wiki-lib.sh`.

## Log

- 2026-12-13 — implemented: docs/plans/2026-12-13-speed-up-slow-test-files-409.md, tasks 1-6 and 2b · cost: codeo 1.1.1 · 118m · sonnet-5-5 854k in + 26M cached / 154k out · time: model 105m08s · tools 8m32s · network 0m00s · engineer 4m35s · idle 0m00s · wall 118m15s · on linux-x86_64
