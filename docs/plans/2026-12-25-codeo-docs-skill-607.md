# `/codeo:docs` Implementation Plan (#607)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Take the wiki refresh out of `/codeo:close`, and replace `/codeo:wiki` with `/codeo:docs`, which refreshes docs, man pages and the GitHub Wiki.

**Architecture:** `/codeo:docs` runs in the home checkout. Docs and man edits are made in a marked scratch worktree on a `docs/refresh-<stamp>` branch; `hooks/home-guard.sh` lets the file tools write there, and a new `scripts/docs-branch.sh` does every git write and opens the pull request. The wiki surface keeps `scripts/wiki.sh` and its steps, and is skipped when the same run opened a pull request.

**Tech Stack:** Bash, Markdown skills, the `tests/run.sh` harness.

**Spec:** issue #607 (https://github.com/kbajpai/codeo/issues/607) and the answers Q1-Q6 in `.codeo/607/plan.md`. The guard exemption is documented in `docs/home-checkout.md` (Task 6).

## Global Constraints

- Syntax: `/codeo:docs [docs] [man] [wiki] [--fresh]`; no surface named means all three, in that order. An unknown word prints one line and stops. `--fresh` affects `wiki` only.
- Runs only where `role.sh --check docs` allows (home kind). The home checkout's own tree and branch are never edited.
- Never commits or pushes to the base branch; never merges; never applies a queue label.
- Config keys `wiki.publish` and `review.*.points.wiki*`, the `review.sh` point `wiki` and the name `scripts/wiki.sh` do not change. Config schema is unchanged.
- Hard rename: no `codeo:wiki` alias, no fallback to `wiki.md`.
- The wiki rules wiki-01..wiki-05 carry over, unweakened, as docs-01..docs-05.
- No invariants document and no shared environment are configured. No `wiki` module.
- Each commit leaves `bash tests/run.sh` passing. New scripts run on bash 3.2 with BSD tools (no `sed -i`, `date -d`, `sha256sum` without a `shasum` fallback).
- #606 is in flight and also changes `templates/containers.manifest`; whichever merges second re-runs `bash scripts/containers.sh --stamp`.

## Review Focus

- A worktree on a `docs/refresh-*` branch with no marker, or a marked worktree switched to another branch: edits stay refused (Task 1).
- The worktree changes after the diff was shown: `publish` refuses (Task 2).
- The push or the pull request creation fails: the worktree and its commit are kept and the output says where (Task 2).
- A file named like `app.log.1` that is not roff, and a project with no man pages: not listed, surface skipped (Task 2).
- An adopter's left-over `.codeo/overlays/wiki.md`: `wiki.sh stage` and `doctor` refuse and name the rename; the default four pages are never published in its place (Tasks 3 and 4).

---

### Task 1: home-guard allows file edits in a docs worktree

**Files:** Modify `hooks/home-guard.sh`; Test `tests/home-guard.test.sh`

**Interfaces:**
- Produces: `docs_worktree_p <root>`, true only when all hold: `<root>` is a linked worktree (absolute git dir differs from the common dir); `<git dir>/codeo-docs` exists; the current branch matches `docs/refresh-*`.

- [ ] **Step 1: Write the failing cases** `docs_worktree_allows_file_tools` and `docs_worktree_exemption_is_narrow`, using `clone` plus `git worktree add`, on a host, for `Edit`, `Write`, `NotebookEdit`:
  - marked worktree on `docs/refresh-20260101-000000` in a folder without the codename: `allow` (the same worktree without the marker: `deny`, role `stray`);
  - marker present, branch `other`: `deny`;
  - marker file placed in the main clone's `.git/`: `deny`;
  - `<worktree>/.git` as the edited path: `deny`;
  - a Bash `git -C <worktree> commit -am x` and `git -C <worktree> push`: `deny` (the exemption covers file tools only).
  - One agy payload (`toolCall`, `write_to_file`) in the marked worktree: allowed.
- [ ] **Step 2: Run** `bash tests/run.sh home-guard` — Expected: FAIL in the two new cases.
- [ ] **Step 3: Implement** `docs_worktree_p` and call it in `main`'s file-tool path only, after `root` is resolved and before `guarded_role`. `bash_guard` is not changed.
- [ ] **Step 4: Run** `bash tests/run.sh home-guard` — Expected: PASS.
- [ ] **Step 5: Commit** `feat(guard): allow file edits in a marked docs worktree (#607)`

**Done when:** `bash tests/run.sh` and `bash tools/shellcheck.sh` exit 0.

### Task 2: `scripts/docs-branch.sh`

**Files:** Create `scripts/docs-branch.sh`, `tests/docs-branch.test.sh`

