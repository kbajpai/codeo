# Close the medium-priority QC leftovers (#240) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix, or record as already fixed or accepted, every finding the issue lists from #190, #192, #198, #207, #217, #220 and #233, defects first, in one pull request.

**Architecture:** No new subsystem. Each task is a bounded edit to one script family plus its test file and the pages that describe it, test first. Files that exist twice (`.devcontainer/codeo`, `codeo.1` and the other managed scripts) are edited in the checked-in copy and in `templates/containers/` together; `bash scripts/containers.sh --check` proves parity.

**Tech Stack:** bash 3.2-portable shell (`${var,,}` is already used in `scripts/lock.sh`, so bash 4 features exist on the floor the repo requires, but new code stays portable), tests under `tests/` (one `.test.sh` per script, run by `bash tests/run.sh [pattern]`), Markdown docs.

**Spec:** `.codeo/240/init.md` (acceptance criteria), the answers to Q1-Q8 in `.codeo/240/plan.md` (all "take the recommendation"), and the QC records `.codeo/done/{190,192,198,207,217,220,233}/qc.md`. No reference doc: nothing here is a standing decision.

## Global Constraints

Decisions taken (dossier Q1-Q8, each the recommendation):

- **Guard (Q1-Q3).** A `cd`/`-C` target the hook cannot resolve (`~`, `$VAR`, bare `cd`) stays allowed and is listed on the page; a quoted target holding a space is fixed. Refused newly: `git stage`, `update-index`, `update-ref`, `notes`, `sparse-checkout`, an attached `git -C<dir>`, `--am`, and a rename whose source leaves the staged set. Listed on the page, not refused: `checkout -- <path>` / `checkout .`, `config`, `gc`, `replace`, `sudo`/`env`/`exec`/`nohup` before `git`, a backtick before `git`, the false refusals (quoted `.codeo` pathspec, heredoc body). `git clean` and `git branch -f` stay out of the guard; the page names `clean` as allowed.
- **Run files (Q4).** Stale vs edited is decided by blob ancestry (`git hash-object` against `git rev-list <tip> -- <path>`), never mtime. Stale local copy of a finished origin run: origin wins and the local file is refreshed. Local copy edited and origin finished: stop with one `intake: …` line naming the file; nothing is overwritten. No origin copy, or origin not finished: local wins as today.
- **Logins and abandoned runs (Q5).** Compare lowercased at the two sites in `scripts/intake.sh`; generated names keep their case. No `--abandon` verb; the hand-edit is documented.
- **Wizard (Q6).** `codename` default order: kept config, config `repo.name`, origin. `scripts/containers.sh` drops `perl` for `sed`; if a BSD `sed` check shows a difference, list `perl` as a host requirement instead and say so in the PR. `--force` replaces a symlink at a managed path. `setup.sh --containers` refuses before writing when the base is `TODO-set-me`; the fresh wizard path is unchanged. N2 and M6 are one docs sentence each, no doctor change.
- **Changelog (Q7).** Released `CHANGELOG.md` text is not edited; `CONTRIBUTING.md:39` is corrected and the new fragment says so. F13 appends. `assemble` refuses a newest `Config schema` that is not `^[0-9]+( \(unchanged\))?$` and any non-blank text between `# Changelog` and the first `## ` heading. F21 is accepted and documented. F12 is a wording fix.
- **Tests (Q8).** `tests/live.test.sh` bounds a stalled wait with a poll count through its existing `stat` stub; `tests/devcontainer.test.sh` bound drops to `< 9`. `codeo` usage errors name the command's own help (`Try 'codeo rm --help'`) where one exists. "20 of 20" is the touched test files 20 times under `taskset -c 0-3 env CODEO_TEST_JOBS=8`, plus the full suite once; the recipe goes into `CONTRIBUTING.md` `## Tests`.
- **Byte parity.** Every edit to a managed file is made in both the checked-in file and `templates/containers/`. `bash scripts/containers.sh --check` must print only `containers: ok` lines.
- **Skills.** Edits to `skills/*/SKILL.md` keep every `<!-- rule: … -->` marker in place and put new sentences outside rule bullets, so `docs/skills-inventory.md` and its pinned hashes do not move. If a task must reword a rule bullet it runs `bash tests/inventory.test.sh --update` and commits the fixture.
- **Order.** Tasks 1-4 are the defects (guard bypasses, stale run file, release-checklist, `assemble`); the rest follow. Every task ends with its own proof; Task 11 runs the whole suite.
- **Documentation this change moves:** `docs/home-checkout.md` (Task 1), `docs/dossier.md` and `docs/skills.md` (Tasks 2, 4), `docs/release-checklist.md` and `CONTRIBUTING.md` (Task 3), `docs/container-templates.md` and `README.md` (Task 7), `.devcontainer/README.md` and `README.md` (Tasks 5, 6), `changelog.d/240.md` (Task 10).
- **Invariants:** none configured. **Shared environment:** none, so no task carries `Needs lease:` or `Runs on:`. **Skill leases:** `skill:close`, `skill:init`, `skill:triage` (tasks 2, 4, 5).
- **Proof of done.** The `shell` suite has no `filter`: a task's proof is its test file run directly, ending `all cases passed`, then `bash tests/run.sh` for the whole suite.
- **Commits:** one per task, staged by name.

