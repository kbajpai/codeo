# Issue #572 — issue

## Questions

None: the engineer's triage answers (2026-12-23) settle the scope.

## Draft

Title: mac-check runs no codeo-command test suites

### Description

`tests/mac-check.sh` runs none of the host `codeo` command's test suites (`tests/codeo-command*.test.sh`), so a change to `.devcontainer/codeo` gets no coverage from the Mac gate.

`.devcontainer/codeo` requires bash 4.3 or later, so the gap is the missing suites under Homebrew bash (the `bash` that `mac-check.sh` already runs `tests/run.sh` with), not a `/bin/bash -n` (3.2) check of that file.

### Motivation / Context

`codeo` is the command Mac users run, and BSD tool differences only show on a Mac.

### Key Requirements

- `mac-check.sh` runs the `codeo-command` suites under Homebrew bash.
- A case that cannot run on a Mac is skipped with its reason written down, never dropped silently.

### Acceptance Criteria

- [ ] `bash tests/mac-check.sh` on a Mac runs every `tests/codeo-command*.test.sh` suite and passes.
- [ ] `.devcontainer/codeo` is not added to the `/bin/bash -n` loop.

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

- #555 `qc.md` F8.

## Log

- 2026-12-23 — drafted from triage, at the review gate
- 2026-12-23 — approved and filed as #572
