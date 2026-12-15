# Fix the red macOS CI job Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The `macos` CI job (`bash tests/mac-check.sh`) is green and finishes in at most 15 minutes, with no case that stays in its list using a GNU-only tool or flag.

**Architecture:** Three separate causes, found in the logs of CI runs 49220957513, 49275722033, 49308782576 and 49323078286: (1) `sed -i` without a suffix in `tests/serve.test.sh` (reached by `serve-portable`) and in `tests/cmd-mode.test.sh`; (2) on macOS the stubbed `mktemp -d` does not use the `TMPDIR` the test hands the script, so `cm_calls` in `tests/cmd-mode.test.sh` does not recognise the export directory and eight cases compare unequal; (3) `mac-check.sh` runs eleven patterns one after another, five test files twice (the `gnu-free` pattern already selected the `gnu-free-<suite>` wrappers that `inflight`, `intake`, `qc-verdict`, `dossier-check` and `release` select again), each in its own `tests/run.sh` call, so a three-core runner idles. The fix is in the tests and the runner: `tests/run.sh` takes several patterns and runs the union of files once, in parallel; `mac-check.sh` makes one call. `ci.yml` keeps `timeout-minutes: 30`. A draft pull request is opened first, because the `macos` job only runs for a pull request or a push to `main`, so it is the only way to see the next macOS failure while implementing.

**Tech Stack:** bash (3.2-compatible test code), `gh`, GitHub Actions `macos-latest`.

**Spec:** issue #427 and `.codeo/427/plan.md` (Q1-Q5 answered). No separate reference doc: the decisions are small and recorded in `CONTRIBUTING.md` (Task 9).

## Global Constraints

