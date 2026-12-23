# Issue #571 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/571 |
| Branch | `fix/571-timing-sensitive-codeo-go-tests` |
| Updated | 2026-12-23 |

## Where this stands

Planned: `docs/plans/2026-12-23-event-driven-go-tests-571.md`. Q1-Q4 are answered, the footprint is recorded, nothing is open. Next is `/codeo:implement`, once the plan file is committed.

## Questions

### Q1 — Fix only the five named cases, or every case in the file built the same way?

**Why it matters:** the five named cases fail for two different reasons (Notes, "What is wrong"). Fixing them means changing two shared pieces: the `pkill -f` in the TERM case, and `go_pty_setup`'s fixed `sleep 3` before the typed answer. The second already carries two cases the issue does not name (`t_go_quiet_prompt_shows_the_duplicate_list_first`, `t_go_verbose_prompt_shows_the_duplicate_list_once`), so those are fixed whichever option is chosen. What is left open is eight more cases in the same file that assert on a spinner frame drawn inside a fixed sleep and that the issue does not name:

- `t_go_tty_fallback_spinner_shows_the_build_line` (`sleep 2.5` in the stub; needs a frame carrying the build line inside it)
- `t_spinner_label_follows_the_label_file` (`sleep 1.3` / `sleep 1.8`; needs both labels and a `(2s)` or `(3s)` counter)
- `t_spinner_restart_keeps_elapsed` (`sleep 0.5`; needs a `(7s)` or `(8s)` frame)
- `t_spinner_label_no_color_has_no_escapes` (`sleep 1.5`)
- `t_spinner_stops_on_term_and_removes_nothing_it_does_not_own` (`sleep 0.5` before the TERM; needs a frame with the label)
- `t_spinner_no_color_frame_has_fixed_width` (`sleep 1.3` / `sleep 1.8`; the last frame must carry the new text)
- `t_spinner_no_color_frame_fits_what_stop_erases` (`sleep 2.5`)
- `t_spinner_term_exits_143` has no window of its own and stays as it is under every option.

None of these was seen to fail, in the two QC passes or in my load runs. They are the same construction as `t_go_tty_quiet_spinner_shows_live_activity`, which the issue does name on that ground alone. The issue's second criterion ("no assertion depends on an event landing inside a fixed short window") does not say whether it means the five cases or the file.

**Options:**
- **(a) The five, plus the seven sibling cases, in this plan** (recommended). One helper (wait until the transcript shows a frame, with a long ceiling that only bounds a hang) replaces the sleeps in all of them, so the extra cost is seven small edits to the test bodies and the same proof run. The second criterion then holds for the whole file, and the gate does not meet the same flake again from a case nobody named.
- **(b) The five only.** The plan touches the two shared pieces and the bodies of the five. The seven siblings keep their fixed sleeps and go into a promise line for `/codeo:issue`.
- **(c) no preference, you pick.** I would take (a).

**Answer:**
(a). Fix the five named cases plus the seven sibling spinner cases in `tests/codeo-command-go-done-serve.test.sh` using the shared event-driven wait helper.
(Answered in the conversation, 2026-12-23; recorded here.)

### Q2 — Overlap with #568

**Why it matters:** #568 (`feat/568-wire-single-engine-host-modes`, kbajpai, at plan) also changes `glob:tests/**` and `glob:docs/**`. The first includes the test file this plan edits; under `docs/` the two write different files.
**Options:** proceed and coordinate · sequence after #568 · re-scope.

**Answer:**
Proceed and coordinate. "#568 and #572 also touch `tests/codeo-command-go-done-serve.test.sh` (fine to proceed and coordinate; #571 is focused on this one file and will likely land first)."
(Answered in the conversation, 2026-12-23; recorded here.)

### Q3 — Overlap with #572

**Why it matters:** #572 (`feat/572-mac-check-runs-no-codeo`, kbajpai, at plan) also changes `glob:tests/codeo-command*.test.sh` and `glob:changelog.d/**` (the fragments are separate files). Its dossier ports these terminal cases to macOS, `script` included. This plan adds `-f` (GNU) to every `script` call, which the port has to carry over (`-F` on BSD).
**Options:** proceed and coordinate · sequence after #572 · re-scope.

