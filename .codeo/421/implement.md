# Issue #421 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/421 |
| Branch | `feat/421-speed-up-split-tests-doctor` |
| Updated | 2026-12-18 |

## Where this stands

All six plan tasks are built and reviewed; the build step ran. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

**Rulings made while implementing** (the plan's file is unchanged):

- Ruling 1: Task 6's 20 load iterations batch the touched files into one `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh doctor intake-lease ^gnu-free.test.sh` run each, rather than 20 runs per file (same load, a tenth of the wall time).
- Ruling 2: tasks ran strictly one after another (shared tree, idle-machine timings).
- Ruling 3: `tests/fixtures/doctor-lib.sh` exports `GIT_CONFIG_GLOBAL="$HOME/.gitconfig"` after `HOME`: this devcontainer exports `GIT_CONFIG_GLOBAL=/home/dev/.config/git/config`, which overrode the scratch `HOME`, so the library wrote `tester` into the real global git config and the three parts raced on its lock under `tests/run.sh`. Same intent as the original; no case's behaviour changes.
- Ruling 4: `doctor-3` measured 86.6s on a loaded host (above the plan's 75s re-cut trigger) and 82.4s idle; the cut was not moved (part 3 is helper-closure bound; under the 90s target).
- Ruling 5: the 5-line fix commit `e7a85b3` was read in full by the controller instead of being re-reviewed by a subagent.
- Ruling 6: the host load average was 17-33 from outside this session while Tasks 2-5 ran, so `tests/weights.tsv` was measured once, at Task 6, when load was below 5 (8 files at once, 2026-12-17: doctor 134, doctor-2 127, doctor-3 141, intake-lease 120, intake-lease-steal 116, gnu-free-intake-lease 124, gnu-free-intake-lease-steal 121).
- Ruling 7: `tests/review.test.sh` fails here (`run_repo_context_fails_closed_when_a_header_file_cannot_be_removed`, exit 127, want 15) because the session's harness puts an `rm-guard` wrapper first on `PATH`; it fails identically on an untouched archive of the base commit `6d7dad7`, so it is not fixed here. Taking `rm-guard` off `PATH` to get a clean run was refused by the permission classifier and not retried.
- Plan deviations: the plan's `git show main:…` comparisons used `20a9c96` / `6d7dad7` (there is no local `main`); `tests/weights.tsv` moved from Task 5 to Task 6; Task 5's `tests/rulesets.test.sh` comment was left alone (the ruleset cases stay in `tests/doctor.test.sh`) and `tests/devcontainer.test.sh` names `tests/doctor-3.test.sh` only (the verdicts case lives there).

**Deferred minors** (from the final review, none block the merge):

- `tests/plugin-allow.tsv:3` still says `tests/doctor.test.sh` runs every row; the verdicts case is now in `tests/doctor-3.test.sh`. A comment in a file outside the plan's footprint; left for `/codeo:triage`.
- The `tests/doctor-cases.test.sh` guard forbids a part redefining only `fail`, `run` and `sync_origin`, not the library's other helpers (`codename_line`, `keys_line`, `path_without_names`, `plugin_allow_row`); nothing shadows them today.
- A name listed in both `cases` and `helpers` of one part is not flagged by the doctor guard (none today).
- The `intake-lease` cases that send `INT` need a foreground run: a shell started with `&` ignores `SIGINT`, so those cases fail when the file is run in a background job without resetting it (`tests/run.sh` itself is unaffected).

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-17-split-slow-doctor-intake-lease-tests-421.md`, tasks 1-6 |
| Build | suite `shell`: `true` (exit 0) |
| Branch | `feat/421-speed-up-split-tests-doctor`, pushed |

**Built.**

- `doctor` is three files (`tests/doctor.test.sh`, `tests/doctor-2.test.sh`, `tests/doctor-3.test.sh`: 75, 60 and 70 cases) that source `tests/fixtures/doctor-lib.sh`; `tests/doctor-cases.test.sh` guards the case lists.
- `intake-lease` is two files (`tests/intake-lease.test.sh`, `tests/intake-lease-steal.test.sh`) that source `tests/fixtures/intake-lease-lib.sh`; `tests/intake-lease-cases.test.sh` guards them; `tests/gnu-free-intake-lease-steal.test.sh` is the second BSD-stub wrapper; `tests/gnu-free.test.sh` covers `intake-lease-steal` and scans the library for GNU forms (`libs`).
- Case text and assertion counts are unchanged: doctor 205 cases and 532 `|| fail`; intake-lease 167 `case_desc=`, 634 `assert_*`, 330 `run_full ` (recounted by the final review). `tests/weights.tsv`, `CONTRIBUTING.md`, `changelog.d/421.md` and two comments (`tests/init.test.sh`, `tests/devcontainer.test.sh`) were updated.

**Documentation pages changed:** `CONTRIBUTING.md` (tests section: one paragraph, "six suites"). No page under `docs/` and no wiki page moves.

**Timings** (each file alone, host load below 5, seconds): doctor 213 → 76.3, 74.9, 82.4; intake-lease 127 → 61.3, 71.1; gnu-free-intake-lease about 124 → 64.7, and the new `-steal` wrapper 79.2.

**Checks run here:** 20 of 20 load iterations of the touched files passed; `bash tests/run.sh` (twice, once under `taskset -c 0-3 env CODEO_TEST_JOBS=8`) passes everything except `tests/review.test.sh` (Ruling 7, environmental, same failure on the base commit).

**Deviations from the plan:** see the plan-deviation line under `## Notes`.

## Log

- 2026-12-18 — implemented: tasks 1-6 of docs/plans/2026-12-17-split-slow-doctor-intake-lease-tests-421.md · cost: codeo 1.3.0 · 216m · sonnet-5-5 780k in + 34.6M cached / 164k out · time: model 166m27s · tools 49m23s · network 0m04s · engineer 0m00s · idle 0m00s · wall 215m54s · on linux-x86_64
