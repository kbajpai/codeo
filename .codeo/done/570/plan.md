# Issue #570 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/570 |
| Branch | `fix/570-quiet-output-can-hide-real` |
| Updated | 2026-12-23 |

## Where this stands

Planned: `docs/plans/2026-12-23-quiet-output-hides-reason-570.md`. Q1-Q7 are answered, the footprint is recorded, nothing is open. Next is `/codeo:implement`.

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
(a). Carry the last stderr line of `plugins.sh` in the TODO, plus the command that shows the full output; with empty stderr, leave no blank segment.
(Answered in the conversation, 2026-12-23; recorded here.)

### Q2 — Line 258 says "fix what plugins.sh printed above". Fix it here too?

**Why it matters:** it is the same defect one screen lower (the output it points at is hidden under a launcher), but the issue names only lines 184 and 308. In scope it adds one reworded TODO and one assertion; out of scope it stays wrong and wants its own issue.
**Options:**
- **(a) In scope** (recommended): reword it to point at the `plugins.sh` TODO above it, which after Q1 carries the reason: `codeo is not installed, so no lock was taken: see the plugins.sh TODO, then re-run this script`.
- **(b) Out of scope**: leave it and file it with `/codeo:issue`.

**Answer:**
(a). In scope: reword line 258 to point to the `plugins.sh` TODO above it.
(Answered in the conversation, 2026-12-23; recorded here.)

### Q3 — Should the three new `die` messages carry Docker's own error line?

