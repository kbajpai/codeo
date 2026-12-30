# Issue #733 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/733 |
| Branch | `fix/733-fix-ui-ui-spin-stop` |
| Updated | 2026-12-30 |

## Where this stands

Explored `lib/ui.sh`, `scripts/gate.sh` (#711's fix), `tests/ui.test.sh` and the three callers.
No other workflow is in flight. Blocked on Q1 and Q2, which decide how the spinner is stopped;
the draft follows once both are answered.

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

## Notes

- Test approach, not a question: the test drives the real spinner under the pty harness with a
  `TERM` trap in the caller and a `kill` wrapper that drops every signal but `KILL` to the spinner,
  which is what Bash 5.2 does to the `SIGTERM`. A watchdog fails the test if `ui_spin_stop` has not
  returned. It needs no hook in `lib/ui.sh`, and it hangs on today's code on any Bash version.
- One plan under `docs/plans`, one pull request. No reference document: nothing here is a standing
  decision beyond the code comment.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-30 — Q1-Q2 raised · cost: codeo 1.14.0 · 1m · fable-5-2 73k in + 547k cached / 6k out · time: model 1m11s · tools 0m03s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m14s · on linux-x86_64