**Interfaces:**
- Consumes: the marker and branch pattern of Task 1; `lib/env.sh`; `scripts/github.sh pr create <title> <body-file> <branch> <base>`.
- Produces:
  - `open <dir>` — `<dir>` absent or empty; fetches `origin/<base>`, `git worktree add -b docs/refresh-<YYYYmmdd-HHMMSS>`, writes the marker; prints `branch=<b>` and `dir=<d>`.
  - `manpages <dir>` — tracked `*.[1-8]` files with a line starting `.TH ` or `.Dd ` in the first 20 lines, one path per line; none prints nothing, exit 0.
  - `diff <dir> <out-file>` — stages all, writes the full diff to `<out-file>`, prints the stat and last `tree: <id>`; exit 3 `docs: no change`.
  - `publish <dir> --confirmed --tree <id> --title <t> --body-file <f>` — commits, pushes `HEAD:refs/heads/<branch>`, creates the pull request, prints its output. Exit 2: no `--confirmed`, tree mismatch, no marker or wrong branch. Exit 21: push failed. Exit 22: pushed, pull request failed (prints the compare URL).
  - `remove <dir>` — marked worktrees only; removes the worktree; deletes the local branch only when it has no commit missing from `origin`, else prints that it was kept.
  - Every failure is one `codeo:` line.

