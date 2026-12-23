# Issue #571 — issue

## Questions

None: the engineer's triage answers (2026-12-23) settle the scope.

## Draft

Title: Timing-sensitive codeo go tests fail on a loaded machine

### Description

Several `codeo go` tests in `tests/codeo-command-go-done-serve.test.sh` failed on a loaded machine and passed on rerun:

- `t_go_and_done_emit_plain_progress_without_ansi_on_pipe` and `t_go_term_stops_spinner_and_removes_label_file` (failed once each during #555's QC).
- `t_go_creates_a_missing_home` (failed once during #556's QC while another process ran tests).

Two more are timing-dependent by construction, found in review and not seen to fail: `t_go_tty_quiet_spinner_shows_live_activity` (needs a frame inside a 2 s window) and `t_go_quiet_prompt_is_not_held_back` (fixed `sleep 3`).

### Motivation / Context

The local gate runs this suite, so a flake blocks a merge or teaches people to rerun until green.

### Key Requirements

- The named tests do not depend on how fast the machine is.
- They keep testing the same behaviour; none is deleted or skipped to get there.

### Acceptance Criteria

- [ ] Each of the five tests passes 20 consecutive runs while the machine is under load (for example a second `bash tests/run.sh`).
- [ ] No assertion depends on an event landing inside a fixed short window.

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

- #555 `qc.md` F4 (round 4); #556 `qc.md` G8 and H5.

## Log

- 2026-12-23 — drafted from triage, at the review gate
- 2026-12-23 — approved and filed as #571
