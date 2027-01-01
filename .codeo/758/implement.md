# Issue #758 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/758 |
| Branch | `fix/758-fix-update-check-can-refresh` |
| Owner | kbajpai |
| Updated | 2027-01-01 |

## Where this stands

Round 3 (Task 4) is built, reviewed and committed. No environment, so no deployment. Next: `/codeo:qc`.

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

### Round 2

2026-12-31
(after plan.md round 2)

Built Task 3, which answers qc.md round 1:

- F1: the kept stderr descriptor exists only around the worker calls, and the call's job closes its copy before `ssh` starts (`ae5faf06`). The later-work note above about children inheriting it is covered by this and needs no issue.
- F2: the sentence in `docs/updating.md` is limited to the machine the check runs on (`ae5faf06`).
- A race the branch review found: a signal between closing the descriptor and emptying its variable skipped cleanup. `upd_err_drop` now empties it first (`d122a976`). No test: the window cannot be hit on purpose.

`changelog.d/758.md` is unchanged.

Build: every configured suite's `build` is `true`; `containers.sh --check` shows no drift.

Tests run while building: `tests/run.sh` passed at `ae5faf06` (`all cases passed`; the F29 case did not fail). At `d122a976` only the `codeo-command-update-2` and `-3` test files, `tools/shellcheck.sh` and `containers.sh --check` were run. The `mac` suite was not run.

Deviations:

- The new test redirects stderr with its own `exec 2> >(…)` line. The plan's form, a redirect on the `exec`ed command, leaves the pipe on a second descriptor (bash 5.3), so the case failed with any code.
- The pipe iteration of `t_interrupt_shows_a_cleanup_error` keeps the old form, as the plan gave it, so its held-pipe check says nothing about the kept descriptor; the new case covers that.
- No test fails if the `upd_err_drop` calls are removed.
- `superpowers:receiving-code-review` was not invoked for this send-back.

### Round 3

2027-01-01
(after plan.md round 3)

Built Task 4, which answers qc.md round 2 (`ed37c80a`):

- F3: `upd_hush` runs a shell function with stderr dropped while the run's stderr is kept, for the download (`upd_fetch`) and the login lookup (`upd_find_running_home`).
- F4: `upd_clone_behind` treats a failed `git status` as not clean.
- F5: the pipe iteration of `t_interrupt_shows_a_cleanup_error` redirects with an `exec` of its own.

F3, F4 and F5 were checked against the code before building and hold.

The branch review then led to `3d646d17` and `51156bee`:

- Deviation from the plan: the `--version` release lookup in `upd_resolve` runs in a `( )` subshell, not through `upd_hush`. The kept descriptor is inherited by git's children, and a credential-cache daemon kept it open in the reviewer's check. The plan's "None leaves a process behind" is wrong for `git ls-remote`. No test covers this line; no staging directory exists there.
- Beyond the plan: the two `read … 2>/dev/null` of the rejected-token retry (`upd_fetch_opt`, `upd_fetch_sums`) lost their redirect; a TERM inside one lost the trap's output in the reviewer's check. No test covers them.
- The `upd_hush` comment now says which redirects the rule covers.
- `t_check_reads_a_failed_git_status_as_not_clean` also asserts exit 100.

Left as it is: other builtins that redirect stderr in the run's own shell (`upd_say`'s `printf`, `kill`, `wait`). A signal would have to land inside the builtin itself; closing all of them needs a descriptor kept for the whole run, which QC round 1 rejected.

Documentation: `changelog.d/758.md` (second bullet). No page changed.

Build: every configured suite's `build` is `true`; `containers.sh --check` shows no drift.

Tests run while building: `tests/run.sh` passed at `3d646d17` (`all cases passed`); the last commit changes a comment only, and `containers.sh --check` and `tools/shellcheck.sh` passed on it. `tests/mac-check.sh` passed at `ed37c80a` and was not run after that.

## Log

- 2026-12-31 — implemented: Tasks 1-2, 90046786..bd9072f6 · cost: codeo 1.15.0 · 33m · sonnet-5-6 522k in + 10.5M cached / 64k out · time: model 31m52s · tools 0m07s · network 0m07s · engineer 0m31s · idle 0m00s · wall 32m37s · on linux-x86_64
- 2026-12-31 — implemented (round 2): Task 3, ae5faf06..d122a976 · cost: codeo 1.15.0 · 29m · sonnet-5-6 453k in + 5.3M cached / 40k out · time: model 28m35s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 28m49s · on wsl2-x86_64
- 2027-01-01 — implemented (round 3): Task 4, ed37c80a..51156bee · cost: codeo 1.15.0 · 43m · sonnet-5-6 435k in + 8M cached / 59k out · time: model 42m56s · tools 0m14s · network 0m07s · engineer 0m00s · idle 0m00s · wall 43m17s · on wsl2-x86_64
