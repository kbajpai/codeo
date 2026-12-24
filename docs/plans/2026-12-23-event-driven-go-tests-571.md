# Event-driven `codeo go` terminal tests Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** No case in `tests/codeo-command-go-done-serve.test.sh` passes or fails because of how fast the machine is, or because another run of the same file is on it.

**Architecture:** One helper script, `$scratch/waitfor`, blocks until a file shows a pattern. Stubs, the pty wrapper and the spinner drivers call it where they slept for a fixed time, so each step waits for the event it needs. The TERM case signals the process ID it recorded instead of every process whose command line matches. Only test code changes.

**Tech Stack:** bash, util-linux `script(1)`, the stubbed-host harness in `tests/fixtures/codeo-command-lib.sh`.

**Spec:** issue #571 and `.codeo/571/plan.md` (Q1 answered; its Notes hold the root causes). No reference doc.

```mermaid
sequenceDiagram
    participant C as case
    participant W as pty wrapper
    participant G as codeo go (under script)
    participant S as stub
    C->>W: done_run go 5
    W->>G: script -qefc (PID recorded)
    G->>S: home-launch.sh start
    S-->>G: echo "#6 CACHED"
    G-->>W: spinner frame in the transcript
    W->>W: waitfor the frame
    W->>G: kill -TERM <recorded PID>
```

## Global Constraints

- **Only `tests/codeo-command-go-done-serve.test.sh` and `changelog.d/571.md` change.** `.devcontainer/codeo` and its template are not edited; a step that edits it on purpose restores it with `git checkout -- .devcontainer/codeo` before anything else.
- **No case is deleted or skipped, and each keeps testing the same behaviour** (issue requirement). Existing assertions stay as written unless a step says otherwise.
- **No assertion depends on an event landing inside a fixed short window.** No fixed `sleep` orders events. A `sleep` that only holds a process open, or the poll interval inside `waitfor`, is not an assertion window.
- **One ceiling, 120 s**, only to bound a hang. A wait that reaches it makes the running case print a `FAIL` line naming the file and the pattern.
- **Every `script(1)` call passes `-f`.** Without it the transcript is not written until `script` exits, and every wait on it times out (checked 2026-12-23 with util-linux 2.41.3).
- **No documentation page under `docs/` moves:** the change is to tests only. No invariants document, shared environment or `wiki` module is configured, so no `Needs lease:` and no `Runs on:` task.
- **The `shell` suite has no single-test filter.** The file run directly is the quick loop inside a task; each task's proof is `bash tests/run.sh`, run with no other full run on the machine (`tests/agy-boundary-real.test.sh` fails when two overlap, a separate problem).

## Review Focus

- A wait times out inside a stub or wrapper, whose exit status nobody reads, and the case still passes: the case runner must turn every timeout into a `FAIL` (Task 1).
- The TERM reaches a `codeo go 5` that this case did not start: the other process must survive (Task 2, the decoy).
- The launcher holds the `[y/N]` prompt back until after the answer: the case must fail, not pass (Task 2, Step 4).
- A pattern with `.*` matches across two spinner frames, because frames are separated by `\r` and not by newlines: `waitfor` splits on `\r` first (Task 1).
- A stub left running after `codeo go` was TERMed: it is stopped by its recorded PID (Task 2).

## File Structure

- Modify: `tests/codeo-command-go-done-serve.test.sh`: the helper and its case, the runner loop, `go_pty_setup`, `go_driver`, `go_tty_run`, and the case bodies named below.
- Create: `changelog.d/571.md`.

---

### Task 1: `waitfor`, and the spinner cases wait for frames

**Files:**
- Modify/Test: `tests/codeo-command-go-done-serve.test.sh`

**Interfaces:**
- Produces: `$scratch/waitfor <file> <ERE>`: exit 0 once a line of `<file>`, split also at `\r`, matches; after `${CM_WAIT_MAX:-120}` seconds it appends `waitfor: never saw /<ERE>/ in <file>` to `$scratch/wait-timeouts` and exits 1. `$scratch` is the parent of every `cm_dir`, so a stub reaches it as `"$d/../waitfor"`.
- Produces: `expect_no_wait_timeout`: if `$scratch/wait-timeouts` is not empty, `fail` with its content and empty it.

- [ ] **Step 1: Write the failing case** `t_waitfor_waits_for_a_frame_and_reports_a_missing_one`, added to `cases=(...)`. With `printf 'a\rframe two (3s)\r' >"$scratch/probe"`:
  - `"$scratch/waitfor" "$scratch/probe" '^frame two \(3s\)$'` exits 0.
  - `CM_WAIT_MAX=1 "$scratch/waitfor" "$scratch/probe" 'a.*frame'` exits 1 (two frames never match as one).
  - `$scratch/wait-timeouts` holds `never saw /a.*frame/`; the case then empties the file.
