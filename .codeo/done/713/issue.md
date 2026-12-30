# Issue #713 — issue

## Questions

### Q1 — What should this issue require: `git` working, or only the docs stating the limit?

**Why it matters:** it decides between a gate change and a wording fix. The draft assumes `git` must work.
**Options:** make `git` work (the draft) · document the limit only.

**Answer:**
make `git` work, as drafted (engineer: "Yes, go ahead")

### Q2 — Approve the draft below?

Title: `fix(gate): git fails with "dubious ownership" in a container suite when the user IDs differ`
Labels: `bug`, `priority: low` (your choice at triage). No Issue Type: the repository offers none. Backlog after filing.

**Answer:**
approved (engineer: "Yes, go ahead")

## Notes

## Draft

### Description

A local `"runner": "container"` suite gets `fatal: detected dubious ownership` from `git` when the user inside the container has a different user ID from the owner of the gate's checkout. That happens with an image that runs as root, or on a gatekeeper whose user ID differs from the image user's (the shipped template's image user is 1000).

`docs/gate.md` says a container suite's checkout is a git repository of its own "so `git` works inside the container", without that condition.

**What was checked, on `main` at `29da7073`:**

- `scripts/gate.sh` mounts the checkout the gatekeeper created into the container and passes no `--user`.
- `git status` with `GIT_TEST_ASSUME_DIFFERENT_OWNER=1` exits 128 with `fatal: detected dubious ownership in repository`.
- Not run under real Docker.

**Open question:** `scripts/gate-linux.sh` builds the same shape and passes no `--user` in the lines read, so the remote Linux worker may be affected too. This has not been shown.

### Motivation / Context

On such a setup, every container suite that calls `git` fails, whatever the pull request contains. #704 put differing user IDs out of scope.

### Key Requirements

- `git` works in a container suite's checkout when the container user ID differs from the checkout's owner.
- The container keeps its current restrictions (dropped capabilities, no new privileges, no network without a Compose stack).
- The gate can still remove the checkout afterwards.

### Acceptance Criteria

- [ ] With the image running as root, a container suite running `git status` in its checkout passes.
- [ ] With a gatekeeper user ID that differs from the image user's, the same suite passes.
- [ ] The gate leaves no checkout behind after either run.
- [ ] A test covers the differing-owner case and fails on today's scripts.
- [ ] `docs/gate.md` describes the behaviour, including any case that still does not work.

### Out of Scope

- Suites that need to write files when the user IDs differ, beyond what `git` needs to run.
- The `host` and `macos` runners.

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

- #704, `.codeo/done/704/qc.md`, finding F1.
- `scripts/gate.sh` (`gate_suite_checkout` and the `docker run` call), `docs/gate.md`.

## Outcome

Filed #713 with `bug` and `priority: low`, approved by the engineer.

## Log

- 2026-12-28 — filed #713 · cost: unavailable
