# Speed up and split the slowest monolithic test files Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Cut the wall time of `tests/release.test.sh`, `tests/wiki.test.sh` and `tests/codeo-command.test.sh` so no single file sets a floor above 90s (`codeo-command`) or 2x faster than today (`release`, `wiki`), with every case and assertion kept and every case still isolated.

**Architecture:** Each file's cost was measured case by case (Notes of `.codeo/409/plan.md`) and is fixed where it is spent: `release` by a template repository plus a nested run that stops before its `publish` section; `wiki` by a template repository and one pristine plugin-root copy; `codeo-command` by a shared tool mirror copied with one `cp -a` and a split into six files that source one helper library. A permanent guard test keeps the split honest (every case defined is listed in exactly one file).

**Tech Stack:** bash (`set -euo pipefail`, no Python), git, `jq`, `cp -a`, the repository's own `tests/run.sh`.

**Spec:** the issue's acceptance criteria in `.codeo/409/init.md` (`## Outcome`) and the decisions Q1-Q3 in `.codeo/409/plan.md`. No reference doc: nothing here outlives the change.

## Global Constraints

- **Test-suite performance only.** No change under `.devcontainer/`, `scripts/`, `tools/`, `lib/`, `hooks/` or `skills/` (issue, out of scope). CI sharding, `tests/run.sh` scheduling and the restructuring of `tests/gnu-free.test.sh` belong to #408 and are not touched.
- **No case is dropped, renamed or weakened.** Every `t_*` function keeps its name and its body byte for byte (Task 4 proves it against `main`); every `case_desc=` block in `release.test.sh` and every function in `wiki.test.sh` stays.
- **Isolation stays.** Each case keeps its own scratch directory (`$scratch/$current` in `codeo-command`, a fresh `mktemp -d` repository in `wiki` and `release`). A template is only ever copied from, never written to by a case.
- **Plain bash.** Nothing a test needs requires Python (CONTRIBUTING.md). `cp -a` is the copy (it is in POSIX-extended use on GNU and macOS `cp`).
- **Guards that scan tests keep passing:** `tests/system-path.test.sh` (no system directory written into a `PATH` on a line of `tests/*.sh` or `tests/fixtures/*.sh`, so the new library builds its mirror through `system_mirror` from `tests/fixtures/system-mirror.sh` only), `tests/pipefail-safe.test.sh` (scans `tests/*.test.sh`, not `tests/fixtures/`; the library still follows its rule: no `producer | grep -q`), `tests/gnu-free.test.sh` (no `date -d`, `sed -i`; it also runs `release.test.sh` under BSD-style tools), `tests/sleep-ledger.test.sh`.
- **Timing claims are standalone runs on an idle machine** (acceptance criteria say "locally"). No test asserts wall time (CONTRIBUTING.md: a timing bound must sit far from the idle time), so the budgets are checked by the measuring steps and recorded in the dossier, not enforced by the suite.
- **Proof of done.** The configured suite `shell` has no `filter`, so a task's proof is its whole test command narrowed by the pattern `tests/run.sh` already takes (CONTRIBUTING.md: `bash tests/run.sh [pattern]`). Tasks with no test of their own are proved by the same command or by a named check.
- **Order.** Tasks 1 and 2 are independent; Task 3 must precede Task 4; Task 5 follows Task 4; Task 6 is last. There is no shared environment (`environment.resource` is unset), so no task carries a lease marker.
- **Documentation.** One page moves: `CONTRIBUTING.md` (its tests section) — Task 5. No page under `docs/` names these three files, and the `wiki` module is not enabled, so no wiki page moves. A `changelog.d/409.md` fragment is written in Task 5.
- **Invariants:** none configured (`.invariants` is unset).

## Review Focus

