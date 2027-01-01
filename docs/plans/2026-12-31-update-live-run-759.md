# Live pool update run Implementation Plan (#759)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Run `codeo update` on the real pool, from Linux and from a Mac, and record it on #759.

**Architecture:** A new script, `tests/update-live.sh`, runs the update commands on a controller, checks worker versions over SSH, and writes one log file that you review and post. It is modelled on `tests/serve-live.sh` and is not part of `tests/run.sh`.

**Tech Stack:** Bash, BSD and GNU tools, `ssh`, the released `codeo` command.

**Spec:** issue https://github.com/kbajpai/codeo/issues/759, and Q1-Q4 in `.codeo/759/plan.md`.

## Global Constraints

- Machines: controller `linux.lan`; workers `spark`, `studio` (macOS 27.3) and `ubuntu`; all on v1.15.0.
- Workers are stepped back to `v1.14.1`, then brought forward by a plain `codeo update`.
- Criterion 3: `/bin/bash` 3.2 does not apply, because `codeo` needs Bash 4.3 or later. The record says so, and a macOS controller run is made on `studio` under Homebrew Bash.
- The live pool config is never edited. The Mac run uses a temporary `CODEO_SERVE_HOME`.
- The 300-second limit is not forced.
- No page under `docs/` changes. A difference from the documentation is a failure with its own issue.
- Failures already covered by #757 or #758 are linked there, not filed again.
- Plain Bash, safe under `set -euo pipefail`, no GNU-only flags.
- #758 claims `changelog.d/**`; this plan proceeds beside it, since the file names differ (plan.md Q5).

## Review Focus

- A run stops halfway: no worker may be left on v1.14.1 without the log saying so and how to restore it.
- A worker is unreachable: it is recorded as a failure and the other workers still run.
- A newer release ships before the run: expected versions come from the run, not from a fixed `v1.15.0`.
- `timeout` is still found during the watchdog run: the run fails rather than recording a false result.
- The log holds host names and user names: you read it before posting.

## Task 1: Script for the Linux controller run

**Files:** create `tests/update-live.sh` and `tests/update-live.test.sh`.

**Interfaces:** `bash tests/update-live.sh --from <tag> [--out <file>]`. `CODEO_BIN` overrides the command. Default log: `update-live.log`. Exit 0 all checks passed, 1 a check failed, 2 usage.

- [ ] Write failing tests with stubbed `codeo` and `ssh`:
  - the call order is: `update --host <w> --version <from>` per worker, `update --check`, `update`, `update --check`;
  - each call is logged with its output and exit status, and worker versions are logged before and after;
  - the first `--check` must exit 100 and the last 0, otherwise a `FAIL` line and exit 1;
  - a failing worker does not stop the others;
  - an interrupted or failed run restores with `codeo update`, or logs the restore command;
  - a missing `--from`, or no workers in `pool.conf`, exits 2 and runs nothing.
  - the expected release is read from the run itself, so a release newer than `v1.15.0` still passes.
- [ ] Run `bash tests/run.sh '^update-live'`; expect failure because the script is missing.
- [ ] Implement it. Workers come from `pool.conf` in the serve home, found the way `codeo` finds it.
- [ ] Run `bash tests/run.sh && bash tools/shellcheck.sh`; expect exit 0. Commit.

## Task 2: Options for the Mac controller run

**Files:** modify both files from Task 1.

**Interfaces:** adds `--pool <name>=<user>@<address>[:<port>]` (repeatable) and `--no-timeout`.

- [ ] Write failing tests:
  - `--pool` builds a temporary serve home (`role=controller` and those workers), leaves the real one unchanged, and removes it on exit;
  - `--no-timeout` runs `codeo` with a `PATH` holding neither `timeout` nor `gtimeout` (built with `tests/fixtures/path-without.sh`);
  - the log names the Bash version and which time limit applies.
  - `--no-timeout` with `timeout` or `gtimeout` still found gives a `FAIL` line and exit 1.
- [ ] Run `bash tests/run.sh '^update-live'`; expect the new cases to fail.
- [ ] Implement, then run `bash tests/run.sh && bash tools/shellcheck.sh`; expect exit 0.
- [ ] Add `changelog.d/759.md`. Commit and push.

## Task 3: Run from `linux.lan`

Runs on: the engineer's host

Needs a clone of this repository there, on this branch.

- [ ] `git fetch origin`
- [ ] `git switch chore/759-test-update-run-record-pool`
- [ ] `bash tests/update-live.sh --from v1.14.1 --out update-live-linux.log`
- [ ] Expect exit 0, and all three workers back on the latest release.

## Task 4: Run from `studio` as a temporary controller

Runs on: the engineer's host

Needs a clone on this branch, Homebrew Bash, and key-based SSH from `studio` to `ubuntu`. Replace `USER` with your login on `ubuntu`.

- [ ] `git fetch origin`
- [ ] `git switch chore/759-test-update-run-record-pool`
- [ ] `bash tests/update-live.sh --from v1.14.1 --pool ubuntu=USER@ubuntu.lan --no-timeout --out update-live-mac.log`
- [ ] Expect exit 0, the watchdog named as the limit, and `ubuntu` back on the latest release.

## Task 5: Record the results

Runs on: the engineer's host

- [ ] Read both logs, then post each: `gh issue comment 759 --body-file update-live-linux.log` and the same for `update-live-mac.log`.
- [ ] Add a comment giving the Bash 3.2 reason.
- [ ] File each new failure with `/codeo:issue`; link known ones to #757 or #758.
- [ ] Proof: `gh issue view 759 --comments` shows both logs and the reason.
