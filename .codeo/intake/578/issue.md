# Issue #578 — issue

## Questions

### Q1 — Should `merging` be one of the `pending` descriptions on GitHub?

**Why it matters:** #566 posts `success` just before the merge. A `pending` written after it would block the merge; one written before it is replaced at once.
**Options:** drop it (recommended) · keep it, written before `success`

**Answer:**
Drop it (the draft's pick). The engineer approved with "Go ahead" on 2026-12-23.

### Q2 — Does this issue wait for #566 (PR #577, open)?

**Why it matters:** it decides whether the GitHub status criterion is firm or conditional ("when #566's support is present").
**Options:** wait, with a firm criterion (recommended) · do not wait, conditional criterion

**Answer:**
Wait for #566, with a firm criterion (the draft's pick). The engineer approved with "Go ahead" on 2026-12-23.

## Draft

Title: Show live test counts, early failure notices and the current phase in `codeo gate`

Labels: `enhancement`, `priority: medium` (worth doing; the effect is limited to feedback)

### Description

During a `codeo gate` run, the Linux tests (`tests/run.sh`) and the Mac tests (`tests/mac-check.sh`) can take 10 to 15 minutes, and almost nothing shows how they are going:

- `tests/run.sh` keeps each file's output in a temporary log and prints nothing until every file has finished.
- On a terminal, `scripts/gate.sh` shows one line (`running tests/run.sh... [mac: running on <host>]`) where only the elapsed seconds change. It has no test counts, does not say when a test file fails, and does not say when the Mac has finished or failed.
- Without a terminal (`systemd`, `journalctl -f`), nothing is printed between the start and the end of a phase.
- `codeo gate status` shows the pull request, pid and start time of the active run, but not what it is doing.
- The `codeo/gate` commit status that #566 adds reads `validating` from the start of a run until its result.

### Motivation / Context

Someone watching a run cannot tell a slow run from a stuck one, and learns of a failure in the first minute only when the whole suite ends. #523 added live progress to `codeo go` and other long commands; this does the same for the inside of a gate run.

### Key Requirements

**Progress in `tests/run.sh` (opt-in)**
- When asked for, print one short line as each test file finishes: files done, total, name, result and seconds, for example `[42/152] doctor-3.test.sh ok (12s)`.
- Without it, the output is unchanged. Test files stay hermetic: they never see the setting.
- The Mac's log carries the same lines, with no change to the SSH protocol.
- A tree whose `tests/run.sh` has no progress support still passes the gate; the gate then shows elapsed time without counts. Today that script reads an unknown option as a test name pattern and fails.

**Live progress in `scripts/gate.sh`**
- On a terminal, the `tests` and `mac` phases show files done, total and failed, the last file finished, and the Mac's state and counts, for example `tests 42/152 (0 failed) · last: doctor-3.test.sh [mac: 6/12 on <host>] (1m 48s)`.
- Print a lasting notice as soon as the first test file fails, and when one side (Linux or Mac) finishes while the other is still running.
- Without a terminal, print a regular heartbeat line during long phases with the phase, counts and elapsed time. An idle `watch` prints none.
- `CODEO_PROGRESS=0` turns off all of this output, `NO_COLOR` is respected, and `INT` or `TERM` leaves no process and no half-drawn line behind.

**Current phase in `codeo gate status`**
- While a run is active, show its phase and counts, for example `busy: PR #N, phase: tests (42/152) + mac (6/12), pid ..., since ...`. This works with `CODEO_PROGRESS=0` too.
- `gate.run` is replaced atomically, so a reader never sees a partial file. A `gate.run` holding only `pid`, `pr` and `started` still works.

**Current phase on GitHub**
- The description of the `pending` `codeo/gate` status changes with each major phase, for example `running tests + mac (<host>)` or `running agy review`, at most 140 characters.
- It is updated on phase changes only, never per test file. A failed update is a warning and never fails the run. `--dry-run` writes nothing.
- No `pending` update is written after `success`: #566 posts `success` just before the merge, and a later `pending` would block that merge.

**Documentation**
- `docs/gate.md` covers the progress output, the phase in `gate status`, the status descriptions and the new setting. The man page `codeo.1` and its template are updated if a user-facing flag or variable changes.

### Acceptance Criteria

- [ ] With progress on, `tests/run.sh` prints a `done/total` line as each file finishes, `FAIL` included. Without it, the output is the same as today.
- [ ] On a terminal, `codeo gate run`, `next` and `watch` show live test counts and the Mac's state and counts, and report the first failed file before the suite ends.
- [ ] Without a terminal, long phases print regular heartbeat lines with no ANSI escapes and no carriage returns.
- [ ] With `CODEO_PROGRESS=0`, no progress or heartbeat line is printed.
- [ ] A trial tree whose `tests/run.sh` has no progress support passes the gate as it does today.
- [ ] `codeo gate status` shows the phase of an active run, and still works with an older `gate.run`.
- [ ] The `pending` `codeo/gate` description changes at each major phase, a failed update does not fail the run, nothing is written as `pending` after `success`, and `--dry-run` makes no GitHub write.
- [ ] Tests in `tests/gate*.test.sh` and `tests/run.test.sh` cover each of the above.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh` and `bash tests/run.sh` pass.

### Out of Scope

- Stopping the run at the first failed test file. It is reported early, and the suite still runs to the end.
- Replacing the label-based queue with a message broker (Kafka, RabbitMQ, Redis).
- Changing the SSH protocol between `gate.sh` and `gate-mac.sh`.
- Streaming the full output of passing test files.

### Open Questions

For `/codeo:plan`:
- Is progress in `tests/run.sh` turned on by a variable (`CODEO_TEST_PROGRESS=1`) or a flag (`--progress`)? The gate removes every `CODEO_*` variable except `CODEO_TEST_JOBS` and `CODEO_TEST_TIMES` before it runs the tests, and `tests/run.sh` does the same.
- How often does the heartbeat print (30 to 60 seconds suggested), and can it be configured?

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

- Depends on #566 (PR #577), which adds the `codeo/gate` status. Start this once it is merged.
- #523: live progress for `codeo go` and other long commands.
- `tests/run.sh`; `tests/mac-check.sh`; `scripts/gate-mac.sh`; `docs/gate.md`.
- `scripts/gate.sh`: `gate_prog_*`, `gate_exec`, `gate_codeo_strip`, `mac_start`, `mac_wait`, `cmd_status`.

## Log

- 2026-12-23 — drafted with Q1-Q2 raised, at the review gate
- 2026-12-23 — approved; filing