- A case that removes a tool from its own `sys/` (`rm -f "$cm_dir/sys/cmp"`, 8 sites) must never delete from a mirror another case reads: the mirror is copied per case, never linked. Pinned in Task 3.
- A helper used by cases in two output files must live in the library, not be copied: a stale second copy would drift. Pinned by Task 4's closure check (`bash -n` plus a run of every file).
- A `t_*` function defined but missing from every `cases=(` array runs nowhere and passes silently. Pinned by Task 3's guard test, which fails on exactly that.
- A template copied with `cp -a` keeps the repository's remote URL pointing at the template: both `new_repo` and `new_release_repo` must repoint `origin` at the copy's own bare repository. Pinned in Tasks 1 and 2 by a case that pushes and checks the copy's origin, not the template's.
- The nested `release` run must still end with the line `all cases passed`, exit 0, when it stops early. Pinned by the existing `release_tests_survive_a_release` assertions (Task 1).

```mermaid
flowchart LR
    A[tests/codeo-command.test.sh<br/>364 cases, ~376s] -->|Task 3| L[tests/fixtures/codeo-command-lib.sh<br/>cm_setup, cm_run, shared helpers]
    L -->|Task 4| F1[codeo-command.test.sh: core]
    L --> F2[-rm]
    L --> F3[-check]
    L --> F4[-go-done-serve]
    L --> F5[-update]
    L --> F6[-update-2]
    G[codeo-command-cases.test.sh<br/>every case listed once] -.guards.-> F1 & F2 & F3 & F4 & F5 & F6
```

## File Structure

| File | Change | Responsibility |
|---|---|---|
| `tests/release.test.sh` | modify | template repository in `new_release_repo`; nested run ends before `# ---- publish` |
| `tests/wiki.test.sh` | modify | template repository in `new_repo`; one pristine plugin-root copy; cheaper bulk file creation |
| `tests/fixtures/codeo-command-lib.sh` | create | `fail`, scratch and shared tool mirror, `cm_setup`, `cm_run`, every helper used by more than one of the six files |
| `tests/codeo-command.test.sh` | modify | the core cases (usage, help, home, issue, shell, list, lookup, bootstrap and the rest) |
| `tests/codeo-command-rm.test.sh` | create | the `t_rm_*` cases and the helpers only they use |
| `tests/codeo-command-check.test.sh` | create | the `t_check_*` cases and their helpers |
| `tests/codeo-command-go-done-serve.test.sh` | create | the `t_go_*`, `t_done_*` and `t_serve_*` cases and their helpers |
| `tests/codeo-command-update.test.sh`, `tests/codeo-command-update-2.test.sh` | create | the `t_update_*` cases, first half and second half in their present order |
| `tests/codeo-command-cases.test.sh` | create | guard: every `t_*` function of `tests/codeo-command*.test.sh` is in exactly one `cases=(` array |
| `CONTRIBUTING.md` | modify | tests section: the six-file split, the library, the template copies |
| `changelog.d/409.md` | create | the release fragment |

Footprint file set is the table above; `tests/run.sh` needs no edit (it globs `*.test.sh`, and the library is not one).

---

### Task 1: `release.test.sh` — template repository and a nested run that stops before `publish`

**Files:**
- Modify: `tests/release.test.sh` (`new_release_repo` at line 66; the nested case at line 548; the `# ---- publish` marker at line 559)

