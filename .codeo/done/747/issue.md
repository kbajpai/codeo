# Issue #747 — issue

| | |
|---|---|
| Issue | [#747](https://github.com/kbajpai/codeo/issues/747) |
| Updated | 2026-12-30 |

## Where this stands

Filed as [#747](https://github.com/kbajpai/codeo/issues/747).

## Questions

None open. Scope was answered in triage 2026-12-31 (Q3: "as suggested").

## Draft

Title: fix(tests): gate hangup case fails when SIGHUP is ignored
Labels: bug, priority: low

### Description

`t_hangup_after_success_overwrites_it` in `tests/gate.test.sh` fails when the test run starts with `SIGHUP` ignored, as some tool shells do.

Steps to reproduce, from the repository root:

```
(trap '' HUP; GATE_ONLY=t_hangup_after_success bash tests/gate.test.sh)
```

Observed: `FAIL: t_hangup_after_success_overwrites_it — exit code: want [129] got [4]`. Without `trap '' HUP` the case passes. A shell cannot trap a signal that was ignored when it started, so the gate under test never sees the hangup.

### Motivation / Context

A QC run from such a shell reports a failure that is not in the change.

### Acceptance Criteria

- [ ] The command above passes, or the case reports that it was skipped and why.
- [ ] With the default `SIGHUP` disposition the case still runs and still checks exit 129.

### Out of Scope

- Changing how `scripts/gate.sh` handles signals.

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

- `tests/gate.test.sh`, `signal_while_blocked`
- Found in QC of #739

## Outcome

Filed as #747 (https://github.com/kbajpai/codeo/issues/747), approved by the engineer.

## Log

- 2026-12-30 — filed as #747 (https://github.com/kbajpai/codeo/issues/747) · cost: unavailable · time: unavailable
