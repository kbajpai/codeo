# Issue #745 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/745 |
| Branch | `feat/745-feat-update-update-pool-workers` |
| Owner | kbajpai |
| Updated | 2026-12-31 |

## Where this stands

Round 2 approved and added to `docs/plans/2026-12-30-update-pool-workers-745.md` (Tasks 5-7), unstaged for the engineer to commit. No overlap and no lock. Next: `/codeo:implement`.

## Questions

### Q1 — How does the controller update a worker?

**Why it matters:** it decides what is sent over SSH, what a worker needs to have, and how much new code there is.

**Options:**
- *Run the worker's own updater* (recommended): the controller runs `codeo update --version <tag>` on the worker over SSH, with `-q`, `--cli-only` and `--check` passed on when given. The worker downloads and verifies the release itself, with its own network and its own token, so nothing secret leaves the controller. A worker's plain `codeo update` already updates only itself, so a worker on an older release needs no new option to understand the request. The worker also syncs its own host plugin and home checkout, as it does when you run the command there by hand.
- *Push the files from the controller:* the controller copies the files it has verified to each worker with `scp` and swaps them in. The worker needs no network, but the swap, rollback, completions and plugin sync would all have to be done again remotely, and the worker's install paths can differ from the controller's.

**Answer:**
Run the worker's own updater (recommended pick accepted, engineer, in the conversation, 2026-12-30).

### Q2 — When the controller's own update fails, are the workers still updated?

**Why it matters:** it sets the order and what a half-finished run looks like. The controller is updated first, because the workers get the release the controller ends on.

**Options:**
- *Stop when the controller's CLI update fails; carry on when only its plugin sync fails* (recommended): a failure that ends with `nothing changed` (no network, release not found, bad checksum) stops before any worker is touched, since there is then no release to put them on. A failed host plugin sync on the controller is already a non-fatal warning with exit 1 today: the workers are still updated and the exit status stays non-zero.
- *Always stop:* any failure on the controller, the plugin sync included, leaves the workers alone.

Workers are updated one after another, in `pool.conf` order, so the output stays readable and one slow worker does not hide another's failure. Say so if you want them in parallel.

**Answer:**
Stop when the controller's CLI update fails; carry on when only its plugin sync fails; workers one after another in `pool.conf` order (pick accepted, 2026-12-30). Engineer added: plain `--check` sends each worker the resolved latest release tag, not the controller's installed version; only `--host <worker>` without `--version` sends the installed `CODEO_VERSION`.

### Q3 — What does `--check` ask of each worker?

**Why it matters:** it decides when `--check` exits `100`. A worker can be on the right release and still have a stale host plugin or home checkout.

**Options:**
- *The worker's own `codeo update --check --version <tag>`* (recommended): it writes nothing, and it answers `100` whenever that worker's CLI, completions, plugin or home checkout would change, the same test the controller applies to itself. The controller exits `100` when it or any targeted worker answers `100`.
- *Compare versions only:* the controller reads `codeo --version` from each worker, as the drift hint does today, and reports a worker as needing an update only when the number differs. Cheaper, but a worker whose plugin is stale is reported as up to date.

**Answer:**
The worker's own `codeo update --check --version <tag>` (pick accepted, 2026-12-30).

### Q4 — Under `--check`, which exit status wins when one worker cannot be reached and another would change?

**Why it matters:** scripts read it. The issue gives `100` for "would change" and non-zero for an unreachable worker, and does not say which wins when both hold.

**Options:**
- *The failure wins: exit `1`* (recommended): `100` then always means "every targeted machine was checked, and at least one would change", and `0` means all were checked and none would. The unreachable worker is named either way.
- *`100` wins:* an update is known to be available, so say so; the unreachable worker is named on stderr only.

**Answer:**
The failure wins: exit `1` (pick accepted, 2026-12-30).

### Q5 — How much of each worker's output do you want to see?