- **Timeout (Q1).** One `tests/run.sh` call with every pattern; `tests/run.sh` gains multi-pattern support. `timeout-minutes` stays 30. "Comfortably below" is a `macos` job wall time of at most 900 seconds on the pull request's run, read from the job's `startedAt` and `completedAt`. The runner's speed varied by 2x across the four runs, so Task 8 reads the number from the run, never an estimate. If the first green run is over 900 seconds, Task 8 trims the list (or raises `timeout-minutes`) and says which.
- **#434 waits (Q2).** `tests/review.test.sh` is not added to the list and `scripts/review.sh` is not touched.
- **Proof on the pull request's `macos` job (Q3, Q4).** Nothing here runs macOS. Task 1 opens a draft pull request, so every push to the branch runs `macos`; Task 8 reads each result with `gh` and fixes the next failure. `/codeo:qc` grades criteria 1 and 3 from that run. The runner can carry GNU tools a stock Mac lacks (its `sha256sum` ran), so a green job does not prove stock macOS by itself; criterion 4 is held by the static scan of Task 4.
- **Task 1 is outward-facing.** Opening the pull request was approved at Q4 (answer: "Open a draft PR (gh pr create --draft) as task 1"). The engineer marks it ready for review and refreshes its body after `/codeo:close` archives the dossier; `/codeo:close` takes the pull request on its first-open-resumed path. This plan never marks it ready and never merges.
- **Test code only, no product change.** `.devcontainer/codeo-container.sh` and `.devcontainer/codeo-serve.sh` stay as they are: their own `shasum` fallbacks and use of the system temp directory are not defects.
- **Bash 3.2 for test code that runs on the Mac.** `tests/cmd-mode.test.sh`, `tests/serve.test.sh`, `tests/serve-portable.test.sh` and `tests/mac-check.sh` run under Homebrew bash, but the stubs they build run the scripts under test, so new test code uses no `mapfile`, `declare -A` or `${var,,}`. In-place edits go through `edit_in_place`, hashes through `sha256_of` / `sha256_text` (`tests/portable-helpers.sh`).
- **Invariants.** None configured. **Documentation.** One page moves: `CONTRIBUTING.md`'s `## Shellcheck and the macOS job` paragraph (Task 9), plus the fragment `changelog.d/427.md`. No wiki module, and no other `docs/` page describes `mac-check.sh` (searched).
- **Order and lease.** No shared environment: no `Needs lease:` task, no task runs on the engineer's host. Every task is proved in this checkout except Task 8, whose proof is the pull request's `macos` run.
- **Proof form.** The suite config's `shell` suite has no single-test `filter`; `bash tests/run.sh <pattern>` (the runner's own file filter) is the per-task proof, and Task 9 ends with the whole suite.
- **Beside #405 (Q5).** #405's footprint also lists `tests/cmd-mode.test.sh`. Both proceed; whichever merges second rebases. Task 1's pull request body says so, and Task 5 keeps its edits to the stub setup, `cm_calls`, the one `sed -i`, the hash lines and one marker comment, so the conflict hunks stay few. If #405 merges first, Task 5 is re-applied on top of it before pushing.
- **Not in scope.** `pins.sh` `shasum` fallback and `wc` padding (#398); `review.test.sh` in the list (#434).

## Review Focus

- A pattern that selects nothing makes `tests/run.sh` exit 1 and name it, so a rename cannot turn a suite into "ran nothing, ok". (Tasks 2, 7)
- A file selected by two patterns runs once. (Task 2)
- On Linux the `cmd-mode` stub `mktemp` now ignores `TMPDIR` like macOS does, so the eight failures reproduce here before the fix. (Task 5)
- After the fixes no `sed -i`, `date -d` or piped `sha256sum` is left in the three test files. (Tasks 4-6)
- A case that still fails after three read-and-fix rounds leaves the list with the reason beside the entry and its own issue, rather than keeping the job red. (Task 8)

```mermaid
flowchart LR
    T1[Task 1: draft PR] --> T2[Tasks 2-7: fixes, each proved on Linux]
    T2 --> P[push: macos job runs on the PR]
    P --> R{green and under 900 s?}
    R -- no, next failure --> F[Task 8: fix or remove with reason, max 3 rounds]
    F --> P
    R -- yes --> D[Task 9: docs, changelog, full suite]
```

## File Structure

| File | Change |
|---|---|
| `tests/run.sh` | modify: several patterns, union, dedupe, each must match |
| `tests/run.test.sh` | modify: cases for the above |
| `tests/portable-helpers.sh` | modify: `sha256_text <string>` |
| `tests/portable-time.test.sh` | modify: a case for `sha256_text` |
| `tests/gnu-free.test.sh` | modify: scan `cmd-mode`, `serve`, `serve-portable` tests |
| `tests/cmd-mode.test.sh` | modify: `edit_in_place`, `sha256_of`, tool linking, `mktemp` stub, `cm_calls` |
| `tests/serve.test.sh` | modify: `edit_in_place`, `sha256_text` |
| `tests/serve-portable.test.sh` | modify: scan-exempt marker on its pattern list |
| `tests/mac-check.sh` | modify: one `run.sh` call, `patterns` array, timing line, reason comments |
| `tests/ci-workflow.test.sh` | modify: read the array, require one call |
| `CONTRIBUTING.md`, `changelog.d/427.md` | modify / create |

---

### Task 1: Open the draft pull request

**Files:** none.

**Interfaces:**
- Produces: an open draft pull request from `fix/427-fix-red-macos-ci-job` into `main`, whose `ci` run includes the `macos` job.

- [ ] **Step 1: Confirm the branch is pushed:** `git push` (up to date is fine).
- [ ] **Step 2: Open it as a draft.** Run: `gh pr create --draft --base main --head fix/427-fix-red-macos-ci-job --title "fix: make the macos CI job green and fast (#427)" --body "Draft for #427, opened early so the macos job runs on every push. Beside #405, which also edits tests/cmd-mode.test.sh: whichever merges second rebases. Refreshed and marked ready after /codeo:close."` Add the session attribution line the commit rules give to the body.
- [ ] **Step 3: Note the baseline.** Read the first run once it starts: `gh run list --branch fix/427-fix-red-macos-ci-job --workflow ci --limit 1`. It is expected red on `macos` (the same two failures); it need not finish before Task 2 starts. The pull request's `qc-verdict` check may report not clear until `/codeo:qc` has run; that is expected.

**Proof of done:** `gh pr view --json state,isDraft --jq '"\(.state) \(.isDraft)"'` prints `OPEN true`.

---

### Task 2: `tests/run.sh` takes several patterns

**Files:**
- Modify: `tests/run.sh`, `tests/run.test.sh`

**Interfaces:**
- Produces: `run.sh [--shard k/N] [--list] [pattern...]`. A file runs when its name contains any pattern, once however many match. A pattern that matches no file makes the run exit 1 with `no tests matched '<pattern>'` (the existing text, naming the pattern). With no pattern, every file, as now. Extra positional arguments were silently ignored before; now they are patterns.

- [ ] **Step 1: Write the failing cases in `tests/run.test.sh`** (using its `alpha`/`beta`/`gamma` stubs and `lst`/`joined` helpers): `bash run.sh alpha gamma` runs both (a stub's output appears for each) and exits 0; `--list alpha gamma` prints both names; `--list alpha a` (overlapping patterns) prints `alpha.test.sh` once; `bash run.sh alpha nosuch` exits 1 and the output names `nosuch`; `--shard 1/2 alpha gamma` with two patterns deals the union (the two files land in different shards).
- [ ] **Step 2: Run and see it fail.** Run: `bash tests/run.test.sh`. Expected: FAIL on the multi-pattern cases (today only the first pattern applies).
- [ ] **Step 3: Edit `tests/run.sh`:** collect patterns into an array (bash 3.2 safe: `patterns=()` with `${patterns[@]+"${patterns[@]}"}`); a file is kept when any pattern is a substring of its name, or when there are none; after scanning, any pattern that kept nothing prints `no tests matched '<pattern>'` to stderr and exits 1. Update the header comment (`run.sh [--shard <k>/<N>] [--list] [pattern...]`).
- [ ] **Step 4: Run.** Run: `bash tests/run.test.sh`. Expected: `all cases passed`.
- [ ] **Step 5: Commit:** `test: let tests/run.sh take several patterns (#427)`.

**Proof of done:** `bash tests/run.sh run.test` ends `all cases passed`.

---

### Task 3: `sha256_text` helper

**Files:**
- Modify: `tests/portable-helpers.sh`, `tests/portable-time.test.sh`

**Interfaces:**
- Produces: `sha256_text <string>` prints the bare SHA-256 of exactly the string given (a trailing newline in the argument is part of the input), by `sha256sum` or `shasum -a 256`, same fallback as `sha256_of`.

- [ ] **Step 1: Write the failing case in `tests/portable-time.test.sh`:** `sha256_text abc` equals `ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad`, and equals `sha256_of` of a file holding `abc` with no newline. Also add the helper to the header list of `tests/portable-helpers.sh`.
- [ ] **Step 2: Run and see it fail.** Run: `bash tests/portable-time.test.sh`. Expected: FAIL, `sha256_text: command not found`.
- [ ] **Step 3: Add `sha256_text`** beside `sha256_of`, written through `printf '%s' "$1"` into the same two-tool fallback.
- [ ] **Step 4: Run.** Expected: `all cases passed`.
- [ ] **Step 5: Commit:** `test: add sha256_text to the portable helpers (#427)`.

**Proof of done:** `bash tests/run.sh portable-time` ends `all cases passed`.

---

### Task 4: The scan that holds criterion 4 (written first, red)

**Files:**
- Modify: `tests/gnu-free.test.sh`, `tests/serve-portable.test.sh`, `tests/cmd-mode.test.sh`

**Interfaces:**
- Produces: in `scan_for_gnu_forms`, a second list `macos_tests=(cmd-mode serve serve-portable)` scanned with the existing `gnu_re` and, for these three only, a pipeline use of `sha256sum` (`sha256sum |` or `| sha256sum`) is a hit too. A tool-name list such as `for t in … shasum sha256sum; do` is not a pipeline use and stays. Lines that name a GNU form on purpose (the portability scans' pattern lists) carry a trailing `# gnu-free: ok`.

- [ ] **Step 1: Edit `scan_for_gnu_forms`** as above, and add `# gnu-free: ok` to the pattern-list lines that must name the forms: `tests/cmd-mode.test.sh` (the `fixed=(… 'sed -i' …)` line, about 963) and `tests/serve-portable.test.sh` (about line 42). Update the header comment.
- [ ] **Step 2: Run and see it fail.** Run: `bash tests/gnu-free.test.sh`. Expected: FAIL lines naming `tests/cmd-mode.test.sh` (the `sed -i` at about line 655 and the `sha256sum |` uses at about 188 and 202), `tests/serve.test.sh` (about lines 46 and 1455) and no hit for `serve-portable.test.sh`.
- [ ] **Step 3: Commit:** `test: scan the macOS-listed tests for GNU-only forms (#427)`. The suite is red between this commit and Task 6's; nothing runs tests on commit, and Task 8 only pushes after Task 7.

**Proof of done:** `bash tests/gnu-free.test.sh` exits 1 with the hits above (it goes green at the end of Task 6).

---

### Task 5: `tests/cmd-mode.test.sh` runs under BSD tools

**Files:**
- Modify: `tests/cmd-mode.test.sh`

**Interfaces:**
- Produces: `cm_setup` links whichever of `sha256sum` and `shasum` exists into the stub `bin` (never `ln -sf ""`); `cm_sha` and `def_sha` use `sha256_of` / `sha256_text`; the open-with-spaces case edits through `edit_in_place`; the stub `mktemp` ignores `TMPDIR`; `cm_calls` rewrites the export directory whatever directory `mktemp` chose.

- [ ] **Step 1: Source the helpers:** `source "$repo/tests/portable-helpers.sh"` with the `# shellcheck source=` line the other tests use.
- [ ] **Step 2: Reproduce the macOS failure on Linux (red).** In `cm_setup`, replace the `mktemp` symlink with a stub file: `#!/bin/bash`, `unset TMPDIR`, `exec <the real mktemp> "$@"`. Run `bash tests/run.sh cmd-mode`. Expected: FAIL for `home_creates_builds_clones_and_starts`, `home_says_the_remote_when_there_is_no_local_checkout`, `an_explicit_repo_url_skips_the_local_checkout`, `issue_builds_locally_only_on_the_checkouts_branch`, `remote_build_exports_then_builds_from_the_export`, `identity_is_passed_to_the_start_script_only`, `issue_uses_the_numbered_name_and_the_branch` and `issue_rebuild_and_rerun_follow_home` (the eight of the macOS log). If a different set fails, stop and read why before going on; the cause in the dossier's `## Notes` is a reading of the log, not a proof.
- [ ] **Step 3: Fix `cm_calls`.** In `cm_setup`, probe once the directory the stub really uses: make one directory with the stub `mktemp -d`, keep its parent as `cm_mkroot`, remove the probe. `cm_calls` then also rewrites `<cm_mkroot>/tmp.<chars>` to `TMPDIR` when it is followed by a space or the end of the line (so `$scratch` itself, which sits under the same root but is followed by `/`, is left alone). Keep the old `$cm_dir/tmp/<x>` rule.
- [ ] **Step 4: Remove the other GNU forms.** The `for tool in mktemp tr sha256sum rm sed od` line (about 143) links each tool only when `command -v` finds it, and links `shasum` when `sha256sum` is missing; `cm_sha` strips the CRs into a scratch file (`tr -d "\r" <"$1" >"$scratch/sha-in"`) and prints `sha256_of "$scratch/sha-in"`, and `def_sha=$(sha256_text $'FROM scratch\n')` (the input keeps its newline, the hash stays `bb57c7da…`, the value in the macOS log); the expected hashes must stay byte-identical to today's; line about 655 becomes `edit_in_place "s#^d=.*#d=$cm_dir#" "$cm_dir/with space/code"`.
- [ ] **Step 5: Run.** Run: `bash tests/run.sh cmd-mode`. Expected: `all cases passed`, all eight cases back.
- [ ] **Step 6: Commit:** `test: make cmd-mode.test.sh portable to BSD sed, mktemp and shasum (#427)`.

**Proof of done:** `bash tests/run.sh cmd-mode` ends `all cases passed`.

---

### Task 6: `tests/serve.test.sh` runs under BSD tools

**Files:**
- Modify: `tests/serve.test.sh`

- [ ] **Step 1: Source `tests/portable-helpers.sh`** next to the `system-mirror.sh` source.
- [ ] **Step 2: Replace** the `sed -i "s#^container_script=…#" "$home/serve.conf"` (about line 1455) with `edit_in_place` (same script, same file), and the `vsuf` line (about 46) `printf '%s' … | sha256sum | cut -c1-8` with `$(sha256_text "$scratch/ihome")` cut to eight characters.
- [ ] **Step 3: Run.** Run: `bash tests/serve.test.sh && bash tests/serve-portable.test.sh && bash tests/gnu-free.test.sh`. Expected: three `all cases passed` (the scan is now green).
- [ ] **Step 4: Commit:** `test: make serve.test.sh portable to BSD sed and shasum (#427)`.

**Proof of done:** `bash tests/run.sh serve gnu-free.test` ends `all cases passed` (this also exercises the multi-pattern runner).

---

### Task 7: `mac-check.sh` makes one call

**Files:**
- Modify: `tests/mac-check.sh`, `tests/ci-workflow.test.sh`

**Interfaces:**
- Produces: in `tests/mac-check.sh` a line `patterns=(gnu-free inflight intake qc-verdict dossier-check release portable-time serve-portable cmd-mode host.test install.test)` with a comment above it saying that an entry removed from the list gets its reason written beside it and an issue; one `bash tests/run.sh "${patterns[@]}"` call; a final line `mac-check: suites ok (<n>s)` or `mac-check: suites FAILED (<n>s)`, `<n>` from `SECONDS`. The per-pattern `mac-check: <pattern> ok` lines go away; `run.sh` prints `=== FAIL: <file>` blocks and `failed: <files>` itself.

- [ ] **Step 1: Update the failing cases in `tests/ci-workflow.test.sh`:** `mac_check_patterns_each_select_a_test_file` reads the words of the `patterns=(…)` line (not `for pattern in`) and checks each with `bash tests/run.sh --list`; add `mac_check_runs_every_pattern_in_one_call`: exactly one line in `tests/mac-check.sh` matches `tests/run.sh`, and it passes `"${patterns[@]}"`; `mac_check_checks_host_scripts_with_bin_bash_first` compares against that call's line instead of the `for pattern in` line.
- [ ] **Step 2: Run and see it fail.** Run: `bash tests/ci-workflow.test.sh`. Expected: FAIL (no `patterns=(` line yet).
- [ ] **Step 3: Edit `tests/mac-check.sh`** as above, keeping the `bash -n` loop and the toolchain lines, `set -u`, and the exit status (`failed`).
- [ ] **Step 4: Run.** Run: `bash tests/ci-workflow.test.sh && bash tests/mac-check.sh`. Expected: `all cases passed`, then `mac-check: suites ok (<n>s)`, exit 0. (Linux proves the list and the script, not macOS.)
- [ ] **Step 5: Commit:** `test: run the macOS suites in one parallel call (#427)`.

**Proof of done:** `bash tests/run.sh ci-workflow` ends `all cases passed` and `bash tests/mac-check.sh` exits 0.

---

### Task 8: Read the pull request's `macos` run, fix what is left, record the time

**Files:** whatever the next failure names; `tests/mac-check.sh` if a case leaves the list.

- [ ] **Step 1: Push Tasks 2-7:** `git push`. The draft pull request starts a `ci` run.
- [ ] **Step 2: Wait for it and read it.** Run `gh run watch <id> --exit-status` for the run `gh run list --branch fix/427-fix-red-macos-ci-job --workflow ci --limit 1` names, or, when the `macos` job is the only one left, read it with `gh run view --job <macos job id> --log`. Look for `=== FAIL:` and `FAIL <case>` lines.
- [ ] **Step 3: For each failure,** find the BSD or runner difference in the log, fix the test (never the script under test unless the log shows a real macOS defect there: then stop and file it with `/codeo:issue`), prove the fix on Linux with `bash tests/run.sh <file>`, commit and push. At most three rounds. A case that still fails after the third (or whose cause is outside this issue) leaves `patterns` with a comment beside the entry naming the reason and the issue filed, and `tests/ci-workflow.test.sh` still passes.
- [ ] **Step 4: Record the result** in `.codeo/427/implement.md`: the run id, `macos` conclusion, and the job's wall time in seconds. If it is over 900, trim or raise `timeout-minutes` as the Global Constraints say, push, and read the next run.

**Proof of done:** `gh run view <run id> --json jobs --jq '.jobs[] | select(.name=="macos") | "\(.conclusion) \((.completedAt|fromdate) - (.startedAt|fromdate))"'` prints `success` and a number of at most 900.

---

### Task 9: Document it, and the whole suite

**Files:**
- Modify: `CONTRIBUTING.md`
- Create: `changelog.d/427.md`

- [ ] **Step 1: In `CONTRIBUTING.md`, rewrite the `macos` paragraph of `## Shellcheck and the macOS job`:** the job runs `tests/mac-check.sh`, which runs the listed patterns in one parallel `tests/run.sh` call; the job's measured wall time on its pull request (from Task 8) and that its timeout is 30 minutes; `run.sh` accepts several patterns; a case removed from the list keeps its reason beside the entry; the runner has GNU tools a stock Mac lacks, so `tests/gnu-free.test.sh` also scans `cmd-mode`, `serve` and `serve-portable` for `sed -i`, `date -d` and a piped `sha256sum`. Keep the sentence on a failure outside the change.
- [ ] **Step 2: Create `changelog.d/427.md`:** header lines `Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes`, a blank line, then one bullet: the `macos` job is green and runs the portability suites once in a single parallel call, `tests/run.sh` takes several patterns, and the three test files no longer use BSD-incompatible forms (#427).
- [ ] **Step 3: Run the whole suite.** Run: `bash tools/changelog.sh cat && bash tools/shellcheck.sh && bash tests/run.sh`. Expected: `cat` prints the new bullet; shellcheck prints nothing; `run.sh` ends `all cases passed`, exit 0.
- [ ] **Step 4: Commit and push:** `docs: describe the single-call macOS job and its time (#427)`.

**Proof of done:** the Step 3 command exits 0.

---

## Self-review

- Criterion 1 (green on `main`): the pull request's run is the evidence `/codeo:qc` grades; the first post-merge `main` run is noted by `/codeo:close`. Tasks 1, 8.
- Criterion 2 (pass or leave the list with the reason): Tasks 5-8; the reason-comment rule is written in `mac-check.sh` (Task 7) and `CONTRIBUTING.md` (Task 9).
- Criterion 3 (wall time recorded, below timeout): Task 8's proof prints it, Task 9 documents it.
- Criterion 4 (no GNU-only tool in a case that stays): Task 4's scan, green after Task 6.
- Names used across tasks: `sha256_text`, `edit_in_place`, `patterns`, `cm_mkroot`, `macos_tests`. Consistent.
