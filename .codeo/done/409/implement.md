# Issue #409 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/409 |
| Branch | `feat/409-speed-up-split-slowest-monolithic` |
| Updated | 2026-12-13 |

## Where this stands

Round 3 answers QC round 2: F1 to F5 are fixed, Q1 is answered, `origin/main` is already merged, and the build (`true`, the `shell` suite's) passes. F6 and F7 are `/codeo:plan`'s. Nothing is open; the next step is `/codeo:qc`.

## Questions

### Q1 — Edit `docs/wiki.md` for F5, a page the plan does not name?

**Why it matters:** QC round 2's F5 says `docs/wiki.md:84` names `tests/wiki.test.sh` as the file that proves agy-change detection with the stub agy. That is now untrue: the case, `fingerprint_check_names_what_agy_changed`, sits in `tests/wiki-fingerprint.test.sh` since the wiki split the engineer chose. The finding holds against the code. But the plan's documentation line says no page under `docs/` names these files, so no task names `docs/wiki.md`, and this skill does not write a page the plan does not name; `docs/wiki.md` is also outside the footprint, where only `/codeo:plan` can add it. The edit itself is one file name in one sentence.

**Options:**

- **(a) Edit it in this round** (recommended): `docs/wiki.md` line 84 then names `tests/wiki-fingerprint.test.sh` for that case. The page joins the footprint gap QC already lists as F7, and `/codeo:qc` classifies it as it does the other four files.
- **(b) Leave it for a plan round**: nothing is edited here, and QC's F5 stays open until `/codeo:plan` adds the page.
- **(c) Leave the page as it is** and accept the untrue sentence.

**Answer:**
(a) Edit it in this round. (The engineer's words, "Q1 - (a)"; recorded here by the skill.)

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

### Round 2 — 2026-12-13

(send-back from qc.md round 1)

Each finding was checked against the code and the plan before it was worked; all seven hold, and none needed a question. The cause of F1 was read from the pre-change `cm_sys` (`git show 56f0b67:tests/codeo-command.test.sh`), so no debugging round was needed.

**Base.** `sync-main.sh` merged `origin/main` (1 commit: #408, `74e02b8`), and `also changed on main: CONTRIBUTING.md`. Re-check of that file: #408's two paragraphs sit at old line 30 and this branch's at old lines 44 and 60; the merge is clean and the merged text reads as one section. Beyond that file, #408 added `tests/weights.tsv`, `tests/run.sh --shard`, the `tests/gnu-free-<suite>.test.sh` files and `tests/ci-workflow.test.sh`; none of them names `tests/codeo-command.test.sh`, `tests/wiki.test.sh` or `tests/release.test.sh` except `tests/weights.tsv` (below) and `tests/gnu-free-release.test.sh`, which runs `tests/release.test.sh` and passes (rc 0). `overlap.sh 409` printed nothing.

**What changed**

- **F1** (`75439b8`): `cm_sys` is now `rm -rf "$cm_dir/sys"; cp -a "$cm_sys_shared" "$cm_dir/sys"`, so a second `cm_setup` under one name restores every tool and nests nothing. New case `t_a_second_setup_under_one_name_restores_a_removed_tool` in `tests/codeo-command.test.sh`, listed in its array: red on the old `cm_sys` (two `FAIL` lines: `cmp` missing, nested `sys-shared`), green on the fix. `t_check_failures_are_1_not_100` now reaches the `sha256sum` path in its `nosha` pass.
- **F6** (`75439b8`): the guard case is now `t_every_file_sources_the_library_and_leaves_its_helpers_there`; it fails a file that does not source `tests/fixtures/codeo-command-lib.sh` (checked by removing the `source` line from one file: `FAIL … codeo-command-check.test.sh: does not source …`, then restored).
- **F2, F3** (`417e641`): `CONTRIBUTING.md` now says the nested run leaves the publish cases to run once, on the checkout under test, and not again on a prepared release; that `bash tests/run.sh wiki` also runs `tests/wiki-skill.test.sh`; that the two release cases that seed a hook still build from scratch; and that a second setup under one name starts from a whole copy.
- **F4, F5** (`417e641`): the two comments in `tests/wiki-fingerprint.test.sh` now match `plugin_copy` (no docs, no tests) and `wiki.sh` (names of ignored paths only).
- **F7** (`417e641`): `tests/pipefail-safe.test.sh` scans `tests/fixtures/*-lib.sh` as well (clean; `all cases passed`), and `tests/fixtures/wiki-lib.sh` opens with `# shellcheck shell=bash`.

**Deviation: two files outside the footprint.** `tests/weights.tsv` and `tests/pipefail-safe.test.sh` are not in the plan's footprint, and with `tests/wiki-fingerprint.test.sh` and `tests/fixtures/wiki-lib.sh` (round 1's note) `overlap.sh --outside 409` now prints four paths.
- `tests/weights.tsv` is #408's table, merged first. It listed the three files this branch splits (`codeo-command.test.sh` 377, `wiki.test.sh` 197, `release.test.sh` 337), and CI's six shards deal files by those weights, so the table put three files at their old weight and the new files at a size-based guess. QC round 1's Q1 answer (*proceed and coordinate*) left the refresh to whichever branch merged second, and this is that branch. Entries now: `codeo-command` 32, `-rm` 32, `-update-2` 32, `-update` 31, `-check` 29, `-go-done-serve` 21, `wiki` 37, `wiki-fingerprint` 66, `release` 96, `gnu-free-release` 29. They are seconds of one file at a time on an idle machine (QC round 1's table; `gnu-free-release` timed this round), where the table's header says 8 files at once, so they are lower than their neighbours' by the load factor; the order between files is what the dealing reads.
- `tests/pipefail-safe.test.sh`: F7 asks for the scan to cover the libraries this change moved code into; the alternative, leaving about 700 lines outside the guard, is a regression the change causes.
Both are small and the plan's `### Footprint` is `/codeo:plan`'s to change; `/codeo:qc` classifies them.

**Build.** `bash -c true` (the `shell` suite's `build`): exit 0. Checked this round, narrowly and not as grading: `tests/codeo-command.test.sh` and `tests/codeo-command-check.test.sh` (`all cases passed`), `tests/codeo-command-cases.test.sh`, `tests/pipefail-safe.test.sh`, `tests/sleep-ledger.test.sh`, `tests/run.test.sh`, `tests/ci-workflow.test.sh`, `tests/changelog.test.sh`, `tests/gnu-free-release.test.sh` (all `all cases passed`). The full suite is `/codeo:qc`'s.

No issue was filed this round. The doctor and intake-lease speed-up (plan Q2) is still the engineer's to file with `/codeo:issue`.

### Round 3 — 2026-12-13

(send-back from qc.md round 2)

Each finding was checked against the code before it was worked; F1 to F5 hold. F6 and F7 are classified `/codeo:plan`'s and non-blocking, and are not changed here.

**Base.** `sync-main.sh` printed `sync-main: the branch already contains origin/main`; `overlap.sh 409` printed nothing.

**What changed**

- **F1** (`a85061a`): the early stop in `tests/release.test.sh` keys on `CODEO_RELEASE_TEST_STOP_AT_PUBLISH`, which only the nested invocation sets, and `CODEO_RELEASE_TEST_NESTED` goes back to meaning "skip the nested run", as #408's `tests/gnu-free-release.test.sh` uses it. The cause was read from the code: both files keyed on one variable. `tests/gnu-free-release.test.sh` took 83s (it took 29s while it skipped the publish section) and `tests/release.test.sh` 105s, both `all cases passed` with the two run at once.
- **F1, a regression the fix first caused, found and fixed in the same commit:** moving the BSD stub setup above the publish section made the stubs link the real `gh` instead of the stub `gh`, so `publish_checks_sums_with_shasum_only` failed with `gh is not logged in`. The prepare case now has its own stubs (`bsd_prep_dir`) and the publish cases make theirs after the stub `gh` is on `PATH`.
- **F2** (`a85061a`): `release_docs_name_the_script` and `prepare_without_sed_i_or_gnu_hash` moved above the stop, so the nested run still runs them on a prepared release.
- **F3** (`401a763`): `tests/weights.tsv` holds timings of the ten files taken eight at a time on eight cores, the table header's conditions: `codeo-command` 57, `-rm` 58, `-update-2` 58, `-update` 55, `-check` 41, `-go-done-serve` 31, `wiki` 66, `wiki-fingerprint` 106, `release` 139, `gnu-free-release` 117 (all ten `rc=0`).
- **F4** (`401a763`): `CONTRIBUTING.md` says the library builds a shared directory of tool links once, from the mirror, and names `CODEO_RELEASE_TEST_STOP_AT_PUBLISH` and what `CODEO_RELEASE_TEST_NESTED` alone does.
- **F5** (Q1 (a), the engineer's answer): `docs/wiki.md` line 84 names `tests/wiki-fingerprint.test.sh` for the detection case; the sentence before it, about the whole flow, still names `tests/wiki.test.sh`, where that case is. `tests/wiki.test.sh` still `all cases passed`.

**Deviation: footprint.** `docs/wiki.md` joins the four paths of round 2 outside the plan's footprint (`overlap.sh --outside 409`): `tests/fixtures/wiki-lib.sh`, `tests/pipefail-safe.test.sh`, `tests/weights.tsv`, `tests/wiki-fingerprint.test.sh`. The plan's footprint is `/codeo:plan`'s to change (QC round 2's F6 and F7).

**Build.** `bash -c true` (the `shell` suite's `build`): exit 0. Checked narrowly this round, not as grading: `tests/release.test.sh`, `tests/gnu-free-release.test.sh`, `tests/wiki.test.sh`, `tests/run.test.sh`, `tests/ci-workflow.test.sh`, `tests/changelog.test.sh`, `tests/pipefail-safe.test.sh`, `tests/codeo-command-cases.test.sh` (all `all cases passed`). The full suite is `/codeo:qc`'s.

No issue was filed this round. The doctor and intake-lease speed-up (plan Q2) is still the engineer's to file with `/codeo:issue`.

## Log

- 2026-12-13 — implemented: docs/plans/2026-12-13-speed-up-slow-test-files-409.md, tasks 1-6 and 2b · cost: codeo 1.1.1 · 118m · sonnet-5-5 854k in + 26M cached / 154k out · time: model 105m08s · tools 8m32s · network 0m00s · engineer 4m35s · idle 0m00s · wall 118m15s · on linux-x86_64
- 2026-12-13 — round 2 (send-back from qc.md round 1): F1-F7 fixed, origin/main merged · cost: codeo 1.1.1 · 5m · sonnet-5-5 181k in + 4.3M cached / 17k out · time: model 2m14s · tools 2m31s · network 0m00s · engineer 0m00s · idle 0m00s · wall 4m45s · on linux-x86_64
- 2026-12-13 — Q1 raised (round 3: F1-F4 fixed, F5 waits on Q1) · cost: codeo 1.1.1 · 8m · sonnet-5-5 263k in + 3.9M cached / 14k out · time: model 3m47s · tools 4m12s · network 0m00s · engineer 0m00s · idle 0m00s · wall 7m59s · on linux-x86_64
- 2026-12-13 — round 3 (send-back from qc.md round 2): F1-F5 fixed, Q1 (a) · cost: codeo 1.1.1 · 1m · sonnet-5-5 24k in + 1.2M cached / 4k out · time: model 0m21s · tools 0m41s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m02s · on linux-x86_64
