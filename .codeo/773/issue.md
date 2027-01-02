# Issue #773 — issue

## Questions

### Q1 — Should a busy worker be left alone, or should only the header change?

**Why it matters:** it decides the fix for F16.

**Options:** *send it no update* (recommended: two updates at once on a real machine is the risk) · *keep sending it and correct the header*

**Answer:**
Send it no update; draft approved (engineer, in the conversation, 2027-01-02).

## Draft

Title: fix(tests): the update-live restore updates a busy worker, and other leftovers from #759
Labels: bug, priority: low (a manual test script; a follow-up nobody is waiting on). No Issue Type.

### Description

`tests/update-live.sh`, the live run of `codeo update` across a real pool, has faults left over from the #759 quality checks. The main one: its header says a worker that is busy, or cannot be probed, after the wait "is not restored", but the restore still sends it `codeo update`, so two updates can run there at once.

**Steps to reproduce (main fault)**

1. Start the live run so that a restore is needed while one worker still runs the step back, past the 300 s wait.
2. Read the log and the calls made.

**Expected:** what the header says: that worker is not restored.

**Observed:** `restore` calls `settle` and then runs a pool-wide `codeo update` whatever `settle` found. The run logs a FAIL and the restore command. Reproduced by the #759 reviewer, and confirmed by reading `main` at `03b737c2`.

**Smaller faults, as the #759 checks recorded them**

- **F13.** A restore can say `restored` while a worker's host plugin is still on the old release (one engine, failed plugin update, exit 0). Read, not reproduced.
- **F15.** The printed restore command leaves out `XDG_DATA_HOME`, and `CODEO_HOME` when `CODEO_SERVE_HOME` or `--pool` is also in play.
- **F17.** `restored` is also the phase label of the version read, so a log can say a worker was `restored` just before its FAIL line.
- **F18.** `run` turns `set -e` back on inside the restore, so a failed log write there ends it with no verdict or summary and leaves the temporary directory. Reproduced.
- **F19.** An interrupt after a successful plain update skips the `not restored` line for an unsettled worker.
- **F20.** The "at most 300 s" wait is checked only after a full pass, so each hanging worker can add about 61 s (reproduced). The header does not say that a SIGTERM sent to the script alone waits for the current `codeo` call.
- **F21.** The tests send the first signal only to the script's pid, never to its process group as Ctrl-C does. The probe test fails, not skips, without `pgrep`.
- **F22.** An `--out` name starting with `-` is read by `tee` as an option, so `codeo`'s output reaches neither the log nor the terminal while checks still say `ok`. Reproduced.
- **F23.** The comment above `pool_setup` in `tests/update-live.test.sh` describes a `pool_live` function.
- **F24.** A step back that never connected is treated as possibly still running, which adds a wait, a `not restored` line and a second restore.

### Motivation / Context

The script changes real machines, and its log is the record of what happened to them. These faults can leave a worker in a state the log does not describe.

### Key Requirements

- No `codeo update` is sent to a worker on which a step back may still be running, and the log names it and how to restore it.
- A `restored` or `ok` line is written only for what was checked.
- The printed restore command finds the same pool when run from a fresh shell.
- The script and its tests still work where `codeo` does: Bash 4.3 and later, with BSD tools.

### Acceptance Criteria

- [ ] With one worker still busy after the wait, that worker gets no `codeo update`, the other workers are restored, and the log names it with a restore command.
- [ ] A failed host plugin update on a worker is not reported as `restored` (F13).
- [ ] F15 and F17 to F24 are each fixed, or documented in the script's header with the reason.
- [ ] The cases above that change behaviour have tests in `tests/update-live.test.sh`.

### Out of Scope

- The wording of #759's plan (F12).
- New live runs on the pool.
- Changes to `codeo update` itself.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #773`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell 773` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #773`. It prints the commands to run on the host. Run them there, then `codeo shell 773`.
3. **One command from the host.** Run `codeo go 773`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue 773`, then `codeo shell 773`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue 773 --sandbox`, then `codeo shell 773 --sandbox`. `codeo open 773` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #773` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `tests/update-live.sh`, `tests/update-live.test.sh`
- `.codeo/done/759/qc.md`, rounds 2 and 3
