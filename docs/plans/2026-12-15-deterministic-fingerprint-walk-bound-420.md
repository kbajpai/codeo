# Deterministic Fingerprint Walk Bound Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `tests/wiki-fingerprint.test.sh` proves that `wiki.sh fingerprint` bounds its walk of ignored files by counting the processes it starts and the files it hands to the hasher, never by wall-clock time, so the file no longer fails under load.

**Architecture:** Two helpers in the test file put a directory of logging wrappers first on `PATH` for one `fingerprint` run. Each wrapper appends one `call <tool>` line to a log (the two hash tools also append one `arg <path>` line per argument) and then execs the real tool. The two cases that carry a `fast` wall-clock assertion replace it with assertions on that log: the number of tool runs stays under a fixed bound far below the number of ignored files, and no ignored content file is handed to the hasher by name. Product code (`scripts/wiki.sh`) is not changed.

**Tech Stack:** bash test code (portable to bash 3.2 and BSD tools: `/bin/sh` wrappers, `awk` for counting), `tests/run.sh`.

**Spec:** issue #420 and `.codeo/420/plan.md`. No separate reference doc: the decision is small and recorded below.

## Decision: count calls, do not time them

| Option | What it does | Verdict |
|---|---|---|
| A. Logging wrappers on `PATH`, assert on counts | Counts tool runs and hashed paths for the one `fingerprint` call | **Chosen.** Same result at any load. Measured here on `main` at `e10ce4b`. |
| B. A larger time bound (for example 60 s) | Keeps `SECONDS`, raises the number | Rejected. Still depends on load, and it misses a real regression: hashing all 8000 ignored files in one `find -exec … {} +` took 3 s here, under the old 8 s bound. |
| C. CPU time (`times`) in place of wall time | Measures user+system seconds | Rejected. Less load-sensitive but still machine-dependent, and blind to the same batched regression as B. |
| D. `strace`/`dtruss` file-open counts | Counts every file the run opens | Rejected. Not portable (no `strace` on macOS, not in the dev container's tool list). |

Measured with a prototype of A against the test's own trees (numbers are tool runs of the fourteen wrapped tools during one `fingerprint`):

| Tree | Today | Regression simulated | Result |
|---|---|---|---|
| 5000 + 3000 ignored files, 301 ignored `.gitignore` files (`…bounds_the_walk…`) | 1021 runs, 0 ignored files given to the hasher, 2 s | name filter removed from `ignored_dir_files` (batched hashing of everything) | 1025 runs, **8000** ignored files given to the hasher, 3 s |
| same | same | one `file_hash` per ignored file | **17623** runs, 37 s |
| plugin is the project, 2000 ignored `.log` files (`…thousands_of_ignored_files…`) | 119 runs with 2000 files, 119 with none | — | — |

## Global Constraints

- **Test code only.** `scripts/wiki.sh` is not changed in any commit. Task 1 and Task 2 edit it temporarily to see the new assertions fail, and restore it with `git checkout -- scripts/wiki.sh` before committing. What `wiki.sh fingerprint` detects or ignores does not change (the issue's out-of-scope line).
- **Bounds (exact values).** `…bounds_the_walk…`: at most **4000** tool runs (1021 today; one process per ignored file gives over 8300) and exactly **0** ignored content files given to the hasher by name. `…thousands_of_ignored_files…`: at most **1000** tool runs (119 today; one process per ignored file gives over 2000). No hashed-path assertion in the second case: there `tree_hash` hashes every file under the plugin root by design and drops the ignored lines afterwards.
- **Both `fast` assertions go (decision, see the gate note in `.codeo/420/plan.md`).** The issue names the 8-second assertion. Its third criterion asks for zero `fast: want [yes] got [no]` lines under heavy load, and the sibling case `fingerprint_with_thousands_of_ignored_files_is_fast_and_blind_to_them` in the same file prints the same label from a 15-second bound. Task 2 replaces it with the same helpers. After Task 2 the file holds no `SECONDS`.
- **The wrapped tools (exact list).** `sha256sum shasum find git dirname basename cat stat readlink awk sed sort cut tr`; a tool not on `PATH` is skipped (`shasum` here, `sha256sum` on a stock Mac).
- **Existing assertions stay.** `fingerprint-exit`, `content-exit`, `named-exit`, `ignorefile-exit` (first case) and `fingerprint-exit`, `ignored-exit`, `plain-exit` (second case) keep their labels, order and expected values.
- **Portable test code.** No `mapfile`, `declare -A` or `${var,,}`; wrappers are `#!/bin/sh`; counts use `awk`, not `grep -c` (which exits 1 on zero matches under `set -e -o pipefail`).
- **Invariants.** None configured. **Documentation.** No page under `docs/` moves: `docs/wiki.md` describes what the test file proves about detection and never mentions timing (searched `docs/*.md` and `CONTRIBUTING.md`). The one written record is the fragment `changelog.d/420.md` (Task 3). No wiki module.
- **Order and lease.** No shared environment: no `Needs lease:` task. The lock's host is `container`, and no task runs on the engineer's host.
- **Proof form.** The `shell` suite has no single-test `filter`; `bash tests/run.sh wiki-fingerprint` (the runner's own file filter) is the per-task proof, and Task 3 ends with the whole suite.
- **Not in scope.** Other files' wall-clock assertions (`tests/doctor.test.sh`, `tests/codeo-command-update.test.sh`, `tests/devcontainer.test.sh`); speeding up the file; `tests/weights.tsv`.

## Review Focus

- A wrapper that logs nothing would make "at most 4000 runs" pass on an empty log. Each case also asserts the log holds at least one `call git` line (`watched yes`). (Tasks 1, 2)
- `PATH` is restored after the watched run even when `fingerprint` fails, so later cases in the file run unwrapped: `unwatch_calls` is called right after the one `run_wiki` line, before any assertion. (Task 1)
- The watched run must be the `fingerprint` call only, not `stage` or `fingerprint-check`, or the counts drift with unrelated code. (Tasks 1, 2)
- A path with a space in `$scratch` would break a wrapper that interpolates it unquoted; wrappers quote the log path and the real tool path. (Task 1)
- The hashed-path count matches on the tree's own names (`f<n>.py`, `o<n>.txt`), so the 301 `.gitignore` files and `CLAUDE.md`, which are hashed on purpose, are not counted. (Task 1)

```mermaid
flowchart LR
    W[watch_calls: wrappers first on PATH, log emptied] --> F[run_wiki fingerprint]
    F --> U[unwatch_calls: PATH restored, calls counted]
    U --> A1[fingerprint-exit 0]
    U --> A2[watched yes]
    U --> A3[calls-bounded yes]
    U --> A4[hashed-ignored 0, first case only]
```

## File Structure

| File | Change |
|---|---|
| `tests/wiki-fingerprint.test.sh` | modify: helpers `watch_calls`, `unwatch_calls`, `hashed_matching`; the two `fast` assertions replaced; header comment |
| `changelog.d/420.md` | create |

---

### Task 1: Call-count helpers, and the 8-second assertion replaced

**Files:**
- Modify: `tests/wiki-fingerprint.test.sh`

**Interfaces:**
- Produces (defined after `touch_list`, each with a comment in the file's style):
  - `watch_calls` — on first use builds `$scratch/watch/bin` holding one `#!/bin/sh` wrapper per tool of the list in Global Constraints that `command -v` finds. A wrapper appends `call <tool>` to `$scratch/watch/log`; the `sha256sum` and `shasum` wrappers also append `arg <argument>` for each argument; then it execs the real tool by the absolute path `command -v` gave. Every use empties the log, saves `PATH` in the global `watch_path` and sets `PATH="$scratch/watch/bin:$PATH"`.
  - `unwatch_calls` — restores `PATH` from `watch_path`; sets the global `calls` to the number of `call ` lines in the log.
  - `hashed_matching <extended regex>` — prints the number of `arg ` lines whose path (the text after `arg `) matches the regex, `0` when none.

- [ ] **Step 1: Add the three helpers** as specified above, and extend the file's header comment with one sentence: the two cases that bound the walk count tool runs through wrappers on `PATH` instead of timing them.
- [ ] **Step 2: Replace the timing in `fingerprint_bounds_the_walk_of_ignored_ignore_files`.** Remove `start` from the `local` line, the `start=$SECONDS` line and the `fast` assertion. The watched section reads:

```bash
    run_wiki stage "$dir" --fresh
    watch_calls
    run_wiki fingerprint "$scratch/fp-v" "$dir"
    unwatch_calls
    assert_eq fingerprint-exit 0 "$rc"
    assert_eq watched yes "$(grep -q '^call git$' "$scratch/watch/log" && echo yes || echo no)"
    # 8301 ignored files: a process per file is over 8000 runs; the bounded walk is about 1000 (three per ignored .gitignore).
    assert_eq calls-bounded yes "$( ((calls <= 4000)) && echo yes || echo no)"
    assert_eq hashed-ignored 0 "$(hashed_matching "^$repo/(\.venv/lib/f[0-9]+\.py|build/d[0-9]+/o[0-9]+\.txt)\$")"
```

  Everything from `echo more >> "$repo/.venv/lib/f7.py"` on stays as it is. Replace the comment above the tree setup that says the fingerprint "reads only the names of ignored paths" only if it becomes wrong; it does not.
- [ ] **Step 3: Run it green.** Run: `bash tests/run.sh wiki-fingerprint`. Expected: ends `all cases passed`.
- [ ] **Step 4: See `hashed-ignored` fail on a batched regression.** In `scripts/wiki.sh`, function `ignored_dir_files`, temporarily replace the whole `find "$@" … -exec "${hasher[@]}" {} + 2> /dev/null | LC_ALL=C sort -u` statement with `find "$@" -type f -exec "${hasher[@]}" {} + 2> /dev/null | LC_ALL=C sort -u`. Run: `bash tests/wiki-fingerprint.test.sh`. Expected: exit 1 with `FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — hashed-ignored: want [0] got [8000]` (other cases may fail too). Then `git checkout -- scripts/wiki.sh`.
- [ ] **Step 5: See `calls-bounded` fail on a per-file regression.** In the same function, temporarily replace the statement with `find "$@" -type f | while IFS= read -r f; do printf '%s  %s\n' "$(file_hash "$f")" "$f"; done | LC_ALL=C sort -u`. Run: `bash tests/wiki-fingerprint.test.sh`. Expected: exit 1 with `FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — calls-bounded: want [yes] got [no]`. Then `git checkout -- scripts/wiki.sh`, and confirm `git status --short scripts/` prints nothing.
- [ ] **Step 6: Commit:** `test: bound the fingerprint walk by call count, not wall time (#420)` (only `tests/wiki-fingerprint.test.sh`).

**Proof of done:** `bash tests/run.sh wiki-fingerprint` ends `all cases passed`, and `git status --short scripts/` prints nothing.

---

### Task 2: The 15-second assertion in the sibling case replaced

**Files:**
- Modify: `tests/wiki-fingerprint.test.sh`

**Interfaces:**
- Consumes: `watch_calls`, `unwatch_calls` and the global `calls` from Task 1.

- [ ] **Step 1: Replace the timing in `fingerprint_with_thousands_of_ignored_files_is_fast_and_blind_to_them`.** Remove `start` from the `local` line, the `start=$SECONDS` line and the `fast` assertion; the case keeps its name. The watched section reads:

```bash
    wiki_script=$repo/scripts/wiki.sh run_wiki stage "$dir" --fresh
    watch_calls
    wiki_script=$repo/scripts/wiki.sh run_wiki fingerprint "$scratch/fp-big" "$dir"
    unwatch_calls
    assert_eq fingerprint-exit 0 "$rc"
    assert_eq watched yes "$(grep -q '^call git$' "$scratch/watch/log" && echo yes || echo no)"
    # 2000 ignored files: a process per file is over 2000 runs; one awk pass over git's list is about 120 whatever their number.
    assert_eq calls-bounded yes "$( ((calls <= 1000)) && echo yes || echo no)"
```

- [ ] **Step 2: Run it green.** Run: `bash tests/run.sh wiki-fingerprint`. Expected: ends `all cases passed`.
- [ ] **Step 3: See it fail on a per-file regression.** This case runs the copy of `wiki.sh` the case itself makes from `scripts/`, so edit `scripts/wiki.sh` temporarily: in `tree_hash`, directly after the `} > "$drop"` line, add `while IFS= read -r f; do printf '%s\n' "$f" | cut -c1 > /dev/null; done < "$drop"`. Run: `bash tests/wiki-fingerprint.test.sh`. Expected: exit 1 with `FAIL: fingerprint_with_thousands_of_ignored_files_is_fast_and_blind_to_them — calls-bounded: want [yes] got [no]`. Then `git checkout -- scripts/wiki.sh`, and confirm `git status --short scripts/` prints nothing.
- [ ] **Step 4: Confirm no timing is left.** Run: `grep -c SECONDS tests/wiki-fingerprint.test.sh`. Expected: `0` (grep exits 1; that is the pass).
- [ ] **Step 5: Commit:** `test: bound the plugin-as-project fingerprint by call count (#420)`.

**Proof of done:** `bash tests/run.sh wiki-fingerprint` ends `all cases passed`, and `grep -c SECONDS tests/wiki-fingerprint.test.sh` prints `0`.

---

### Task 3: Load runs, the changelog fragment and the whole suite

**Files:**
- Create: `changelog.d/420.md`

- [ ] **Step 1: Eight copies at once** (the machine has 8 CPUs; each copy is itself heavy). Run: `for i in 1 2 3 4 5 6 7 8; do bash tests/wiki-fingerprint.test.sh > "${TMPDIR:-/tmp}/fp-load-$i.log" 2>&1 & done; wait; grep -L 'all cases passed' "${TMPDIR:-/tmp}"/fp-load-*.log; grep -h 'FAIL' "${TMPDIR:-/tmp}"/fp-load-*.log`. Expected: both `grep` calls print nothing. Remove the logs afterwards.
- [ ] **Step 2: The whole suite three times in a row** (the load under which #387 saw the flake). Run: `bash tests/run.sh`, three times. Expected each time: exit 0. A failure in another file is read before going on: if it is a load-sensitive assertion outside `tests/wiki-fingerprint.test.sh`, it is not fixed here; record the file and line in `.codeo/420/implement.md` under `## Notes` as work for a later issue, and repeat the run.
- [ ] **Step 3: Record the runs** in `.codeo/420/implement.md`: the eight-copy result and the three suite results, with the count of `fast: want [yes] got [no]` lines seen (expected 0; the label no longer exists in the file).
- [ ] **Step 4: Write `changelog.d/420.md`:**

```markdown
Config schema: unchanged
Shared state: unchanged
Safe to bump mid-workflow: yes

- `tests/wiki-fingerprint.test.sh` proves that `wiki.sh fingerprint` bounds its walk of ignored files by counting the tool runs and hashed paths of one run instead of timing it, so the two cases no longer fail under load (#420).
```

- [ ] **Step 5: Check the fragment reads.** Run: `bash tools/changelog.sh cat`. Expected: the output holds the `#420` bullet.
- [ ] **Step 6: Commit:** `docs: changelog fragment for the fingerprint walk bound (#420)`.

**Proof of done:** `bash tests/run.sh` exits 0 with no `=== FAIL:` block.
