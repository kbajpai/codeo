# Issue #556 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/556 |
| Branch | `feat/556-keep-codeo-progress-output-quiet` |
| Updated | 2026-12-22 |

## Where this stands

Exploration done; nothing drafted yet. Five questions are open (Q1-Q5); the plan is drafted once they are answered.

What exploration found, which the questions rest on:

- The noise has two producers. **Inside the container scripts**: `codeo-container.sh` streams `docker build` (lines 897/899, `2>&1 1>&3 | redact_stream >&2`), the clone (951, 960), `docker run -d` (927, prints the 64-char container ID on **stdout**) and `run_start` → `devcontainer-start.sh` (997; its `TODO` lines are on stderr, its `say` lines on stdout). **In the launcher**: `go_start_container` (`codeo` 4355) re-streams `home-launch.sh` stderr live (4365) and the local `codeo issue` fallback through `tee` (4389); `cmd_issue`/`cmd_home` end in `run_script`, which `exec`s the script, so the launcher never sees their output.
- `home-launch: no host service configured` (`home-launch.sh` 136/140/199, exit 3) and `no pool host holds` are fallback signals the launcher already reads by exit code; they are noise only because they are echoed.
- `codeo issue` without `--yes` can wait on a question from the script, so the whole child cannot be blindly captured; the capture has to wrap named commands.
- Tests: `t_go_streams_home_launch_progress_to_stderr` (`tests/codeo-command-go-done-serve.test.sh:1125`) pins today's raw streaming and must change; `tests/fixtures/codeo-command-lib.sh` forwards only listed variables, so `CODEO_VERBOSE` must be added; no TTY/spinner test exists for `go` (the `script -qc` harness is in `tests/codeo-command-update.test.sh`).
- Pipeline: edit `templates/containers/.devcontainer/*`, `tools/man-embed.sh`, `scripts/containers.sh --stamp`, `--force`, `--check`. Completions are generated from help text at runtime, so `--verbose` in the help is enough. `CODEO_VERBOSE` must be named in `.devcontainer/codeo.1` or `README` (`tests/env-docs.test.sh`) and in the man page ENVIRONMENT section (`tests/manpage.test.sh`).
- Other workflows: #554 (implement) lists `docs/troubleshooting.md`; #555 (init) has no footprint yet.

## Questions

### Q1 — Where does the capture live: in `codeo-container.sh`, in the launcher, or both?

**Why it matters:** decides which files the tasks edit and whether `codeo issue` / `codeo home` (which the launcher `exec`s) can be quiet at all.
**Options:**
- **(a) In `codeo-container.sh`** (recommended): the script captures its own `docker build`, clone, `docker run` and `run_start` to a temp log, shows `TODO`/warning lines on success and the log on failure, and honours `CODEO_VERBOSE`. The launcher only parses `--verbose` and exports `CODEO_VERBOSE=1`. `go` adds its own capture only around the `home-launch.sh` stream and the local `codeo issue` fallback. Prompts stay visible because only named commands are captured. Cost: the script must stay bash 3.2-clean.
- **(b) In the launcher only**: replace `exec` in `run_script` with a captured run for these three commands. One place, but a prompt on stderr would be swallowed and the script's sub-phase text cannot be told from noise.
- **(c) no preference, you pick.**

**Answer:**

### Q2 — Which lines count as "actionable" and still show on a successful run?

**Why it matters:** decides whether the filter is an allow-list (anything unlisted is hidden) or a deny-list (anything unlisted shows); the first can hide a new warning, the second lets new noise leak back.
**Options:**
- **(a) Allow-list** (recommended): lines matching `: TODO — `, the ordered follow-up block `devcontainer-start` prints after it (`what is left to do, in this order:` and its numbered lines), and `warning:`/`WARNING`. `note:` lines (for example `no devcontainer.metadata`, `no host service configured`) go to the log. The launcher's own `codeo: note: go: …` lines are not captured, so they stay.
- **(b) Deny-list** of the known noise (BuildKit `#n …` lines, container IDs, the two fallback lines).
- **(c) Allow-list that also shows every `note:` line.**