**Why it matters:** the criterion asks only that the last line names the step. A host-service start reports just that last line (`serve: failed: …`), so with the step alone the user learns which command failed but not why.
**Options:**
- **(a) Step and reason** (recommended): capture the command's stderr and end with it, as l.1141 does for `Docker is not available: <err>`: `could not remove the old container <name>: <docker's last line>`, `could not create the volume <name>: <docker's last line>`, `could not give dev the ownership of /workspaces and /home/dev/.gemini in <name>: <docker's last line>`. Docker's line passes through `redact_stream` first.
- **(b) Step only**: `|| die "could not remove the old container <name>"`. Docker's own line still prints, above the dumped log.
- **(c) no preference, you pick.**

**Answer:**
(a). The step plus Docker's last stderr line, redacted; omit the `: <reason>` suffix when stderr is empty.
(Answered in the conversation, 2026-12-23; recorded here.)

### Q4 — The `window-title.sh` TODO (l.308) is accurate as it stands. Leave its wording, or reword it to match Q1?

**Why it matters:** decides whether the third criterion is met by a test and a comment alone, or by a wording change as well. Either way the plan adds a test that the line cannot print when `CODEO_CMD_MODE` is set.
**Options:**
- **(a) Leave the wording** (recommended): the line prints only where the output is on screen. Add the test, and a comment at l.308 saying why "what it printed" is true there, so a later change that runs it under a launcher has to revisit it.
- **(b) Reword to the Q1 form** (`window-title.sh did not finish: <its last stderr line> — run bash .devcontainer/scripts/window-title.sh …`) so the two TODOs read alike and stay true if the line is ever reached under a capture.

**Answer:**
(a). Leave the `window-title.sh` wording; add the test and the explanatory comment at line 308.
(Answered in the conversation, 2026-12-23; recorded here.)

### Q5 — #568 (`feat/568-wire-single-engine-host-modes`, kbajpai, `plan`) edits files this plan edits. Proceed, sequence or re-scope?

**Why it matters:** overlapping paths: `glob:templates/containers/**`, `templates/containers.manifest`, `glob:.devcontainer/**`, `glob:tests/**`, `glob:docs/**`.
**Options:** proceed and coordinate · sequence after #568 · re-scope.

**Answer:**
Proceed and coordinate; #570 is small and will likely land first.
(Given in the conversation with the Q1-Q4 answers, 2026-12-23; recorded here.)

### Q6 — #566 (`feat/566-enforce-local-codeo-gate-results`, kbajpai, `init`) also edits `docs/troubleshooting.md`. Proceed, sequence or re-scope?

**Why it matters:** #566 overlap: `glob:docs/troubleshooting.md`, `glob:changelog.d/566.md`. The first is a shared page: task 3 adds two sentences to its "printed no build output" section. The second only matches this footprint's `changelog.d/**`; #570 writes `changelog.d/570.md` alone.
**Options:** proceed and coordinate (recommended: the edit is small and in one existing section) · sequence after #566 · re-scope (drop the troubleshooting edit).

**Answer:**
Proceed and coordinate.
(Answered in the conversation, 2026-12-23; recorded here.)

### Q7 — #568: `glob:templates/containers.manifest` and `glob:changelog.d/568.md`

**Why it matters:** the footprint check prints these two for #568 in a form Q5 does not quote.
**Options:** covered by the Q5 answer · ask again.

**Answer:**
Proceed and coordinate, as at Q5: the engineer's note named `templates/containers.manifest`; `changelog.d/568.md` is #568's own file, matched only by the `changelog.d/**` glob. (Recorded by `/codeo:plan` from the Q5 answer, not asked again.)

## Notes

- 2026-12-23 — the engineer: the calls under "Where this stands" are accepted; #568 also plans edits to `devcontainer-start.sh`, `codeo-container.sh` and `templates/containers.manifest` — proceed and coordinate, #570 likely lands first.

## Outcome

Plan: `docs/plans/2026-12-23-quiet-output-hides-reason-570.md` (approved by the engineer, 2026-12-23). Shape: a scoped implementation plan, no reference doc.

**Decisions**
- `codeo-container.sh`: a `docker_step` helper for `docker rm -f`, `docker volume create` and the `chown` exec; it dies with the step plus Docker's redacted last stderr line, without the suffix when stderr is empty (Q3).
- `devcontainer-start.sh`: `plugins.sh`'s stderr streams as before and is copied; the TODO carries its last line and the command for the full output (Q1).
- The lock TODO is in scope (Q2) and has two wordings, approved with the draft: it points at the `plugins.sh` TODO only when `plugins.sh` failed, since it can succeed with codeo still not found.
- The `window-title.sh` wording stays; a test and a comment are added (Q4).
- #568 (Q5, Q7) and #566 (Q6): proceed and coordinate.

**Rejected:** rewording the plugins TODO without the reason; widening the notice filters; `die` messages with the step alone.

**Limit:** an error `plugins.sh` reports only on stdout does not reach the TODO.

**Documentation to change:** `docs/troubleshooting.md` ("printed no build output" section), `changelog.d/570.md`.

### Footprint

```
files:      templates/containers/.devcontainer/codeo-container.sh, .devcontainer/codeo-container.sh, .devcontainer/scripts/devcontainer-start.sh, templates/containers.manifest, tests/host-launch.test.sh, tests/devcontainer.test.sh, docs/troubleshooting.md, docs/plans/2026-12-23-quiet-output-hides-reason-570.md, changelog.d/**
wiki:       none
exclusive:  none
sequenced:  beside #568 — glob:templates/containers/**, templates/containers.manifest, glob:.devcontainer/**, glob:tests/**, glob:docs/** (Q5); beside #566 — glob:docs/troubleshooting.md, glob:changelog.d/566.md (Q6)
```

## Log

- 2026-12-23 — Q1-Q4 raised · cost: codeo 1.7.0 · 2m · fable-5-2 112k in + 1.1M cached / 11k out · time: model 1m51s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m59s · on linux-x86_64
- 2026-12-23 — Q1-Q5 answered; draft at the review gate (engineering skills not used: no new component or technology choice) · cost: codeo 1.7.0 · 5m · fable-5-2 115k in + 1.2M cached / 11k out · sonnet-5-6 153k in + 1.1M cached / 15k out · time: model 3m21s · tools 0m22s · network 0m03s · engineer 1m43s · idle 0m00s · wall 5m29s · on linux-x86_64
- 2026-12-23 — draft approved, plan saved, footprint committed; Q6 raised (Q7 recorded) · cost: codeo 1.7.0 · 7m · fable-5-2 115k in + 1.2M cached / 11k out · sonnet-5-6 161k in + 1.6M cached / 17k out · time: model 3m44s · tools 0m27s · network 0m15s · engineer 2m19s · idle 0m00s · wall 6m45s · on linux-x86_64
- 2026-12-23 — planned: docs/plans/2026-12-23-quiet-output-hides-reason-570.md · cost: codeo 1.7.0 · 0m · sonnet-5-6 262 in + 369k cached / 991 out · time: model 0m13s · tools 0m00s · network 0m08s · engineer 0m00s · idle 0m00s · wall 0m21s · on linux-x86_64
