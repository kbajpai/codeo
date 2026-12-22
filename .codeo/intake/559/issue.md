# Issue #559 — issue

| | |
|---|---|
| Owner | kbajpai |
| Updated | 2026-12-22 |

## Where this stands

The engineer supplied a complete brief from a run on the Mac Studio. Reproduced here at `main` 59166e9: with `setsid` removed from `PATH`, `bash scripts/gate.sh status` exits 2 with `codeo gate: setsid is required but not on PATH`; with it present it exits 0. `cmd_status` calls `gate_prereqs` as the brief says. No duplicate: the nearest, #535 (queue and unqueue), is closed. The draft is at the review gate.

## Questions

_None open._

## Draft

**Title:** Allow `codeo gate status` to run on macOS and in containers without `setsid` or `tar`
**Issue Type:** none (user-owned repository)
**Labels:** `bug`, `priority: medium`
**Priority:** medium. There is a workaround (run `status` on the Linux gatekeeper), and the effect is limited to reading the gate's state.

### Description

`codeo gate status` refuses to run where `setsid` is missing, which includes macOS (for example the Mac Studio worker):

`codeo gate: setsid is required but not on PATH` (exit 2)

`cmd_status` (`scripts/gate.sh:1428`) calls `gate_prereqs` (line 179), which requires `flock`, `gh`, `git`, `jq` and `setsid --wait`, plus `tar` when `gate.macMode` is not `off`. `status` itself never runs `setsid` or `tar`, and runs `flock` only when a local `$state/gate.lock` exists. Showing the effective settings and the GitHub queue needs only `gh`, `jq` and `git`, as `queue` and `unqueue` already do through `gate_gh_prereqs` (line 171).

`docs/gate.md:72` already says that `status` "always works", so the docs and the code disagree.

**Steps to reproduce** (on `main` at 59166e9, in the home dev container, with `setsid` removed from `PATH` by a symlink directory that holds every other tool):

1. `PATH=<dir without setsid> bash scripts/gate.sh status`

**Observed:** `codeo gate: setsid is required but not on PATH`, exit 2.
**Expected:** the effective settings, the lock line and the queued PRs, exit 0, as the same command prints with `setsid` present (`mode=local (repo)` … `lock: free`, `queued: none`).

### Motivation / Context

`gate.lock` lives on the Linux gatekeeper host, but the settings and the `ready-to-merge` queue are visible from anywhere `gh` works. Blocking `status` on macOS and in containers stops engineers from checking the gate's settings and queue from the machine they are on.

### Key Requirements

1. `codeo gate status` requires only what it uses: `gh`, `jq` and `git`. It does not require `setsid`, `tar` or `flock` to be installed.
2. The lock line stays accurate:
   - No `$state/gate.lock`: `codeo gate: lock: free`, unchanged.
   - `$state/gate.lock` exists and `flock` is on `PATH`: probed as today (`busy` with the holder, or `free`).
   - `$state/gate.lock` exists and `flock` is not on `PATH`: a clear line saying the lock state is unknown because `flock` is missing. It never says `free` and never fails the command. (Reading the code, today this case would print `busy` with unknown details, since `! (flock -n 8)` is true when `flock` is missing; not reproduced.)
3. `run`, `next` and `watch` still require everything in `gate_prereqs` (`flock`, `setsid --wait`, and `tar` when the Mac gate is on).
4. The `scripts/gate.sh` header comments, `docs/gate.md` and `templates/containers/.devcontainer/codeo.1` (re-embedded and re-stamped) describe what `status` needs, and `tests/gate*.test.sh` covers `status` without `setsid`, `tar` or `flock`, including an existing lock file without `flock`.

### Acceptance Criteria

- [ ] With `setsid`, `tar` and `flock` absent from `PATH`, `codeo gate status` exits 0 and prints the effective settings, a lock line and the queued PRs.
- [ ] On Linux with a held `gate.lock` and `flock` installed, `codeo gate status` still prints `codeo gate: lock: busy: …`.
- [ ] With a `gate.lock` present and `flock` absent, `codeo gate status` exits 0 and its lock line is neither `free` nor `busy`.
- [ ] `codeo gate run` (without `--dry-run`), `next` and `watch` still exit 2 when `setsid` or `flock` is missing.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh` and `bash tests/run.sh` pass.

### Out of Scope

- Making `codeo gate run`, `next` or `watch` work on macOS.
- Reading a remote Linux gatekeeper's `gate.lock` over SSH from another host.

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

- `scripts/gate.sh`: `gate_gh_prereqs` (line 171), `gate_prereqs` (line 179), `cmd_queue` (1385), `cmd_unqueue` (1405), `cmd_status` (1428–1460)
- `docs/gate.md:72`, `templates/containers/.devcontainer/codeo.1`, `tests/gate*.test.sh`
- Related: #535, #457

## Notes

- The flock-missing-with-lock behaviour is from reading the code, not reproduced.

## Outcome

Filed as #559 (labels bug, priority: medium; no Issue Type: user-owned repository). Draft approved by the engineer at the review gate.

## Log
- 2026-12-22 — filed #559 · cost: codeo 1.6.0 · 29m · opus-5-5 169k in + 756k cached / 5k out · sonnet-5-5 165k in + 23k cached / 813 out
