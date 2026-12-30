# Issue (new) — issue

## Where this stands

Split from the release progress draft at the engineer's request (two issues). Draft awaits approval.

## Questions

## Notes

- Simulated in the container (uutils timeout 0.10.0): a tty-reading `GIT_SSH` under `timeout 3` left timeout, git and ssh stopped (state T) after 8s. GNU timeout was not tried.
- Duplicates searched (`test hang`, `ls-remote`, `test timeout ssh`): none found.

## Draft

Title: `Release dry run hangs: doctor's timeout does not stop a git ls-remote over SSH`
Labels: `bug`, `priority: high`. Priority reason: a defect that stops the release dry run.

### Description

`codeo release v1.14.0 --dry-run` hung for over 30 minutes in `tests/init.test.sh`. `doctor.sh` was running `timeout 20 git ls-remote --symref origin HEAD`, which had started `ssh` to github.com for the test's made-up repository `acme-co/emptyrepo`. The 20-second limit did not stop it.

### Motivation / Context

The release cannot finish its dry run on this host, and the test suite reaches the real network with the engineer's SSH setup. `doctor.sh` makes the same call outside tests when `origin/HEAD` is not set.

### Steps to Reproduce

1. On the Ubuntu 26.04 host, in the `home` checkout, run `codeo release v1.14.0 --dry-run`.
2. Wait for the test suite, then run `pstree -ap` on the `doctor.sh` process under `init.test.sh`.

The time limit alone, with uutils coreutils `timeout` 0.10.0: on a terminal, run `git ls-remote` under `timeout 3` with `GIT_SSH` set to a script that reads from `/dev/tty`. After 8 seconds `timeout`, `git` and the script are all still there, in state `T` (stopped).

**Observed:** the run waits indefinitely. **Expected:** doctor gives up after its limit, and tests make no real network calls.

### Key Requirements

- `doctor.sh`'s remote lookup ends within its time limit even when SSH wants input.
- Tests do not contact real hosts or use the engineer's SSH keys or configuration.
- A test file that hangs is stopped and reported as failed.

### Acceptance Criteria

- [ ] With an SSH command that reads from the terminal, `doctor.sh` finishes within its limit and reports the lookup as not verified.
- [ ] `tests/init.test.sh` passes with real SSH made to fail loudly.
- [ ] `tests/run.sh` ends a test file that exceeds a time limit, names it and exits non-zero.

### Open Questions

- What `ssh` was asking for on the host is not shown; a passphrase or host-key prompt is suspected.
- Whether other `timeout` calls in the scripts can be stopped the same way.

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

- `scripts/doctor.sh` (the `plugin-allow` lookup), `lib/env.sh` (`codeo_timeout_bin`), `tests/init.test.sh`, `tests/run.sh`.

## Outcome

Filed as #725, approved by the engineer.

## Log

- 2026-12-30 — draft presented · cost: codeo 1.13.2 · 19m · opus-5-6 124k in + 639k cached / 5k out · sonnet-5-6 165k in + 1.7M cached / 16k out
