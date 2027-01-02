# Issue #786 — issue

## Questions

### Q1 — Approve the draft?

- **Context:** from triage run 2027-01-02 Q2 and Q3, filed together at your choice.
- **Recommendation:** approve as drafted.

**Answer:**
approved as drafted (engineer, in the conversation, 2027-01-02).

## Draft

**Title:** fix(tests): tests fail because of the host, the caller's environment or load

**Labels:** bug, priority: medium (re-running is a workaround, and the effect is limited)

### Description

Several tests fail because of the host they run on, the caller's environment or machine load, not because of the change under test.

| Test | Fails when | Seen in |
|---|---|---|
| `tests/pool-scheduling.test.sh` | `agy` is on `PATH` and `claude` is not (`--engine agy` where `claude` is expected) | #768, #772 |
| `tests/gate.test.sh`, `tests/run.test.sh` | the caller has `CODEO_TEST_TIMES=1` set | #768, #772 |
| `tests/codeo-command-update-3.test.sh`, `t_a_missed_signal_still_stops_the_run` | parallel load (`timeout once: left behind: … sleep 0.1`); passes alone | #769 |
| `tests/codeo-command-go-done-serve.test.sh`, `t_go_quiet_prompt_shows_the_duplicate_list_first` | intermittent timing | #763 |
| `tests/agy-spike-fixtures.test.sh`, `item_env workspace fallback removes $work/.agents` (F29) | intermittent, on a clean `origin/main` in an issue container | #757, #758 |
| `doctor-3`, `review`, `serve-portable`, `serve` test files | 600 s per-file timeout in a 20-worker run on a loaded WSL host | #772 |

### Motivation / Context

Each one can turn a full run or the gate red for a change that did not cause it, and each time someone has to re-run it and prove it is unrelated.

### Key Requirements

- A test's result does not depend on which engine CLIs are installed or on `CODEO_*` variables set by the caller.
- The three intermittent cases have their cause found and fixed. Retrying or skipping them is not a fix.
- Test code stays Bash 3.2 and BSD safe.

### Acceptance Criteria

- [ ] `pool-scheduling.test.sh` passes with only `agy`, only `claude`, both or neither on `PATH`.
- [ ] `gate.test.sh` and `run.test.sh` pass with `CODEO_TEST_TIMES=1` set by the caller.
- [ ] The cause of each intermittent case is recorded and fixed, and each passes repeated runs under parallel load.
- [ ] The 600 s timeouts are either reproduced and fixed, or recorded as a host limit with the evidence.

### Out of Scope

- Making the suite faster in general.

### Open questions

- The causes of the three intermittent cases and of the WSL timeouts are not known.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` or `agy` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` or `agy` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container (Claude only; `agy` uses `--container`).** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `.codeo/done/{757,758,763,768,769,772}/`. Found by triage on 2027-01-02.

## Outcome

Filed as #786.
