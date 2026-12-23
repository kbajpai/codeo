# Issue #573 — issue

## Questions

None: the engineer's triage answers (2026-12-23) settle the scope.

## Draft

Title: Standalone codeo issue and codeo home are silent during a slow build

### Description

A standalone `codeo issue` or `codeo home` shows nothing during a slow uncached image build: since #556 the Docker output is captured, and only `codeo go` has a progress line.

### Motivation / Context

A build of several minutes looks like a hang.

### Key Requirements

- A standalone start shows that it is still working while output is captured.
- Success output stays quiet, `--verbose` is unchanged, and piped output gets no terminal escapes.

### Acceptance Criteria

- [ ] During a long build, a standalone `codeo issue` and `codeo home` on a terminal show a live sign of progress (for example a spinner with elapsed time).
- [ ] With stderr not a terminal, no ANSI escapes or carriage returns are written.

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

- #556, `qc.md` findings F5 and G3.

## Log

- 2026-12-23 — drafted from triage, at the review gate
- 2026-12-23 — approved and filed as #573