## Review Focus

- The new refusals in Task 1 must not refuse a command the page promises is allowed (`git status`, `git log`, `git diff`, `git checkout main`).
- Task 2's `run_paths` filter now depends on origin's tip, which is known per attempt; check the retry loop.
- Task 5 edits the host command in two files; `CODEO_VERSION` stays `1.0.13` in both.
- Task 8 changes eleven test files' set-up; a hostile `GIT_CONFIG_GLOBAL` must no longer fail them.

## The findings ledger

`F` ids are the QC records'. "Already" means the named test or line proves it on `main` today; the PR description copies this table.

| Finding | Disposition | Where |
|---|---|---|
| #192 F15, F16 (space), F17, F18 (the Q2 list), F19 | fixed | Task 1 |
| #192 F16 (`~`, `$VAR`), F18 remainder, `clean`, `branch -f` | accepted, listed on the page | Task 1 |
| #198 F8, F9, F10, F11, F12 | fixed | Task 2 |
| #198 F13 login case | fixed; abandon verb accepted (hand-edit documented) | Task 2 |
| #207 F18, F13, F14, F10, F11 date shape, stripped caution, `yes` dedupe, two cautions | fixed | Task 3 |
| #207 CRLF, existing section, header blank lines, version shape | already | `tools/changelog.sh:54,71,109` |
| #207 F12, F16, F17, F19, F20, merge-base wording | fixed | Task 4 |
| #207 close step 9 remedy, *Update branch* test, `intake-lease` resources | already | `skills/close/SKILL.md:408`, `tests/base-moved.test.sh:216`, `tests/intake-lease.test.sh:105` |
| #207 F21 | accepted | Task 4 |
| #207 F15 | out of scope (plan Q11 of #207) | — |
| #217 F13, F14, F15, F16, F17, F18, F20 | fixed | Task 5 |
| #217 F14 "both need `claude`", F19 | already / fixed with F14 | `README.md:310` |
| #217 parked: board-set failure | fixed (test) | Task 5 |
| #217 parked: custom Backlog name; headless timeout | accepted | `t_go_custom_backlog_name_is_still_moved`; `.devcontainer/README.md:213` |
| #233 F12 (6), (7), F13, F14 | fixed | Task 6 |
| #233 F8, F9, F12 (2) | accepted / already | Task 6 |
| #190 N1, M2, K2, K7, L9, K3, L8, K8, N3, N5, M6 | fixed | Task 7 |
| #190 N2 | fixed by docs sentence | Task 7 |
| #190 J7, N4, M3, M4, M5, L2-L4, K4-K6 | already | `scripts/setup.sh:85`, `README.md:210,253,269`, `docs/container-templates.md:27` |
| #220 F5, F11 (first half), F7, F8, F9, F10, age bounds | fixed | Task 8 |
| #220 F11 (second half, user's own `~/.gitconfig`) | accepted | Task 8 |

## File Structure

