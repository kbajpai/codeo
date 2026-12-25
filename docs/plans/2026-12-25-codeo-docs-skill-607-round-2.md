# `/codeo:docs` Round 2 Implementation Plan (#607)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix what `/codeo:qc` round 1 found in the `/codeo:docs` change: man pages that are missed, three stale pages, and the non-blocking findings the engineer chose (Q8: all of them).

**Architecture:** No new parts. `scripts/docs-branch.sh` gets four fixes, `skills/docs/SKILL.md` gets the matching text, the unused `wiki.sh touched` verb goes, and three pages are corrected. Round 1's plan, `docs/plans/2026-12-25-codeo-docs-skill-607.md`, is built and stays as it is.

**Tech Stack:** Bash, Markdown skills, the `tests/run.sh` harness.

**Spec:** issue #607, `.codeo/607/qc.md` round 1 (findings F1-F11) and the answers Q8 and Q9 in `.codeo/607/plan.md`.

## Global Constraints

- Round 1's constraints still hold: the home checkout is never edited; nothing is committed or pushed to the base branch; nothing is force-pushed; bash 3.2 and BSD tools; config schema unchanged.
- No rule's text changes (docs-01..docs-07, close-*), so `tests/fixtures/skills-inventory.rules.sha256` is not regenerated.
- `docs-branch.sh` keeps its exit codes: 2 refusal, 3 no change, 21 push failed, 22 pushed without a pull request. Every failure stays one `codeo:` line.
- In an issue container, run the suites as `env -u GIT_CONFIG_GLOBAL bash tests/run.sh` and `env -u GIT_CONFIG_GLOBAL bash tests/mac-check.sh`: `tests/script-progress.test.sh` fails otherwise, on the base branch too (F4, a follow-up issue, not this plan's).
- Each commit leaves `bash tests/run.sh` passing.
- Pages describe the system in the present tense, with no issue numbers.
- No invariants document, no shared environment, no `wiki` module.

## Review Focus

- A man page whose `.TH` is far down (a `pod2man` page) is listed; `app.log.1`, which is not roff, is not (Task 1).
- `remove` run with the shell inside the worktree removes it and deletes a pushed branch (Task 1).
- A run whose only change is a file an ignore rule matches says so, and does not discard it unasked (Tasks 1 and 2).
- A revised publish after exit 22 in a single-branch clone succeeds; with origin unreachable, publish still exits 21 with the commit kept (Task 1).
- An overlay `docs.md` whose role check still says `--check wiki` stops the skill (Task 2).

---

### Task 1: `docs-branch.sh` fixes (F1, F6, F7, F8)

**Files:** Modify `scripts/docs-branch.sh`, `tests/docs-branch.test.sh`

**Interfaces (what changes; the rest is as it stands):**
- `manpages <dir>`: a tracked `*.[1-8]` regular file is listed when any line of it starts with `.TH ` or `.Dd `. No line limit.
- `diff <dir> <out-file>`: prints one line `docs: ignored, not in the diff: <path>` per `!!` entry of `git status --porcelain -z --ignored` in `<dir>`, before the stat, and before `docs: no change` when it exits 3.
- `publish`: before it picks the parent of the new commit, it asks origin for the branch with `git ls-remote --exit-code origin refs/heads/<branch>`. Exit 0: fetch `+refs/heads/<branch>:refs/remotes/origin/<branch>`; a failed fetch is exit 1, `codeo: cannot fetch origin/<branch>: <why>; nothing done`. Exit 2 (not on origin): the parent is the point the branch left the base. Any other exit (origin cannot be asked): go on with the tracking ref as today, so the push fails with exit 21. The early return for a HEAD that already is the confirmed commit stays first.
- `remove <dir>`: works whatever the current directory. After `require_worktree`, the script changes directory to the common git dir, and `remove` and `on_origin` run git against it (`git --git-dir=<common dir>`), not against `CODEO_PROJECT_ROOT`.

- [ ] **Step 1: Write the failing cases.**
  - `manpages_lists_only_roff`: `late.1` (20 lines of `x`, then `.TH LATE 1`) is now listed; add `pod.1` with `.TH` on line 58, listed; `app.log.1` stays unlisted.
  - `diff_names_ignored_files`: with `gen/` in `.gitignore` on the base, a new `gen/x.md` alone gives exit 3 and the lines `docs: ignored, not in the diff: gen/` then `docs: no change`; with a second, tracked edit it gives exit 0 and the same `ignored` line before the stat.
  - `publish_again_after_a_pr_failure_in_a_single_branch_clone`: home checkout cloned with `--single-branch`; publish with the stub `gh` failing exits 22; then a further edit, `diff`, and publish with `gh` working exits 0, and origin's branch has two commits, the second on top of the first.
  - `publish_keeps_the_commit_on_push_failure` keeps passing unchanged (exit 21).
  - `remove_works_from_inside_the_worktree`: after a successful publish, `remove "$wt"` run with the worktree as the current directory exits 0, prints no `docs: kept` line, and the directory and the local branch are gone.
- [ ] **Step 2: Run** `bash tests/run.sh docs-branch` — Expected: FAIL in the new and changed cases.
- [ ] **Step 3: Implement** the four changes, and bring the header comment in line with them (`manpages`, `diff`, `publish`, `remove`).
- [ ] **Step 4: Run** `bash tests/run.sh docs-branch` — Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix(docs): find every man page, name ignored files, and make remove and a second publish work everywhere (#607)`

**Done when:** `bash tests/run.sh`, `bash tools/shellcheck.sh` and `bash tests/mac-check.sh` exit 0.

### Task 2: `/codeo:docs` skill text (F9, F10, and Task 1's output)

**Files:** Modify `skills/docs/SKILL.md`, `tests/docs-skill.test.sh`

**Consumes:** Task 1's `docs: ignored, not in the diff:` line.

What the skill says afterwards (no rule text changes):
- **Role guard.** After the `unknown skill 'docs'` stop: when the check exits 2 with `role: unknown skill '<name>'` for any other name, the overlay checks the wrong skill. Print `codeo: .codeo/overlays/docs.md checks the role of '<name>', not docs — change its role check to --check docs` and stop, nothing else done.
- **R3.** Each of the overlay's commands runs as one call of the form `(cd <wt> && <command>)`, so the session's shell never stays inside `<wt>`.
- **R4.** Every `docs: ignored, not in the diff:` line is shown with the diff. On exit 3 with such lines, show them and ask whether to discard the worktree before R6; with none, go to R6 as now.
- **`<work>`.** `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" clean <work>` runs whenever the repo steps end, whichever way: after R6, after a failed R1, and when `<wt>` is kept and no retry is still on offer.
- **A kept worktree.** Wherever `<wt>` is kept and named, also print the command that removes it later, with the plugin root written out: `bash "<plugin root>/scripts/docs-branch.sh" remove <wt>`, and say that it discards what is not committed.

- [ ] **Step 1: Add the assertions** to `tests/docs-skill.test.sh`: the wrong-skill line verbatim, in the role-guard part and after the `unknown skill 'docs'` stop; `(cd <wt> && ` in R3; `docs: ignored, not in the diff:` in R4; `clean <work>` named for a failed R1 and a kept worktree; `docs-branch.sh" remove <wt>` in the kept-worktree text.
- [ ] **Step 2: Run** `bash tests/run.sh docs-skill` — Expected: FAIL.
- [ ] **Step 3: Edit the skill.**
- [ ] **Step 4: Run** `bash tests/run.sh docs-skill inventory skills` — Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix(docs): stop on a wrong role check, relay ignored files and clean up on every exit (#607)`

**Done when:** `bash tests/run.sh` exits 0.

### Task 3: Remove `wiki.sh touched` (F11)

**Files:** Modify `scripts/wiki.sh`, `tests/wiki.test.sh`, `changelog.d/607.md`

- [ ] **Step 1: Change the tests.** Delete the seven `touched_*` cases and their names in the case list, and take `touched` out of the header comment and the verb list of the usage case; add to the usage case that `wiki.sh touched 7` exits 2 with the usage line. Remove a helper or stub branch only when nothing else uses it.
- [ ] **Step 2: Run** `bash tests/run.sh wiki` — Expected: FAIL (`touched` still answers).
- [ ] **Step 3: Remove** the verb from `scripts/wiki.sh`: its header lines, the usage string, the function and the dispatch case. Then `grep -rn 'touched <\|wiki.sh" touched\|run_wiki touched' --exclude-dir=.git --exclude-dir=.codeo --exclude-dir=plans --exclude=CHANGELOG.md .` — Expected: only the new usage assertion.
- [ ] **Step 4: Add** to `changelog.d/607.md` the bullet `` - `wiki.sh touched` is removed; nothing called it once `/codeo:close` stopped offering a refresh (#607). `` and run `bash tools/changelog.sh cat` — Expected: the entry with four bullets.
- [ ] **Step 5: Run** `bash tests/run.sh` — Expected: `all cases passed`.
- [ ] **Step 6: Commit** `refactor(wiki): remove the touched verb, which has no caller (#607)`

**Done when:** `bash tests/run.sh` and `bash tools/shellcheck.sh` exit 0.

### Task 4: The stale pages (F2, F3)

**Files and what each must say afterwards:**

| Page | Change |
|---|---|
| `docs/first-workflow.md` (the `/codeo:close` "It writes" paragraph) | The last sentence, about asking "Refresh the wiki?" after a merge, is removed. Nothing replaces it |
| `docs/clock.md` (the agy-run bullet under the step tables) | "the map runs under init, the spec tests under implement; the wiki pages are written by `/codeo:docs`, which is outside the workflow and takes no snapshot" |
| `docs/review-engine.md` (the paragraph on the runs file) | the same statement, in that paragraph's wording |
| `docs/skills.md`, `## docs` | One sentence: a man page is a tracked file named `*.1` to `*.8` with a line starting `.TH` or `.Dd`; and one: a new file that an ignore rule matches is named beside the diff and is not part of the pull request |

- [ ] **Step 1: Edit** the four pages.
- [ ] **Step 2: Run** `grep -rnE 'Refresh the wiki\?"; a no|under `?close`? or `?wiki' docs README.md` — Expected: no output.
- [ ] **Step 3: Run** `bash tests/run.sh` — Expected: `all cases passed`.
- [ ] **Step 4: Commit** `docs: the wiki no longer runs at close or under a wiki skill (#607)`
- [ ] **Step 5: Final gate:** `bash scripts/containers.sh --check && bash tools/shellcheck.sh && env -u GIT_CONFIG_GLOBAL bash tests/mac-check.sh && env -u GIT_CONFIG_GLOBAL bash tests/run.sh` — Expected: exit 0.

**Done when:** Step 5 exits 0.
