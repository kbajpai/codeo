# Issue #718 — issue

## Questions

### Q1 — Approve the draft below, and leave it in the Backlog or mark it Ready?

Title: `fix(gate): the shellcheck suite no longer enforces the pinned shellcheck version`
Labels: `bug`, `priority: low`.

**Answer:**
approved, Backlog (engineer: "Approved")

## Draft

### Description

The local gate's `shellcheck` suite runs `bash tools/shellcheck.sh` inside the dev container image, with whatever `shellcheck` that image installs from the Ubuntu archive (`.devcontainer/Dockerfile` names no version). `tools/shellcheck.sh --pin` says 0.11.0, and nothing in the gate compares the two since #701 removed the host preflight. `tests/shellcheck.test.sh` compares them and skips on a mismatch.

### Motivation / Context

The pin exists so that a newer release cannot fail a pull request on a check nobody changed. A rebuilt image with a newer `shellcheck` would break that, and the test would only skip. The GitHub Actions job that installs the pinned version is disabled on this repository.

### Acceptance Criteria

- [ ] The gate's `shellcheck` suite runs the version `tools/shellcheck.sh --pin` prints, or fails with a message naming both versions.
- [ ] A test covers it and fails on today's files.
- [ ] `CONTRIBUTING.md`'s paragraph on the pin matches the behaviour.
- [ ] The three Linux suites still pass on x86_64 and aarch64.

### Out of Scope

- Changing the pinned version.
- The shipped container templates for other projects.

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

- #701, `.codeo/done/701/qc.md`, finding F2.
- `.devcontainer/Dockerfile`, `tools/shellcheck.sh`, `tests/shellcheck.test.sh`, `CONTRIBUTING.md`.
