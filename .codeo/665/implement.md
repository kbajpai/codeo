# Issue #665 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/665 |
| Branch | `fix/665-close-codeo-docs-docs-branch` |
| Updated | 2026-12-27 |

## Where this stands

Round 3 (F8, F9, F12 from qc.md round 2) is done, committed and reviewed. Next: `/codeo:qc`.

## Questions

None.

## Notes

- Later work, not in this plan: find out why `authz.test.sh`, `manpage.test.sh` and
  `worktree-pool.test.sh` fail in an issue container on the base branch, and fix them. File it with
  `/codeo:issue` in the home checkout (the role check refuses it here).
- Later work, not in this plan: `codeo-command-go-done-serve`
  (`t_go_quiet_prompt_shows_the_duplicate_list_first`) failed once under `mac-check` and passed on
  every rerun; it looks flaky.
- Minor review findings left as they are:
  - `docs-branch.sh open`: two runs in the same second could let the loser's cleanup try to delete
    the winner's branch; git refuses once that branch is checked out, so no commit is lost.
  - No test for a failing `post-checkout` hook with a pre-existing empty `<dir>`, nor for the
    "could not remove" message.
  - `skills/docs/SKILL.md`: a few over-long lines; "In this case" in the wiki skip paragraph would
    read clearer as "In either case".