**Answer:**
Proceed and coordinate. "#568 and #572 also touch `tests/codeo-command-go-done-serve.test.sh` (fine to proceed and coordinate; #571 is focused on this one file and will likely land first)."
(Answered in the conversation, 2026-12-23; recorded here.)

### Q4 — Overlap with #570

**Why it matters:** #570 (`fix/570-quiet-output-can-hide-real`, kbajpai, at plan) lists `glob:changelog.d/**`. This plan adds only its own `changelog.d/571.md`, so there is nothing to merge by hand. It is not one you named.
**Options:** proceed and coordinate (recommended) · sequence after #570 · re-scope.

**Answer:**
Proceed and coordinate (separate files under `changelog.d/`).
(Answered in the conversation, 2026-12-23; recorded here.)

## Notes

### What is wrong (explored 2026-12-23, read-only)

- **Three of the five are killed by another run of the same file.** `t_go_term_stops_spinner_and_removes_label_file` ends its wrapper with `pkill -TERM -f "^$bash_abs $script go 5$"`. `$script` is the checkout's `.devcontainer/codeo`, so the pattern matches every `codeo go 5` on the machine that was started from this checkout, whichever run started it. A second run of the suite (a reviewer's, a second `bash tests/run.sh`) is TERMed mid-case and exits 143. That is the "pty spinner case, exit 143" and the `go stderr lacks [5/7] init` of #555's QC, and the `home not created` of #556's: `t_go_and_done_emit_plain_progress_without_ansi_on_pipe` and `t_go_creates_a_missing_home` have no timing construct of their own.
- **Reproduced.** Two loops of `bash tests/codeo-command-go-done-serve.test.sh` beside two `bash tests/run.sh` (load average about 26 on 8 CPUs): 4 of the first 6 file runs failed. `t_go_and_done_emit_plain_progress_without_ansi_on_pipe` failed with `go: exit 143, err: [1/7] home ready (1s)`, and `t_go_term_stops_spinner_and_removes_label_file` failed three times with `no codeo-go-label.* file existed before TERM`. Two copies of the file alone, with no other load, passed 3 of 3 pairs, so the kill needs the two TERM cases to overlap.
- **The TERM case also has its own windows.** Its wrapper polls 40 × 0.25 s for `starting container` in the transcript, then goes on whether or not it appeared; `sleep 1`; then looks for the label file. The stub holds step 7 open with `sleep 20`. A `go` that needs more than 10 s to reach step 7 fails the case, and one TERMed by another run has already removed its label file.
- **`t_go_quiet_prompt_is_not_held_back`**: `go_pty_setup` types the answer after a fixed `sleep 3`. When `go` reaches the prompt later than that, the answer is already in the pty, the fallback never waits, the prompt and the next line arrive as one line, and the line still passes the `: TODO — ` filter. The case then passes without the prompt ever being shown early: it can pass falsely as well as fail.
- **`t_go_tty_quiet_spinner_shows_live_activity`**: the stub prints `#6 CACHED`, sleeps 2 s, prints `#7 exporting`, sleeps 1.5 s. The spinner ticks once a second from a background subshell, so each assertion needs a tick to land inside its window.
- **No product change is needed.** `.devcontainer/codeo` (`prog_spin_start`, `go_capture_loop`, the traps of `cmd_go`) behaves as its tests say; the windows are all in `tests/codeo-command-go-done-serve.test.sh`.

### Calls I am making (say so under Q1's answer if any is wrong)

- **Events, not windows.** A stub or wrapper waits until the transcript (or the label file) shows what the assertion needs, then moves on. Every wait has one long ceiling (120 s) that only bounds a hang and ends in a `FAIL` line that says what never appeared; no assertion passes or fails because of where an event fell inside it.
- **The TERM goes to a recorded process ID**, never to a command-line pattern: the wrapper runs `bash -c 'echo $$ >pidfile; exec bash codeo go 5'`, so the file holds the ID of that case's own `codeo go`. This also removes the case's need for `pkill` (and its `skip` line when `pkill` is missing).
- **Proof is the house rule** (`CONTRIBUTING.md`, "A change to a test's timing is checked under load"): `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh codeo-command-go-done-serve`, 20 times, and one full-suite run the same way, with a second `bash tests/run.sh` looping beside it, which is the condition the issue names and the one that reproduces the kill. The second run is only load: its own result is not read, and the one full-suite run that must pass runs with no other full run beside it (see the `agy-boundary-real` line under Out of scope). No single-case runner is added to the test file.
- **Shape:** a plan under `docs/plans/`, no reference doc. Files: `tests/codeo-command-go-done-serve.test.sh`, `changelog.d/571.md`. No page under `docs/` moves: the change is to tests only.

