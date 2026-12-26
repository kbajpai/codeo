# `/codeo:docs` and `docs-branch.sh` Leftovers Implementation Plan (#665)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Close the five non-blocking findings F12 to F16 that `/codeo:qc` left on `/codeo:docs`: wrong `/codeo:docs wiki` advice, a worktree and branch orphaned by a failing `post-checkout` hook, a pushed branch orphaned silently after exit 22, misstated commit-hook exit codes, and four small wording and test leftovers.

**Architecture:** No new parts and no new verb. `scripts/docs-branch.sh` gets two fixes (`open` cleans up after a failed `git worktree add`; `diff` and `publish` name a pushed branch on the no-change exit), `skills/docs/SKILL.md` gets the matching text, and four pages are corrected. Nothing on origin is ever deleted by codeo: the orphan is reported with the command that removes it (Q1).

**Tech Stack:** Bash, Markdown skills, the `tests/run.sh` harness.

**Spec:** issue #665 (acceptance criteria in `.codeo/665/init.md`), `.codeo/done/607/qc.md` round 2 (findings F12 to F16) and the answer Q1 in `.codeo/665/plan.md`.

## Global Constraints

- The home checkout is never edited; nothing is committed or pushed to the base branch; nothing is force-pushed; `docs-branch.sh` makes no new kind of write to origin (no branch delete).
- `docs-branch.sh` keeps its exit codes: 1 other failure, 2 refusal, 3 no change, 21 push failed, 22 pushed without a pull request. Every failure stays one `codeo:` line on stderr.
- No rule's text changes (docs-01 to docs-07), so `tests/fixtures/skills-inventory.rules.sha256` is not regenerated. The line under `<!-- rule: docs-07 -->` stays byte for byte.
- Bash 3.2 and BSD tools (`tests/mac-check.sh`); zero `shellcheck` warnings (`bash tools/shellcheck.sh`).
- Config schema unchanged; no new config key.
- Each commit leaves `bash tests/run.sh` passing.
- Pages describe the system in the present tense, with no issue numbers. The changelog entry is `changelog.d/665.md`, never `CHANGELOG.md`.
- No invariants document, no shared environment (no `Needs lease:` task), no `wiki` module. No task runs on the engineer's host.
- Out of scope: removing `scripts/github.sh pr files`; wiki fingerprinting; branch naming.

## File Structure

- `scripts/docs-branch.sh`: `open_worktree` cleanup and cause; a new helper `left_on_origin`, called by `show_diff` and `publish` before `docs: no change`; the header comment.
- `tests/docs-branch.test.sh`: six new cases, one tightened case.
- `skills/docs/SKILL.md`: role-guard wording, R1, R4, R5, R6, the wiki skip paragraph, the closing block.
- `tests/docs-skill.test.sh`: new and tightened assertions.
- `docs/wiki.md`, `docs/skills.md`, `docs/handoff.md`, `docs/home-checkout.md`, `docs/clock.md`: what Task 3 lists.
- `changelog.d/665.md`: created.

## Review Focus

- A `post-checkout` hook that fails without printing anything still gives a non-empty cause (Task 1, `open_cleans_up_when_post_checkout_fails`).
- A `docs/refresh-<stamp>` branch that existed before `open` (two runs in one second) is never deleted by the cleanup (Task 1, `open_never_deletes_a_branch_it_did_not_make`).
- At the no-change exit with origin unreachable, `diff` still exits 3, not 1, and the tracking ref decides whether the line is printed (Task 1, `diff_names_a_pushed_branch_when_origin_cannot_be_asked`).
- A worktree that was never pushed prints `docs: no change` alone, with no `left on origin` line (Task 1, the tightened no-change case).
- A default-scope run with `wiki.publish` off that opened a pull request prints only the turn-on line and its closing block does not name `/codeo:docs wiki` (Task 2 assertions on the skip paragraph and the closing block).

---

### Task 1: `docs-branch.sh` (F13, F14, and the F15 pin)

**Files:** Modify `scripts/docs-branch.sh`, `tests/docs-branch.test.sh`

**Interfaces (what changes; the rest is as it stands):**