**Why it matters:** a worker's `codeo update` prints about a dozen lines (`Get:`/`Hit:` per file, the plugin lines). With three workers that is a screen of repeated text.

**Options:**
- *One line per worker* (recommended): the controller prints its own output as today, then one line each, for example `w1: codeo v1.14.0 → v1.14.1`, `w2: already v1.14.1`, `w3: failed: could not connect`, and a last line `2 of 3 workers updated; failed: w3`. A failed worker's own error lines are shown under its line. `-q` prints only the failures.
- *Everything, prefixed:* each worker's full output is shown, every line prefixed with `w1: `.

**Answer:**
One line per worker plus a summary line (pick accepted, 2026-12-30).

### Q6 — On a controller, what happens when a `pool.conf` line is invalid, or the file cannot be read?

**Why it matters:** round 1 assumed such a line is skipped with a note, and you accepted that. QC found the result (`qc.md` F2): the worker on that line is not updated, the run exits 0, and under `-q` nothing is printed at all. The exit status then says the pool is on one release when it is not.

**Options:**
- *Count it as a failed worker* (recommended): the controller names the bad line (its number and first word) on stderr, under `-q` too, still updates the valid workers, and exits 1. An unreadable `pool.conf` is one failure with exit 1. `--check` treats both the same way, and the failure beats 100.
- *Keep skipping:* as today, but the note names the line. Exit 0, silent under `-q`.

**Answer:**
Count it as a failed worker and exit 1 (recommended pick accepted, engineer, in the conversation, 2026-12-31).

### Q7 — How should the controller deal with a worker that stops answering after it has connected?

**Why it matters:** the 300 s limit needs `timeout` or `gtimeout`, and a stock Mac has neither (`qc.md` F7). On a Mac controller, a worker that goes to sleep or loses its network in the middle of an update holds the run forever: later workers are never reached and no exit status comes back. Round 1 fixed the SSH options verbatim, so adding one is your call.

**Options:**
- *Keepalive, and a limit that needs no extra program* (recommended): add `-o ServerAliveInterval=30 -o ServerAliveCountMax=3` to every worker `ssh`, so a dead connection ends after about 90 s and is reported as `connection lost`. Where neither `timeout` nor `gtimeout` exists, the 300 s limit is kept by a small watchdog in bash, the one `codeo-pool.sh` already has (`bounded`). The version probe behind the `--host local` hint gets a 20 s limit. A BusyBox `timeout`, which has no `--foreground`, is used without that flag (`qc.md` F15).
- *Keepalive only:* the two SSH options and nothing else. A worker that is reachable but whose update hangs still blocks a Mac controller.
- *Leave it:* documented as "unlimited with neither", as today.

**Answer:**
Keepalive plus a 300 s bash watchdog where `timeout` is absent (recommended pick accepted, 2026-12-31). Engineer added: the watchdog cleans up its child timer and process when the ssh finishes. The assumptions in `## Notes` are accepted.

## Notes

Assumed unless you object, each recorded as a decision in the plan:

