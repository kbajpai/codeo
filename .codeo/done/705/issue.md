# Issue #705 — issue

| | |
|---|---|
| Draft | `new-gate-mac-discards-stderr.kbajpai` |
| Updated | 2026-12-27 |

## Where this stands

Filed as #705. No question is open.

## Questions

None: filing was chosen in triage (2026-12-27, Q1).

## Draft

**Title:** fix(gate): the Mac worker discards standard error after the first suite
**Labels:** bug, priority: medium (the verdict is right; only diagnostics are lost)

### Description

`scripts/gate-mac.sh` discards its own standard error partway through a run. It closes the suite lock with `exec 8>&- 2> /dev/null || true`. Because `exec` has no command there, the `2> /dev/null` applies to the rest of the script, not only to the close.

Two of those places are followed by output that matters:

- After a suite command fails, the redirection runs just before `echo "gate-mac: suite <name> FAIL (exit <rc>)" >&2`, so that line is never written.
- After a suite passes, the redirection runs before the next one starts, so every later Mac suite runs with standard error discarded.

The pass or fail verdict is not affected.

**Expected:** every Mac suite's standard error and the `gate-mac: suite <name> FAIL` line reach the gate's Mac log.

**How it was confirmed:** by reading the script on `main` at `88e55c49`, and by this check of the shell behaviour, which prints nothing:

```bash
bash -c 'exec 8>/dev/null; exec 8>&- 2>/dev/null || true; echo AFTER >&2'
```

The script itself was not run with two suites.

### Motivation / Context

When a Mac suite fails, the log can lack both the failure line and the error output that says why. This repository has one Mac suite today, so it loses the failure line; a project with several loses the later suites' error output too.

### Acceptance Criteria

- [ ] With two Mac suites where the first passes and the second writes to standard error and fails, the output holds the second suite's text and its `gate-mac: suite <name> FAIL` line.
- [ ] With one failing Mac suite, the `gate-mac: suite <name> FAIL` line is written.
- [ ] A test in `tests/gate-mac.test.sh` covers this and fails on today's script.
- [ ] Exit codes are unchanged.

### Out of Scope

- `scripts/gate-linux.sh`.
- The mapping of suite exit codes.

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

- `scripts/gate-mac.sh`: the `exec 8>&- 2> /dev/null || true` lines
- Surfaced while fixing #681: `.codeo/done/681/qc.md` and `plan.md`

## Outcome

Filed #705 with `bug` and `priority: medium`, approved by the engineer.

## Log

- 2026-12-27 — draft prepared for the review gate · cost: unavailable
- 2026-12-27 — filed #705 · cost: unavailable