- Round 2 minor review findings left as they are:
  - `docs-branch.sh publish`: the no-pull-request marker is written after `pr create` returns, so a
    run killed during that call leaves none (the plan's placement).
  - `skills/docs/SKILL.md` R6: "discard" after a retry offer can read as colliding with "never
    straight after exit 21 or 22"; nothing is said about `remove` exiting 1 with the worktree gone.
  - `skills/docs/SKILL.md`: the "abandoned" wiki line's "print instead" could be read as applying
    with publishing off; "the wiki not published line" is singular though there are two such lines.
  - `docs/skills.md:331` still says `/codeo:docs wiki` is run after the merge, with no exception
    for an abandoned branch; `:327` says the line is printed without "if origin still has it".

- Round 3 minor review findings left as they are:
  - `docs-branch.sh open`: content a hook moves onto `<dir>` is deleted with it.
  - `docs-branch.sh open`: a rival run's worktree read before git has set its `HEAD` would not be
    recognised as another run's (untested).
  - `docs-branch.sh open`: a `worktree add` that git refuses outright reports "removed it and
    `<branch>`" although no worktree was made.
  - `docs-branch.sh open`: a hook that renames the branch leaves the renamed branch; one that
    detaches `HEAD` and then moves the worktree leaves its registration (untested).

## Outcome

**Built** (plan `docs/plans/2026-12-26-close-docs-leftovers-665.md`):

- Task 1 (`6d751eb5`): `docs-branch.sh open` cleans up after a failed `git worktree add` and names
  a cause; `diff` and `publish` name a pushed branch left with nothing to carry.
- Task 2 (`a73ccc59`, `10abbafd`): the `/codeo:docs` skill text and its test.
- Task 3 (`6fdd0cae`, `7da6cb24`): the pages and the changelog fragment.

**Documentation pages changed:** `docs/wiki.md`, `docs/skills.md`, `docs/handoff.md`,
`docs/home-checkout.md`, `docs/clock.md`, `changelog.d/665.md`.

**Build:** the `build` command of all four suites (`containers`, `shellcheck`, `tests`, `mac`)
exits 0; each is `true`. No shared environment, so no deployment.

**Test results seen while implementing** (grading is `/codeo:qc`'s): `tools/shellcheck.sh` passes.
`tests/run.sh` fails `authz`, `manpage`, `worktree-pool`; `tests/mac-check.sh` fails
`worktree-pool`. A clean clone of `64eda367` fails the same three the same way. The plan's
"exit 0" gate is therefore not met.

**Deviations from the plan:**

- The skill's "A failure" closing case also covers the `left on origin` branch: without it, the
  exit-22-then-revert run would have been told to merge the reverted change.
- The wiki skip paragraph also says no directory is made and step 0's "go to step 9" does not apply.
- One existing assertion in `tests/docs-skill.test.sh` changed to match the new exit-2 sentence,
  and a one-line fix there (`7da6cb24`) keeps `pipefail-safe` passing.
- `tests/clock-skills.test.sh` needed no change.
- The sub-skill's final whole-branch review was not run: the code review is `/codeo:qc`'s.

### Round 2

2026-12-26
(after plan.md round 2)

**Built** (plan `docs/plans/2026-12-26-close-docs-leftovers-665-round-2.md`, answering qc.md round 1):

- Task 1 (`b0f55d49`, `19d28215`): a failed `open` no longer prunes other worktrees and also removes
  a locked one (F1, F6); blank lines no longer hide the cause (F4); a branch pushed without a pull
  request is marked and named by `remove` and by the no-change exits (F2, F5); tests (F7).
- Task 2 (`b33b514b`): the skill relays that line and, after an abandoned branch, prints a wiki line
  that names `/codeo:docs wiki` (F2, F3).
- Task 3 (`e47d4db0`): the pages and the changelog fragment.

`sync-main.sh`: the branch already contained `origin/main`.

**Documentation pages changed:** `docs/wiki.md`, `docs/skills.md`, `docs/handoff.md`,
`changelog.d/665.md`.

**Build:** the `build` command of all four suites exits 0; each is `true`. No shared environment.

**Test results seen while implementing** (grading is `/codeo:qc`'s): `tools/shellcheck.sh` passes.
`tests/run.sh` fails `authz`, `manpage`, `worktree-pool`; `tests/mac-check.sh` fails
`worktree-pool`. The round 2 plan allows these names.

**Deviations from the plan:**

- `remove` also names the pushed branch when it then fails to delete the local one, with two more
  test cases than the plan listed.
- The sub-skill's final whole-branch review was not run: the code review is `/codeo:qc`'s.

### Round 3

2026-12-27
(send-back from qc.md round 2)

**Built:**

- `a7edefba`: a failing `post-checkout` hook that breaks its own worktree no longer leaves the
  branch or registration (F8); `remove` still names the pushed branch when the removal fails (F9);
  the failure message names only what is left and a colour-coded cause is readable (F12).
- `b12a8ad6`, from the task review: a failed `open` never removes another run's worktree or branch
  (the branch is claimed before `git worktree add`), and a registration is also found by its path.

F10, F11, F13 and F14 are non-blocking findings against the plan and are not addressed here.

`sync-main.sh`: the branch contained `origin/main` when the round started.

**Documentation pages changed:** none.

**Build:** the `build` command of all four suites exits 0; each is `true`. No shared environment.

**Test results seen while implementing** (grading is `/codeo:qc`'s): `tests/run.sh docs-branch` and
`tools/shellcheck.sh` pass. The full suite and `mac-check` were not run this round. Not run on bash
3.2 or BSD tools.

**Deviations:**

- A worktree registered at `<dir>` before the add is also left alone, so a prunable worktree of the
  user's is not cleared.
- This was a single fix task from the qc findings, with no new plan round.

## Log

- 2026-12-26 — implemented: tasks 1-3, build passed · cost: codeo 1.12.0 · 94m · sonnet-5-6 706k in + 10.8M cached / 61k out · time: model 33m57s · tools 0m05s · network 0m01s · engineer 59m32s · idle 0m00s · wall 93m35s · on linux-x86_64
- 2026-12-26 — implemented round 2: tasks 1-3, build passed · cost: codeo 1.12.0 · 32m · sonnet-5-6 627k in + 8.9M cached / 52k out · time: model 31m44s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 31m50s · on linux-x86_64
- 2026-12-27 — implemented round 3: F8, F9, F12 and one review fix, build passed · cost: codeo 1.12.0 · 31m · sonnet-5-6 713k in + 8.8M cached / 68k out · time:  · time: model 6m51s · tools 0m09s · network 0m01s · engineer 23m35s · idle 0m00s · wall 30m36s · on linux-x86_64