- [ ] **Step 2: Run it.** `bash tests/codeo-command-go-done-serve.test.sh` exits non-zero, `waitfor: No such file or directory`.
- [ ] **Step 3: Write the helper** near the top of the file, after the `source` lines:

```bash
cat >"$scratch/waitfor" <<WAITFOR
#!$bash_abs
end=\$((SECONDS + \${CM_WAIT_MAX:-${CM_WAIT_MAX:-120}}))
until tr '\r' '\n' 2>/dev/null <"\$1" | grep -qE -- "\$2"; do
    if ((SECONDS >= end)); then
        echo "waitfor: never saw /\$2/ in \$1" >>"$scratch/wait-timeouts"
        exit 1
    fi
    sleep 0.1
done
WAITFOR
chmod +x "$scratch/waitfor"
```

  Add `expect_no_wait_timeout` and call it in the runner loop after `"$current"`. The value baked in at generation matters because stubs run under `env -i`.
- [ ] **Step 4: Change `go_tty_run` to `script -qefc` and `go_pty_setup` to `-qefc`.**
- [ ] **Step 5: Replace the sleeps.** `go_driver` writes a `waitfor` function into the driver's header (it runs `$scratch/waitfor`), and driver bodies call `waitfor "$PWD/tty" '<ERE>'`. In stubs call `"$d/../waitfor" "$d/tty" '<ERE>'`, with `d=${PWD%/clone}` in `home-launch.sh` and `d=${0%/home/*}` in `codeo-container.sh`.

| Case | Replace | With a wait for (in order) |
|---|---|---|
| `t_spinner_label_follows_the_label_file` | `sleep 1.3`; `sleep 1.8` | `#12 \[6/9\] RUN npm ci`, then write `#13`; `#13 exporting layers`, then `\(2s\)` |
| `t_spinner_restart_keeps_elapsed` | `sleep 0.5` | `\(7s\)` |
| `t_spinner_label_no_color_has_no_escapes` | `sleep 1.5` | `#12 \[6/9\] RUN npm ci` |
| `t_spinner_stops_on_term_and_removes_nothing_it_does_not_own` | `sleep 0.5` | `#12 building` |
| `t_spinner_no_color_frame_has_fixed_width` | `sleep 1.3`; `sleep 1.8` | `#12 \[6/9\]`, then write `#13 done`; `#13 done` |
| `t_spinner_no_color_frame_fits_what_stop_erases` | `sleep 2.5` | `\(99998s\)` |
| `t_go_tty_fallback_spinner_shows_the_build_line` | stub `sleep 2.5` | `starting container\.\.\. — #12 \[6/9\] RUN npm ci \(` |
| `t_go_tty_quiet_spinner_shows_live_activity` | stub `sleep 2`; `sleep 1.5` | `#6 CACHED.*\([1-9][0-9]*s\)`, then echo `#7`; `starting container\.\.\. — #7 exporting` |

  `t_spinner_term_exits_143` and the `sleep 5 &` after a `kill -TERM $$` have no window and stay.
- [ ] **Step 6: Run the file.** `bash tests/codeo-command-go-done-serve.test.sh` prints `all cases passed`.
- [ ] **Step 7: Check a missing event fails loudly.** In `.devcontainer/codeo`, `go_capture_loop`, delete the line that writes `${l:0:48}` to `$prog_label_file` (and keep the `if` valid with `:`). `CM_WAIT_MAX=5 bash tests/codeo-command-go-done-serve.test.sh` exits 1 with `waitfor: never saw` lines for the two `t_go_tty_*spinner*` cases. Then `git checkout -- .devcontainer/codeo`.
- [ ] **Step 8: Commit** `test(go): wait for spinner frames instead of sleeping (#571)`.

**Proof of done (Task 1):** `bash tests/run.sh` exits 0.

### Task 2: the typed answer waits for the prompt, and the TERM goes to one PID

**Files:**
- Modify/Test: `tests/codeo-command-go-done-serve.test.sh`

**Interfaces:**
- Consumes: `$scratch/waitfor`, `expect_no_wait_timeout` (Task 1).

- [ ] **Step 1: Write the failing check** in `t_go_term_stops_spinner_and_removes_label_file`. Before `done_run`, start a decoy whose command line is exactly that of the case's `codeo go`:

