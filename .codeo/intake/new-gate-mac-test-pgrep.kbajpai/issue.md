# Issue draft — issue

## Questions

None: the report, the code and the reproduction agree, so nothing open would change the issue.

## Draft

Title: gate-mac.test.sh fails under a real gate run: pgrep matches the outer Mac job
Type: none (user-owned repository)
Labels: bug, priority: high
Priority reason: high — a defect that affects normal gating, whose only workaround drops the Mac tests.

### Description

`tests/gate-mac.test.sh`, case `t_a_mac_failure_stops_nothing_early_but_the_suite_failure_cancels_the_mac`, fails when it runs inside a real `codeo gate` that has a Mac job in progress.

Its "no mac-check left" assertion (line 304) is `pgrep -f 'codeo-gate\.XXXXXX'`, which searches every process the user can see. The gate's Mac job carries that literal string in its `ssh` command (`scripts/gate.sh:974`), so the assertion picks up the outer gate's processes and not only the ones the test started.

**Observed:** `codeo gate next` on PR #638 (docs and man page only) failed its `tests` suite:

```
FAIL: t_a_mac_failure_stops_nothing_early_but_the_suite_failure_cancels_the_mac — no mac-check left: want [] got [3549352
3549389
3549390
3549396]
```

**Expected:** the case passes whatever else is running on the machine, and still fails when its own Mac job is left behind.

**Steps to reproduce** (Linux, main at d3ae541f):

1. Start an unrelated process whose command line holds the string: `bash -c 'exec -a "stand-in codeo-gate.XXXXXX" sleep 900' &`
2. Run `bash tests/gate-mac.test.sh`. The case fails, naming that process.
3. Stop the process and run it again: all cases pass.

Run these from a script file: a shell whose own command line contains the string is matched too.

That the four process ids in the gate run were its Mac job is inferred from the command line and the reproduction; they were not inspected while running.

### Motivation / Context

A pull request whose paths select a `macos` suite runs that suite beside the Linux tests, so the gate can fail on this case for a change unrelated to it. A requeue can fail the same way while the Mac job outlasts this test.

### Acceptance Criteria
- [ ] The case passes while an unrelated process with `codeo-gate.XXXXXX` in its command line is running.
- [ ] The case still fails when the Mac job it started is left running after the suite failure.

### Out of Scope

- `tests/gate.test.sh` also searches processes machine-wide (`pgrep -f 'sleep 61.457'`); no failure from it has been seen.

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

- `tests/gate-mac.test.sh:297-305`
- `scripts/gate.sh:974`
- PR #638