- [ ] **Step 1: Write failing tests** (scratch repo with a bare origin, stub `gh`, isolated git config as in `tests/fixtures/wiki-lib.sh`): `open_marks_a_worktree_on_origin_base` (home checkout's HEAD and status unchanged); `manpages_lists_only_roff` (`man/a.1` with `.TH` listed, `app.log.1` not; none → empty, exit 0); `diff_reports_no_change` (exit 3); `publish_needs_confirmed_and_matching_tree` (exit 2 twice, origin unchanged); `publish_pushes_only_the_docs_branch` (origin base sha unchanged); `publish_keeps_the_commit_on_push_failure` (exit 21); `publish_reports_pr_failure` (exit 22, compare URL); `remove_refuses_an_unmarked_dir` and `remove_keeps_an_unpushed_branch`.
- [ ] **Step 2: Run** `bash tests/run.sh docs-branch` — Expected: FAIL, script missing.
- [ ] **Step 3: Implement** the verbs above, with the header comment form of `scripts/wiki.sh`.
- [ ] **Step 4: Run** `bash tests/run.sh docs-branch` — Expected: PASS.
- [ ] **Step 5: Commit** `feat(docs): docs-branch.sh for the docs skill's worktree and pull request (#607)`

**Done when:** `bash tests/run.sh`, `bash tools/shellcheck.sh` and `bash tests/mac-check.sh` exit 0.

### Task 3: Replace `/codeo:wiki` with `/codeo:docs`

One commit: the generic skill, registry, inventory and role tests tie these together.

**Files:**
- Create: `skills/docs/SKILL.md`, `.codeo/overlays/docs.md`, `tests/docs-skill.test.sh`
- Delete: `skills/wiki/SKILL.md`, `.codeo/overlays/wiki.md`, `tests/wiki-skill.test.sh`
- Modify: `lib/extension-points.tsv`, `scripts/wiki.sh`, `.devcontainer/scripts/role.sh`, `templates/containers.manifest`, `docs/extension-points.md`, `docs/skills.md`, `docs/skills-inventory.md`, `README.md` (skill table), `tests/{role,role-guard,home-sync-overlays,inventory,agy-cue,skills,wiki}.test.sh`, `tests/fixtures/wiki-lib.sh`, `tests/fixtures/skills-inventory.rules.sha256`

**Interfaces:**
- Consumes: Task 2's verbs and exit codes.
- Produces: points `docs/role-guard`, `docs/pages`, `docs/man` (default: "Edit the listed pages as they are; there is nothing to rebuild."); `role.sh --check docs`; the rules docs-01..docs-07.

**Skill shape** (front matter: `name: docs`, `model: sonnet`, `argument-hint: "[docs] [man] [wiki] [--fresh]"`; the description keeps the triggers "refresh the wiki", "update the wiki", "publish the wiki" and adds "refresh the docs", "update the man page"):

- Precedence sentence; the engine cue, unchanged in meaning (agy only on the yes at wiki step 3); the host-runtime paragraph; role guard (rule docs-05); argument parsing.
- **Repo steps, numbered R1-R6** (only when `docs` or `man` is in scope):
  - R1 `docs-branch.sh open <wt>`, `<wt>` under `$TMPDIR` from `mktemp -d`.
  - R2 `docs`: audit `README.md` and the docs directory against the code in `<wt>`; never `docs/plans/`, `CHANGELOG.md` or `.codeo/`. List each drift with file and evidence, then edit with the file tools.
  - R3 `man`: `docs-branch.sh manpages <wt>`; none → `codeo: no man pages; skipped`. Else audit each against the CLI's help and source; follow `docs/man` for generated copies and rebuild commands, run inside `<wt>`.
  - R4 `docs-branch.sh diff`; exit 3 → say no drift, go to R6. Read and show the whole diff.
  - R5 Ask: open a pull request, revise, or discard. Only on yes: `publish … --confirmed --tree <id>`. Never a raw git write. Exit 21/22: print the line, keep `<wt>`, name it.
  - R6 `docs-branch.sh remove <wt>` (not after exit 21 or 22).
- **Wiki steps 0-9**, the text of the deleted skill with `/codeo:wiki` → `/codeo:docs wiki`, the `/codeo:close` passages removed, and one paragraph before step 0: when R5 pushed a branch in this run (published, or exit 22), run none of steps 0-9 and print `codeo: wiki not published — the docs pull request is not merged yet; run /codeo:docs wiki after it merges`.
- When `wiki` is in scope by default and `wiki.publish` is false, step 0's one line is the whole wiki result and the other surfaces still run.
- Closing block: after a pull request, step 1 is merging it (through the project's gate) and then `/codeo:docs wiki`.
- New rules: **docs-06** "The repository changes only through a docs branch: the home checkout is never edited, nothing is committed or pushed to the base branch, and the branch is pushed only after the engineer's yes to the shown diff." **docs-07** "When this run pushed a docs branch, the wiki is not generated or published."

- [ ] **Step 1: Write `tests/docs-skill.test.sh`** from `tests/wiki-skill.test.sh`: keep its wiki-step assertions with the names changed, drop the close-driven ones; add assertions for the argument-hint, R1-R6 in order with their `docs-branch.sh` verbs, the skip line verbatim, rules docs-01..07, the three points, and codeo's overlay (`--check docs`, the 7 page lines, a `## man` section).
- [ ] **Step 2: Update the other tests**: skill lists (`wiki` → `docs`) in `role`, `role-guard`, `home-sync-overlays`, `inventory`; `agy-cue`'s wiki block to `skills/docs`; `skills.test.sh`'s hash-command exception comment; `wiki.test.sh` overlay file `docs.md` and the three "run /codeo:wiki again" strings → `run /codeo:docs wiki again`; `wiki-lib.sh`'s registry row `docs	pages`. Add `stage_refuses_a_leftover_wiki_overlay` to `wiki.test.sh`: with `.codeo/overlays/wiki.md` present, exit 1 and `codeo: .codeo/overlays/wiki.md is no longer read — rename it to docs.md (and its role check to --check docs)`.
- [ ] **Step 3: Run** `bash tests/run.sh docs-skill role wiki inventory skills` — Expected: FAIL.
- [ ] **Step 4: Write the skill and overlay.** `.codeo/overlays/docs.md`: `role-guard` and `pages` from `wiki.md` (`--check docs`; the `Codeo-command` and other page lines unchanged), and `## man`: codeo's page is edited at `templates/containers/.devcontainer/codeo.1`, bumping its `codeo-template` number; then `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`; `.devcontainer/codeo.1` is a copy, never edited by hand.
- [ ] **Step 5: Change the code and registries.** `wiki.sh`: the refusal above in `page_list`, `overlay.sh docs pages`, the three messages. `role.sh`: `wiki` → `docs` in the header, the accepted list and the home kind; `codeo-template: 3` → `4`; then `bash scripts/containers.sh --stamp`. Registry rows, `docs/extension-points.md`, `docs/skills.md` `## docs` section, inventory `## docs` section, README rows. Then `bash tests/inventory.test.sh --update`.
- [ ] **Step 6: Run** `bash tests/run.sh` — Expected: `all cases passed`.
- [ ] **Step 7: Commit** `feat(docs)!: replace /codeo:wiki with /codeo:docs (#607)`

**Done when:** `bash tests/run.sh`, `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh` exit 0.

### Task 4: doctor names the rename

**Files:** Modify `scripts/doctor.sh` (overlays check; the `wiki` row's "then /codeo:wiki"), `lib/env.sh` (the comment near line 98); Test `tests/doctor.test.sh`

- [ ] **Step 1: Write the failing test:** with `.codeo/overlays/wiki.md`, the row is `fail overlays: … wiki.md: /codeo:wiki is now /codeo:docs — rename it to docs.md (and its role check to --check docs)`; change the line 147 expectation to `then /codeo:docs wiki`.
- [ ] **Step 2: Run** `bash tests/run.sh doctor` — Expected: FAIL.
- [ ] **Step 3: Implement:** a `skill == wiki` branch before the generic "no extension points" message.
- [ ] **Step 4: Run** `bash tests/run.sh doctor` — Expected: PASS.
- [ ] **Step 5: Commit** `feat(doctor): point a leftover wiki overlay at docs.md (#607)`

**Done when:** `bash tests/run.sh` exits 0.

### Task 5: Remove the wiki refresh from `/codeo:close`

**Files:** Modify `skills/close/SKILL.md`, `docs/skills.md` (its `## close` section), `docs/skills-inventory.md`, `tests/close-skill.test.sh`, `tests/agy-cue.test.sh`, `tests/fixtures/skills-inventory.rules.sha256`

- [ ] **Step 1: Change the tests:** delete the step 13a block (`close-skill.test.sh`, from "# Step 13a" through the non-goals assertion); add `grep -qi wiki "$skill"` → fail `close still mentions the wiki`. In both tests the cue line becomes: `**Engine cue.** This skill has no review point, and agy never runs here. If the engineer's words ask for agy, print \`codeo: /codeo:close has no review point; say "claude" or leave the cue out\` and stop, before anything else is done.`
- [ ] **Step 2: Run** `bash tests/run.sh close-skill agy-cue` — Expected: FAIL.
- [ ] **Step 3: Edit the skill:** remove step 13a, rule close-19, the host-runtime paragraph's last sentence about 13a, the Hand-off "Runs `wiki.sh`" bullet and the non-goal about wiki pages; new cue line. Renumber close-20 → close-19 and close-21 → close-20 in the skill, the inventory and any test that names them (`grep -rn 'close-2[01]'`), then `bash tests/inventory.test.sh --update`.
- [ ] **Step 4: Run** `bash tests/run.sh` — Expected: `all cases passed`.
- [ ] **Step 5: Commit** `feat(close): drop the wiki refresh offer (#607)`

**Done when:** `bash tests/run.sh` exits 0 and `grep -ci wiki skills/close/SKILL.md` prints `0`.

### Task 6: The remaining pages

**Files and what each must say afterwards:**

| Page | Change |
|---|---|
| `docs/wiki.md` | The wiki is one surface of `/codeo:docs`; how to run it alone; the skip after a docs pull request; nothing offered at close |
| `docs/home-checkout.md` | Home skills list `docs`; under "The edit guard", the docs-worktree exemption (three conditions, file tools only) with a Mermaid flow `open → edit → diff → yes → push → PR → merge → /codeo:docs wiki`; `docs-branch.sh` named |
| `docs/handoff.md` | close no longer runs `wiki.sh`; `/codeo:docs` in place of `/codeo:wiki` |
| `docs/troubleshooting.md` | renamed commands; new entry for the leftover `wiki.md` refusal |
| `docs/configuration.md`, `docs/review-engine.md`, `docs/setting-up.md`, `docs/container-templates.md`, `.devcontainer/README.md`, `CONTRIBUTING.md` | renamed command and test file; close-time offer removed where mentioned |

- [ ] **Step 1: Run** `grep -rnE 'codeo:wiki|skills/wiki|wiki-skill|overlays/wiki|--check wiki|wiki/(pages|role-guard)|13a' --exclude-dir=.git --exclude-dir=plans --exclude-dir=.codeo --exclude=CHANGELOG.md .` — the list to fix.
- [ ] **Step 2: Edit** the pages per the table.
- [ ] **Step 3: Run** the same grep — Expected: only the two refusal messages naming the old file or command (`scripts/wiki.sh`, `scripts/doctor.sh`), their tests, and the troubleshooting entry.
- [ ] **Step 4: Commit** `docs: /codeo:docs replaces /codeo:wiki (#607)`

**Done when:** `bash tests/run.sh` exits 0 and Step 3's output matches.

### Task 7: Changelog

**Files:** Create `changelog.d/607.md`

- [ ] **Step 1: Write** headers `Config schema:` omitted; `Safe to bump mid-workflow: yes — rename .codeo/overlays/wiki.md to docs.md, change its role check to --check docs, and refresh the container files (/codeo:setup)`. Bullets: close no longer offers a wiki refresh; `/codeo:wiki` is now `/codeo:docs [docs] [man] [wiki]`; docs and man changes arrive as a pull request from the home checkout (#607).
- [ ] **Step 2: Run** `bash tools/changelog.sh cat` — Expected: the entry is printed.
- [ ] **Step 3: Commit** `docs: changelog for #607`
- [ ] **Step 4: Final gate:** `bash scripts/containers.sh --check && bash tools/shellcheck.sh && bash tests/mac-check.sh && bash tests/run.sh` — Expected: exit 0.

**Done when:** Step 4 exits 0.
