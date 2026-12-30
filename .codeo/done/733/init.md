# Issue #733 — init

| | |
|---|---|
| Issue | [#733](https://github.com/kbajpai/codeo/issues/733) |
| Branch | `fix/733-fix-ui-ui-spin-stop` |
| Owner | kbajpai |
| Base | `main` at `8443b60dcc5d6e584153c216af8453a624e1eb38` |
| Updated | 2026-12-30 |

## Where this stands

Branch `fix/733-fix-ui-ui-spin-stop` off `main` at `8443b60dcc5d6e584153c216af8453a624e1eb38`. Next: `/codeo:plan`, in the issue's container.

## Questions

None.

## Notes

- 2026-12-30 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/733 — fix(ui): ui_spin_stop can hang on Bash 5.2 when the caller traps TERM |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/733-fix-ui-ui-spin-stop` off `main` at `8443b60dcc5d6e584153c216af8453a624e1eb38` |
| Board | Ready → In progress |

**Problem.** `ui_spin_stop` in `lib/ui.sh` sends its spinner `SIGTERM` and then blocks in `wait`.
On Bash 5.2, a `SIGTERM` arriving while the subshell is still starting can be dropped when the parent traps `TERM`, so the spinner loops and `wait` never returns.
This is inferred from the code and from #711's fix to `gate_prog_spin_stop`; it has not been reproduced in `ui_spin_stop`.
Stopping must always return, leave no `sleep` behind, and keep the line erase and cursor restore as they are.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A test in which the spinner does not respond to `SIGTERM` shows `ui_spin_stop` returning; it fails on today's `lib/ui.sh`.
- [ ] After `ui_spin_stop`, the spinner and its `sleep` child are gone.
- [ ] The existing test suites pass.

**Out of scope.** `gate_prog_spin_stop`, fixed by #711.

**Open at intake.** Nothing left open. The issue was not reproduced: the filing container has Bash 5.3.9.

## Log
- 2026-12-30 — initialized: branch fix/733-fix-ui-ui-spin-stop off main at 8443b60dcc5d6e584153c216af8453a624e1eb38 · cost: codeo 1.14.0 · 1m · sonnet-5-6 65k in + 725k cached / 5k out · time: model 0m40s · tools 0m01s · network 0m04s · engineer 0m00s · idle 0m00s · wall 0m45s · on unrecorded
