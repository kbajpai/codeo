# Fix `spike-capture.sh` `run_all` Equal-Timestamp Result Handling Implementation Plan (#769)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix `run_all` in `tests/fixtures/agy/spike-capture.sh` so a result file written with the same modification time as the start marker is accepted as this run's result, while strictly older or missing result files still report `not-recorded — the item wrote no result`, backed by deterministic tests and WSL gate-host verification.

**Architecture:** `run_all` currently rejects any result file that is not strictly newer than `$work/all-start` (`[ ! "$res" -nt "$mark" ]`), causing fast items on coarse-tick filesystems (such as the WSL gate host) to be misreported as missing when `mtime(res) == mtime(mark)`. Changing the guard to `[ "$mark" -nt "$res" ]` treats a result as stale only when the start marker is strictly newer than the result, accepting both `mtime(res) > mtime(mark)` and `mtime(res) == mtime(mark)` using Bash 3.2 and BSD-portable `test -nt`.

**Tech Stack:** Plain Bash (Bash 3.2+ and BSD-portable `[ ... -nt ... ]` and POSIX `touch -r`, no Python), `shellcheck`.

**Spec:** GitHub issue https://github.com/kbajpai/codeo/issues/769 and `.codeo/769/init.md`.

## Options Considered

| Option | Trade-off | Decision |
|---|---|---|
| Flip freshness check to `[ "$mark" -nt "$res" ]` | Accepts `mtime(res) >= mtime(mark)` and rejects `mtime(res) < mtime(mark)`; built into Bash 3.2+ and BSD `test`; non-destructive; zero extra delay | **Chosen** |
| Delete `$res` before running each item | Destroys committed fixture files in the working tree if an item fails or is interrupted | Rejected |
| `sleep 1` after creating `$mark` or backdate `$mark` | Adds wait time or GNU/BSD `date` portability issues, and still fails when a test sets `mtime(res) == mtime(mark)` on purpose (Criterion 3) | Rejected |

## Decision Flow

```mermaid
flowchart TD
    A["item_$run finishes with exit code $rc"] --> B{"$rc -ne 0?"}
    B -- yes --> R1["$run: not-recorded — the item exited $rc and wrote no result"]
    B -- no --> C{"! -f $res || $mark -nt $res?"}
    C -- "yes (missing or mtime(res) < mtime(mark))" --> R2["$run: not-recorded — the item wrote no result"]
    C -- "no (mtime(res) >= mtime(mark))" --> D{"grep -q '^status: recorded$' $res?"}
    D -- yes --> R3["$run: recorded"]
    D -- no --> R4["$run: <first : not-recorded — reason>"]
```

## Global Constraints

- **Plain bash only:** Committed scripts and tests stay plain bash and must not require Python (`CONTRIBUTING.md`).
- **Bash 3.2 & BSD portability:** Use only Bash 3.2+ and POSIX/BSD-portable primitives (`[ "$mark" -nt "$res" ]`, `touch -r`); no GNU-only flags (`date -d`, `sed -i`, `stat -c`, etc.).
- **`set -euo pipefail` & linting:** Safe under `set -euo pipefail` (no piping into early-exiting readers) and clean under `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh`.
- **Out of scope:** Do not modify captured agy fixtures (`tests/fixtures/agy/spike-*-result.txt`), the spike findings doc, or anything from PR #767.
- **Documentation:** No page under `docs/` moves; add `changelog.d/769.md`.
- **No invariants document / no shared environment:** Neither is configured in `.codeo/config.json`, so no task carries `Needs lease:`.
- **Footprint:** Zero overlap with in-flight workflow `#757`; no exclusive resources (`skills/**`, `tests/*-skill.test.sh`) are touched.

## Review Focus

1. **Equal mtime with `status: recorded`** (`mtime(res) == mtime(mark)`): fast items on coarse-tick filesystems must report `<item>: recorded`, never `not-recorded — the item wrote no result` (pinned by `all_same_time` in Task 1).
2. **Equal mtime with `status: not-recorded — ...`** (`mtime(res) == mtime(mark)`): `run_all` must read the result file and print its real `not-recorded` reason rather than `the item wrote no result` (pinned by `all_same_time_partial` in Task 1).
3. **Pre-existing older result left untouched** (`mtime(res) < mtime(mark)`): `run_all` must still report `not-recorded — the item wrote no result` for the stale item and `recorded` for the other five items (pinned by `all_stale` in Task 1).
4. **Missing result file after exit 0** (`! -f "$res"`): `run_all` must report `not-recorded — the item wrote no result` and continue running later items (pinned by `all_missing` in Task 1).
5. **Non-zero item exit with a result file present** (`rc != 0`): the `[ "$rc" -ne 0 ]` check precedes the freshness check and must still report `not-recorded — the item exited <rc> and wrote no result` (already pinned by `all_fail`).

## File Structure

- Modify `tests/fixtures/agy/spike-capture.sh`: update `run_all` freshness condition (`[ "$mark" -nt "$res" ]`) and its comment.
- Modify `tests/agy-spike-fixtures.test.sh`: extend `all_run` with `sametime`, `sametime-part`, and `missing` modes; add `all_same_time`, `all_same_time_partial`, and `all_missing`; verify remaining five items in `all_stale`.
- Create `changelog.d/769.md`: release changelog fragment for `#769`.

---

## Tasks

### Task 1: Fix `run_all` equal-mtime check and add deterministic tests

**Files:**
- Modify: `tests/fixtures/agy/spike-capture.sh`
- Modify: `tests/agy-spike-fixtures.test.sh`