### Out of scope

- Promised later work, no issue yet: `tests/gate.test.sh` `t_term_kills_the_gates_grandchildren` asserts with `pgrep -f 'sleep 61.457'`, a pattern that matches the same grandchild of any other run of that file on the machine, so `grandchild gone` can fail when two runs overlap. Same class as this issue, another file; to be filed with `/codeo:issue` in a home checkout (the role check refuses `/codeo:issue` in this issue's container).
- Promised later work, no issue yet: `tests/agy-boundary-real.test.sh` fails when two full suite runs overlap on one machine (2026-12-23: many `FAIL` lines in both runs, among them `session returned 3: reaped: codeo-agy-…`; the file alone then passed, exit 0, and no test user was left). My reading, not traced in the code: one run's `agy-boundary.sh reap` removes the other run's throwaway user. Another file, not one of the five tests; to be filed with `/codeo:issue` in a home checkout.

## Outcome

**Plan:** `docs/plans/2026-12-23-event-driven-go-tests-571.md`, approved as drafted on 2026-12-23. Shape: an executable plan only, no reference doc (test code, no architectural choice).

**Decisions.**
- Fix the five named cases and the seven sibling spinner cases (Q1); the two duplicate-list cases share the changed wrapper.
- One helper, `waitfor <file> <pattern>`, replaces the fixed sleeps; a single 120 s ceiling only bounds a hang and always ends in a `FAIL` line.
- The TERM goes to the case's recorded process ID. The `pkill -f` pattern, which killed other runs' `codeo go`, goes.
- Every `script` call gets `-f`, so a running case can read its own transcript.
- Only the test file and `changelog.d/571.md` change. No product change.
- Proof: 20 runs of the file beside a looping full suite, then one full suite run alone.

**Rejected.** Fixing the five only (Q1); longer sleeps in place of event waits; a single-case runner in the test file.

**Documentation pages:** none; the change is to tests only.

**Intake questions:** none were open.

**For triage (not filed):** the `gate.test.sh` and `agy-boundary-real.test.sh` concurrent-run clashes, under `## Notes`.

### Footprint

```
files:      tests/codeo-command-go-done-serve.test.sh, changelog.d/571.md, docs/plans/2026-12-23-event-driven-go-tests-571.md
wiki:       none
exclusive:  none
sequenced:  beside #568 — glob:tests/**, glob:docs/** (Q2); beside #572 — glob:tests/codeo-command*.test.sh, glob:changelog.d/** (Q3); beside #570 — glob:changelog.d/** (Q4)
```


## Log

- 2026-12-23 — Q1-Q1 raised · cost: codeo 1.7.0 · 18m · fable-5-2 145k in + 1.7M cached / 20k out · time: model 3m29s · tools 14m58s · network 0m00s · engineer 0m00s · idle 0m00s · wall 18m27s · on linux-x86_64
- 2026-12-23 — Q2-Q4 raised, plan drafted for approval · cost: codeo 1.7.0 · 46m · fable-5-2 149k in + 1.8M cached / 21k out · sonnet-5-6 181k in + 2.2M cached / 29k out · time: model 17m40s · tools 18m25s · network 0m19s · engineer 9m13s · idle 0m00s · wall 45m37s · on linux-x86_64
- 2026-12-23 — planned: docs/plans/2026-12-23-event-driven-go-tests-571.md · cost: codeo 1.7.0 · 47m · fable-5-2 149k in + 1.8M cached / 21k out · sonnet-5-6 187k in + 3M cached / 32k out · time: model 18m02s · tools 18m25s · network 0m30s · engineer 9m52s · idle 0m00s · wall 46m49s · on linux-x86_64
