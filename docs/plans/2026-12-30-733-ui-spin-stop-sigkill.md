# Plan: `ui_spin_stop` always returns (#733)

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` or `superpowers:executing-plans` to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Stopping a `lib/ui.sh` spinner always returns, even when the spinner never acts on `SIGTERM`, and leaves no `sleep` behind.

**Architecture:** `ui_spin_stop` kills the spinner's children and then the spinner with `SIGKILL`, which cannot be dropped, and waits. On Bash 4 and later the spinner ticks with `read -t`, so it has no `sleep` child; on Bash 3.2 it keeps the `sleep` tick.

**Tech Stack:** Bash 3.2 to 5.3, `pgrep`, `script(1)` for the pty tests.

**Spec:** GitHub issue #733 and `.codeo/733/plan.md` (Q1, Q2).

## Global Constraints

- Bash 3.2 and BSD/macOS portable; `lib/ui.sh` stays safe under `set -euo pipefail`.
- The line erase and cursor restore in `ui_spin_stop` stay byte for byte as they are.
- `lib/ui.sh` does not source `lib/env.sh`; do not add that dependency.
- Only `ui_spin_stop` and the tick in `ui_spin_start`. The spinners in `install.sh`, `codeo-pool.sh` and `codeo-container.sh` are not touched.
- No documentation page moves: `docs/gate.md` and `docs/review-engine.md` describe the spinner's look and cursor restore, which do not change.
- No invariants document and no shared environment are configured.

## Review Focus

- A stop right after the start (the Bash 5.2 window): returns. Pinned by the quick-restart loop in Task 1.
- No `pgrep` on `PATH`: the stop still returns; on Bash 3.2 one `sleep` may live for up to one tick. Pinned by the empty-`PATH` case in Task 1.
- `SIGKILL` of a background job must not print a `Killed` notice on the terminal. Pinned in Task 1.
- The spinner line is still erased. Pinned in Task 1.
- `INT`/`TERM` to the script while the spinner runs: exit code, cursor restore and reaping as before. Pinned by the existing `t_ui_tty_signals_restore_cursor_and_reap_spinner`.

## File Structure

- `lib/ui.sh`: `ui_spin_stop` and the tick in `ui_spin_start`
- `tests/ui.test.sh`: one new case
- `changelog.d/733.md`: changelog fragment

## Tasks

### Task 1: Stop the spinner with `SIGKILL`

**Files:**
- Modify: `lib/ui.sh` (`ui_spin_stop`, `ui_spin_start`)
- Test: `tests/ui.test.sh`

- [ ] **Step 1: Write the failing test.** Add this function before `t_ui_nontty_clean_and_progress_flags`, and add its name to the `cases` array after `t_ui_tty_signals_restore_cursor_and_reap_spinner`.

```bash
t_ui_spin_stop_returns_when_term_is_dropped() {
    local sh d n=0 i p st returned
    local shells=("$bash_abs")
    [[ /bin/bash -ef "$bash_abs" ]] || shells+=(/bin/bash)
    for sh in "${shells[@]}"; do
        n=$((n + 1))
        d="$scratch/dropterm-$n"
        mkdir -p "$d"
        cat >"$d/driver.sh" <<DRV
set -euo pipefail
source "$repo/lib/ui.sh"
trap 'exit 143' TERM
# Drop every signal but KILL to the spinner, as Bash 5.2 can do to a TERM sent while the subshell starts.
kill() {
    if [[ "\${!#}" == "\$_ui_spin_pid" && "\$1" != -KILL && "\$1" != -0 ]]; then return 0; fi
    builtin kill "\$@"
}
printf '%s\n' "\$\$" >"$d/driver.pid"
# Stops right after the start, the window where Bash 5.2 loses the TERM.
for _ in 1 2 3 4 5; do
    ui_spin_start "quick..."
    ui_spin_stop
done
_ui_tick=30 # a long tick, so a sleep that survives the stop is still there to see
ui_spin_start "working..."
printf '%s\n' "\$_ui_spin_pid" >"$d/spin.pid"
sleep 0.5
pgrep -P "\$_ui_spin_pid" >"$d/child.pids" || true
ui_spin_stop
# With no pgrep (and no other tool) on PATH the stop still returns.
PATH=/nonexistent
_ui_tick=0.12
ui_spin_start "bare..."
ui_spin_stop
: >"$d/done"
DRV
        (
            unset NO_COLOR CODEO_PROGRESS
            export TERM=xterm-256color
            "$pty_run" "$d/tty" "$sh $d/driver.sh" </dev/null >/dev/null 2>&1
        ) &
        local runner=$!
        for ((i = 0; i < 100; i++)); do
            [[ -e "$d/done" ]] && break
            sleep 0.1
        done
        returned=1
        if [[ ! -e "$d/done" ]]; then
            returned=0
            fail "$sh: ui_spin_stop did not return"
            # Stuck in wait: kill the driver and whatever it spawned, so the pty closes.
            p=$(cat "$d/driver.pid")
            # shellcheck disable=SC2046
            kill -KILL $(pgrep -P "$p" 2>/dev/null) "$p" 2>/dev/null || true
        fi
        for p in $(cat "$d/spin.pid" "$d/child.pids" 2>/dev/null); do
            for ((i = 0; i < 20; i++)); do
                st=$(ps -o stat= -p "$p" 2>/dev/null || true)
                [[ -n "$st" && "$st" != Z* ]] || break
                sleep 0.05
            done
            if [[ -n "$st" && "$st" != Z* ]]; then
                [[ "$returned" == 0 ]] || fail "$sh: process $p survived ui_spin_stop"
                kill -KILL "$p" 2>/dev/null || true
            fi
        done
        wait "$runner" 2>/dev/null || true
        LC_ALL=C grep -q $'\r\033\[K' "$d/tty" || fail "$sh: spinner line was not erased"
        ! grep -q 'Killed' "$d/tty" || fail "$sh: job-control 'Killed' notice on the terminal"
    done
}
```

- [ ] **Step 2: Run it and see it fail.** `bash tests/run.sh` — `ui.test` fails with `ui_spin_stop did not return`.

- [ ] **Step 3: Change `lib/ui.sh`.** In `ui_spin_stop`, replace the `kill "$_ui_spin_pid"` line (the `wait` and everything after it stay):

```bash
        # SIGKILL, not SIGTERM: Bash 5.2 can drop a TERM sent while the subshell is starting when the
        # caller traps TERM, and wait would never return. KILL skips the spinner's trap, so its
        # children (the sleep tick on Bash 3.2) are killed first.
        local child
        if command -v pgrep >/dev/null 2>&1; then
            for child in $(pgrep -P "$_ui_spin_pid" 2>/dev/null || true); do
                kill -KILL "$child" 2>/dev/null || true
            done
        fi
        kill -KILL "$_ui_spin_pid" 2>/dev/null || true
