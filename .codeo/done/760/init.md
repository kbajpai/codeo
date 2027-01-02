# Issue #760 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/760 |
| Branch | `fix/760-fix-ui-subshells-inherit-spinner` |
| Owner | kbajpai |
| Updated | 2027-01-02 |

## Where this stands

Initialized branch `fix/760-fix-ui-subshells-inherit-spinner` off `origin/main` at `a28a2e9795528843a41da9ad0c544990ba1dcbb9`, claimed `#760`, and handed off to `/codeo:plan`.

## Questions

None.

## Notes

- 2027-01-02 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/760 — fix(ui): subshells inherit spinner PID and SIGKILL the parent's spinner |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/760-fix-ui-subshells-inherit-spinner` off `main` at `a28a2e9795528843a41da9ad0c544990ba1dcbb9` |
| Board | Ready → In progress |

**Problem.** Subshells and command substitutions (such as `out=$(go_branches ...)` in `codeo go`) inherit the parent shell's non-empty spinner PID variable. When a helper inside the subshell calls `prog_spin_stop` (or any of the five sibling `*_spin_stop` helpers), it sends `SIGSTOP`+`SIGKILL` to the parent's spinner PID; Bash then dumps the full `Killed` job-control diagnostic to stderr when the parent next reaps or settles the step.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Running `codeo go` steps that call `go_branches` / `branches_for` inside a command substitution while a TTY step spinner is active produces zero `Killed` or job-control output on stderr and settles each step cleanly.
- [ ] Invoking `prog_spin_stop` (and the equivalent stop helper in `lib/ui.sh`, `install.sh`, `scripts/gate.sh`, `codeo-pool.sh`, and `codeo-container.sh`) from a subshell does not terminate a parent shell's active spinner.
- [ ] Stopping a spinner from the owning shell still terminates the spinner and its child processes immediately without hanging (preserving `#733` and `#746` behaviour).
- [ ] Regression tests cover subshell calls while a parent spinner is active, and Bash 3.2 / macOS checks (`tests/mac-check.sh`) pass.

**Out of scope.** Changing the `SIGKILL` stop strategy introduced in `#733` and `#746` for spinners owned by the calling shell; changing how `codeo go` runs branch lookups (`branches_for`).

**Open at intake.** None.

## Log

- 2027-01-02 — initialized: branch fix/760-fix-ui-subshells-inherit-spinner off main at a28a2e9795528843a41da9ad0c544990ba1dcbb9 · cost: codeo 1.15.0 · 150m · gemini-4-neon-high 1.4M in + 33.6M cached / 111k out · gemini-helium-tiered-xhigh 326k in + 2.9M cached / 100k out · time: model 15m00s · tools 7m35s · network 4m39s · engineer 65m14s · idle 57m21s · wall 149m49s · on unrecorded
