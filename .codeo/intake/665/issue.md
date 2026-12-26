# Issue #665 — issue

| | |
|---|---|
| Issue | [#665](https://github.com/kbajpai/codeo/issues/665) |
| Branch | none (intake) |
| Updated | 2026-12-26 |

## Where this stands

Filed as #665 (https://github.com/kbajpai/codeo/issues/665) in Backlog.

## Questions

None (grouped from triage Q1–Q5 on engineer's "Go with your picks").

## Notes

- **Title:** Close the /codeo:docs and docs-branch.sh leftovers from #607 (F12–F16)
- **Issue Type:** none (user-owned repository)
- **Labels:** `bug`, `priority: medium`
- **Priority reason:** `medium` — worth doing; each defect has a workaround or limited scope, and none breaks the base branch or blocks active work.

## Draft Body


### Description

Close the five non-blocking leftovers from `#607`'s Round 2 QC review (`F12`–`F16`) across `skills/docs/SKILL.md`, `scripts/docs-branch.sh`, `docs/wiki.md`, `docs/clock.md`, and `tests/docs-skill.test.sh`:

1. **Wrong `/codeo:docs wiki` advice when wiki publishing is off or only `docs`/`man` was requested (`F12`):** After opening a docs pull request, `skills/docs/SKILL.md:143-146` skips wiki steps 0–9 without checking `wiki.publish`, so a project that publishes no wiki — or a run that explicitly named only `docs` or `man` — is still told `wiki not published — … run /codeo:docs wiki after it merges`, and the closing block (`skills/docs/SKILL.md:274-279`) names that command too. `docs/wiki.md:57-58` also states conflicting behaviors.
2. **Orphan worktree/branch and empty error on `post-checkout` hook failure (`F13`):** In `scripts/docs-branch.sh` (`open`, line 111–112), when `git worktree add` fails in a `post-checkout` hook (`exit 1`), git still leaves behind the created worktree directory and `docs/refresh-*` branch without the `docs-branch` marker (so `docs-branch.sh remove` refuses to clean them up), and the error line ends `cannot add the docs worktree: ` with no cause.
3. **Orphan remote branch when edits are reverted after exit 22 (`F14`):** When a PR creation fails with exit 22 (after the branch was pushed to `origin`) and the engineer reverts edits so a subsequent `diff`/`publish` hits `docs: no change` (exit 3), the worktree and local branch are removed silently while the pushed `docs/refresh-*` branch remains orphaned on `origin` with no pull request.
4. **Misstated commit-hook exit codes in `skills/docs/SKILL.md` (`F15`):** `skills/docs/SKILL.md:116-119` says "a commit hook's refusal included" under exit 2, whereas a `pre-commit` hook that refuses exits 1 (falling under "Any other failure") and exit 2 is a hook that changed the commit.
5. **Small wording and test-assertion leftovers (`F16`):** `clean <work>` is stated twice on the R6 path; "One refusal" introduces two stops; the R6 `remove` assertion in `tests/docs-skill.test.sh` is also satisfied by the next paragraph; and `docs/clock.md:280` has a comma splice.

### Motivation / Context

All five items were reproduced during `#607`'s Round 2 QC review (`origin/main:.codeo/done/607/qc.md`) and live in the same `/codeo:docs` skill, helper, docs, and test files. Leaving them open causes misleading next-step advice on non-wiki repos, orphaned local/remote `docs/refresh-*` branches on hook or exit-22-revert edge cases, and inaccurate hook error handling guidance.

### Key Requirements

1. Check `wiki.publish` and the run's requested target (`docs`, `man`, `wiki`, or default all) before printing the "wiki not published — run `/codeo:docs wiki` after it merges" note or naming `/codeo:docs wiki` in the closing block, and align `docs/wiki.md:57-58` to describe one consistent behavior.
2. When `git worktree add` fails in `scripts/docs-branch.sh open` (including a `post-checkout` hook failure), clean up any partially created worktree directory and `docs/refresh-*` branch before failing, and always report a non-empty cause.
3. Handle the post-exit-22 revert path so a pushed `docs/refresh-*` branch with no pull request is not silently orphaned on `origin` when the local worktree is cleaned up on `docs: no change`.
4. Correct `skills/docs/SKILL.md:116-119` to reflect the actual exit codes (`exit 1` for a refusing commit hook vs `exit 2` for a hook that modified the commit tree).
5. Clean up the `F16` wording and test-assertion leftovers (`skills/docs/SKILL.md`, `tests/docs-skill.test.sh`, and `docs/clock.md:280`).

### Acceptance Criteria

- [ ] After opening a docs PR, `/codeo:docs` does not advise running `/codeo:docs wiki` when `wiki.publish` is disabled or when the run only requested `docs` or `man`, and `docs/wiki.md` states one consistent behavior.
- [ ] In `scripts/docs-branch.sh open`, a failing `post-checkout` hook leaves neither an orphan worktree nor an orphan `docs/refresh-*` branch behind, and the failure message names a non-empty cause.
- [ ] Reverting edits after an exit-22 PR-creation failure does not silently leave an orphaned `docs/refresh-*` branch on `origin` with no pull request (it either removes/reports it explicitly with the cleanup command).
- [ ] `skills/docs/SKILL.md` accurately distinguishes exit 1 (refusing commit hook / other failure) from exit 2 (hook changed the commit), matching `docs-branch.sh`'s actual exit codes.
- [ ] The four `F16` leftovers (`clean <work>` duplication, "One refusal" wording, tighter R6 `remove` assertion in `tests/docs-skill.test.sh`, and the comma splice in `docs/clock.md:280`) are resolved.
- [ ] `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Removing `scripts/github.sh pr files` (dismissed during triage).
- Redesigning `/codeo:docs` wiki fingerprinting or branch naming conventions.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #665`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell 665` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #665`. It prints the commands to run on the host. Run them there, then `codeo shell 665`.
3. **One command from the host.** Run `codeo go 665`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue 665`, then `codeo shell 665`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue 665 --sandbox`, then `codeo shell 665 --sandbox`. `codeo open 665` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #665` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `.codeo/done/607/qc.md` (Round 2 findings `F12`–`F16`)
- `skills/docs/SKILL.md`, `scripts/docs-branch.sh`, `docs/wiki.md`, `docs/clock.md`, `tests/docs-skill.test.sh`
- Related: `#607`

## Outcome

Filed as #665 (https://github.com/kbajpai/codeo/issues/665) with labels `bug`, `priority: medium`.