**Interfaces:**
- Consumes: `seed_paths`, `plugin_root`, `scratch_root`, `seed_hook` (two cases set it: lines 228 and 303).
- Produces: `new_release_repo [version]` with unchanged behaviour and output (prints the new repository's path); `finish_cases` (new) prints `$failures failure(s)` and exits 1, or prints `all cases passed` and exits 0.

- [ ] **Step 1: Record the baseline.** From a clean tree run `bash tests/run.sh release` and note the wall time (about 300s solo) and that it ends `all cases passed`. Keep the number for Task 6.
- [ ] **Step 2: Write the failing check.** In the existing nested assertions of `release_tests_survive_a_release` (line 556) add `assert_contains "nested run ends before publish" "nested: stopped before publish" "$nested_out"`. Run `bash tests/run.sh release`; expected: FAIL with `want substring [nested: stopped before publish]`.
- [ ] **Step 3: Implement `finish_cases`** (a function at file level, before the first case) holding the existing closing block (`if ((failures > 0)); then echo "$failures failure(s)"; exit 1; fi; echo "all cases passed"`), and make the file's last lines call it. Then, immediately before `# ---- publish`, add `if [[ -n ${CODEO_RELEASE_TEST_NESTED:-} ]]; then echo "nested: stopped before publish"; finish_cases; fi`. Note the nested run's last line must still be `all cases passed`, so print the `nested:` line first and call `finish_cases` last.
- [ ] **Step 4: Implement the template in `new_release_repo`.** Rename the present function body to `new_release_repo_scratch` (unchanged). New `new_release_repo [version]`: when `${seed_hook:-}` is set, return `new_release_repo_scratch "$@"` (the two seed-hook cases keep today's path, because the hook's changes belong in the seed commit). Otherwise build once, lazily, `$scratch_root/release-template` and `$scratch_root/release-template.origin.git` with the same steps as `new_release_repo_scratch` (copy the seed files, the `changelog.d/9000.md` fallback, `git init -b main`, seed commit, `git clone --bare`, `remote add`, `fetch`, upstream) but **without** the final `git checkout -b release/<version>`; then each call does: `repo=$(mktemp -d "$scratch_root/repo.XXXXXX")`, `cp -a "$tpl/." "$repo/"`, `cp -a "$tpl.origin.git" "$repo.origin.git"`, `git -C "$repo" remote set-url origin "$repo.origin.git"`, `git -C "$repo" checkout -q -b "release/$version"`, prints `$repo`.
- [ ] **Step 5: Run** `bash tests/run.sh release`. Expected: `all cases passed`, wall time at most 150s solo. Then `bash tests/run.sh gnu-free`. Expected: `all cases passed`.
- [ ] **Step 6: Commit** `tests/release.test.sh` with subject `test: copy a template repository in release.test.sh and stop its nested run before publish (#409)`.

**Proof of done:** `bash tests/run.sh release` ends `all cases passed` in at most 150s on an idle machine; `bash tests/run.sh gnu-free` ends `all cases passed`.

### Task 2: `wiki.test.sh` — template repository and one pristine plugin copy

**Files:**
- Modify: `tests/wiki.test.sh` (`new_repo` at line 41; the `tar` copy at line 1722 in `fingerprint_check_names_what_agy_changed`; the 5000-file loops in `fingerprint_bounds_the_walk_of_ignored_ignore_files`, line 2830)

**Interfaces:**
- Consumes: `scratch`, `stub`, `plugin_root`.
- Produces: `new_repo` with unchanged contract (sets `repo`, `origin`, `last_tree`); `plugin_copy <dest>` (new): makes `<dest>` a fresh copy of the plugin root without `.git`, `.superpowers` and `.codeo`, building `$scratch/plugin-pristine` once on first use.

- [ ] **Step 1: Baseline.** `bash tests/run.sh wiki` solo, note the wall time (about 138s).
- [ ] **Step 2: Failing check.** Add case `new_repo_copies_a_template_and_repoints_origin` (listed in the final `for c in …` loop): call `new_repo` twice; assert the two repositories differ, that `git -C "$repo" remote get-url origin` equals the second call's own `$origin`, that `git -C "$repo" push -q origin main` succeeds, and that the first call's origin did not receive the second's push (`git -C "$first_origin" rev-parse main` unchanged). It passes on today's code; its job is to pin the isolation the template must keep. Run `bash tests/run.sh wiki`; expected: `all cases passed` (baseline for the pin).
- [ ] **Step 3: Implement the template in `new_repo`.** On first call build `$scratch/repo-template` and `$scratch/origin-template` with today's exact steps (including the `jq` write of `.codeo/config.json`), then every call does `origin=$(mktemp -d -p "$scratch")`, `repo=$(mktemp -d -p "$scratch")`, `cp -a "$tpl_origin/." "$origin/"`, `cp -a "$tpl_repo/." "$repo/"`, `git -C "$repo" remote set-url origin "$origin"`, keeps `last_tree=`.
- [ ] **Step 4: Implement `plugin_copy <dest>`** and use it at line 1722 (`rm -rf "$plug"; plugin_copy "$plug"`). The pristine copy is the `tar | tar` pipeline run once into `$scratch/plugin-pristine`; each call is `cp -a "$scratch/plugin-pristine/." "$dest/"` after `mkdir -p "$dest"`.
- [ ] **Step 5: Cheaper bulk files.** In `fingerprint_bounds_the_walk_of_ignored_ignore_files` replace the per-file `echo "$i" > …` loops by one `printf '%s\0' … | xargs -0 touch` (or brace expansion into one `touch`) per directory; file contents are not read by the fingerprint, which hashes names and stat data of ignored paths only. If any assertion in that case changes result, restore the loop for that directory and say so in the commit message.
- [ ] **Step 6: Measure.** `bash tests/run.sh wiki` solo: `all cases passed`, at most 69s. If it is above 69s, time each case as the profile did (`EPOCHREALTIME` around the `"$c"` call in a scratch copy, never committed), take the single largest remaining case that builds repositories or copies trees in a loop, and cut it with the same two techniques; repeat until under 69s; list each case touched in the commit message.
- [ ] **Step 7: Commit** `tests/wiki.test.sh` with subject `test: copy template repositories and one plugin copy in wiki.test.sh (#409)`.

**Proof of done:** `bash tests/run.sh wiki` ends `all cases passed` in at most 69s on an idle machine.

### Task 3: the shared mirror, the helper library and the guard test

**Files:**
- Create: `tests/fixtures/codeo-command-lib.sh`, `tests/codeo-command-cases.test.sh`
- Modify: `tests/codeo-command.test.sh` (still one file after this task)

**Interfaces:**
- Produces, from the library (sourced, defines functions and variables, runs nothing): `repo`, `script`, `bash_abs`, `failures`, `current`, `scratch`, `mirror`, `cm_sys_shared`, `fail`, `cm_sys`, `cm_setup <name>`, `cm_run <args…>`, and every other helper that more than one of the six final files uses (Task 4's closure rule). The sourcing file keeps its own `cases=( … )`, its loop and its closing `if ((failures > 0)); then exit 1; fi; echo "all cases passed"`.
- `cm_sys` is the only function that changes behaviour: `cm_sys_shared` (`$scratch/sys-shared`) is built once, on the library's load, from `system_mirror` and the fixed tool list that `cm_sys` holds today; `cm_sys` becomes `cp -a "$cm_sys_shared" "$cm_dir/sys"` — one fork and a private copy, so the 8 sites that `rm -f "$cm_dir/sys/<tool>"` delete from their own copy only.

- [ ] **Step 1: Write the guard** `tests/codeo-command-cases.test.sh` (same house style as `tests/gnu-free.test.sh`: `cases=( … )` array, `fail`, `all cases passed`). Case `every_case_is_listed_once`: for each `tests/codeo-command*.test.sh`, take the names of its top-level `t_*() {` functions and the names inside its `cases=(` … `)` array; fail on a defined name missing from its own array, a listed name with no definition in the same file, and a name listed in two files. Case `every_file_sources_the_library_or_is_whole`: a file that contains `source …codeo-command-lib.sh` must not define `cm_setup` or `cm_run` itself. Run it on the unsplit tree; expected: `all cases passed` (the baseline the split must keep).
- [ ] **Step 2: Extract the library.** Move into `tests/fixtures/codeo-command-lib.sh` lines 18-161 of today's file (the `source` of `system-mirror.sh`, `repo`, `script`, `bash_abs`, `failures`, `current`, `fail`, `scratch`/`trap`/`mirror`, `cm_sys`, `cm_setup`) and `cm_run` (line 163); `repo` is computed from the library's own path (`$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)`). Add `cm_sys_shared` and the one-line `cm_sys` described above. The monolith now begins `source "$(dirname "${BASH_SOURCE[0]}")/fixtures/codeo-command-lib.sh"` after `set -euo pipefail`. Keep the header comment of the monolith, adjusted to say the helpers live in the library.
- [ ] **Step 3: Run** `bash tests/run.sh codeo-command`. Expected: `all cases passed`, and `bash tests/run.sh system-path` `all cases passed` (the library builds its mirror through `system_mirror` only).
- [ ] **Step 4: Commit** the three files with subject `test: build the codeo-command tool mirror once and move the helpers to a library (#409)`.

**Proof of done:** `bash tests/run.sh codeo-command` and `bash tests/run.sh system-path` both end `all cases passed`.

### Task 4: split `tests/codeo-command.test.sh` into six files

**Files:**
- Modify: `tests/codeo-command.test.sh`, `tests/fixtures/codeo-command-lib.sh`
- Create: `tests/codeo-command-rm.test.sh`, `tests/codeo-command-check.test.sh`, `tests/codeo-command-go-done-serve.test.sh`, `tests/codeo-command-update.test.sh`, `tests/codeo-command-update-2.test.sh`

**Interfaces:**
- Consumes: the library of Task 3.
- Produces: the assignment of every case by the word after `t_`: `rm` → `-rm`; `check` → `-check`; `go`, `done`, `serve` → `-go-done-serve`; `update` → `-update` for the first 37 in their present order and `-update-2` for the last 36; everything else stays in `codeo-command.test.sh`. A helper is placed by the closure rule: used by cases of one output file only (directly or through other helpers) → that file; of two or more → the library. The measured users (Notes of the dossier): `cm_setup`, `cm_run`, `expect_usage`, `expect_call`, `expect_no_script`, `expect_refused`, `pool_stub`, `expect_no_script_but_pool`, `done_setup`, `done_run`, `cm_keychain`, `rm_stubs`, `list_stubs`, `sbx_down_stub`, `detect_down_setup`, `expect_could_not_ask`, `expect_no_docker_change`, `cm_clone` are shared; `update_codeo_body`, `update_old_version`, `upd_bytes`, `skew_project`, `check_setup`, `update_snapshot`, `update_same_everything`, `update_man`, `update_comp_bash`, `update_comp_zsh`, `adopt_command`, `adopted_setup`, `expect_branch_urls` are used by both `check` and `update` cases, so they go to the library too; the rest stay with their one file. Re-derive the list with the loop in Step 2 rather than trusting this paragraph.

- [ ] **Step 1: Failing check.** Save the pre-split file: `git show main:tests/codeo-command.test.sh > "$TMPDIR/codeo-command.orig.sh"` (outside the repository). Run `bash tests/codeo-command-cases.test.sh` with the six files named in a one-line list inside it (`expected_files=(…)`, asserted to exist): expected FAIL naming the five missing files.
- [ ] **Step 2: Split.** Write each file as: shebang and a header comment saying what it covers and `bash tests/codeo-command-<x>.test.sh`, `set -euo pipefail`, `source` of the library, its own helpers, its `t_*` functions copied unchanged, its `cases=( … )` in the original relative order, the loop `for current in "${cases[@]}"; do "$current"; done`, and the closing block. Compute the closure with: for each helper name, search each `t_*` body and each other helper's body (`awk` over `^name() {` … `^}`) for `\bname\b`, then group. Remove the moved cases and helpers from the core file and move shared helpers into the library.
- [ ] **Step 3: Prove nothing was lost.** For every `t_*` function in `$TMPDIR/codeo-command.orig.sh`, extract its text (from `^t_name() {` to the next `^}$`) and compare it to the same function in the new files: `diff` must be empty for all 364; the union of the six `cases=(` arrays must equal the original array's names in set and count (364). Print the counts. Expected: `364 364 0 differences`.
- [ ] **Step 4: Run** `bash tests/run.sh codeo-command`. Expected: all six files and the guard end `all cases passed`. Then time each file solo (`time bash tests/codeo-command-<x>.test.sh`): each at most 90s. If one is above 75s, move the largest `t_*` cases of the lightest-loaded sibling's neighbour into it by the closure rule and repeat; record the six times for Task 6.
- [ ] **Step 5: Commit** with subject `test: split codeo-command.test.sh into six files that share a helper library (#409)`.

**Proof of done:** `bash tests/run.sh codeo-command` ends `all cases passed`, the Step 3 comparison prints `364 364 0 differences`, and no file takes more than 90s solo.

### Task 5: documentation and changelog

**Files:**
- Modify: `CONTRIBUTING.md`
- Create: `changelog.d/409.md`

- [ ] **Step 1: `CONTRIBUTING.md`.** In the tests section (the paragraphs on `bash tests/run.sh [pattern]`), add: the host command's tests are six files, `tests/codeo-command*.test.sh`, sharing `tests/fixtures/codeo-command-lib.sh`, `bash tests/run.sh codeo-command` runs all six; a new case goes in the file of its command and in that file's `cases=( … )`, and `tests/codeo-command-cases.test.sh` fails a case listed nowhere; a helper two files use goes in the library. Add one line that `tests/wiki.test.sh` and `tests/release.test.sh` copy a template repository instead of running `git init` per case (a case never writes to the template), and that the nested run of `release.test.sh` stops before its `publish` section because the outer run already ran those cases. Describe what the system does; the why stays in the plan.
- [ ] **Step 2: `changelog.d/409.md`** with header lines `Config schema: unchanged`, `Shared state: none`, `Safe to bump mid-workflow: yes`, then one bullet: the three test files are faster and `codeo-command` is six files. The `tools/changelog.sh` format check is the proof.
- [ ] **Step 3: Run** `bash tests/run.sh changelog` and `bash tests/run.sh links`. Expected: `all cases passed` for both.
- [ ] **Step 4: Commit** with subject `docs: describe the split codeo-command tests and the template copies (#409)`.

**Proof of done:** `bash tests/run.sh changelog` and `bash tests/run.sh links` end `all cases passed`.

### Task 6: the whole suite, timings and load checks

**Files:** none changed unless a check fails.

- [ ] **Step 1: Shell check.** `shellcheck -x tests/fixtures/codeo-command-lib.sh tests/codeo-command*.test.sh tests/release.test.sh tests/wiki.test.sh`. Expected: no new finding against `main` (compare with the same command on a `git stash`-free checkout of `main` in a scratch worktree); fix any new one.
- [ ] **Step 2: Full suite.** `bash tests/run.sh`. Expected: `all cases passed`, with `gnu-free`, `pipefail-safe` and `sleep-ledger` among the passing files.
- [ ] **Step 3: Timings.** Solo, idle machine: record in `.codeo/409/implement.md` the before and after wall time of `release` (303s → at most 150s), `wiki` (138s → at most 69s) and each of the six `codeo-command` files (each at most 90s).
- [ ] **Step 4: Load check** (CONTRIBUTING.md): for each touched test file, `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh <pattern>` 20 times, and one full run the same way; each run ends `all cases passed`.
- [ ] **Step 5: Commit** any fix with its own subject; otherwise nothing to commit.

**Proof of done:** `bash tests/run.sh` ends `all cases passed`, and the Step 3 figures are in the implement dossier.
