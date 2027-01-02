# Issue #772 — issue

## Questions

### Q1 — Should a successful run exit 0 when only its cleanup failed?

**Why it matters:** it sets one acceptance criterion.

**Options:** *exit 0, with the error on stderr* (recommended: the update itself succeeded) · *exit non-zero*

**Answer:**
Exit 0, error on stderr; draft approved (engineer, in the conversation, 2027-01-02).

## Draft

Title: fix(update): a failed removal ends codeo update's exit cleanup early and changes the exit status
Labels: bug, priority: low (polish; needs a removal to fail, and nobody is waiting on it). No Issue Type (the repository has none).

### Description

When a removal in `codeo update`'s exit cleanup fails, the cleanup stops there. The run then ends with the failed command's status instead of its own, and the second removal is skipped.

**Steps to reproduce**

1. Run `upd_cleanup` as the EXIT trap under `set -euo pipefail`, with `upd_tmp` and `upd_new` set and an `rm` that fails.
2. End the run three ways: `exit 0`, SIGINT and SIGTERM.

**Expected:** both removals are attempted, and the run exits 0, 130 and 143.

**Observed:** all three exit 1, and only the first removal is attempted. Reproduced with the function from `main` at `03b737c2` and a stubbed `rm`; not observed in a real `codeo update`.

**Cause:** `upd_cleanup` runs its removals in sequence under `set -e`, so the first failure ends the trap.

### Motivation / Context

An interrupted update stops reporting that it was interrupted, and can leave its new-release file beside `codeo`. A successful run can be reported as failed. The gap predates #758.

### Key Requirements

- A failed removal does not stop the rest of the cleanup.
- Cleanup does not change the run's exit status: success stays 0, and an interrupt stays 130 or 143.
- The failure stays visible on stderr.
- The behaviour holds in Bash 4.3 and later, with BSD tools.

### Acceptance Criteria

- [ ] With a failing first removal, the second removal still runs.
- [ ] A run interrupted by SIGINT exits 130, and by SIGTERM 143, when a removal fails.
- [ ] A successful run exits 0 when a removal fails.
- [ ] A run that fails for another reason keeps that exit status.
- [ ] The failed removal's error appears on stderr.
- [ ] A test with a removal that fails covers these cases.

### Out of Scope

- The exit traps of other commands.
- The other #757 and #758 leftovers (#768 covers the #757 ones).

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #772`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell 772` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #772`. It prints the commands to run on the host. Run them there, then `codeo shell 772`.
3. **One command from the host.** Run `codeo go 772`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue 772`, then `codeo shell 772`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue 772 --sandbox`, then `codeo shell 772 --sandbox`. `codeo open 772` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #772` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `upd_cleanup` in `templates/containers/.devcontainer/codeo`
- Found while planning #758 (`.codeo/done/758/plan.md`)