| File | Task |
|---|---|
| `hooks/home-guard.sh`, `tests/home-guard.test.sh`, `docs/home-checkout.md` | 1 |
| `scripts/intake.sh`, `skills/close/SKILL.md`, `skills/triage/SKILL.md`, `tests/intake.test.sh`, `tests/close-skill.test.sh`, `docs/dossier.md`, `docs/skills.md` | 2 |
| `tools/changelog.sh`, `tests/changelog.test.sh`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `tests/inventory-pin.test.sh` | 3 |
| `skills/init/SKILL.md`, `skills/close/SKILL.md`, `scripts/base-moved.sh`, `tests/init-skill.test.sh`, `tests/close-skill.test.sh`, `docs/skills.md`, `docs/dossier.md`, `README.md` | 4 |
| `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo`, `tests/codeo-command.test.sh`, `.devcontainer/README.md`, `README.md`, `skills/init/SKILL.md`, `tests/init-skill.test.sh` | 5 |
| `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo.1`, `tests/codeo-help.test.sh`, `.devcontainer/README.md`, `README.md` | 6 |
| `scripts/codeo-init.sh`, `scripts/setup.sh`, `scripts/containers.sh`, `lib/codename.sh`, `templates/containers/.devcontainer/Dockerfile`, `tests/init.test.sh`, `tests/containers.test.sh`, `tests/doctor.test.sh`, `README.md`, `docs/container-templates.md` | 7 |
| `tests/live.test.sh`, `tests/sync-main.test.sh`, `tests/devcontainer.test.sh`, `tests/scope.test.sh`, `tests/inflight.test.sh`, `tests/skills.test.sh`, `CONTRIBUTING.md` | 8 |
| `changelog.d/240.md` | 10 |

## Tasks

### Task 1: the home-checkout guard (#192)

**Files:** `hooks/home-guard.sh`, `tests/home-guard.test.sh`, `docs/home-checkout.md`.

- [ ] **Step 1: Failing tests** in `tests/home-guard.test.sh` (it has no `cases=(…)`; each group is `case_desc=<name>` then assertions with `bcheck deny|allow <cwd> <cmd>`):
  - `bash_commit_abbreviated_options`: add `git commit --am -m x` (and `--amen`) with only `.codeo/` staged to the deny list.
  - `bash_quoted_targets_with_a_space`: a clone in a folder with a space; `git -C "<home with space>" commit -m x` and `cd "<home with space>" && git commit -m x` from an issue checkout deny; the same command with an issue-checkout target allows.
  - `bash_commit_rename_into_codeo`: in a home clone, `git mv src/a.txt .codeo/a.txt` staged then `git commit -m x` denies (the source path leaves the staged set); a rename wholly inside `.codeo/` still allows.
  - `bash_git_writes_refused_in_home`: add `stage`, `update-index`, `update-ref`, `notes add`, `sparse-checkout set`, and an attached `git -C<dir> commit`; assert `git status`, `git log`, `git diff`, `git checkout main` still allow.
  - `bash_unresolvable_targets_are_listed_not_refused`: `cd ~/x && git commit`, `cd $VAR/x && git commit` allow, with a comment pointing at the page line.