**Interfaces:**
- `run_all` in `tests/fixtures/agy/spike-capture.sh`: uses `$work/all-start` as `$mark` and checks `elif [ ! -f "$res" ] || [ "$mark" -nt "$res" ]; then`.
- `all_run <name> <mode>` in `tests/agy-spike-fixtures.test.sh`: adds modes `sametime`, `sametime-part`, and `missing`.

- [ ] **Step 1: Write the failing tests in `tests/agy-spike-fixtures.test.sh`**

  Extend `all_run` (around line 1191):
  - `sametime:plugins`: write `status: recorded\nx: recorded — fine\n` to `"$dir/spike-plugins-result.txt"` and set its timestamp equal to the marker with `touch -r "$work/all-start" "$dir/spike-plugins-result.txt" || return 1`.
  - `sametime-part:env`: write `status: not-recorded — every key is not recorded\nx: not-recorded — no sign-in carried\n` to `"$dir/spike-env-result.txt"` and set its timestamp equal to the marker with `touch -r "$work/all-start" "$dir/spike-env-result.txt" || return 1`.
  - `missing:env`: `return 0` without creating `"$dir/spike-env-result.txt"` (and no pre-existing file).

  Add cases after `all_stale` (and tighten `all_stale` to also assert the other 5 items report `recorded`):
  - `all_same_time`: runs `all_run sametime sametime`; asserts `grep -qx 'plugins: recorded' <<<"$o"`, `[ "$(grep -c '^[a-z]*: recorded$' <<<"$o")" -eq 6 ]`, and `! grep -q 'not-recorded' <<<"$o"`.
  - `all_same_time_partial`: runs `all_run stpart sametime-part`; asserts `grep -qx 'env: not-recorded — no sign-in carried' <<<"$o"` and `[ "$(grep -c '^[a-z]*: recorded$' <<<"$o")" -eq 5 ]`.
  - `all_missing`: runs `all_run missing missing`; asserts `[ ! -e "$tmp/allrun-missing/spike-env-result.txt" ]`, `grep -qx 'env: not-recorded — the item wrote no result' <<<"$o"`, and `[ "$(grep -c '^[a-z]*: recorded$' <<<"$o")" -eq 5 ]`.
  - `all_stale`: keep `grep -q '^env: not-recorded — the item wrote no result$' <<<"$o"` and also assert `[ "$(grep -c '^[a-z]*: recorded$' <<<"$o")" -eq 5 ]`.

- [ ] **Step 2: Run the test file to verify TDD red**

  Run: `bash tests/run.sh agy-spike-fixtures`
  Expected: FAIL on `all_same_time` and `all_same_time_partial` on every host (because current `run_all` rejects equal mtimes with `not-recorded — the item wrote no result`).

- [ ] **Step 3: Implement the fix in `tests/fixtures/agy/spike-capture.sh`**

  In `run_all()` (lines 1595-1617):
  - Change line 1609 from:
    ```bash
    elif [ ! -f "$res" ] || [ ! "$res" -nt "$mark" ]; then
    ```
    to:
    ```bash
    elif [ ! -f "$res" ] || [ "$mark" -nt "$res" ]; then
    ```
  - Update the comment above `run_all` (line 1597) so it accurately states that an item that failed, wrote no file, or left a result older than the start marker is never summarised as `recorded`.

- [ ] **Step 4: Proof of done**

  - `tests` suite (targeted): `bash tests/run.sh agy-spike-fixtures` → exit 0, prints `ok` for `all_same_time`, `all_same_time_partial`, `all_missing`, `all_stale`, and ends with `all cases passed`.
  - `shellcheck` suite: `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` → exit 0.
  - `tests` suite (full): `bash tests/run.sh` → exit 0 (`all cases passed`).

- [ ] **Step 5: Commit**

  Stage and commit `tests/fixtures/agy/spike-capture.sh` and `tests/agy-spike-fixtures.test.sh` as `fix(tests): accept equal-mtime results in spike-capture run_all (#769)`.

---

### Task 2: Add changelog fragment and verify portability

**Files:**
- Create: `changelog.d/769.md`

- [ ] **Step 1: Create `changelog.d/769.md`**

  ```markdown
  Shared state: none
  Safe to bump mid-workflow: yes

  - `tests/fixtures/agy/spike-capture.sh`: `run_all` now treats a result file as stale only when the start marker is strictly newer than it (`[ "$mark" -nt "$res" ]`), so results written within the same filesystem timestamp tick count as this run's result (#769).
  ```

- [ ] **Step 2: Proof of done**

  - `bash tools/changelog.sh cat >/dev/null` → exit 0.
  - `tests` suite: `bash tests/run.sh agy-spike-fixtures gnu-free pipefail-safe system-path` → exit 0 (`all cases passed`).
  - `shellcheck` suite: `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` → exit 0.

- [ ] **Step 3: Commit and push**

  Stage and commit `changelog.d/769.md` as `docs(changelog): note spike-capture run_all mtime fix (#769)`, then push the branch.

---

### Task 3: Verify `tests/agy-spike-fixtures.test.sh` on the WSL gate host

Runs on: the engineer's host

Needs a clone of this repository on the WSL gate host, updated to branch `fix/769-fix-tests-spike-capture-run`.

- [ ] **Step 1: Update the branch on the WSL gate host**

  ```text
  git fetch origin
  git switch fix/769-fix-tests-spike-capture-run
  git pull --ff-only
  ```

- [ ] **Step 2: Proof of done**

  Run on the WSL gate host:
  ```text
  bash tests/agy-spike-fixtures.test.sh
  ```
  Expected: exit 0 and `all cases passed`.
