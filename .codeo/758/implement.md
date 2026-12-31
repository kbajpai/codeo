# Issue #758 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/758 |
| Branch | `fix/758-fix-update-check-can-refresh` |
| Owner | kbajpai |
| Updated | 2026-12-31 |

## Where this stands

Both tasks are built, reviewed and committed. No environment, so no deployment. Next: `/codeo:qc`.

## Questions

### Q1 — How should #758 go ahead, given that #757 now claims the same files?

**Why it matters:** it decides whether the two tasks are built now or wait for #757 to merge. #757 (`fix/757-fix-update-pool-update-can`, kbajpai, `init (working)`, waiting on `/codeo:plan`'s hand-off) pushed its footprint after this plan's check. It has changed no code yet. The overlaps with #757, as `overlap.sh` prints them:

- `glob:.devcontainer/codeo`
- `glob:templates/containers/.devcontainer/codeo`
- `glob:templates/containers.manifest`
- `glob:tests/codeo-command-update-3.test.sh`
- `glob:docs/updating.md`
- `glob:changelog.d/757.md` (only because this plan's footprint says `changelog.d/**`; this issue writes `changelog.d/758.md` alone)

From #757's dossier: it reports workers' failed steps and changes the command `upd_remote` sends. This issue changes two `git status` calls, `upd_cleanup` and the two places that trap it. The same files, but by plan not the same lines, apart from the generated stamps and `templates/containers.manifest`.

**Options:**
- *Proceed and coordinate* (recommended): build now; whichever merges second merges `main`, re-stamps the templates and resolves what conflicts.
- *Sequence after #757*: build once #757 has merged.
- *Re-scope*: drop part of this issue.

**Answer:**
Proceed and coordinate (engineer, in the conversation, 2026-12-31).

## Notes

- Later work, to file with `/codeo:issue` in the home checkout (this checkout's role refuses it): `bash tests/run.sh` fails in `tests/agy-spike-fixtures.test.sh`, case "item_env workspace fallback removes $work/.agents (F29)", in this container, on a clean export of `origin/main` too (seen by Task 2's implementer).
- Later work, to file with `/codeo:issue` in the home checkout: the stderr descriptor `codeo update` now keeps is inherited by its children, so a process that outlives the run (a detached helper started by the home sync, a plugin update or a hook) would hold `codeo update 2>&1 | tee log` open. No such process was observed.

## Outcome

Built the plan's two tasks:

- `codeo update --check` runs `git --no-optional-locks status` in the host home checkout and in the home container's (`90046786`, test tightened in `bd9072f6`).
- An interrupted `codeo update` keeps the errors from its cleanup: `upd_cleanup` restores the run's stderr (`8eebc901`, `6ab069ad`).

Documentation: `docs/updating.md` (one sentence replaced) and `changelog.d/758.md`.

Build: every configured suite's `build` is `true`; `containers.sh --check` shows no drift.

Tests run while building: the two update test files, `tools/shellcheck.sh` and `containers.sh --check` passed. `tests/run.sh` ran once, at `8eebc901`, and failed only on the F29 case in Notes; it was not re-run after `6ab069ad` and `bd9072f6`. So the plan's "`tests/run.sh` exits 0" is not met in this container. The `mac` suite was not run.

Deviations from the plan:

- The stderr descriptor is opened only when stderr is open (`if true >&2; then …`): a bare `exec` ended a run started with stderr closed. Added `t_closed_stderr_does_not_stop_the_run`.
- The test's `rm` stub fails only cleanup's `rm -rf <staging dir>`: the plan's pattern also matched a normal `rm -f`, so most variants passed without the fix.
- The piped-stderr check is an extra iteration with an end marker: the plan's form could not detect a held pipe.
- The test keeps its staging directories under the case's own directory, not the host's `/tmp`.
- The home-container test's `docker` stub matches `status --porcelain`: the plan's `status` also matched `docker ps --filter status=running`.

Overlap: #757 as answered in Q1. `overlap.sh` now also prints `759` `glob:changelog.d/759.md`, only because the footprint says `changelog.d/**`; this branch writes `changelog.d/758.md` alone.

## Log

- 2026-12-31 — implemented: Tasks 1-2, 90046786..bd9072f6 · cost: codeo 1.15.0 · 33m · sonnet-5-6 522k in + 10.5M cached / 64k out · time: model 31m52s · tools 0m07s · network 0m07s · engineer 0m31s · idle 0m00s · wall 32m37s · on linux-x86_64
