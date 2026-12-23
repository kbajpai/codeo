# Issue #570 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/570 |
| Branch | `fix/570-quiet-output-can-hide-real` |
| Updated | 2026-12-23 |

## Where this stands

Explored the code; Q1-Q4 are raised and nothing is drafted yet. The plan is drafted once they are answered.

What the code shows today:

- `.devcontainer/codeo-container.sh` `ensure_container`: `docker rm -f` (l.974), `docker volume create` (l.980) and `docker exec … chown` (l.995) run under `set -e` with no `die`. `cap_exit` then dumps the build log and has no `cap_die_msg` to repeat, so the last line is a BuildKit line. Every other command after the build either dies (`check_volume`, the clones) or sends its own stderr into the log (`docker run`, `run_start`), so these three are the whole gap.
- `.devcontainer/scripts/devcontainer-start.sh` l.184: `plugins.sh` runs with its output inherited. Under a launcher that output is captured, and the notice filters (`cap_notices`, `go_notices`) pass only `plugins: …` failure lines, so a raw `jq`, `claude plugin` or `set -e` error is dropped on a start that exits 0 (the start script always exits 0).
- l.258 has the same defect in other words: `codeo is not installed, so no lock was taken: fix what plugins.sh printed above`.
- l.308 (`window-title.sh`) runs only when `CODEO_CMD_MODE` is unset. Both launchers set it, so the line prints only under VS Code's `postCreateCommand` or a hand re-run in a shell, where nothing captures the output. `window-title.sh` fails only through its own `die` (a `window-title:` line) or a `set -e` abort (bash's own error line), so "fix what it printed" is true there today.

My calls, stated so they can be corrected: one pull request; the template `templates/containers/.devcontainer/codeo-container.sh` is edited and the installed copy rendered from it (`containers.sh --stamp`, `--force`, `--check`), as #556 did; `devcontainer-start.sh` has no template copy and is edited in place with its `codeo-template:` revision re-stamped; `.sbx/codeo-sandbox.sh` is not changed (it captures nothing); `docker start` and `docker run` are not changed (the first runs before any build, the second already logs its own error last); a `changelog.d/570.md` fragment is added.

## Questions

### Q1 — When `plugins.sh` fails without a `plugins:` line, should the start show its error, or should the TODO say how to see it?

**Why it matters:** the acceptance criterion allows either, and they are different amounts of code. It decides whether `devcontainer-start.sh` starts reading `plugins.sh`'s output.
**Options:**
- **(a) Carry the error in the TODO, and say how to see the rest** (recommended): the start script keeps `plugins.sh`'s output streaming as now and also keeps a copy of its stderr. When `plugins.sh` fails, the TODO becomes `plugins.sh did not finish: <its last stderr line> — run bash .devcontainer/scripts/plugins.sh to see its full output`. A TODO line already passes both notice filters, so this works under `codeo issue`, `codeo go`, a host service and VS Code with no change to either filter. It is the form l.256 (`lock.sh failed …: <output>`) and l.295 (the image check) already use. Cost: about ten lines in the start script and a temp file.
- **(b) Reword only**: `plugins.sh did not finish: run bash .devcontainer/scripts/plugins.sh in the container to see why`. One line, true everywhere, but the user has to run a second command to learn the reason, and a failure that does not repeat is lost.
- **(c) Widen the notice filters** so every stderr line of a failed `plugins.sh` shows. Needs a marker both filters can recognise and a change in two files kept in step; I would not pick it.
- **(d) no preference, you pick.**

**Answer:**

### Q2 — Line 258 says "fix what plugins.sh printed above". Fix it here too?

**Why it matters:** it is the same defect one screen lower (the output it points at is hidden under a launcher), but the issue names only lines 184 and 308. In scope it adds one reworded TODO and one assertion; out of scope it stays wrong and wants its own issue.
**Options:**
- **(a) In scope** (recommended): reword it to point at the `plugins.sh` TODO above it, which after Q1 carries the reason: `codeo is not installed, so no lock was taken: see the plugins.sh TODO, then re-run this script`.
- **(b) Out of scope**: leave it and file it with `/codeo:issue`.

**Answer:**

### Q3 — Should the three new `die` messages carry Docker's own error line?

**Why it matters:** the criterion asks only that the last line names the step. A host-service start reports just that last line (`serve: failed: …`), so with the step alone the user learns which command failed but not why.
**Options:**
- **(a) Step and reason** (recommended): capture the command's stderr and end with it, as l.1141 does for `Docker is not available: <err>`: `could not remove the old container <name>: <docker's last line>`, `could not create the volume <name>: <docker's last line>`, `could not give dev the ownership of /workspaces and /home/dev/.gemini in <name>: <docker's last line>`. Docker's line passes through `redact_stream` first.
- **(b) Step only**: `|| die "could not remove the old container <name>"`. Docker's own line still prints, above the dumped log.
- **(c) no preference, you pick.**

**Answer:**

### Q4 — The `window-title.sh` TODO (l.308) is accurate as it stands. Leave its wording, or reword it to match Q1?

**Why it matters:** decides whether the third criterion is met by a test and a comment alone, or by a wording change as well. Either way the plan adds a test that the line cannot print when `CODEO_CMD_MODE` is set.
**Options:**
- **(a) Leave the wording** (recommended): the line prints only where the output is on screen. Add the test, and a comment at l.308 saying why "what it printed" is true there, so a later change that runs it under a launcher has to revisit it.
- **(b) Reword to the Q1 form** (`window-title.sh did not finish: <its last stderr line> — run bash .devcontainer/scripts/window-title.sh …`) so the two TODOs read alike and stay true if the line is ever reached under a capture.

**Answer:**

## Notes

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-23 — Q1-Q4 raised · cost: codeo 1.7.0 · 2m · fable-5-2 112k in + 1.1M cached / 11k out · time: model 1m51s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m59s · on linux-x86_64
