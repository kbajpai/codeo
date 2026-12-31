# Issue #759 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/759 |
| Branch | `chore/759-test-update-run-record-pool` |
| Owner | kbajpai |
| Updated | 2026-12-31 |

## Where this stands

The plan is approved and saved to `docs/plans/2026-12-31-update-live-run-759.md`, unstaged for the engineer to commit. No lock needed. Next: `/codeo:implement`.

## Questions

### Q1 — Which machines are in the pool, and can a Mac be the controller?

**Why it matters:** it decides which worker names the runs use, and whether the third criterion gets a recorded run or a written reason. This container can see only its own host: `studio`, macOS 27.3, pool role `worker`. It cannot see the controller or the other workers.

Please give:
- the controller's name and operating system;
- each worker's name and operating system (as `pool.conf` names them);
- whether a Mac can act as the controller for this run (for example `studio` with a `pool.conf` that lists one Linux worker, set up for the run and removed afterwards), or whether no Mac can and why.

There are no options to pick from here; the plan needs the facts.

**Answer:**
Controller `linux.lan` (`local`, `linux/amd64`, fallback, v1.15.0). Workers: `spark` (`spark.lan`, `linux/arm64`), `studio` (`studio.lan`, macOS 27.3 `arm64`), `ubuntu` (`ubuntu.lan`, `linux/amd64`), all primary and on v1.15.0. `studio` is a worker, and `.devcontainer/codeo` needs Bash 4.3+, so `/bin/bash` 3.2 does not apply. A macOS controller run can still be recorded from `studio` (Homebrew Bash and BSD tools) with a temporary `CODEO_SERVE_HOME` pointing at a worker, leaving the live pool config untouched. (engineer, in the conversation, 2026-12-31)

### Q2 — Every machine is already on v1.15.0. How should the runs get a real version change to record?

**Why it matters:** with nothing to change, `codeo update --check` and `codeo update` print only `already v1.15.0` and `no version change`. That would record the connection and the summary, and none of the update itself.

**Options:**
- *Step the workers back first* (recommended): from the controller, run `codeo update --host <worker> --version v1.14.1` for each worker, the macOS one included. Then record `--check` (expected: `would update`, exit 100), the plain `codeo update` (expected: `v1.14.1 → v1.15.0` per worker), and a second `--check` (expected: nothing to change). The step back is itself the `--host <worker>` record. The controller stays on v1.15.0, because v1.14.1 cannot update a pool.
- *Step back one worker only:* the same, with the macOS worker alone. The other workers record the unchanged path. Less is changed on the pool and less is proven.
- *Record the unchanged runs only:* no machine is stepped back. The record shows that every worker is reached and reports its version, and nothing more.
- *Wait for the next release:* record the first real update after #757 or #758 ships. Nothing is stepped back, and this issue stays open until then.

**Answer:**
Approved: step the workers back to `v1.14.1` with `codeo update --host <worker> --version v1.14.1`, then run `--check`, then `codeo update` to bring them back to `v1.15.0`. (engineer, in the conversation, 2026-12-31)

### Q3 — Are the runs made by a script kept in the repository, or typed by hand?

**Why it matters:** it decides whether this issue changes any file. A script means a new file, a test for it and a changelog entry, all reviewed by `/codeo:qc`. Runs typed by hand mean the plan is a checklist and the branch carries only the dossier.

**Options:**
- *A script, `tests/update-live.sh`* (recommended): the same idea as `tests/serve-live.sh`. You run one command on the controller, `bash tests/update-live.sh`, with the worker to target as an option. It prints, for each run, the command, its output, and its exit status, with the facts a reader needs beside them: each machine's version before and after, the Bash version, and whether the time limit is kept by `timeout`, `gtimeout` or the Bash watchdog. It writes the whole record to one file, which you read and then post on #759 yourself. It can be run again at any later release. It needs a checkout of this branch on the controller.
- *By hand:* the plan lists each command, and you paste what each one printed into a comment on #759. No file changes. The exit statuses and the version facts are collected by hand, and the plan first has to ask which shell you type in, because reading an exit status differs between shells.

If you pick the script, say whether the controller (and the Mac, for the macOS run) has a clone of this repository where the branch can be checked out.

**Answer:**
Approved: write `tests/update-live.sh` modelled on `tests/serve-live.sh`. (engineer, in the conversation, 2026-12-31)

