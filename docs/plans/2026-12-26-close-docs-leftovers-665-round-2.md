# `/codeo:docs` and `docs-branch.sh` Leftovers, Round 2 Implementation Plan (#665)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix what `/codeo:qc` round 1 found in the #665 change: a cleanup that can break unrelated worktrees (F1), a pushed branch still orphaned silently when the worktree is discarded after exit 22 (F2), wiki advice that waits for a pull request that does not exist (F3), and an error cause that can be blank or wrong (F4). The three small findings F5, F6 and F7 ride along, because each is a line or a test in the same code.

**Architecture:** No new verb. `scripts/docs-branch.sh` gains one more marker file in the docs worktree's git directory, `codeo-docs-no-pr`: `publish` writes it when the push succeeded and the pull request failed (exit 22), and removes it when a later `publish` opens the pull request. `remove` reads it, so a branch pushed without a pull request is named whenever its worktree goes, whoever runs `remove` and for whatever reason. Round 1's plan, `docs/plans/2026-12-26-close-docs-leftovers-665.md`, is built and stays as it is.

**Tech Stack:** Bash, Markdown skills, the `tests/run.sh` harness.

**Spec:** issue #665 (acceptance criteria in `.codeo/665/init.md`), `.codeo/665/qc.md` round 1 (findings F1 to F7) and the answer Q3 there.

## Global Constraints