**Answer:**

### Q3 — Standalone `codeo issue` prints the container ID on stdout. Keep it there?

**Why it matters:** `docker run -d` (`codeo-container.sh` 927) writes the 64-character ID to stdout. `codeo go` already sends that into its capture, so its criterion holds either way. A standalone `codeo issue` / `codeo home` would still print the ID to the terminal under (a), but the issue says stdout contracts must not change; under (b) the ID moves to the log (and appears only with `--verbose`), which changes what a script reading that stdout sees. I found no documentation that promises the ID.
**Options:**
- **(a) Leave stdout alone** (recommended, matches "stdout contracts stay exactly as they are"): the ID stays on a standalone `codeo issue`'s stdout; only `go` hides it.
- **(b) Move the ID to the log** for all three commands.

**Answer:**

### Q4 — With `go --verbose`, should a pool host's raw output stream too?

**Why it matters:** `go` reaches a pool host through `home-launch.sh` over ssh with a forced command, so the remote `codeo-container.sh` cannot see this machine's `--verbose`. The remote quiets by default, and its captured error output already comes back through ssh on failure.
**Options:**
- **(a) `--verbose` covers this machine only** (recommended): on a pool host the remote decides, and the plan documents it. No change to the ssh request protocol or to `codeo-serve.sh`.
- **(b) Forward a verbose request** through the `home-launch.sh` → forced-command protocol. It changes a security-sensitive surface (`codeo-serve.sh`, its request word and tests) and needs the pool hosts updated, so it is a larger plan.

**Answer:**

### Q5 — Overlap with #554 on `docs/troubleshooting.md`: how do we proceed?

**Why it matters:** the plan's documentation task adds a quiet-output entry to `docs/troubleshooting.md`, and #554 (`fix/554-skip-host-only-gate-probes`, assignee kbajpai, step implement) already changes that file. Two edits to one page on parallel branches can conflict at merge. #555 (init, no footprint yet) shows no overlap. Nothing else of ours overlaps: #554 touches `scripts/doctor.sh`, `docs/gate.md`, `docs/setting-up.md`, `docs/skills.md`, `docs/configuration.md` and its own `changelog.d/554.md`.
**Options:** proceed and coordinate (recommended: add a separate section at the end of the page, so the merge is a clean append) · sequence after #554 · re-scope (drop the `docs/troubleshooting.md` change and put the text in `docs/quickstart.md` and `.devcontainer/README.md` only).

**Answer:**

## Notes

Calls I made, so they can be corrected (none changes the question list):

- The flag is `--verbose` only (`-v` is `--version`). `CODEO_VERBOSE` is on for any value but empty or `0`, and `--verbose` exports `CODEO_VERBOSE=1` so `go` → `issue` inherits it.
- The capture log is a `mktemp` file, deleted on success. On failure a log of 60 lines or fewer is printed whole; a longer one prints its last 40 lines plus the kept path.
- Live progress: the TTY spinner label shows the step plus the latest log line (trimmed to the width), so a 1-3 minute build shows activity. No new marker protocol. Non-TTY keeps the #523 rule (one announce line per long step), so a successful run still prints only the compact lines.
- Exit codes and the `go` stdout lines are unchanged; `home-launch.sh` exit 3 (fall back) and 127 keep their meaning.
- Interactive paths (`shell`, `open`, the `exec` at `codeo-container.sh` 1182/1193) are never captured.
- `changelog.d/556.md` is a task of the plan; `SHA256SUMS` is left to the release.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-22 — Q1-Q5 raised · cost: codeo 1.6.0 · 4m · fable-5-2 109k in + 855k cached / 6k out · sonnet-5-5 246k in + 2.1M cached / 26k out · time: model 3m46s · tools 0m18s · network 0m00s · engineer 0m00s · idle 0m00s · wall 4m04s · on macos-arm64
