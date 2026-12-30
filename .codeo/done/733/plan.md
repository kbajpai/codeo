# Issue #733 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/733 |
| Branch | `fix/733-fix-ui-ui-spin-stop` |
| Updated | 2026-12-30 |

## Where this stands

Planned and approved. Next: review and commit the plan file, then `/codeo:implement`.

## Questions

### Q1 — How should `ui_spin_stop` stop the spinner?

**Why it matters:** it decides which lines of `lib/ui.sh` change and whether a stop can ever be
delayed. The spinner today ticks with an external `sleep` child, and only the spinner's own `TERM`
trap kills that child. `SIGKILL` skips the trap, so a plain copy of #711's fix would leave a
`sleep` behind for up to one tick, against the second acceptance criterion. #711 avoided this
because the gate spinner ticks with `read -t` and has no child.
**Options:**
- **`SIGKILL` at once, and tick with `read -t` on Bash 4 and later** (as `gate_prog_spin_start`
  does). No `sleep` child exists, so nothing is left behind and a stop never waits. Changes both
  `ui_spin_start` (tick order) and `ui_spin_stop`.
- **`SIGTERM`, a short bounded wait, then `SIGKILL`.** The tick stays as it is. A normal stop
  cleans up through the trap; a dropped `SIGTERM` costs the wait (about 0.5 s) and can leave a
  `sleep` for one tick. Changes only `ui_spin_stop`, and adds a polling loop to it.
- **`SIGKILL` at once, tick unchanged.** The smallest diff, but every stop leaves a `sleep` for up
  to 0.12 s.

**Suggested:** the first. It is the pattern #711 already proved, and it is the only one that
meets both acceptance criteria with no wait.

**Answer:**
Option 1 — SIGKILL at once, and tick with read -r -t on Bash 4+.

### Q2 — On Bash 3.2 (macOS `/bin/bash`), may the `sleep` outlive the stop by one tick?

**Why it matters:** only applies if Q1 is answered with `SIGKILL` at once. Bash 3.2 cannot do
`read -t 0.12`, so the spinner must keep its `sleep` tick there, and `SIGKILL` then leaves that
`sleep` running for at most 0.12 s. The dropped-`SIGTERM` bug itself is Bash 5.2 only. The answer
decides whether `ui_spin_stop` gets a second, Bash 3.2 branch and what the `mac` suite's test
asserts.
**Options:**
- **Yes.** One code path: `SIGKILL` everywhere. On Bash 3.2 the test checks the `sleep` is gone
  one tick after the stop.
- **No, keep `SIGTERM` first on Bash 3.2.** `ui_spin_stop` sends `SIGTERM`, waits a bounded
  time, then `SIGKILL`, on Bash before 4 only. Two code paths, and nothing is left behind unless
  the `SIGTERM` is ignored.
- **No, tick with `read -t 1` on Bash 3.2.** No child anywhere, but the spinner frame on macOS
  `/bin/bash` then moves once a second, not eight times.

**Suggested:** yes. The leftover is 0.12 s at most, on one shell, and it keeps one code path.

**Answer:**
Option 1 (one code path) — and if easy, kill pgrep -P "$_ui_spin_pid" children before kill -KILL "$_ui_spin_pid" (like _codeo_kill_tree KILL) so even Bash 3.2 leaves no sleep behind without needing a separate SIGTERM path.

## Notes

- Test approach, not a question: the test drives the real spinner under the pty harness with a
  `TERM` trap in the caller and a `kill` wrapper that drops every signal but `KILL` to the spinner,
  which is what Bash 5.2 does to the `SIGTERM`. A watchdog fails the test if `ui_spin_stop` has not
  returned. It needs no hook in `lib/ui.sh`, and it hangs on today's code on any Bash version.
- One plan under `docs/plans`, one pull request. No reference document: nothing here is a standing
  decision beyond the code comment.

- Q1 and Q2 were answered in the conversation; the answers above are the engineer's words.
- It is easy: `lib/ui.sh` does not source `lib/env.sh`, so the plan writes a one-level `pgrep -P`
  loop in place rather than calling `_codeo_kill_tree`. The spinner has no grandchildren.
- The test was tried in a scratch copy: it fails on today's `lib/ui.sh` and passes with the change.
- Out of scope, to be filed with `/codeo:issue`: `inst_spin_stop` (`install.sh`), `pool_spin_stop`
  (`codeo-pool.sh`) and `cap_spin_stop` (`codeo-container.sh`) use the same `kill` then `wait`
  pattern, and their scripts trap `TERM`.

## Outcome

Plan: `docs/plans/2026-12-30-733-ui-spin-stop-sigkill.md` (approved; one pull request, two tasks).
Shape: a plan under `docs/plans`, with no reference document.

**Decided.** `ui_spin_stop` kills the spinner's children and then the spinner with `SIGKILL` (Q1,
Q2). On Bash 4 and later the spinner ticks with `read -t` and has no `sleep` child; Bash 3.2 keeps
the `sleep` tick.

**Rejected.** `SIGTERM` with a bounded wait before `SIGKILL` (a delay, and a second code path);
`SIGKILL` with the tick unchanged (leaves a `sleep` after every stop); a once-a-second tick on
Bash 3.2.

**Documentation.** No page under `docs/` moves; `changelog.d/733.md` is added.

**Left for triage.** The three other spinner copies named under Notes; `/codeo:issue` cannot run in
this container.

### Footprint

```
files:      lib/ui.sh, tests/ui.test.sh, changelog.d/**, docs/plans/2026-12-30-733-ui-spin-stop-sigkill.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-30 — Q1-Q2 raised · cost: codeo 1.14.0 · 1m · fable-5-2 73k in + 547k cached / 6k out · time: model 1m11s · tools 0m03s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m14s · on linux-x86_64
- 2026-12-30 — planned: docs/plans/2026-12-30-733-ui-spin-stop-sigkill.md · cost: codeo 1.14.0 · 77m · fable-5-2 82k in + 839k cached / 9k out · sonnet-5-6 121k in + 1.6M cached / 23k out · time: model 3m50s · tools 2m37s · network 0m21s · engineer 70m33s · idle 0m00s · wall 77m21s · on linux-x86_64