```

In `ui_spin_start`'s loop, replace the tick so that `read` comes first:

```bash
            if [[ ${BASH_VERSINFO[0]:-0} -ge 4 ]]; then
                read -r -t "$tick" _ <> <(:) 2>/dev/null || true
            elif command -v sleep >/dev/null 2>&1; then
                sleep "$tick" &
                sp=$!
                wait "$sp" || exit 0
                sp=""
            else
                exit 0
            fi
```

The subshell's `INT TERM HUP` trap stays: it still serves signals sent from outside.

- [ ] **Step 4: Run the suites.** `bash tests/run.sh` passes, and `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` passes.

- [ ] **Step 5: Commit** `lib/ui.sh` and `tests/ui.test.sh`: `fix(ui): stop the spinner with SIGKILL so ui_spin_stop always returns (#733)`.

### Task 2: Changelog entry

**Files:**
- Create: `changelog.d/733.md`

- [ ] **Step 1: Write the fragment** (no header lines):

```markdown
- Fix `ui_spin_stop` in `lib/ui.sh` hanging on Bash 5.2 when the caller traps `TERM`: the spinner and its children are stopped with `SIGKILL`, and on Bash 4 and later the spinner no longer starts a `sleep` process (#733).
```

- [ ] **Step 2: Prove it.** `bash tools/changelog.sh cat` prints the bullet.

- [ ] **Step 3: Commit** `changelog.d/733.md`: `docs(changelog): add the fragment for #733`.
