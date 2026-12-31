# Issue — issue

| | |
|---|---|
| Draft | `new-spinner-subshell-sigkill.kbajpai` |
| Updated | 2026-12-31 |

## Where this stands

Draft ready for review gate before filing on `kbajpai/codeo`.

## Questions

No open questions — root cause was reproduced directly from the reported `codeo go 757 --host spark` run on Bash 5.3.9 (`codeo 1.15.0`).

## Notes

- **Title:** `fix(ui): subshells inherit spinner PID and SIGKILL the parent's spinner`
- **Issue Type:** none (user-owned repository has no Issue Types)
- **Labels:** `bug`, `priority: medium`
- **Priority:** `medium` — worth doing; the command still completes normally, so the effect is limited to loud `Killed` job-control output on stderr during `codeo go` steps `[2/7]` and `[6/7]`.
- **Repro verified:** minimal Bash 5.3.9 script where a parent starts `prog_spin_start`, runs `out=$(go_branches)` calling `prog_spin_stop`, then calls `prog_step_done` reproduces the exact `<script>: line <N>: <pid> Killed ( sp=""; ... ) < /dev/null` dump.

### Draft Body

### Description

On an interactive TTY running Bash 5.3.9 (Linux) with `codeo 1.15.0`, `codeo go <N>` dumps Bash's full background job-control `Killed` diagnostic (including the entire spinner subshell body) to stderr twice — at `[2/7] branch` and `[6/7] verify`:

```text
  ◲ [2/7] branch  checking branches for #757... (0s)/home/kbajpai/.local/bin/codeo: line 463: 921913 Killed                     ( sp=""; trap '[ -z "$sp" ] || kill "$sp" 2>/dev/null || true; exit 0' INT TERM HUP; ... ) < /dev/null
  ✓ [2/7] branch  no existing branch for #757 (0s)
...
  ◱ [6/7] verify  verifying pushed branch... (0s)/home/kbajpai/.local/bin/codeo: line 463: 925323 Killed                     ( sp=""; trap '[ -z "$sp" ] || kill "$sp" 2>/dev/null || true; exit 0' INT TERM HUP; ... ) < /dev/null
  ✓ [6/7] verify  fix/757-fix-update-pool-update-can (0s)
```

**Steps to reproduce:**
1. Run `codeo go <N>` on a TTY in `codeo 1.15.0` (or run a minimal Bash script where a parent starts `prog_spin_start`, runs a command substitution `out=$(...)` that invokes `prog_spin_stop`, and then calls `prog_step_done`).
2. Observe that during `[2/7] branch` and `[6/7] verify`, `out=$(go_branches "$n" ...)` calls `branches_for`, which invokes `prog_transient_clear` → `prog_spin_stop` inside the command-substitution subshell.

**Observed:** The subshell inherits the parent shell's non-empty `prog_spin_pid`, so `prog_spin_stop` inside the subshell runs `kill -STOP` and `kill -KILL` against the parent's spinner PID (its `wait` fails silently because the spinner is not its own child). When control returns to the parent shell and `prog_step_done` runs line 463, Bash reports the unreaped `SIGKILL`'d background job to stderr with the entire subshell body.

**Expected:** A subshell never stops or signals a spinner owned by an ancestor shell, and `codeo go` steps `[2/7] branch` and `[6/7] verify` settle cleanly on a TTY with no `Killed` job-control output on stderr.

### Motivation / Context

`#746` updated spinner stop helpers (`prog_spin_stop`, `ui_spin_stop`, `inst_spin_stop`, `gate_prog_spin_stop`, `pool_spin_stop`, `cap_spin_stop`) to terminate spinners with `kill -STOP` + `kill -KILL` instead of `SIGTERM` so stops never hang. Before `#746`, a subshell calling `prog_spin_stop` sent `SIGTERM`, which the spinner's `trap '... exit 0' TERM` caught cleanly (still killing the parent's spinner prematurely, but silently). With `SIGKILL`, Bash prints the full `Killed` job-control notice whenever the job is killed outside the owning shell's `wait`.

### Key Requirements

- A spinner stop helper must only signal and wait on a spinner started by the same shell (never a spinner inherited from a parent shell via a subshell or command substitution).
- Calling `prog_transient_start`, `prog_transient_clear`, `prog_spin_start`, or `prog_spin_stop` inside a subshell must leave any active parent spinner intact and produce no `Killed` or job-control output on stderr.
- Apply the same subshell-ownership protection consistently across all spinner stop helpers (`prog_spin_stop` in `.devcontainer/codeo`, `ui_spin_stop` in `lib/ui.sh`, `inst_spin_stop` in `install.sh`, `gate_prog_spin_stop` in `scripts/gate.sh`, `pool_spin_stop` in `.devcontainer/codeo-pool.sh`, and `cap_spin_stop` in `.devcontainer/codeo-container.sh`), preserving Bash 3.2 portability where required.

### Acceptance Criteria

- [ ] Running `codeo go` steps that call `go_branches` / `branches_for` inside a command substitution while a TTY step spinner is active produces zero `Killed` or job-control output on stderr and settles each step cleanly.
- [ ] Invoking `prog_spin_stop` (and the equivalent stop helper in `lib/ui.sh`, `install.sh`, `scripts/gate.sh`, `codeo-pool.sh`, and `codeo-container.sh`) from a subshell does not terminate a parent shell's active spinner.
- [ ] Stopping a spinner from the owning shell still terminates the spinner and its child processes immediately without hanging (preserving `#733` and `#746` behaviour).
- [ ] Regression tests cover subshell calls while a parent spinner is active, and Bash 3.2 / macOS checks (`tests/mac-check.sh`) pass.

### Out of Scope

- Changing the `SIGKILL` stop strategy introduced in `#733` and `#746` for spinners owned by the calling shell.
- Changing how `codeo go` runs branch lookups (`branches_for`).

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `.devcontainer/codeo` (`prog_spin_start`, `prog_spin_stop`, `prog_transient_clear`, `prog_step_done`, `branches_for`, `cmd_go`)
- `lib/ui.sh`, `install.sh`, `scripts/gate.sh`, `.devcontainer/codeo-pool.sh`, `.devcontainer/codeo-container.sh`
- `#733`, `#746`

## Log

- 2026-12-31 — Phase 1 root-cause investigation reproduced subshell `Killed` spinner dump on Bash 5.3.9; full draft recorded for review gate · cost: unavailable · time: unavailable