- `open <dir>`:
  - Before `git worktree add`: when `refs/heads/<branch>` already exists, exit 1 with `codeo: <branch> exists already; run open again`. Nothing is touched. This is what makes the branch safe to delete below.
  - When `git worktree add` fails (its status is `<rc>`): remove what it left. `git worktree remove --force <dir>` when `<dir>` exists, then `git worktree prune`, then `git branch -D <branch>` when `refs/heads/<branch>` exists. Then exit 1 with exactly one of:
    - nothing was left to remove: `codeo: cannot add the docs worktree: <cause>`
    - neither `<dir>` nor `<branch>` is left afterwards: `codeo: cannot add the docs worktree: <cause>; removed it and <branch>`
    - either is still there: `codeo: cannot add the docs worktree: <cause>; could not remove <dir> or <branch>`
  - `<cause>` is `why "$out"`; when that is empty it is `git worktree add exited <rc> with no message (a post-checkout hook may have refused)`.
  - A `<dir>` that existed as an empty directory before `open` may be gone after the cleanup.
- `left_on_origin` (new helper; uses the caller's `dir` and `branch`; prints at most one line on stdout and always returns 0): asks `to_origin ls-remote --exit-code origin "refs/heads/$branch"`. Status 0: on origin. Status 2: not on origin. Any other status (origin cannot be asked): on origin exactly when `refs/remotes/origin/<branch>` exists in `<dir>`. When on origin it prints:
  `docs: left on origin: <branch>, pushed earlier and now with nothing to carry; when no pull request uses it, delete it with: git push origin --delete <branch>`
- `diff <dir> <out-file>` and `publish`: on the no-change exit, call `left_on_origin` immediately before `echo "docs: no change"`. In `diff` the order is: `docs: ignored, not in the diff:` lines, the `left on origin` line, `docs: no change`. Exit stays 3. Nothing on origin changes.
- Header comment: `open`, `diff` and `publish` say the above.

- [ ] **Step 1: Write the failing cases** in `tests/docs-branch.test.sh`, before `case_desc=usage`, with the file's own helpers (`new_repo`, `opened`, `changed`, `publish`, `run`, `remote_refs`, `assert_*`):
  - `open_cleans_up_when_post_checkout_fails`: `new_repo`; `post-checkout` hook `#!/bin/sh` + `exit 1`; `run open "$wt"`. Assert: `rc` 1; `assert_one_line`; `err` has `cannot add the docs worktree: git worktree add exited`; `err` has `; removed it and docs/refresh-`; `$wt` does not exist; `git -C "$repo" branch --list 'docs/*'` is empty; `git -C "$repo" worktree list | wc -l` is 1.
  - `open_names_the_hooks_own_message`: the same with a hook that runs `echo "fatal: house rule" >&2` before `exit 1`. Assert: `rc` 1; `assert_one_line`; `err` has `cannot add the docs worktree: fatal: house rule; removed it and docs/refresh-`.
  - `open_never_deletes_a_branch_it_did_not_make`: `new_repo`; write `$scratch/bin/date` that prints `20260101-000000` and is executable; `git -C "$repo" branch docs/refresh-20260101-000000 main`; `run open "$wt"`; then `rm "$scratch/bin/date"`. Assert: `rc` 1; `assert_one_line`; `err` has `docs/refresh-20260101-000000 exists already`; the branch still resolves to `$base_sha`; `$wt` does not exist.
  - `diff_names_a_pushed_branch_with_nothing_to_carry`: `changed`; `: > "$scratch/gh-fail"`; `publish` (assert `rc` 22); `refs=$(remote_refs)`; restore the file with `git -C "$wt" show "$base_sha:docs/alpha.md" > "$wt/docs/alpha.md"`; `run diff "$wt" "$scratch/diff"`. Assert: `rc` 3; `out` is exactly the two lines `docs: left on origin: $branch, pushed earlier and now with nothing to carry; when no pull request uses it, delete it with: git push origin --delete $branch` and `docs: no change`; `remote_refs` equals `$refs`. Then `run publish "$wt" --confirmed --tree "$(git -C "$wt" rev-parse "$base_sha^{tree}")" --title t --body-file "$scratch/body.md"`: `rc` 3 and the same two lines. Then `run remove "$wt"`: `rc` 0, `$wt` gone, `remote_refs` still equals `$refs`.
  - `diff_names_a_pushed_branch_when_origin_cannot_be_asked`: the same up to the restore, then `git -C "$repo" remote set-url origin "$scratch/nowhere"`; `run diff "$wt" "$scratch/diff"`. Assert: `rc` 3 and `out` has `docs: left on origin: $branch`.
  - `publish_reports_a_refusing_commit_hook` (pins F15; passes before Step 3): `changed`; `pre-commit` hook `#!/bin/sh` + `exit 1`; `refs=$(remote_refs)`; `publish`. Assert: `rc` 1; `assert_one_line`; `err` has `cannot commit in`; `$wt` exists; `remote_refs` equals `$refs`; `$scratch/gh.log` is absent or empty.
  - Tighten the existing case in which `diff` on an opened, unchanged worktree exits 3: assert `out` is exactly `docs: no change`.
- [ ] **Step 2: Run** `bash tests/run.sh docs-branch` — Expected: FAIL in the first five new cases (`publish_reports_a_refusing_commit_hook` and the tightened case pass).
- [ ] **Step 3: Implement** the interface above in `scripts/docs-branch.sh` and bring the header comment in line.
- [ ] **Step 4: Run** `bash tests/run.sh docs-branch` — Expected: `all cases passed`.
- [ ] **Step 5: Run** `bash tools/shellcheck.sh` — Expected: exit 0.
- [ ] **Step 6: Commit** `fix(docs): clean up after a failed worktree add and name a pushed branch left with nothing to carry (#665)`

**Done when:** `bash tests/run.sh`, `bash tools/shellcheck.sh` and `bash tests/mac-check.sh` exit 0.

### Task 2: `/codeo:docs` skill text (F12, F14's relay, F15, F16)

**Files:** Modify `skills/docs/SKILL.md`, `tests/docs-skill.test.sh`

**Consumes:** Task 1's `docs: left on origin:` line and its `open` failure lines.

What the skill says afterwards. Each quoted phrase stays on one line of the file, because the test matches substrings:

- **Role guard (F16).** The sentence that opens the two stops reads `Two refusals are not the overlay's to pass over.` and the first stop then starts `When the check exits 2 with` + the `role: unknown skill 'docs'` text as it stands. `One refusal` is gone.
- **R1.** `remove the empty directory when it is still there` (Task 1's cleanup may have removed it).
- **R4 (F14).** One added sentence: a `docs: left on origin:` line is relayed as printed, with or without ignored lines, and does not change where the step goes.
- **R5 (F14, F15).** `Exit 3`: there was nothing to push; relay a `docs: left on origin:` line and go to R6. The exit-2 sentence reads: `Exit 2 saying to run diff again (the worktree changed since the diff was shown, or a commit hook changed what was committed, which is undone): go back to R4 and ask again.` The next reads: `Any other failure, a commit hook that refused the commit (exit 1) and a branch that moved on origin (exit 2) included: print the line, keep` + the rest as it stands. `a commit hook's refusal included` is gone. The wrapped phrase the test already pins (`go` / `to the wiki surface (after exit 22 its skip rule applies)`) keeps its line break.
- **R6 (F16).** Its last sentence, `Then bash … clean <work>`, is removed: the paragraph above R1 already says `<work>` is cleaned after R6. `wiki.sh" clean <work>` then appears once in the file.
- **Wiki skip paragraph (F12).** The rule line is unchanged. The paragraph after it reads: when R5 pushed a branch in this run (published, or exit 22), `run step 0 and nothing after it`: when step 0 stops the surface (publishing off, or its own failure), its line is the whole wiki result; otherwise `run none of steps 1 to 9`, print the `codeo: wiki not published — …` line verbatim as today, and stop the surface; no directory was made, so nothing is cleaned. With `wiki` out of scope nothing of this section runs and no wiki line is printed.
- **Closing block (F12, F14).**
  - A failure, after exit 22: step 3 is `/codeo:docs wiki` `only when this run printed the wiki not published line`.
  - A pull request was opened: the next goal is the refresh merged, `and then in the wiki when this run printed the wiki not published line`. `Step 1 is merging the pull request` stays; step 2 is `/codeo:docs wiki` only then, and there is no step 2 otherwise.
  - No change or discarded: when a `docs: left on origin:` line was printed, step 1 is checking that no pull request uses that branch and then running the delete command the line gave; otherwise as it stands.

- [ ] **Step 1: Add and tighten the assertions** in `tests/docs-skill.test.sh`, with its own `need`, `rstep` and `check_fail`:
  - `! grep -qF 'One refusal' "$skill"`; `need "$guard_part"` for `Two refusals are not the overlay's to pass over.`
  - R6, tightened: `r6=$(rstep 6 | awk '/^$/{exit} {print}')`; the existing R6 `need` runs on `$r6`, not `$(rstep 6)`; `[[ $r6 != *'clean <work>'* ]]`; `[[ $(grep -cF 'wiki.sh" clean <work>' "$skill") -eq 1 ]]`.
  - R1: `when it is still there`.
  - R4: `docs: left on origin:`.
  - R5: `a commit hook changed what was committed`, `a commit hook that refused the commit (exit 1)`, `docs: left on origin:`; and `! grep -qF "a commit hook's refusal included" "$skill"`.
  - Skip paragraph (`awk` from the line after `<!-- rule: docs-07 -->` to the next blank line): `run step 0 and nothing after it`, `run none of steps 1 to 9`, `its line is the whole wiki result`.
  - Closing block (`$closing`): `only when this run printed the wiki not published line`, `and then in the wiki when this run printed the wiki not published line`, `docs: left on origin:`.
- [ ] **Step 2: Run** `bash tests/run.sh docs-skill` — Expected: FAIL in the new assertions only; every assertion that was there before still passes.
- [ ] **Step 3: Edit** `skills/docs/SKILL.md` as listed.
- [ ] **Step 4: Run** `bash tests/run.sh docs-skill inventory skills agy-cue` — Expected: `all cases passed` (the rules hash is unchanged).
- [ ] **Step 5: Commit** `fix(docs): advise the wiki only when it waits, state the hook exit codes, and tidy R6 and the role guard (#665)`

**Done when:** `bash tests/run.sh` exits 0.

### Task 3: The pages and the changelog (F12, F14, F16)

**Files:** Modify `docs/wiki.md`, `docs/skills.md`, `docs/handoff.md`, `docs/home-checkout.md`, `docs/clock.md`; create `changelog.d/665.md`

What each must say afterwards:

- `docs/wiki.md`, `## When it runs`, the bullet **After a docs pull request**: with the wiki in scope and `wiki.publish` on, a run that pushes a docs branch generates and publishes no wiki page (the reason and the printed line as today). With `wiki.publish` off, the one line of the bullet above is the whole wiki result. A run that named only `docs` or `man` prints nothing about the wiki. The bullet above it is unchanged; the two no longer disagree.
- `docs/skills.md`, `## docs`:
  - the sentence starting "When the same run pushed a docs branch" gains the condition: with the wiki in scope and publishing on;
  - one new sentence in the repo-surfaces paragraph: when a branch was pushed without a pull request and the edits are then reverted, the run prints a `docs: left on origin:` line with the command that deletes the branch, and deletes nothing on origin itself;
  - the closing-block bullet ("Hands off to nobody"): `/codeo:docs wiki` follows the merge only when the run said the wiki was waiting.
- `docs/handoff.md`, the `docs` row of the closing-block table: "the docs pull request merged, then `/codeo:docs wiki` when the run said the wiki waits".
- `docs/home-checkout.md`, the flow diagram under the edit guard: the last edge is labelled, `M -- "wiki waiting" --> W["/codeo:docs wiki"]`.
- `docs/clock.md`, the agy-run bullet: "the map runs under init and the spec tests under implement; the wiki pages are written by `/codeo:docs`, which is outside the workflow and takes no snapshot."
- `changelog.d/665.md`, no header lines, three bullets:
  - `` - `/codeo:docs` names `/codeo:docs wiki` as a next step only when the wiki was in scope with `wiki.publish` on (#665). ``
  - `` - `docs-branch.sh open` leaves no worktree or branch behind when `git worktree add` fails, a `post-checkout` hook included, and always names a cause (#665). ``
  - `` - A `docs/refresh-*` branch pushed without a pull request is named, with the command that deletes it, when the run ends with no change (#665). ``

- [ ] **Step 1: Run** `grep -n 'under implement, the wiki pages' docs/clock.md` — Expected: one line (the comma splice, before the edit).
- [ ] **Step 2: Edit** the five pages and create the fragment.
- [ ] **Step 3: Run** `grep -n 'under implement, the wiki pages' docs/clock.md` — Expected: no output. Run `bash tools/changelog.sh cat` — Expected: the three bullets.
- [ ] **Step 4: Run** `bash tests/run.sh` — Expected: `all cases passed` (`tests/clock-skills.test.sh` reads `docs/clock.md`; when it pins the old sentence, change its needle to the new one in this commit).
- [ ] **Step 5: Commit** `docs: say when the wiki waits for a docs pull request and what is left on origin (#665)`
- [ ] **Step 6: Final gate:** `bash tools/shellcheck.sh && bash tests/mac-check.sh && bash tests/run.sh` — Expected: exit 0.

**Done when:** Step 6 exits 0.