- [ ] **Step 2: Run to see failure.** `bash tests/home-guard.test.sh` → the new groups fail.
- [ ] **Step 3: Implement** in `hooks/home-guard.sh`: accept two or more letters for an abbreviation of `amend` (keep three for `include`/`only`); join a quoted target before the `read -ra` split and judge it; add `--no-renames` and `-c diff.relative=false` to both staged-set `git diff` calls; add `stage`, `update-index`, `update-ref`, `notes`, `sparse-checkout` to the refused list; strip an attached `-C<dir>`'s prefix and judge the directory. Cost (F19): one `jq` run for the three fields, `pwd -P` moved after the `git` test, early return when the project has no `.devcontainer/scripts/role.sh`. If the single-`jq` rewrite proves invasive, keep three runs and add one sentence to the page accepting the cost.
- [ ] **Step 4: Page.** `docs/home-checkout.md`: the refused list (:46), the staged-set sentence (:50, rename sources now seen), delete "quoted targets are followed" (:54) and restate it truthfully, list `~`/`$VAR`/bare `cd`, `checkout --`/`checkout .`, `config`, `gc`, `replace`, wrapper prefixes, backtick, `>`/`<` suffix, and name `git clean` and `branch -f` as allowed (the owner's open question); move the heredoc and quoted-pathspec items under "refuses wrongly".
- [ ] **Step 5: Proof.** `bash tests/home-guard.test.sh` → `all cases passed`; `bash tests/readme.test.sh` → `all cases passed`.
- [ ] **Step 6: Commit** the three files · `fix: the home-checkout guard refuses --am, quoted targets, renames and the staging aliases (#240)`.

### Task 2: intake run files and archive text (#198)

**Files:** `scripts/intake.sh`, `skills/close/SKILL.md`, `skills/triage/SKILL.md`, `tests/intake.test.sh`, `tests/close-skill.test.sh`, `docs/dossier.md`, `docs/skills.md`.

- [ ] **Step 1: Failing tests** in `tests/intake.test.sh` (helpers `pending_run`, `done_run`, the repro of `commit_does_not_push_a_stale_copy_of_anothers_run_file`):
  - `a_finished_run_on_origin_is_not_replaced_by_a_stale_local_pending_copy` (machine A pending, machine B finished and pushed, A `commit triage`; origin's finished file must survive).
  - `run_file_does_not_resume_a_stale_pending_copy_of_a_finished_run`.
  - `unsaved_local_answers_still_win_over_an_older_origin_copy`.
  - `an_edited_local_copy_of_a_finished_run_stops_with_one_line` (the Q4 case: exit non-zero, one `intake:` line naming the file, nothing overwritten).
  - Rewrite `two_logins_the_same_day_make_two_run_files` and `two_drafts_with_one_slug_do_not_overwrite` to take each name from `run-file triage` and `draft-dir fix-it` under each login, and seed the other login's stale copy so the assertion is about the whole-directory commit.
  - `run_file_resumes_a_run_under_a_login_in_another_case`, `drop_accepts_the_callers_draft_in_another_case` (copy `run_file_resumes_only_the_callers_open_run` and `drop_refuses_another_logins_draft`).
- [ ] **Step 2: Run to see failure.** `bash tests/intake.test.sh` → the F8, case and rewritten F9 groups fail. Demonstrate F9: `git archive 1f6053d | tar -x -C <scratch>/old`, copy HEAD's `tests/intake.test.sh` into `<scratch>/old/tests/` and run it; the two rewritten tests fail there.
- [ ] **Step 3: Implement** in `scripts/intake.sh`: in `run_file` (~419-421) and `run_paths` (~373-381), when origin's copy is finished and the local copy is open, compare the local blob (`git hash-object`) with the versions in `git rev-list "$tip" -- <path>`: in history → origin wins and the local file is refreshed; not in history → print the one `intake:` line and exit non-zero; otherwise local wins. Move the `run_paths` filter inside the attempt loop (the tip is known per attempt). Lowercase both sides at the two login compares (`guard_draft` ~:175, `is_run_file_of` ~:365); `me()` is unchanged. Header lines 18-20 name `new-<slug>.<login>` (F12).
- [ ] **Step 4: Text.** `docs/skills.md:192` and `docs/dossier.md:73-75` say `archive.sh` also refuses a missing source (copy `README.md:391`); `skills/close/SKILL.md` :219 and :687 carry "A refusal from `archive.sh` is a stop" with scoped guards `step_contains 3 …` and `section_contains "Stash, and closed unmerged" …` in `tests/close-skill.test.sh` (prove they fail before the edit); `skills/triage/SKILL.md` and `docs/dossier.md` document giving up an abandoned run by hand-editing the local file.
- [ ] **Step 5: Proof.** `bash tests/intake.test.sh`, `bash tests/close-skill.test.sh`, `bash tests/triage-skill.test.sh`, `bash tests/skills.test.sh`, `bash tests/inventory.test.sh`, `bash tests/archive.test.sh` each end `all cases passed`.
- [ ] **Step 6: Commit** · `fix: a finished triage run is never replaced by a stale copy; logins compare case-insensitively (#240)`.

### Task 3: changelog tool and release docs (#207)

**Files:** `tools/changelog.sh`, `tests/changelog.test.sh`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `tests/inventory-pin.test.sh`.

- [ ] **Step 1: Failing tests** in `tests/changelog.test.sh`: `text_before_the_first_heading_is_refused` (an orphan line under `# Changelog`; exit non-zero, file unchanged) and the checklist no longer says "or remove the heading"; `yes_note_survives_a_caution` (change the "caution beats notes" assertion in `yes_notes_are_all_kept`); `none_with_a_note_does_not_lead` (extend `shared_state_joins_and_none_is_dropped`); `config_schema_arrow_is_refused` (`1 → 2` in the newest section; exit 1; `CHANGELOG.md` unchanged); `safe_of 'No.' yes` → `no` and `safe_of 'yes, a' 'Yes, a'` → one note and `safe_of maybe depends` → `maybe; depends` in `any_caution_beats_yes`/`yes_notes_are_all_kept`; `2026-13-45` in `bad_version_or_date`.
  In `tests/inventory-pin.test.sh` add `last_rule_beside_reworded_next_first_rule_conflicts_in_the_fixture` (copy `appended_rules_still_conflict`, `append_rule_and_pin`, `reword_and_pin`; register at :124-127).
- [ ] **Step 2: Run to see failure.** `bash tests/changelog.test.sh` and `bash tests/inventory-pin.test.sh`.
- [ ] **Step 3: Implement** in `tools/changelog.sh`: append notes to the caution (:129-135); drop a `none…` value when any real value exists (:101); refuse a newest `Config schema` not matching `^[0-9]+( \(unchanged\))?$` (:116-124); add `.` and `;` to the stripped-separator class (:93); lowercase the `yes` dedupe (:89); month/day range check on the date; refuse any non-blank text before the first `## ` heading (before :144).
- [ ] **Step 4: Docs.** `docs/release-checklist.md:90` → "fold `## Unreleased` into a fragment (`changelog.d/<N>.md`, its header lines first)"; `CONTRIBUTING.md:31-33` states append and the refusals; `CONTRIBUTING.md:39` says two changes to different rules merge cleanly except when one appends a rule beside a reworded neighbour, where `--update` resolves the fixture.
- [ ] **Step 5: Proof.** `bash tests/changelog.test.sh`, `bash tests/inventory-pin.test.sh`, `bash tests/readme.test.sh` end `all cases passed`.
- [ ] **Step 6: Commit** · `fix: assemble refuses orphan text and a changed schema, keeps adopter steps (#240)`.

### Task 4: close, init and the moved-base wording (#207)

**Files:** `skills/init/SKILL.md`, `skills/close/SKILL.md`, `scripts/base-moved.sh`, `tests/init-skill.test.sh`, `tests/close-skill.test.sh`, `docs/skills.md`, `docs/dossier.md`, `README.md`.

- [ ] **Step 1: Failing tests:** `tests/init-skill.test.sh` — `step_contains` step 3 "the lease read never stops the skill" (copy the check at :97); `tests/close-skill.test.sh` — step 9 names the merge base, not "the graded commit with `origin/<base>`" (copy :196-212 pattern). Prove each fails first.
- [ ] **Step 2: Implement.** `skills/init/SKILL.md` step 3 gains one sentence (outside rule `init-12`): a failed `lease list` read is reported and never stops the skill, `--approved` or not; `skills/close/SKILL.md` step 9 (:394-395) describes the merge-base start; `scripts/base-moved.sh` header is already right. `README.md:391` and `docs/skills.md:200` say the moved-base check runs on every pass of the waiting phase, that any shared path counts as moved so a pull request that merges first can send a later one back through a round, and (F16) `docs/dossier.md:358` names the accepted `Graded base:` forms (bare, `- `, backticked) and that a bold form is not read (exit 4). `docs/skills.md:67` and `README.md:350` record the F21 gap: the `holds` and `waits for` lines `init` prints are not carried into `init.md` on a headless `codeo go`.
- [ ] **Step 3: Proof.** `bash tests/init-skill.test.sh`, `bash tests/close-skill.test.sh`, `bash tests/base-moved.test.sh`, `bash tests/inventory.test.sh`, `bash tests/skills-doc.test.sh`, `bash tests/readme.test.sh` end `all cases passed`.
- [ ] **Step 4: Commit** · `docs: the moved-base check, the init lease read and the graded-base forms say what the code does (#240)`.

### Task 5: `codeo go`, `codeo done`, `codeo update` (#217)

**Files:** `.devcontainer/codeo` and `templates/containers/.devcontainer/codeo`, `tests/codeo-command.test.sh`, `.devcontainer/README.md`, `README.md`, `skills/init/SKILL.md`, `tests/init-skill.test.sh`.

- [ ] **Step 1: Failing tests** in `tests/codeo-command.test.sh` (add `cmp` to `cm_sys` at :36-44): retarget `t_update_same_version_says_so` (:1552) to the changed-files line and assert no `already the newest`; add `t_update_same_version_identical_files_says_so`; `t_go_missing_jq_stops_before_the_board` and `t_go_missing_claude_stops_before_the_board` (copy `t_go_ready_card_is_not_moved`; remove `$cm_dir/sys/jq` as well as `bin/jq`; assert no `board.sh` call; messages `go: home: jq is not installed`, `go: home: claude is not installed`); `t_go_board_set_failure_stops_before_claude` (separate `board_set_rc` in the `go_setup` stub); `t_keychain_unlocked_goes_on` calls `cm_keychain` and asserts a `security show-keychain-info` call; update `t_go_without_a_board_skips_the_move` (:2733) to `codeo: note: go: board: not configured, skipped`; the retry message no longer claims "the card is In progress"; the `--approved` note reads `approved in advance by the command that started this run` (also `skills/init/SKILL.md:304`, `tests/init-skill.test.sh:116`, `README.md:346`).
- [ ] **Step 2: Run to see failure.** `bash tests/codeo-command.test.sh`.
- [ ] **Step 3: Implement** in `.devcontainer/codeo` (and the template): `update` runs `cmp -s` of each downloaded file against the installed one after the downloads and before the installs, guarded so a missing `cmp` cannot fail the update, and prints `version: X -> Y` / `version: X (same version; the files differ from the installed ones)` / `version: X (same version; the files are identical to the installed ones)`; `go` checks `command -v jq` and `command -v claude` in its `home` step before any board write; the retry message and the board note are reworded. `CODEO_VERSION` is untouched.
- [ ] **Step 4: Docs.** `.devcontainer/README.md`: :116 (the new lines), :211 (the `home` step downloads none; the `container` step runs `codeo issue`, which downloads missing scripts), :215 (both messages of `done`), the diagram gains `S -- "board not configured" --> I`, delete "each failure is one line" (also `codeo.1:65`, the `go` help at `.devcontainer/codeo:417`, both copies, and any help test pinning it).
- [ ] **Step 5: Proof.** `bash tests/codeo-command.test.sh`, `bash tests/codeo-help.test.sh`, `bash tests/manpage.test.sh`, `bash tests/init-skill.test.sh`, `bash tests/inventory.test.sh` end `all cases passed`; `bash scripts/containers.sh --check` prints only `containers: ok …`.
- [ ] **Step 6: Commit** · `fix: codeo update says when files changed; go checks jq and claude before the board (#240)`.

### Task 6: help, man page and usage errors (#233)

**Files:** `.devcontainer/codeo` + template, `.devcontainer/codeo.1` + template, `tests/codeo-help.test.sh`, `.devcontainer/README.md`, `README.md`.

- [ ] **Step 1: Failing tests** in `tests/codeo-help.test.sh` (new `case_…` functions, listed in `cases=(` at :294-314; copy `case_rm_dashdash_help_is_usage`): `case_rm_unknown_option_names_its_own_help` (`codeo rm 42 --frob` → the command's usage line and `Try 'codeo rm --help'`); `case_help_unknown_command_names_the_overview` (`codeo help frob` keeps the overview pointer); overview EXIT STATUS contains "otherwise the script's status"; overview and `open --help` ENVIRONMENT contain `CODEO_CODE` (update the exact-set `open)` list at :226); `open --help` EXIT STATUS lists the `detect_kind` and `ensure_home` failures.
- [ ] **Step 2: Implement** in both copies of `codeo` (hard-coded Try line at :32 becomes per-command where a command help exists; EXIT STATUS :141-143; ENVIRONMENT :145-152 and the `open` block; `open` EXIT STATUS :321-326) and both copies of `codeo.1`.
- [ ] **Step 3: Docs.** `.devcontainer/README.md:135` (the Try line), `:139` reworded to what `codeo -h extra`, `codeo help rm --help` and `codeo help -- rm` do (usage, status 2), `:170` stays true now that `CODEO_CODE` is listed. Recorded as accepted in the PR: #233 F8 (no man renderer in CI; the scratch-`HOME` install is tested by `t_update_installs_the_man_page`), F9 (the `mv -f` across filesystems leaves the old page if it fails), F12 (2) (README already says when the progress lines print).
- [ ] **Step 4: Proof.** `bash tests/codeo-help.test.sh`, `bash tests/script-help.test.sh`, `bash tests/manpage.test.sh`, `bash tests/readme.test.sh` end `all cases passed`; `bash scripts/containers.sh --check` prints only `containers: ok …`.
- [ ] **Step 5: Commit** · `fix: usage errors name the command's own help; CODEO_CODE and exit statuses are in the help (#240)`.

### Task 7: the setup wizard and container templates (#190)

**Files:** `scripts/codeo-init.sh`, `scripts/setup.sh`, `scripts/containers.sh`, `lib/codename.sh`, `templates/containers/.devcontainer/Dockerfile`, `tests/init.test.sh`, `tests/containers.test.sh`, `tests/doctor.test.sh`, `README.md`, `docs/container-templates.md`.

- [ ] **Step 1: Failing tests.** `tests/init.test.sh` (copy `a_kept_config_without_a_codename_and_an_underivable_name_fails_before_writing` :261 and `questions_are_asked_only_for_what_flags_left` :100): `a_rerun_uses_the_kept_codename_when_the_repo_name_gives_none`, `an_interactive_rerun_defaults_to_the_kept_codename`, `an_invalid_flag_codename_does_not_stop_a_rerun_with_a_kept_one`, `the_wizard_stops_on_a_bad_codename_before_any_write`. `tests/containers.test.sh` (copy `setup_refuses_a_todo_base_branch_before_any_write` :270): `setup_refuses_a_bad_codename_before_the_pin_is_written`, `setup_refuses_a_non_object_repo_before_any_write`, `setup_without_origin_head_writes_nothing_with_containers`, `force_does_not_write_through_a_symlink`, and `containers_render_needs_no_perl` (PATH without `perl`). `tests/doctor.test.sh:375` expects the hint as the docs describe it.
- [ ] **Step 2: Run to see failure.** `bash tests/init.test.sh`, `bash tests/containers.test.sh`.
- [ ] **Step 3: Implement.** A shared validator in `lib/codename.sh` (`repo` is an object; owner, name and codename are valid), called where `codeo_base_error` is called now (`scripts/setup.sh:85`, `scripts/codeo-init.sh:130-132`) and from `scripts/containers.sh:43-56`; the default codename is read from the kept config after `scripts/codeo-init.sh:117` (order: kept codename, config `repo.name`, origin); `scripts/setup.sh` dies after `base` is computed (:144-149) when `--containers` is set and `base` is `TODO-set-me`, before the writes at :151; `scripts/containers.sh` removes a symlink at a managed path before the write (:100) and replaces `perl` (:71) with `sed -e "s|@CODENAME@|$codename|g" …` (verify against `--check` and the byte-parity tests; if a BSD `sed` check shows a difference, list `perl` in the README Requirements instead and say so in the PR). Dockerfile seed line 43 reads "the codeo plugin's `examples/csharp-angular`".
- [ ] **Step 4: Docs.** The `codename` row (`README.md:424`) and `docs/container-templates.md` (the "Managed and seed files" section from :43 and the `@CODENAME@` row at :90) say that after a codename change the engineer runs `containers.sh --force` and deletes and re-seeds the seeds; one sentence for the temporary-path refresh hint under `curl | bash` (M6).
- [ ] **Step 5: Proof.** `bash tests/init.test.sh`, `bash tests/containers.test.sh`, `bash tests/doctor.test.sh`, `bash tests/setup.test.sh`, `bash tests/manpage.test.sh`, `bash tests/readme.test.sh` end `all cases passed`; `bash scripts/containers.sh --check` prints only `containers: ok …`.
- [ ] **Step 6: Commit** · `fix: a wizard rerun keeps its codename; refusals come before writes; --force leaves symlink targets alone (#240)`.

### Task 8: test isolation, margins and determinism (#220)

**Files:** `tests/live.test.sh`, `tests/sync-main.test.sh`, `tests/devcontainer.test.sh`, `tests/scope.test.sh`, `tests/inflight.test.sh`, `tests/skills.test.sh`, `CONTRIBUTING.md`.

- [ ] **Step 1: Failing check.** `GIT_CONFIG_GLOBAL=<file with commit.gpgsign=true> bash tests/live.test.sh; bash tests/sync-main.test.sh; bash tests/devcontainer.test.sh` (each with the same hostile file) → live and sync-main exit 128 and devcontainer FAILs: the gap exists.
- [ ] **Step 2: Implement.** Call the `isolate_git_config` pattern (`tests/sandbox.test.sh:35-42`: `GIT_CONFIG_GLOBAL` to an empty scratch file, `GIT_CONFIG_NOSYSTEM=1`, `XDG_CONFIG_HOME` to a scratch dir) at the top of `tests/live.test.sh` (after :27), `tests/sync-main.test.sh` (after :18), `tests/devcontainer.test.sh` (after `repo=$(repo_root)`); do not redirect `HOME` in the last. F7: `tests/live.test.sh:358-366` counts polls through the `stat` stub, `tests/devcontainer.test.sh:1355-1364` bounds `< 9`; F8 `tests/scope.test.sh:169` margin about 30; F9 `tests/inflight.test.sh:243` matches `…(container), ` and keeps the `s ago` check; F10 `tests/skills.test.sh:31` becomes `awk 'NR>1{if(/^---$/)exit;print}'`; the age regexes at `tests/live.test.sh:497` and `:550` accept 60 to agree with `:414` and `:193`. `CONTRIBUTING.md` `## Tests` gains the "20 of 20 under load" recipe (`taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh <pattern>`, 20 times) and says F11's second half (the user's own `~/.gitconfig`, `~/.config/git/ignore`) is not pinned.
- [ ] **Step 3: Proof.** The Step 1 command now ends `all cases passed` for all three files; `bash tests/pipefail-safe.test.sh` ends `all cases passed`; 20 runs of `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh "live"` (and `sync-main`, `devcontainer`, `scope`, `inflight`, `skills`) each end `all cases passed`.
- [ ] **Step 4: Commit** · `test: real git runs under isolated config; time bounds survive load (#240)`.

### Task 9: README and docs read against the code

**Files:** `README.md`, `docs/skills.md`, `docs/dossier.md`, `CONTRIBUTING.md`, `.devcontainer/README.md`.

- [ ] **Step 1: Read each statement named in the issue against the code**: `README.md`, `docs/skills.md`, `CONTRIBUTING.md` state what the moved-base check, the pin and the init lease read do, with no sentence claiming more than the code (acceptance criterion of #226). List every line changed in the task's commit message.
- [ ] **Step 2: Proof.** `bash tests/readme.test.sh`, `bash tests/skills-doc.test.sh` end `all cases passed`.
- [ ] **Step 3: Commit** the named files · `docs: moved-base, pin and lease statements match the code (#240)`. A task with no remaining change after Tasks 1-8 is skipped and the log says so.

### Task 10: the changelog fragment

**Files:** `changelog.d/240.md` (create the directory).

- [ ] **Step 1: Failing check.** `bash tools/changelog.sh cat` shows no `#240` entry.
- [ ] **Step 2: Write** the fragment, header lines first (`Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes — …` with the adopter step: run `codeo update` and `containers.sh --force` after a codename change), then bullets for the guard, intake, changelog, `codeo`, wizard and test changes ending `(#240)`, and one bullet saying the released `CHANGELOG.md` sentence about "merge without a conflict" is corrected in `CONTRIBUTING.md`.
- [ ] **Step 3: Proof.** `bash tests/changelog.test.sh` ends `all cases passed`; `bash tools/changelog.sh cat | grep -c '#240'` prints `1` or more.
- [ ] **Step 4: Commit** · `docs: changelog entry for #240`.

### Task 11: the whole suite

- [ ] **Step 1:** `bash scripts/containers.sh --check` → only `containers: ok …` lines.
- [ ] **Step 2:** `bash tests/readme.test.sh` → `all cases passed`.
- [ ] **Step 3:** `bash tests/run.sh` → ends `all cases passed`.
- [ ] **Step 4:** `bash /workspaces/.claude/plugins/cache/codeo/codeo/1.0.13/scripts/overlap.sh --outside 240` prints nothing.
- [ ] **Step 5:** the Task 8 under-load runs are repeated once on the final tree for the touched files; the findings ledger above goes into the pull request description.

## Self-review

- **Spec coverage:** every acceptance criterion in `.codeo/240/init.md` maps to a task or a ledger row: #205 criteria → Tasks 1 and 7; #226 → Tasks 3, 4, 5, 9; #238 → Tasks 2, 6, 8; "fixed or recorded as accepted in the PR description" → the ledger.
- **Proportion:** large because the issue is a consolidation of seven QC records; tasks are independent so they can be committed and reverted separately.