- Round 1's constraints still hold: the home checkout is never edited; nothing is committed or pushed to the base branch; nothing is force-pushed; `docs-branch.sh` deletes nothing on origin; its exit codes are unchanged (1, 2, 3, 21, 22) and every failure is one `codeo:` line on stderr.
- A failed `open` touches no worktree but its own: no `git worktree prune`, in any form.
- No rule's text changes (docs-01 to docs-07), so `tests/fixtures/skills-inventory.rules.sha256` is not regenerated. The line under `<!-- rule: docs-07 -->` stays byte for byte: after a pushed branch the wiki is still not generated in the same run.
- Bash 3.2 and BSD tools; zero `shellcheck` warnings. Config schema unchanged.
- Pages describe the system in the present tense, with no issue numbers.
- `authz`, `manpage` and `worktree-pool` fail in an issue container on the base branch too (Q3 in `qc.md`: not this plan's). `serve-multiproject` can fail in a full parallel run and passes alone. A task's proof is therefore its focused run; the full suites are run once at the end and must show no failure outside those four names.
- No invariants document, no shared environment (no `Needs lease:` task), no `wiki` module. No task runs on the engineer's host.

## Decisions

- **F2, where the report lives.** Chosen: a marker the script writes at exit 22 and `remove` reads. Rejected: a rule in the skill only (the engineer is also given `remove` to run by hand later, and that path would stay silent); asking GitHub from `remove` whether a pull request exists (a network call and a new failure mode in a cleanup verb).
- **F3, the wiki after an abandoned branch.** Chosen: the wiki is still not generated in that run (rule docs-07), but the line printed says the branch was abandoned and names `/codeo:docs wiki` as the step after the delete. Rejected: generating the wiki in the same run, which would need the rule's text changed.
- **F1.** Chosen: drop the prune and use `git worktree remove --force --force`, which also removes a locked worktree (F6). Rejected: a prune limited to one entry, which git does not offer.

## File Structure

- `scripts/docs-branch.sh`: `add_failed` (no prune, double force, cause), the `codeo-docs-no-pr` marker in `publish`, `left_on_origin`'s fallback, `remove`, the header comment.
- `tests/docs-branch.test.sh`: eight new cases.
- `skills/docs/SKILL.md`: R6, the kept-worktree paragraph, the wiki skip paragraph, the closing block.
- `tests/docs-skill.test.sh`: new and changed assertions.
- `docs/wiki.md`, `docs/skills.md`, `docs/handoff.md`, `changelog.d/665.md`: what Task 3 lists.

## Review Focus

- A worktree of the same project whose directory is only temporarily missing survives a failed `open` (Task 1, `open_leaves_other_worktrees_alone`).
- A hook whose message starts with an empty line, as a missing `git-lfs` prints, is named by that message, never as "no message" (Task 1, `open_names_a_message_after_a_blank_line`).
- After a successful retry opened the pull request, `remove` prints no `left on origin` line (Task 1, `remove_is_silent_once_a_retry_opened_the_pull_request`).
- After exit 22, a branch the engineer already deleted on origin is not named (Task 1, `remove_is_silent_when_origin_no_longer_has_the_branch`).
- Exit 22, then *revise*, then *discard*: the closing block says to delete the branch, never to merge it (Task 2 assertions on R6 and the closing block).

---

### Task 1: `docs-branch.sh` (F1, F2, F4, F5, F6)

**Files:** Modify `scripts/docs-branch.sh`, `tests/docs-branch.test.sh`

**Interfaces (what changes; the rest is as it stands):**

- `add_failed`:
  - The `git worktree prune` line is removed and nothing replaces it.
  - The removal is `git worktree remove --force --force <dir>`.
  - `<cause>`: blank lines (empty, or only whitespace) are dropped from git's output before `why` reads it; the fallback `git worktree add exited <rc> with no message (a post-checkout hook may have refused)` is used only when nothing is left.
- A second marker, `nopr=codeo-docs-no-pr`, beside `marker=codeo-docs`, in the docs worktree's git directory:
  - `publish` creates it (empty) immediately before `fail 22`. A marker that cannot be written does not change the exit or the line.
  - `publish` removes it (`rm -f`) when `github.sh pr create` succeeds.
- `left_on_origin`: when origin cannot be asked, the branch counts as on origin when the tracking ref exists **or** the `nopr` marker does.
- `remove <dir>`: before removing the worktree it notes whether the `nopr` marker is there. After the worktree is removed, and whether or not the local branch is then kept, when the marker was there and origin has the branch (asked with `git --git-dir=<common> ls-remote --exit-code origin refs/heads/<branch>`; status 2 means no; any other failure counts as yes), it prints on stdout:
  `docs: left on origin: <branch>, pushed without a pull request; when no pull request uses it, delete it with: git push origin --delete <branch>`
  It prints after any `docs: kept` line. Exit stays 0.
- Header comment: `open`, `publish` and `remove` say the above.

- [ ] **Step 1: Write the failing cases** in `tests/docs-branch.test.sh`, before `case_desc=usage`, with the file's own helpers (`new_repo`, `changed`, `publish`, `run`, `remote_refs`, `post_checkout`, `orphaned`, `single_branch`, `assert_*`):
  - `open_leaves_other_worktrees_alone`: `new_repo`; `git -C "$repo" worktree add -q -b other "$scratch/ext$n"`; move that directory aside; `post_checkout 'exit 1'`; `run open "$wt"`; move it back. Assert: `rc` 1; `git -C "$scratch/ext$n" rev-parse --abbrev-ref HEAD` prints `other`.
  - `open_removes_a_worktree_the_hook_locked`: `post_checkout 'git worktree lock "$PWD"' 'exit 1'`. Assert: `rc` 1; `err` has `; removed it and docs/refresh-`; `$wt` does not exist; `git -C "$repo" branch --list 'docs/*'` is empty.
  - `open_names_a_message_after_a_blank_line`: `post_checkout 'printf "\nhouse rule broken\n" >&2' 'exit 2'`. Assert: `rc` 1; `assert_one_line`; `err` has `cannot add the docs worktree: house rule broken; removed it and docs/refresh-`.
  - `open_names_a_cause_for_a_blank_message`: `post_checkout 'printf "   \n" >&2' 'exit 3'`. Assert: `err` has `cannot add the docs worktree: git worktree add exited 3 with no message`.
  - `remove_names_a_branch_pushed_without_a_pull_request`: `changed`; `: > "$scratch/gh-fail"`; `publish` (`rc` 22); `refs=$(remote_refs)`; `echo again >> "$wt/docs/alpha.md"`; `run remove "$wt"`. Assert: `rc` 0; `out` is exactly `docs: left on origin: $branch, pushed without a pull request; when no pull request uses it, delete it with: git push origin --delete $branch`; `$wt` is gone; `git -C "$repo" branch --list "$branch"` is empty; `remote_refs` equals `$refs`.
  - `remove_is_silent_once_a_retry_opened_the_pull_request`: `changed`; `: > "$scratch/gh-fail"`; `publish` (`rc` 22); `rm "$scratch/gh-fail"`; `publish` (`rc` 0); `run remove "$wt"`. Assert: `rc` 0 and `out` is empty.
  - `remove_is_silent_when_origin_no_longer_has_the_branch`: as the first `remove` case up to the failed `publish`, then `git -C "$origin" update-ref -d "refs/heads/$branch"`; `run remove "$wt"`. Assert: `rc` 0 and `out` has no `left on origin`.
  - `diff_names_a_pushed_branch_without_a_tracking_ref`: `single_branch`; `: > "$scratch/gh-fail"`; `publish` (`rc` 22); restore `docs/alpha.md` from `$base_sha` as `orphaned` does; `git -C "$repo" remote set-url origin "$scratch/nowhere"`; `run diff "$wt" "$scratch/diff"`. Assert: `rc` 3 and `out` has `docs: left on origin: $branch`.
- [ ] **Step 2: Run** `bash tests/run.sh docs-branch` — Expected: FAIL in each of the eight new cases except `remove_is_silent_once_a_retry_opened_the_pull_request` and `remove_is_silent_when_origin_no_longer_has_the_branch`, which pass before and after (they pin what must stay silent).
- [ ] **Step 3: Implement** the interface above and bring the header comment in line.
- [ ] **Step 4: Run** `bash tests/run.sh docs-branch` — Expected: `all cases passed`.
- [ ] **Step 5: Run** `grep -n 'worktree prune' scripts/docs-branch.sh` — Expected: no output. Run `bash tools/shellcheck.sh` — Expected: exit 0.
- [ ] **Step 6: Commit** `fix(docs): leave other worktrees alone, name every cause, and name a branch pushed without a pull request on remove (#665)`

**Done when:** `bash tests/run.sh docs-branch` prints `all cases passed` and `bash tools/shellcheck.sh` exits 0.

### Task 2: `/codeo:docs` skill text (F2, F3)

**Files:** Modify `skills/docs/SKILL.md`, `tests/docs-skill.test.sh`

**Consumes:** Task 1's `docs: left on origin: <branch>, pushed without a pull request; …` line from `remove`.

What the skill says afterwards. Each quoted phrase stays on one line of the file, because the test matches substrings:

- **R6.** The condition reads: run it only after a successful publish, a no-change diff or the engineer's *discard*, `also when an earlier publish in this run exited 22`; `never straight after exit 21 or 22`, another failure or an unanswered question. Its relay sentence reads: Relay a `docs: kept` line and a `docs: left on origin:` line.
- **The kept-worktree paragraph.** One added sentence: after exit 22 that command also names the branch left on origin, with the command that deletes it.
- **Wiki skip paragraph.** The rule line and the existing `codeo: wiki not published — the docs pull request is not merged yet; …` line stay verbatim. Added: when a `docs: left on origin:` line was printed in this run, print instead
  `codeo: wiki not published — this run pushed a docs branch and then abandoned it; run /codeo:docs wiki`
  and stop the surface the same way. Step 0 still runs first in both cases.
- **Closing block.**
  - A failure: after the sentence on the `docs: left on origin:` line, added: `step 2 is /codeo:docs wiki when this run printed either wiki not published line`.
  - No change or discarded: the same added step 2, after its own `left on origin` sentence.

- [ ] **Step 1: Add and change the assertions** in `tests/docs-skill.test.sh`:
  - The R6 `need` on `$r6`: replace `'never after exit 21 or 22'` with `'never straight after exit 21 or 22'`, and add `'also when an earlier publish in this run exited 22'` and ``'Relay a `docs: kept` line and a `docs: left on origin:` line'``.
  - `need "$kept_part"`: add `'names the branch left on origin'`.
  - `grep -qF` the new wiki line verbatim, as the existing skip line is checked; `need "$skip_part"`: add `'this run pushed a docs branch and then abandoned it'`.
  - `need "$failure"`: add `'step 2 is /codeo:docs wiki when this run printed either wiki not published line'`. The same phrase must appear twice in `$closing`: `[[ $(grep -cF 'step 2 is /codeo:docs wiki when this run printed either wiki not published line' <<<"$closing") -eq 2 ]]`.
- [ ] **Step 2: Run** `bash tests/run.sh docs-skill` — Expected: FAIL in the new and changed assertions only.
- [ ] **Step 3: Edit** `skills/docs/SKILL.md` as listed.
- [ ] **Step 4: Run** `bash tests/run.sh docs-skill inventory skills agy-cue pipefail-safe` — Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix(docs): name the abandoned branch on discard and keep the wiki step after it (#665)`

**Done when:** Step 4 prints `all cases passed`.

### Task 3: The pages and the changelog

**Files:** Modify `docs/wiki.md`, `docs/skills.md`, `docs/handoff.md`, `changelog.d/665.md`

What each must say afterwards:

- `docs/wiki.md`, `## When it runs`, the bullet **After a docs pull request**: one added sentence. When the pushed branch was abandoned in the same run (a `docs: left on origin:` line), the line printed says so and names `/codeo:docs wiki`, which then needs no merge first.
- `docs/skills.md`, `## docs`:
  - the sentence on a branch pushed without a pull request covers both ends: when the edits are then reverted, or the worktree is removed, the run prints a `docs: left on origin:` line with the command that deletes the branch;
  - the closing-block bullet: after that line the steps are the check and the delete, then `/codeo:docs wiki` when the run said the wiki was not published.
- `docs/handoff.md`, the `docs` row: after "running the delete command it gave", add "then `/codeo:docs wiki` when the run said the wiki was not published".
- `changelog.d/665.md`, the third bullet reads: `` - A `docs/refresh-*` branch pushed without a pull request is named, with the command that deletes it, when the run ends with no change or its worktree is removed (#665). ``

- [ ] **Step 1: Edit** the three pages and the fragment.
- [ ] **Step 2: Run** `bash tools/changelog.sh cat` — Expected: three bullets, the third ending `or its worktree is removed (#665).`
- [ ] **Step 3: Run** `bash tests/run.sh docs-skill docs-branch inventory skills` — Expected: `all cases passed`.
- [ ] **Step 4: Commit** `docs: say what is printed when a docs branch is abandoned (#665)`
- [ ] **Step 5: Final gate.** Run each, one at a time: `bash tools/shellcheck.sh` — Expected: exit 0. `bash tests/mac-check.sh` and `bash tests/run.sh` — Expected: every name on a `failed:` line is one of `authz.test.sh`, `manpage.test.sh`, `worktree-pool.test.sh`, `serve-multiproject.test.sh`; report the lines as printed. Any other name is a failure of this task.

**Done when:** Step 5 shows no failing file outside those four names.