```bash
mkfifo "$cm_dir/5"
(cd "$cm_dir" && exec -a "$bash_abs $script go" cat 5) &
local decoy=$!
```

  After the run: `kill -0 "$decoy" 2>/dev/null || fail "the TERM reached a codeo go 5 this case did not start"`, then `kill "$decoy" 2>/dev/null || true; wait "$decoy" 2>/dev/null || true`.
- [ ] **Step 2: Run it.** The file exits 1 with that `FAIL` line.
- [ ] **Step 3: Rewrite the case's wrapper.**
  - The command under `script -qefc` is `"$bash_abs" -c 'echo $$ >"$0"; exec "$@"' "$cm_dir/go.pid" "$bash_abs" "$script" "$@"`, quoted with `printf '%q '`.
  - Replace the 40-step poll and `sleep 1` with `"$scratch/waitfor" "$cm_dir/tty" 'starting container\.\.\. — #6 CACHED'`, then the `compgen` line, then `kill -TERM "$(cat "$cm_dir/go.pid")"`, then `wait $sp`.
  - In the stub, `sleep 20` becomes `echo $$ >"${PWD%/clone}/hl.pid"` and `exec sleep 120`.
  - Both `pkill` uses go, with the `skip … no pkill` line: clean up with `kill "$(cat "$cm_dir/hl.pid")" 2>/dev/null || true`.
- [ ] **Step 4: Make the answer follow the prompt** in `go_pty_setup`. The left side of the pipe becomes: nothing when `$cm_dir/typed` does not exist, else `"$scratch/waitfor" "$cm_dir/tty" 'Create another\? \[y/N\]' && cat "$cm_dir/typed"`. Then prove the case now sees a held-back prompt: in `.devcontainer/codeo`, `go_capture_loop`, change `*"[y/N] "` to `*"[never] "`; `CM_WAIT_MAX=5 bash tests/codeo-command-go-done-serve.test.sh` exits 1 with `FAIL t_go_quiet_prompt_is_not_held_back`, and the two `..._shows_the_duplicate_list_...` cases print `FAIL` lines too. Then `git checkout -- .devcontainer/codeo`. Before this step the same edit leaves `t_go_quiet_prompt_is_not_held_back` passing and `t_go_quiet_prompt_shows_the_duplicate_list_first` ends the whole file with no `FAIL` line (checked 2026-12-23 on a copy): in that case add `|| true` to the four `p=`, `h=`, `r=`, `a=` pipelines so it reaches its own `fail`.
- [ ] **Step 5: Run the file.** `bash tests/codeo-command-go-done-serve.test.sh` prints `all cases passed`, including `t_go_quiet_prompt_shows_the_duplicate_list_first` and `t_go_verbose_prompt_shows_the_duplicate_list_once`, which share the wrapper. `grep -nE 'pkill|sleep [0-9]+\.[0-9]|sleep 3' tests/codeo-command-go-done-serve.test.sh` prints only the `sleep 0.1` inside `waitfor`.
- [ ] **Step 6: Commit** `test(go): signal only the case's own go and type after the prompt (#571)`.

**Proof of done (Task 2):** `bash tests/run.sh` exits 0.

### Task 3: changelog, and the proof under load

**Files:**
- Create: `changelog.d/571.md`

- [ ] **Step 1: Write the fragment**, one bullet in the form of the other fragments (`bash tools/changelog.sh cat` shows them): the `codeo go` terminal tests wait for events instead of fixed times, and a second run of the suite on the same machine no longer kills them `(#571)`. Run `bash tools/changelog.sh cat`: exit 0, the bullet is there.
- [ ] **Step 2: Commit** `docs(changelog): note the event-driven go tests (#571)`.
- [ ] **Step 3: Run the load proof** from the repository root, saved as a script in a `mktemp -d` directory and run in the background (it takes tens of minutes):

```bash
d=$(mktemp -d)
(while [ ! -e "$d/stop" ]; do bash tests/run.sh >/dev/null 2>&1; done) &
load=$!
ok=0
for i in $(seq 20); do
    if taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh codeo-command-go-done-serve >"$d/$i.log" 2>&1; then ok=$((ok + 1)); fi
done
touch "$d/stop"
wait "$load"
echo "passed $ok/20; logs in $d"
```

  Expected: `passed 20/20`. The second run is only load; its result is not read. Let it finish rather than killing it, so no test user is left behind.
- [ ] **Step 4: Run the full suite once** with nothing else running: `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh`, exit 0.

**Proof of done (Task 3):** `bash tests/run.sh` exits 0, Step 3 printed `passed 20/20`, and `git status --short` prints nothing.