- One pull request. The change is in `.devcontainer/codeo` (`upd_parse_args`, `cmd_update`, a new worker loop that replaces the "run codeo update on each" hint), its help text and embedded man page, `.devcontainer/codeo.1`, the bash and zsh completions, `docs/updating.md`, `.devcontainer/README.md` and `tests/codeo-command-update-2.test.sh` (or a third update test file if that one grows too long).
- Workers are reached exactly as the version check reaches them today: your own `ssh` with `BatchMode=yes`, `ConnectTimeout=5`, `ForwardAgent=no`, `ClearAllForwardings=yes`, and the same validation of each `pool.conf` line. An invalid line is skipped with a note and counts as a failure for the exit status only when it is the host `--host` names.
- Each worker's update is limited to 300 s where `timeout` or `gtimeout` exists; a worker that exceeds it is reported as failed.
- `--host <worker>` without `--version` sends the controller's installed version (`CODEO_VERSION`) and makes no release lookup on the controller. `--host local` behaves as `codeo update` does today on a machine with no pool, and prints the existing "pool worker(s) behind" hint with its wording changed to "run codeo update".
- `--host` needs a name: a missing or malformed name is a usage error (exit 2). An unknown name, or a worker's name given on a worker or an unconfigured machine, exits 1 before anything is fetched.
- With `CODEO_RAW_URL` set on the controller the workers are left alone and a note says so: that variable names a source the workers cannot be assumed to reach, and it is not sent to them.
- A worker whose `codeo` is too old to have `update --version`, or has no `codeo` on its non-interactive `PATH`, is reported as a failed worker with the error it printed.
- No wiki module is configured, so no wiki page is named.
- 2026-12-30 — engineer accepted every assumption above. Added: the remote command puts `$HOME/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin` on the worker's `PATH`, so a macOS worker (`studio.lan`) finds `codeo`, Homebrew bash 4.3+ and `flock` under non-interactive SSH.

Round 2 (send-back from `qc.md` round 2), assumed unless you object:

- F16, the blocking finding: codeo v1.9.0 and v1.10.0 choose a project before `update` runs, so a worker on either whose default or only registered project is not codeo refuses `update --version`. The controller already reads the worker's version, so for a worker on v1.9.x or v1.10.x it sends `codeo --project codeo update …`. Checked against each release's own script: that works on v1.9.0 and later, v1.8.0 and earlier reject `--project` and do not need it, and v1.11.0 and later do not need it either. Rejected: sending it to every worker (older ones fail on it); telling the engineer to update such workers by hand (the first criterion says they end on the release).
- `--cli-only` with a worker older than v1.6.0, which does not know the option (F9): that worker fails before anything is sent, with the reason `its codeo v<x> has no --cli-only; update it without --cli-only`.
- Worker lines and summary (F8): a worker already on the tag prints `w1: v1.0.14, no version change`, since any file that differed was refreshed. The summary counts both kinds: `2 workers: 1 updated, 1 unchanged`.
- The hint after `--host local` (F11, F23): workers on another version are listed as `on another version than v<x>`, and the advice is `run codeo update --host <name> to update one`. Where a controller cannot update workers (an adopted project's command, `CODEO_RAW_URL`), it reads `run codeo update on each`.
- A controller running an adopted project's command (F13) prints that same hint after a plain update, as it did before this change.
- The implement-owned findings from `qc.md` round 2 (F17 to F22) become one task, so the next QC pass sees them fixed: the control-character filter loops until nothing changes; the exit 130/143 help text covers the worker phase; under `--check` one bad `serve.conf` value means no settings are passed, as in a real update; the last `path=` line wins again when `codeo serve env` is read; `docs/updating.md` says a worker's stderr is shown; the remote command exports `GIT_OPTIONAL_LOCKS=0`, and the docs say exactly what `--check` leaves untouched.
- The footprint gains `docs/quickstart.md`, `tests/codeo-help.test.sh` and `tests/env-allow.tsv` (F3).
- The plan file is amended in place with a round 2 section. Nothing is tried on a real worker or a Mac here; the plan says so.

## Outcome

Plan: `docs/plans/2026-12-30-update-pool-workers-745.md` (an executable plan, four tasks, one pull request; no separate reference doc). Approved by the engineer, 2026-12-30.

Decisions:
- The controller runs each worker's own `codeo update --version <tag>` over the engineer's SSH login, one at a time (Q1, Q2). Rejected: pushing files with `scp`; parallel runs.
- A failed CLI update on the controller stops before any worker; a failed plugin sync does not (Q2).
- `--check` runs each worker's own `--check`; a failure (1) beats would-change (100) (Q3, Q4). Plain `--check` sends the latest release tag; only `--host <worker>` without `--version` sends the installed version.
- One line per worker and a summary (Q5).
- The remote `PATH` adds `$HOME/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin`; `codeo serve env` is read too.
- `CODEO_UPDATE_REMOTE=1` stops recursion; `--host <worker>` refuses under `CODEO_RAW_URL`.

Documentation the plan changes: `codeo.1`, `codeo help update`, `docs/updating.md`, `.devcontainer/README.md`, `changelog.d/745.md`. Intake left nothing open.

### Round 2

2026-12-31
(send-back from qc.md round 2)

Plan: `docs/plans/2026-12-30-update-pool-workers-745.md`, "Round 2" section (Tasks 5-7; Tasks 1-4 are built). Approved by the engineer, 2026-12-31.

Decisions:
- A worker on v1.9.x or v1.10.x is sent `codeo --project codeo update …` (F16). Rejected: sending it to every worker; updating such workers by hand.
- An invalid or unreadable `pool.conf` is a failed worker, exit 1 (Q6). Rejected: keep skipping.
- Keepalives on every worker `ssh`, and a bash watchdog with a 300 s limit where `timeout` is absent, leaving no child process behind (Q7). Rejected: keepalive only; unlimited.
- The other round 2 assumptions in `## Notes`, covering the smaller QC findings.

Documentation the round changes: `docs/updating.md`, `.devcontainer/README.md`, `docs/quickstart.md`, `codeo.1`, `codeo help update`, `changelog.d/745.md`.

### Footprint

```
files: templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, docs/updating.md, docs/quickstart.md, tests/codeo-command-update-2.test.sh, tests/codeo-command-update-3.test.sh, tests/completion.test.sh, tests/codeo-help.test.sh, tests/env-allow.tsv, changelog.d/**, docs/plans/2026-12-30-update-pool-workers-745.md
wiki: none
exclusive: none
sequenced: none
```

## Log
- 2026-12-30 — Q1-Q5 raised · cost: codeo 1.14.1 · 2m · fable-5-2 96k in + 632k cached / 9k out · time: model 1m30s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m34s · on linux-x86_64
- 2026-12-30 — Q1-Q5 answered, draft presented for approval · cost: codeo 1.14.1 · 6m · fable-5-2 101k in + 867k cached / 9k out · sonnet-5-6 151k in + 1.2M cached / 23k out · time: model 4m06s · tools 0m06s · network 0m03s · engineer 1m33s · idle 0m00s · wall 5m48s · on linux-x86_64
- 2026-12-30 — planned: docs/plans/2026-12-30-update-pool-workers-745.md · cost: codeo 1.14.1 · 6m · fable-5-2 101k in + 867k cached / 9k out · sonnet-5-6 165k in + 1.7M cached / 25k out · time: model 4m26s · tools 0m08s · network 0m07s · engineer 1m47s · idle 0m00s · wall 6m28s · on linux-x86_64
- 2026-12-31 — Q6-Q7 raised (send-back from qc.md round 2) · cost: codeo 1.14.1 · 2m · fable-5-2 266k in + 569k cached / 8k out · time: model 1m28s · tools 0m15s · network 0m01s · engineer 0m00s · idle 0m00s · wall 1m44s · on linux-x86_64
- 2026-12-31 — Q6-Q7 answered, round 2 draft presented · cost: codeo 1.14.1 · 12m · fable-5-2 271k in + 855k cached / 9k out · sonnet-5-6 46k in + 851k cached / 11k out · time: model 2m45s · tools 0m16s · network 0m05s · engineer 9m08s · idle 0m00s · wall 12m14s · on linux-x86_64
- 2026-12-31 — planned: docs/plans/2026-12-30-update-pool-workers-745.md (round 2) · cost: codeo 1.14.1 · 16m · fable-5-2 271k in + 855k cached / 9k out · sonnet-5-6 54k in + 1.8M cached / 14k out · time: model 3m03s · tools 0m16s · network 0m10s · engineer 12m36s · idle 0m00s · wall 16m05s · on linux-x86_64
