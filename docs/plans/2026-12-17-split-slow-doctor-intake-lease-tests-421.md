# Split tests/doctor.test.sh and tests/intake-lease.test.sh Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** No test file left from `tests/doctor.test.sh` and `tests/intake-lease.test.sh` (or the BSD-stub wrappers that re-run them) takes more than 90s alone, with every case and assertion kept and every case still isolated.

**Architecture:** The profile (`.codeo/421/plan.md` Notes) shows no hot case in either file, so the fix is the one #409 used for `codeo-command`: cut at existing seams into parts that source one helper library, and keep a guard that proves every case still runs in exactly one part. `doctor` (213s solo) becomes three files of about 70s, `intake-lease` (127s solo) two files of about 65s, each part with its own BSD-stub wrapper.

**Tech Stack:** bash (`set -euo pipefail`, no Python), `git`, `jq`, the repository's own `tests/run.sh`.

**Spec:** the issue's acceptance criteria in `.codeo/421/init.md` (`## Outcome`) and the decisions Q1-Q5 in `.codeo/421/plan.md`. No reference doc: nothing here outlives the change.

## Global Constraints

- **Test-suite performance only.** No change under `scripts/`, `lib/`, `hooks/`, `skills/`, `tools/` or `.devcontainer/` (issue, out of scope: `scripts/doctor.sh`, `scripts/intake.sh`). CI shard count and `tests/run.sh` scheduling are not touched (#408).
- **Target (Q1a):** every file this plan produces, and every `gnu-free-*` wrapper of it, takes at most 90s alone on an idle machine. Wall times are recorded, not asserted: no test asserts wall time (CONTRIBUTING.md).
- **No case is dropped, renamed or weakened.** Every case function (`doctor`) and every `case_desc=` block (`intake-lease`) keeps its text byte for byte; Tasks 2 and 4 prove it against `main`. Assertion counts stay 532 (`|| fail`) in `doctor` and 634 (`assert_*`) in `intake-lease`.
- **Isolation stays.** `doctor` cases keep overwriting `.codeo/config.json` in their part's own scratch repository; `intake-lease` cases keep their own origin and clone (`origin_with`, `clone_of`). Nothing is shared between parts: each part is a separate process with its own `scratch_root` / `work`.
- **Library rule (Q3a, as #409):** a helper or top-level variable used by cases of one part lives in that part; used by two or more parts, in the library. The library defines functions and variables only and runs no case. The library is named `*-lib.sh` so `tests/pipefail-safe.test.sh` scans it, and builds any `PATH` through `path_without` / `system_mirror` so `tests/system-path.test.sh` stays green.
- **GNU-form scanning does not shrink (Q2a):** every `intake-lease` part is in `covered` in `tests/gnu-free.test.sh` with its own `tests/gnu-free-<part>.test.sh`, and `tests/fixtures/intake-lease-lib.sh` is scanned by `scan_for_gnu_forms` too, so the lines moved out of the test files keep being checked. `doctor` is not in `covered` today and stays out.
- **Guards that scan tests keep passing:** `tests/pipefail-safe.test.sh` (no `producer | grep -q`, `awk … exit`, `sed … q` in a new test or library), `tests/system-path.test.sh`, `tests/gnu-free.test.sh`, `tests/sleep-ledger.test.sh`, `tests/run.test.sh` (shards partition every `tests/*.test.sh`; no registration needed), and `shellcheck` over what `tools/shellcheck.sh` covers.
- **Overlap (Q4a):** #410 (Backlog, no branch) will add cases to `tests/doctor.test.sh`; it re-homes them into the part their name fits, and `tests/doctor-cases.test.sh` fails if one is left unlisted. Nothing here for it to wait on.
- **Order.** Tasks 1-2 (`doctor`) and Tasks 3-4 (`intake-lease`) are independent of each other; Task 5 follows both; Task 6 is last. There is no shared environment (`environment.resource` is unset), so no task carries a lease marker, and no task runs on the engineer's host.
- **Proof of done.** The configured suite `shell` has no `filter`, so a task's proof is `bash tests/run.sh <pattern>` (CONTRIBUTING.md), narrowed by file name, plus the named measuring or comparison command.
- **Documentation.** One page moves: `CONTRIBUTING.md` (its tests section) — Task 5. No page under `docs/` names these files and the `wiki` module is off, so no wiki page moves. Three comments naming `tests/doctor.test.sh` are corrected in Task 5; `changelog.d/421.md` is written there too.
- **Invariants:** none configured.

## Review Focus

- A function or top-level variable left behind in one part but used by another (`doctor`: `reg`, `plugin_version`, `path_without_names`, `plugin_allow_row`; `intake-lease`: `fresh_env`, `wait_since`, `lease_on`, `real_date`, `real_git`, `old`) fails at run time only in the case that uses it. Pinned by Tasks 2 and 4: `bash -n` is not enough; each part is run to the end.
- A `doctor_*` function defined but missing from its part's `cases=( … )` runs nowhere and passes silently. Pinned by the Task 1 guard, which fails on exactly that.
- Environment a case exports and never unsets (`image_project` exports `CODEO_DOCKERENV`, `CODEO_CMD_MODE`, `CODEO_IMAGE_*`; `intake-lease` `PATH`, `HOOK_*`, `intake`) used to leak into the next case of the *same* file; a cut can move the next case into a different process. Harmless, but the order inside each part is the original order, and Task 2 and 4's runs prove each part passes alone.
- `gnu-free-run.sh`'s check `grep -Fq "gnu_free_run intake-lease"` is also a substring of `gnu_free_run intake-lease-steal`; each wrapper is its own file, so each is checked in its own file. Pinned by Task 4 running `bash tests/run.sh gnu-free`.
- The BSD-stub cases (`no_gnu_date_*`, the last `intake-lease` section) must stay in a part that is a `covered` suite. Pinned by Task 4: they land in `intake-lease-steal`, and its wrapper runs it.

```mermaid
flowchart LR
    D[tests/doctor.test.sh<br/>205 cases, 213s] -->|Task 1| DL[tests/fixtures/doctor-lib.sh<br/>gh stub, run, fail, sync_origin, shared helpers]
    DL -->|Task 2| D1[doctor.test.sh ~68s]
    DL --> D2[doctor-2.test.sh ~70s]
    DL --> D3[doctor-3.test.sh ~75s]
    DG[doctor-cases.test.sh] -.guards.-> D1 & D2 & D3
    I[tests/intake-lease.test.sh<br/>~166 cases, 127s] -->|Task 3| IL[tests/fixtures/intake-lease-lib.sh<br/>stubs, repo builders, run_full, shared helpers]
    IL -->|Task 4| I1[intake-lease.test.sh ~60s]
    IL --> I2[intake-lease-steal.test.sh ~68s]
    IG[intake-lease-cases.test.sh] -.guards.-> I1 & I2
    I1 --> W1[gnu-free-intake-lease.test.sh]
    I2 --> W2[gnu-free-intake-lease-steal.test.sh]
```

## File Structure

| File | Change | Responsibility |
|---|---|---|
| `tests/fixtures/doctor-lib.sh` | create | lines 1-152 of today's `doctor.test.sh` (scratch repository, `HOME`, `gh` stub, `PATH`, `fail`, `sync_origin`, `run`) and every helper or top-level variable used by more than one part |
| `tests/doctor.test.sh` | modify | cases at definition lines 153-857 (rulesets, wiki, agy, board, suites, unusable config) |
| `tests/doctor-2.test.sh` | create | cases at 858-1559 (parallel reads, overlays, superpowers, codename, priority labels, containers and image, plugin pin, the start of plugin-allow) |
| `tests/doctor-3.test.sh` | create | cases at 1560-2307 (the rest of plugin-allow, markdown, git identity, config keys, host service, tools, gate) |
| `tests/doctor-cases.test.sh` | create | guard (Q3a): every top-level function of a part is a listed case or a declared helper, listed once across the parts |
| `tests/fixtures/intake-lease-lib.sh` | create | lines 11-282 of today's `intake-lease.test.sh` and every mid-file helper used by both parts |
| `tests/intake-lease.test.sh` | modify | sections from `# --- list` to `# --- the queue is ordered …` (lines 283-1577) |
| `tests/intake-lease-steal.test.sh` | create | sections from `# --- lease steal` to the end (1578-2468), including the BSD-stub cases |
| `tests/intake-lease-cases.test.sh` | create | guard (Q3a): no `case_desc=` literal in two parts, no part redefines a library function, every part sources the library |
| `tests/gnu-free.test.sh` | modify | `covered` gains `intake-lease-steal`; new `libs=(intake-lease-lib)` scanned from `tests/fixtures/<name>.sh` |
| `tests/gnu-free-intake-lease-steal.test.sh` | create | the 7-line wrapper, `gnu_free_run intake-lease-steal` |
| `tests/weights.tsv` | modify | measured rows for every file above and its wrappers |
| `CONTRIBUTING.md` | modify | tests section: the two splits and their guards |
| `tests/init.test.sh`, `tests/rulesets.test.sh`, `tests/devcontainer.test.sh` | modify | one comment each names the part that now holds the cases |
| `changelog.d/421.md` | create | the release fragment |

The cut points (858, 1560; 1578) come from the profile; Tasks 2 and 4 move one if a part measures above 75s.

---

### Task 1: `doctor` — library and guard, still one file

**Files:**
- Create: `tests/fixtures/doctor-lib.sh`, `tests/doctor-cases.test.sh`
- Modify: `tests/doctor.test.sh`

**Interfaces:**
- Produces: the library, sourced, defining functions and variables and running nothing: `plugin_root`, `script`, `work`, the `gh` stub and `PATH`, `fail`, `healthy`, `pinned`, `base_json`, `origin_head_unset`, `sync_origin`, `run`. `plugin_root` comes from the library's own path (`$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)`). The library keeps the `trap 'rm -rf "$work"' EXIT`, the `cd "$work/repo"` and the `export HOME`; each part's own `cases=( … )` array (one name per line, definition order inside the part's loop order) and `for c in "${cases[@]}"; do "$c"; done` stay in the part.
- Guard contract (Task 2 relies on it): in each file named in `parts=(doctor.test.sh doctor-2.test.sh doctor-3.test.sh)`, `cases=(` … `)` and `helpers=(` … `)` list one function name per line.

- [ ] **Step 1: Write the failing guard** `tests/doctor-cases.test.sh` in the house style of `tests/codeo-command-cases.test.sh` (`cases=( … )` array, `fail`, `all cases passed`). Cases: `the_three_parts_exist` (each of `parts` is a file); `every_function_is_a_case_or_a_declared_helper` (every `^name() {` in a part is in that part's `cases=(` or `helpers=(` array; a listed name with no definition in the same part also fails); `every_case_is_listed_once` (`sort | uniq -d` over the `cases` arrays of all parts is empty); `every_part_sources_the_library` (each part has `source …doctor-lib.sh`, and defines none of `fail`, `run`, `sync_origin`). Use `sed -n '/^cases=($/,/^)$/p'` as the model.
- [ ] **Step 2: Run** `bash tests/run.sh doctor-cases`. Expected: FAIL naming `doctor-2.test.sh` and `doctor-3.test.sh` as missing.
- [ ] **Step 3: Extract the library.** Move lines 10-152 of `tests/doctor.test.sh` into `tests/fixtures/doctor-lib.sh` (header comment: sourced, defines, runs nothing); `tests/doctor.test.sh` starts `source "$(dirname "${BASH_SOURCE[0]}")/fixtures/doctor-lib.sh"` after `set -euo pipefail`. Convert the single `for c in a b c …; do` line of the file to `cases=(` one name per line `)` and `for c in "${cases[@]}"; do "$c"; done`, with the same names in the same order; add `helpers=( … )` listing the 19 helper functions that remain in the file (`codename_line`, `image_project`, `image_cleanup`, `containers_project_with_pin`, `plugin_allow_row`, `make_tag_repo`, `path_without_names`, `plugin_allow_origin_setup`, `keys_line`, `hs_stub`, `hs_run`, `hs_cleanup`, `tools_run`, `tools_config`, `gate_run`, `gate_cfg`; `fail`, `sync_origin` and `run` move to the library). Temporarily set the guard's `parts` to the one file; it must pass.
- [ ] **Step 4: Prove nothing moved.** `bash tests/run.sh doctor` and `bash tests/run.sh pipefail-safe system-path` end `all cases passed`; `git diff --stat main -- tests/doctor.test.sh` shows only the removed lines 10-152 and the loop rewrite.
- [ ] **Step 5: Commit** the three files with subject `test: move the doctor test helpers to a library and guard its case list (#421)`.

**Proof of done:** `bash tests/run.sh doctor pipefail-safe system-path` ends `all cases passed` (each file prints it).

### Task 2: split `doctor` into three parts

**Files:**
- Modify: `tests/doctor.test.sh`, `tests/fixtures/doctor-lib.sh`, `tests/doctor-cases.test.sh`
- Create: `tests/doctor-2.test.sh`, `tests/doctor-3.test.sh`

**Interfaces:**
- Consumes: the Task 1 library and guard.
- Produces: each part is `#!/usr/bin/env bash`, a header comment naming what it covers and how to run it, `set -euo pipefail`, `source …/fixtures/doctor-lib.sh`, its private helpers and top-level variables, its cases, `helpers=( … )`, `cases=( … )`, the loop, `echo "all cases passed"`.

- [ ] **Step 1: Failing check.** Save the original with `git show main:tests/doctor.test.sh > "$TMPDIR/doctor.orig.sh"` (outside the repository), then restore the guard's `parts` to the three files. `bash tests/run.sh doctor-cases` must FAIL on the two missing files.
- [ ] **Step 2: Split at the seams.** `doctor.test.sh` keeps cases defined before the comment at original line 858; `doctor-2.test.sh` takes 858-1559; `doctor-3.test.sh` takes 1560-2307. Each case function is copied unchanged and listed in the part's `cases=( … )` in its original relative order of the old loop. Place each helper and top-level variable by the closure rule: for every helper name and every top-level assignment (`reg`, `plugin_version`, the `sshbin` stub), search every case body and every other helper body for it with `awk` over `^name() {` … `^}`; one part → that part, two or more → `tests/fixtures/doctor-lib.sh`. Re-derive the list with that loop rather than trusting a guess (the measured candidates for the library: `path_without_names`, `plugin_allow_row`, `make_tag_repo`, `plugin_version`).
- [ ] **Step 3: Prove nothing was lost.** For every function in `$TMPDIR/doctor.orig.sh` extract its text (`^name() {` to the next `^}$`) and require it identical, by `diff`, to the same function in the new files; require the union of the three `cases=( … )` arrays to equal the original loop's 205 names in set and count, and `grep -c '|| fail'` over the parts and the library, summed, to equal 532. Print `205 205 532 0 differences`.
- [ ] **Step 4: Run and time.** `bash tests/run.sh doctor` ends `all cases passed` for all four files (three parts and the guard); then `time bash tests/doctor.test.sh`, `time bash tests/doctor-2.test.sh`, `time bash tests/doctor-3.test.sh`, each at most 90s alone. If one is above 75s, move the cut to the next comment boundary that evens them (the comments sit at original lines 930, 1048, 1146, 1317, 1442, 1462, 1649, 1789, 1954) and repeat Steps 3-4. Record the three times for Task 6.
- [ ] **Step 5: Commit** with subject `test: split doctor.test.sh into three files that share a helper library (#421)`.

**Proof of done:** `bash tests/run.sh doctor` ends `all cases passed` for each file, the Step 3 comparison prints `205 205 532 0 differences`, and no part takes more than 90s alone.

### Task 3: `intake-lease` — library and guard, still one file

**Files:**
- Create: `tests/fixtures/intake-lease-lib.sh`, `tests/intake-lease-cases.test.sh`
- Modify: `tests/intake-lease.test.sh`, `tests/gnu-free.test.sh`

**Interfaces:**
- Produces: the library, sourced, defining functions and variables and running no case: everything of lines 11-282 (`intake`, `scratch_root` and its `trap`, `HOME`, the stubs `gh`, `lands_bin/git`, `hook.sh`, `change.sh`, the config builders, `stub_plugin`/`stub_intake`/`real_intake`, `failures`, `case_desc`, `assert_eq`, `assert_contains`, `assert_not_contains`, `assert_matches`, `fresh_repo`, `origin_with`, `clone_of`, `run_full` and its siblings), with `plugin_root` computed from the library's path, plus every mid-file helper used by two parts (Task 4 fixes the list). The closing block (`if ((failures)); then echo "$failures case(s) failed"; exit 1; fi; echo "all cases passed"`) stays in each part.
- `tests/gnu-free.test.sh` gains `libs=(intake-lease-lib)` and, in `scan_for_gnu_forms`, a loop over `libs` that reads `tests/fixtures/$f.sh` with the same pattern, comment skip and `gnu-free: ok` exemption as the `covered` loop, reporting `tests/fixtures/$f.sh:$n holds a GNU-only form`.

- [ ] **Step 1: Failing tests.** In `tests/intake-lease-cases.test.sh` (the `cases=( … )` house style) write `the_parts_exist` (`parts=(intake-lease.test.sh intake-lease-steal.test.sh)`), `no_case_desc_is_in_two_parts` (the literal text of every `case_desc="…"` line, compared across parts with `sort | uniq -d`; a repeat inside one part is allowed), `every_part_sources_the_library` and `no_part_redefines_a_library_function` (every `^name() {` of the library is absent from the parts). In `tests/gnu-free.test.sh` add the case `the_intake_lease_library_is_scanned` (listed in its `cases=( … )`), which fails unless `libs` contains `intake-lease-lib` and `tests/fixtures/intake-lease-lib.sh` exists; the scan loop over `libs` is what `scan_for_gnu_forms` then runs. Run `bash tests/run.sh intake-lease-cases gnu-free`; expected: FAIL (`intake-lease-steal.test.sh` missing; library missing).
- [ ] **Step 2: Extract the library** from lines 11-282 of `tests/intake-lease.test.sh`, and `source` it in the test after `set -euo pipefail`. Keep the header comment of the test. Do the `gnu-free.test.sh` edit above. Temporarily set the guard's `parts` to the one file.
- [ ] **Step 3: Run.** `bash tests/run.sh intake-lease gnu-free pipefail-safe system-path` ends `all cases passed` for each file (the BSD-stub run `gnu-free-intake-lease` takes the full file time still).
- [ ] **Step 4: Commit** with subject `test: move the intake-lease test helpers to a library and scan it for GNU forms (#421)`.

**Proof of done:** `bash tests/run.sh intake-lease gnu-free pipefail-safe system-path` ends `all cases passed` for each file.

### Task 4: split `intake-lease` into two parts, each with a BSD-stub wrapper

**Files:**
- Modify: `tests/intake-lease.test.sh`, `tests/fixtures/intake-lease-lib.sh`, `tests/intake-lease-cases.test.sh`, `tests/gnu-free.test.sh`
- Create: `tests/intake-lease-steal.test.sh`, `tests/gnu-free-intake-lease-steal.test.sh`

**Interfaces:**
- Consumes: the Task 3 library, guard and `libs`.
- Produces: `covered=(inflight intake-lease intake-lease-steal qc-verdict dossier-check release)`; `tests/gnu-free-intake-lease-steal.test.sh` is the same seven lines as `tests/gnu-free-intake-lease.test.sh` with the suite name `intake-lease-steal`.

- [ ] **Step 1: Failing check.** Save `git show main:tests/intake-lease.test.sh > "$TMPDIR/intake-lease.orig.sh"` (outside the repository), restore the guard's `parts` to both files, add `intake-lease-steal` to `covered` and run `bash tests/run.sh intake-lease-cases gnu-free`; expected: FAIL (the part file and its wrapper are missing).
- [ ] **Step 2: Split.** `intake-lease.test.sh` keeps from `# --- list` through the section `# --- the queue is ordered by what origin accepted …`; `intake-lease-steal.test.sh` takes from `# --- lease steal ---` (original line 1578) to the end. Case text is moved unchanged. Place each mid-file helper and top-level variable by the closure rule used in Task 2 (search every case block and helper body of both parts): the measured shared ones are `fresh_env`, `wait_since`, `lease_on`, `real_date`, `real_git`, `refuse_intake`, `clock_ahead`, `clock_reset`; `steal_world`, `age_lease`, `steal`, `stolen_files`, `old` go to the steal part, and `saved_path` assignments stay where they are. Each part ends with the closing block. Create the wrapper.
- [ ] **Step 3: Prove nothing was lost.** Remove the helper definitions from the original and from the concatenation of the two parts' case regions (an `awk` over `^name() {` … `^}`), then `diff` the two remainders: it must be empty; and print `grep -c 'case_desc='`, `grep -cE '^\s*assert_'` and `grep -c 'run_full '`, each summed over the two parts and the library, each equal to the original's (167, 634, 330). Print `167 634 330 0 differences`.
- [ ] **Step 4: Run and time.** `bash tests/run.sh intake-lease gnu-free` ends `all cases passed` for every file (both parts, the guard, both wrappers, `gnu-free`); then `time bash tests/intake-lease.test.sh`, `time bash tests/intake-lease-steal.test.sh`, `time bash tests/gnu-free-intake-lease.test.sh`, `time bash tests/gnu-free-intake-lease-steal.test.sh`, each at most 90s alone. If a part is above 75s, move the cut to the neighbouring banner and repeat Steps 3-4. Record the four times for Task 6.
- [ ] **Step 5: Commit** with subject `test: split intake-lease.test.sh into two files, each with a BSD-stub wrapper (#421)`.

**Proof of done:** `bash tests/run.sh intake-lease gnu-free` ends `all cases passed` for each file, the Step 3 comparison prints `167 634 330 0 differences`, and no part or wrapper takes more than 90s alone.

### Task 5: weights, documentation and changelog

**Files:**
- Modify: `tests/weights.tsv`, `CONTRIBUTING.md`, `tests/init.test.sh`, `tests/rulesets.test.sh`, `tests/devcontainer.test.sh`
- Create: `changelog.d/421.md`

- [ ] **Step 1: Weights.** Measure the files that `tests/weights.tsv` calls "8 files at once on 8 cores": `printf '%s\n' tests/doctor.test.sh tests/doctor-2.test.sh tests/doctor-3.test.sh tests/intake-lease.test.sh tests/intake-lease-steal.test.sh tests/gnu-free-intake-lease.test.sh tests/gnu-free-intake-lease-steal.test.sh tests/release.test.sh | xargs -P 8 -I{} bash -c 'TIMEFORMAT="{} %R"; time bash {} >/dev/null'`. Replace the `doctor`, `intake-lease` and `gnu-free-intake-lease` rows and add rows for the four new test files and the new wrapper, as whole seconds, in the table's tab format; update the date in the header line. (`tests/doctor-cases.test.sh` and `tests/intake-lease-cases.test.sh` are a second or two; they need no row.)
- [ ] **Step 2: `CONTRIBUTING.md`.** In the tests section, after the host-command and wiki paragraphs, add one paragraph: `doctor` is `tests/doctor.test.sh`, `tests/doctor-2.test.sh`, `tests/doctor-3.test.sh` sharing `tests/fixtures/doctor-lib.sh`; `intake-lease` is `tests/intake-lease.test.sh` and `tests/intake-lease-steal.test.sh` sharing `tests/fixtures/intake-lease-lib.sh`; each part has a case guard (`tests/doctor-cases.test.sh`: a function in a part is in its `cases=( … )` or `helpers=( … )` array, once; `tests/intake-lease-cases.test.sh`: no `case_desc=` in two parts, no library function redefined); a new `doctor` case goes in the part its name fits and in that array; a new `intake-lease` case goes in the part of its section; a helper two parts use goes in the library; each `intake-lease` part has a `tests/gnu-free-<part>.test.sh` and the library is scanned for GNU forms by `tests/gnu-free.test.sh`. Edit line 37's "the five suites" to "the six suites".
- [ ] **Step 3: Comments.** `tests/init.test.sh:38` names `tests/doctor-2.test.sh` (the image row), `tests/rulesets.test.sh:193` names `tests/doctor.test.sh` (it holds the ruleset cases, unchanged), `tests/devcontainer.test.sh:683` names `tests/doctor-2.test.sh` and `tests/doctor-3.test.sh` (the plugin-allow cases). Check each against where the named cases landed in Task 2 before editing.
- [ ] **Step 4: Fragment** `changelog.d/421.md`: header lines `Config schema: unchanged`, `Shared state: none`, `Safe to bump mid-workflow: yes`, a blank line, then one bullet saying the doctor and intake-lease tests are split into several files that share a library, so `bash tests/run.sh` finishes sooner, with no change for users of codeo.
- [ ] **Step 5: Run** `bash tests/run.sh changelog run` and `bash tools/shellcheck.sh`; the first ends `all cases passed` for each file, the second exits 0.
- [ ] **Step 6: Commit** with subject `docs: document the doctor and intake-lease splits, refresh weights, add the changelog fragment (#421)`.

**Proof of done:** `bash tests/run.sh changelog run` ends `all cases passed` and `bash tools/shellcheck.sh` exits 0.

### Task 6: the whole suite, timings and load checks

**Files:** none changed unless a check fails.

- [ ] **Step 1: Before and after.** Write the table to the implement dossier: file, before (213s `doctor`, 127s `intake-lease`, 124s `gnu-free-intake-lease`, all alone, from `.codeo/421/plan.md` Notes), after (the Task 2 and 4 times).
- [ ] **Step 2: Load check (CONTRIBUTING.md).** For each touched or new test file that is a test (`doctor`, `doctor-2`, `doctor-3`, `intake-lease`, `intake-lease-steal`, both `gnu-free-intake-lease*`, both guards, `gnu-free`): `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh <name>` 20 times; every run ends `all cases passed`. A failure that appears only here is a timing assumption inside a moved case; fix it in the case's part and say which case.
- [ ] **Step 3: Full suite.** `bash tests/run.sh` ends `all cases passed`, and once more as `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh`. `bash tests/run.sh --list` shows every new file.

**Proof of done:** `bash tests/run.sh` ends `all cases passed`, the Step 2 loops are all green, and the before/after table is in the implement dossier.