### Q4 — On the Mac, is `timeout` or `gtimeout` installed, and should the time limit be made to fire?

**Why it matters:** the Bash watchdog is used only when neither program is on the `PATH`. If Homebrew's coreutils is installed, an ordinary run on the Mac never reaches the watchdog, and the run would have to hide those programs to record it. Separately, an ordinary run only proves that calls wrapped by the watchdog finish; it does not prove that the watchdog stops a stalled call at 300 seconds.

**Options:**
- *Record an ordinary run under the watchdog, and do not force the limit* (recommended): the macOS controller run is made with `timeout` and `gtimeout` absent (hidden for that run if they are installed), and the record says which limiter was used. Making a worker stall for 300 seconds needs a deliberately hung SSH session on a real machine, and the limit has no setting to shorten it.
- *Also force the limit once:* the same, plus one run against a worker whose SSH session is made to hang, to record `timed out after 300 s`. The plan then needs a way to hang it that you are willing to run on that worker.

Please also say whether `timeout` or `gtimeout` is on the Mac's `PATH` today.

**Answer:**
`studio.lan` (macOS 27.3) has `/usr/bin/timeout` and no `gtimeout`. Approved: record an ordinary run under the Bash watchdog, masking `timeout` from `PATH` for that check, without forcing the 300-second limit. (engineer, in the conversation, 2026-12-31)

### Q5 — #758 claims `glob:changelog.d/**`. Does this plan proceed beside it?

**Why it matters:** it decides the footprint's `sequenced:` line and whether `/codeo:implement` waits. #758 is on `fix/758-fix-update-check-can-refresh`, assignee kbajpai; it was at `plan (working)` when the draft was written. The overlap is `glob:changelog.d/**`, which covers this plan's `changelog.d/759.md`.

**Options:**
- *Proceed and coordinate* (recommended): the two files have different names.
- *Sequence after #758:* wait for it to merge.
- *Re-scope:* drop the changelog entry.

**Answer:**
Proceed and coordinate: the draft stated this proposal and the engineer replied "Approved" (2026-12-31).

## Notes

- 2026-12-31 — my reading of the scope, for correction at the draft: a failure that #757 or #758 already describes is recorded as seen and linked to that issue, not filed again; every other failure is filed through `/codeo:issue`. The items #745 left unchecked on BusyBox are not part of this run.
- 2026-12-31 — my call, for correction at the draft: no page under `docs/` changes. A difference between the documentation and what a run shows is a failure, and gets its own issue.
- 2026-12-31 — every task that runs on the pool will be marked `Runs on: the engineer's host` (the lock's host is `container`).

## Outcome

Plan: `docs/plans/2026-12-31-update-live-run-759.md`, a scoped plan of five tasks, approved by the engineer and left unstaged.

Decided:

- A script, `tests/update-live.sh`, makes the runs and writes a log that the engineer reads and posts (rejected: typing each command by hand).
- All three workers are stepped back to v1.14.1 with `--host`, then brought forward by a plain update (rejected: one worker only, unchanged runs only, waiting for the next release).
- The macOS controller run is made on `studio` with a temporary `CODEO_SERVE_HOME`, under the Bash watchdog with `timeout` masked; the 300-second limit is not forced.
- `/bin/bash` 3.2 does not apply, because `codeo` needs Bash 4.3 or later.
- #758 overlaps on `changelog.d/**`; this workflow proceeds beside it (Q5).

Documentation: no page under `docs/` changes. Intake had nothing open.

### Footprint

```
files:      tests/update-live.sh, tests/update-live.test.sh, changelog.d/759.md, docs/plans/2026-12-31-update-live-run-759.md
wiki:       none
exclusive:  none
sequenced:  beside #758 — glob:changelog.d/** (Q5)
```

## Log

- 2026-12-31 — Q1-Q4 raised · cost: codeo 1.15.0 · 2m · fable-5-2 86k in + 758k cached / 6k out · time: model 1m50s · tools 0m02s · network 0m05s · engineer 0m00s · idle 0m00s · wall 1m57s · on macos-arm64
- 2026-12-31 — planned: docs/plans/2026-12-31-update-live-run-759.md · cost: codeo 1.15.0 · 18m · fable-5-2 93k in + 971k cached / 10k out · sonnet-5-6 131k in + 1.1M cached / 15k out · time: model 3m27s · tools 0m04s · network 0m23s · engineer 14m08s · idle 0m00s · wall 18m02s · on macos-arm64
