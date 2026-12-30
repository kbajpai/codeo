# Issue #726 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/726 |
| Updated | 2026-12-30 |

## Where this stands

Request, in the engineer's words: "codeo:release does not shows progress; can we create an issue for that?"

`/codeo:release` runs `scripts/release.sh`, which has numbered progress steps (`[1/N] preflight` and so on), but the engineer sees none of them when the skill runs it. Reproduced and located; the draft waits on Q1-Q3.

## Questions

### Q1 — Where did you see no progress: in the `/codeo:release` skill, or in `codeo release` on a host terminal?

**Why it matters:** they are two different gaps. In the skill, all step lines are silent. On a terminal the steps do show, but the gate step's output is piped, so it has no live spinner or counts, only plain periodic lines. The answer decides whether the issue covers one or both.
**Options:** the skill only (recommended) · the host terminal only · both.

**Answer:**
`codeo release` on a host terminal. "It has been stuck for more that 15 minutes".

### Q2 — What should count as fixed in the skill?

**Why it matters:** it becomes the acceptance criteria. Claude Code may not display a command's output until it ends, so "the script prints step lines" and "the engineer sees each step while it runs" are different promises.
**Options:** the engineer sees each step start and finish, with elapsed time, while the release is still running, including the gate step (recommended) · the step lines only need to be in the output at the end.

**Answer:**
Each step's start and finish seen live, with elapsed time, including the gate.

### Q3 — Only `/codeo:release`, or every skill that runs a slow script?

**Why it matters:** `/codeo:doctor` and others also call scripts whose progress is silent off a terminal. A wider issue is larger and touches many skills.
**Options:** `/codeo:release` only, others as a follow-up (recommended) · all skills with slow scripts.

**Answer:**
The release flow only; other skills as a follow-up.

### Q4 — What did the stuck run last show, and what was it running?

**Why it matters:** decides whether the issue is only missing progress or also a hang with a cause to fix.
**Options:** paste the last lines of the terminal, the process list and the step logs.

**Answer:**
Pasted from the host: `release.sh v1.14.0 --dry-run`, at step 5, running `tests/run.sh`; `tests/init.test.sh` for 33m, in `codeo-init.sh` then `doctor.sh`.

### Q5 — What is the hung `doctor.sh` waiting on, and is the hang its own issue?

**Why it matters:** the process list was cut off above the blocked command. A hang and missing progress have different acceptance criteria.
**Options:** two issues, progress here and the hang separately (recommended) · one issue for both.

**Answer:**
Two issues. `pstree` showed `doctor.sh` -> `timeout 20 git ls-remote --symref origin HEAD` -> `ssh git@github.com ... acme-co/emptyrepo.git`.

## Notes

- `--dry-run` with no open PR runs containers check, shellcheck and `tests/run.sh` directly on the host, not through `codeo gate`. It stops the spinner and leaves `CODEO_TEST_PROGRESS` unset, so `run.sh` prints nothing for passing files.
- `tests/run.sh` has no per-file timeout (the `180` in the process list is the file count), so one hung file blocks the release indefinitely.

- 2026-12-30T02:21Z, read from GitHub during the stuck run: no open release PR and no `release/*` or `chore/pin-sha-*` branch on origin; latest release v1.13.2. So that run had not pushed, and the gate had not started.
- `release.sh` sends the output of pins (`pins.log`), docs check (`docs.log`) and prepare (`prepare.log`) to files under `${TMPDIR:-/tmp}/codeo-release-run.*`, so a slow or blocked command there shows nothing of its own.

Evidence, at main abf0ea5e:

- `lib/ui.sh` `ui_step_start` / `ui_step_done` print nothing when stderr is not a terminal and `CODEO_PROGRESS` is unset. Confirmed by running one step three ways: no output off a terminal, two plain lines with `CODEO_PROGRESS=1`, a spinner on a terminal.
- That silence is deliberate: #598 required no added lines off a terminal unless `CODEO_PROGRESS=1`.
- `skills/release/SKILL.md` steps 1 and 4 run `release.sh` without `CODEO_PROGRESS=1`, and say nothing about running it in the background or relaying progress. #598 put skill prose out of scope; #608 added the skill later.
- Step 4 (`--prepare-only`) includes full `codeo gate` validation. The Bash tool's maximum is 600 s in the foreground, so a long gate could outlast it. Not measured.
- `release.sh` pipes `gate.sh` through `tee`, so the gate never sees a terminal and falls back to plain heartbeats (every 30 s by default).
- No live release was run; the behaviour above comes from the shared library and from reading the code.
- Duplicates searched: #597, #598, #608 and #523 are related and closed. None covers this.

## Draft

Title: `codeo release shows no live progress while it runs`
Labels: `enhancement`, `priority: medium`. Priority reason: the effect is limited; the run still works.

### Description

`codeo release` (and `/codeo:release`, which runs the same `scripts/release.sh`) can run for many minutes without showing what it is doing. At step 5 of `--dry-run` with no open release PR, the spinner is stopped, the tests run directly on the host, and the test runner prints nothing for files that pass. Run off a terminal, as the skill runs it, the numbered step lines are not printed at all.

### Motivation / Context

A working release cannot be told from a stuck one. A hung test file went unnoticed for over 30 minutes.

### Key Requirements

- Each release step is shown when it starts and when it finishes, with elapsed time, while the release is running.
- The gate step shows how far it has got, including test counts, on a live run and on `--dry-run`.
- The same holds when `/codeo:release` runs the script.
- stdout, exit codes and `CODEO_PROGRESS=0` behave as before.

### Acceptance Criteria

- [ ] On a terminal, every `codeo release` step shows a start, a live elapsed time and a finish.
- [ ] During the `--dry-run` test suite, completed and total test file counts appear as files finish.
- [ ] During a live gate run, progress appears while the gate runs.
- [ ] A `/codeo:release` run shows the engineer each step while the release is still running.
- [ ] With `CODEO_PROGRESS=0`, no progress is printed.
- [ ] Tests cover the above.

### Out of Scope

- Progress in other skills and commands (a follow-up).
- The hang in `tests/init.test.sh` and `doctor.sh`, filed separately.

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

- `scripts/release.sh` (step 5), `tests/run.sh` (`CODEO_TEST_PROGRESS`), `lib/ui.sh`, `skills/release/SKILL.md`.
- #598 (silent off a terminal unless `CODEO_PROGRESS=1`), #608.

## Outcome

Filed as #726, approved by the engineer.

## Log

- 2026-12-30 — Q1-Q3 raised · cost: codeo 1.13.2 · 1m · opus-5-6 123k in + 497k cached / 5k out
- 2026-12-30 — Q1-Q3 answered, Q4 raised · cost: codeo 1.13.2 · 8m · opus-5-6 124k in + 639k cached / 5k out · sonnet-5-6 139k in + 466k cached / 4k out
- 2026-12-30 — Q4 answered, Q5 raised · cost: codeo 1.13.2 · 10m · opus-5-6 124k in + 639k cached / 5k out · sonnet-5-6 157k in + 950k cached / 9k out
- 2026-12-30 — Q5 answered, draft presented · cost: codeo 1.13.2 · 19m · opus-5-6 124k in + 639k cached / 5k out · sonnet-5-6 165k in + 1.7M cached / 16k out
