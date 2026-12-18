# Stop install.sh replacing another project's launcher, and close the #402 installer leftovers — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `install.sh` refuses to replace a `~/.local/bin/codeo` that is not codeo's own command (unless `--replace-command`), and every #402 leftover in issue #452 is fixed or pinned by a test.

**Architecture:** A guard runs first in `main`, before any network call: it reads the installed `codeo` and refuses unless it is codeo's own. The other items are local edits to `install.sh` (placement with rollback, the set-up hint, three messages, the head's prerequisite text) and to the pages and tests that quote it. One pull request.

**Tech Stack:** bash 4.3 (`install.sh`'s head stays bash-3.2-parsable), the `shell` suite (`bash tests/run.sh`), Markdown with Mermaid.

**Spec:** none; the decisions are Q1-Q5 of `.codeo/452/plan.md`, quoted below.

## Decisions (engineer's answers)

- Q1: refuse the whole run, before the release is looked up. Detection: the installed file is codeo's own only when it contains the line `upd_codename=codeo` **anchored** (`^upd_codename=codeo$`), or has no `^upd_codename=` line at all (a release before v1.1.0), **and in both cases** contains `raw.githubusercontent.com/kbajpai/codeo/`. A fork with codename `codeo` carries its own repository in that URL and is refused. Anything else at the path, including a file that is no codeo command, is refused.
- Q2: the override is the flag `--replace-command`.
- Q3: `--scope project` without `claude` is refused (exit 1, nothing installed).
- Q4: a plain run of a release before v1.0.12 is refused with a message that says why and names `--plugin-only`.
- Q5: only the host-command transcripts and the sentences about them move to `v1.3.0`; the `--plugin-only` transcripts stay at `v1.0.13`/`v1.0.14`.

## Global Constraints

- No invariants document is configured; none to check.
- Every message line starts with `install: `; exit 1 for a refusal, 2 for a usage error before any command runs. `install.sh`'s head (everything before `set -euo pipefail`) uses only bash-3.2 syntax; no `[[ =~ ]]` there (`t_head_uses_no_bash4_syntax`).
- A refusal changes nothing: no file written, no `claude`, `git` or `curl` call. The guard is the first thing `main` does.
- `SHA256SUMS` is written by `tools/release.sh prepare`; this plan does not edit it.
- J1 is closed by wording, not behaviour (my call, not asked): the hash tool stays checked once `SHA256SUMS` is fetched, because a release that publishes none installs without one (`t_cli_no_hash_tool_refused`, second half). `--help` and the pages stop saying the run names every missing tool up front.
- F4's second-run half already holds on `main` (a no-op run prints no hint, pinned by `t_cli_path_hint`); H2 and the stderr half of H4 are already fixed on `main`. Each gets a pinning test or an unchanged line, not new behaviour.
- No task needs the shared environment: none carries a `Needs lease:` line, and none runs on the engineer's own host.
- Documentation this change moves: `docs/installing.md`, `docs/updating.md`, `docs/setting-up.md`, `.devcontainer/README.md`, `README.md` (Tasks 6-9), each with its own task. No wiki module is configured.
- Proof for a task: the shell suite has no single-test filter, so the proof is `bash tests/run.sh install` (and `readme` for pages), whose last line is `all cases passed` and exit 0; step 2 of a task names the case that must fail first, found in the output by its `fail` message.

## Review Focus

Each line is pinned by a test in the task named.

1. A foreign launcher with `--version v1.0.5` or an offline machine: the guard fires before any lookup, so nothing is fetched (Task 1).
2. A fork's command with `upd_codename=codeo` and its own repository URL, and `upd_codename=codeo2` or a commented `# upd_codename=codeo` line: refused (Task 1).
3. A symbolic link at the path whose target is another project's command: refused, and the target is untouched (Task 1).
4. A move that fails partway, and a restore that fails too: no new `codeo` beside old helpers, or a message naming which are new (Task 2).
5. `--replace-command` on a machine with no launcher, or with codeo's own: no note, no difference (Task 1).

## Flow

```mermaid
flowchart TD
  A[parse args] --> B{prerequisites by mode}
  B -- fail --> X[name the missing tools, exit 1]
  B --> L{CLI wanted and the command at ~/.local/bin/codeo is not codeo's own?}
  L -- yes, no --replace-command --> R[refuse: exit 1, nothing fetched or written]
  L -- no, or --replace-command --> C[resolve release once]
  C --> S{default mode and no claude?}
  S -- yes --> I[one skip note]
  S -- no --> D
  I --> D{CLI wanted?}
  D -- yes --> E[stage: fetch and verify, generate completions]
  E -- refusal --> Y[exit 1, nothing written]
  E --> F[place files, codeo last, undo on a failed move]
  D -- no --> G
  F --> G{plugins wanted?}
  G -- yes --> H[superpowers, then codeo plugin]
  G -- no --> J[summary]
  H --> J
```

## File Structure

- Modify `install.sh`: help text, usage line, `--replace-command`, head checks, `cli_guard_launcher`, `install_cli`, two messages.
- Modify `tests/install.test.sh`: fixtures, new cases (registered in the `cases` array at the end), changed cases.
- Modify `docs/installing.md`, `docs/updating.md`, `docs/setting-up.md`, `.devcontainer/README.md`, `README.md`.
- Create `changelog.d/452.md`.

---

### Task 1: The launcher guard and `--replace-command` (Q1, Q2)

**Files:** Modify `install.sh`, `tests/install.test.sh`.

**Interfaces:**
- Produces: globals `replace_command` (0/1, set by `parse_args`) and `cli_foreign` (0/1); `cli_launcher_own <file>` returns 0 when the file is codeo's own by the Q1 rule; `cli_guard_launcher` (no arguments; called first in `main` when `want_cli=1`) dies with exit 1 on a foreign launcher unless `replace_command=1`, in which case it sets `cli_foreign=1`; test helper `seed_launcher <codename|-> <owner/name|->` writes an executable `$in_dir/home/.local/bin/codeo` that has a `upd_codename=<codename>` line unless `-`, and a `https://raw.githubusercontent.com/<owner/name>/main` line unless `-`.
- Messages (stderr, exit 1), with `<dest>` = `$HOME/.local/bin/codeo` and `<details>` = `codename <c>` and/or `repository <o/n>`, joined by ` and `, read from the file (`^upd_codename=` value; the first `raw.githubusercontent.com/<o>/<n>/`), the whole parenthesis left out when neither is found:
  - `install: <dest> is not codeo's own command (it carries <details>); nothing was installed`
  - `install: to install the plugins alone run install.sh --plugin-only; to replace that command with codeo's own run install.sh --replace-command`
- With `--replace-command` on a foreign launcher, `install_cli` prints `install: <dest> was not codeo's own command; replaced by codeo's own` immediately before that file's `wrote` line.
- Usage: `usage_text` and `usage_line` in the test become `install: usage: install.sh [--version vX.Y.Z] [--scope user|project] [--cli-only | --plugin-only] [--replace-command]`. `--replace-command` with `--plugin-only` is `usage "--replace-command cannot be used with --plugin-only"` (exit 2). `--help` lists the option under OPTIONS, gets one DESCRIPTION sentence on the guard, and an EXAMPLES line.

- [ ] **Step 1: Write the failing tests.** First change `in_release`'s fake `codeo` to also print the two lines `upd_codename=codeo` and `raw=https://raw.githubusercontent.com/kbajpai/codeo/main` (after `CODEO_VERSION=`), update `usage_line`, and change `t_cli_different_file_is_replaced`'s seed from `echo old` to `seed_launcher codeo kbajpai/codeo`. Add `seed_launcher`. Add cases, each `in_setup` + `in_mode=''` + `in_release v1.1.1`:
  - `t_launcher_foreign_is_refused`: for each of `--cli-only` and no argument, seeded `seed_launcher acme acme/widgets`: `in_rc` 1; `in_err` equals the two messages above with `(it carries codename acme and repository acme/widgets)`; the file's bytes unchanged; `$STUB_DIR/curl-calls`, `calls` and `git-calls` empty; `$in_dir/home/codeo` and `$in_dir/home/.local/share` absent. Repeat with `--version v1.0.5` (no tag lookup either).
  - `t_launcher_fork_with_codeo_codename_is_refused`: `seed_launcher codeo acme/codeo`; and `seed_launcher codeo2 kbajpai/codeo`; and a file whose only codename line is `# upd_codename=codeo`: all refused, exit 1.
  - `t_launcher_not_a_codeo_command_is_refused`: the file is `#!/bin/sh` and `echo hi`; message has no parenthesis.
  - `t_launcher_symlink_to_foreign_is_refused`: a link to a foreign file; refused, target bytes unchanged.
  - `t_launcher_own_is_replaced_without_a_note`: `seed_launcher codeo kbajpai/codeo` and `seed_launcher - kbajpai/codeo` (a pre-v1.1.0 command): exit 0, file replaced, `$in_out` has no `was not codeo's own command`.
  - `t_replace_command_replaces_a_foreign_launcher`: with `--replace-command` (plain and `--cli-only`): exit 0; the file equals the release's `codeo`; `$in_out` has the replaced note on the line before `install: wrote <dest>`.
  - `t_replace_command_is_harmless_without_a_launcher`: no launcher, flag given: exit 0, no replaced note.
  - `t_replace_command_with_plugin_only_is_a_usage_error` via `expect_usage_error`; and `t_plugin_only_ignores_a_foreign_launcher` (seeded foreign, `--plugin-only` runs, file untouched).
  - `t_help_documents_replace_command`: `bash "$script" --help` contains `--replace-command`.

- [ ] **Step 2: Run to verify they fail.** `bash tests/run.sh install`. Expected: FAIL at `t_launcher_foreign_is_refused` (`exit 0, want 1` or an unknown-option usage error).

- [ ] **Step 3: Implement** per the Interfaces. Parse `--replace-command` in `parse_args` (a bare flag; with `--plugin-only` the usage error above). `cli_launcher_own` greps the file with `grep -qF 'raw.githubusercontent.com/kbajpai/codeo/'` and, when `grep -q '^upd_codename='` matches, requires `grep -qx 'upd_codename=codeo'`. `cli_guard_launcher` skips when `$dest` does not exist and is not a symbolic link or is a directory (`install_cli` already dies on a directory), reads through a symbolic link (grep and sed follow it), and treats an unreadable file as foreign. Call it first in `main`: `[[ $want_cli -eq 0 ]] || cli_guard_launcher`. Add the replaced note in `install_cli`'s placement loop.

- [ ] **Step 4: Run to verify they pass.** `bash tests/run.sh install` → exit 0, `all cases passed`.

- [ ] **Step 5: Commit** `install.sh tests/install.test.sh` — `feat(install): refuse to replace another project's codeo command (#452)`.

### Task 2: Placement with rollback, `codeo` last (F6)

**Files:** Modify `install.sh`, `tests/install.test.sh`.

**Interfaces:** `install_cli`'s second loop is split into a move pass and a report pass. The move pass handles the indices in the order: every file except `codeo`, then `codeo`; before the first move it copies each existing destination to `$stage/old/<name>` (`cp -p`; a failed copy dies `could not back up <dest>; nothing changed`). A failed `mv` restores the moved files in reverse (`mv -f $stage/old/<name> <dest>`; a destination that did not exist is removed; a symbolic link that was replaced is recreated with `ln -s`) and dies `could not write <dest>; nothing changed`. When a restore itself fails the message is `install failed part-way: <names restored wrongly> are new, <the other planned names> still old; run install.sh again to finish`. After every move succeeded, the report pass prints the symbolic-link note, the foreign-launcher note (Task 1) and `wrote <dest>` per file in the original install order, so the transcripts do not change. Set `cli_changed` there.

- [ ] **Step 1: Write the failing tests.** `t_cli_failed_move_is_rolled_back`: install `v1.1.1` with `--cli-only`; `in_release v1.1.2`; replace `$in_dir/bin/mv` with a script that execs the real `mv` (absolute path from `command -v mv` captured before) unless its last argument ends in `/codeo-pool.sh`, then exits 1; run `--cli-only --version v1.1.2`. Assert exit 1, stderr contains `could not write` and `nothing changed`, every destination (`cli_all_dests`) still `cmp`-equal to the `v1.1.1` release's file, and no `.*.XXXXXX` temp file left under `$in_dir/home`. `t_cli_failed_restore_names_the_files`: the same wrapper but it also fails any `mv` whose first argument contains `/old/`; assert exit 1 and stderr contains `install failed part-way` and `codeo-serve.sh` (moved before the failing one) and `run install.sh again`.

- [ ] **Step 2: Run to verify they fail.** `bash tests/run.sh install`. Expected: FAIL at `t_cli_failed_move_is_rolled_back` (`codeo` already new).

- [ ] **Step 3: Implement** as in Interfaces. Leave signal handling out (J5 is a different finding).

- [ ] **Step 4: Run to verify they pass.** `bash tests/run.sh install` → `all cases passed`; the order of `wrote` lines in `t_installing_transcript_lists_files_in_install_order` is unchanged.

- [ ] **Step 5: Commit** `install.sh tests/install.test.sh` — `fix(install): put the codeo command in place last and undo a failed placement (#452)`.

### Task 3: The set-up hint only for files written for the first time (F4)

**Files:** Modify `install.sh`, `tests/install.test.sh`.

**Interfaces:** `install_cli` records per index whether the destination existed (`-e` or `-L`) before the run; `cli_newdoc=1` only for a written `codeo.1` or `completion.*` that did not.

- [ ] **Step 1: Write the failing tests.** `t_cli_upgrade_prints_no_setup_hint`: `--cli-only` at `v1.1.1`, then `in_release v1.1.2`, `--cli-only --version v1.1.2`; `$in_out` contains `install: wrote ` for the man page and a completion and does not contain `set your shell up once`. `t_cli_deleted_man_page_prints_the_hint_again`: after a first run, `rm` the man page, run again at the same release: hint present once.

- [ ] **Step 2: Run to verify they fail.** `bash tests/run.sh install`. Expected: FAIL at `t_cli_upgrade_prints_no_setup_hint`.

- [ ] **Step 3: Implement** as in Interfaces.

- [ ] **Step 4: Run to verify they pass.** `bash tests/run.sh install` → `all cases passed`.

- [ ] **Step 5: Commit** — `fix(install): print the shell set-up hint only for files written for the first time (#452)`.

### Task 4: The prerequisite check: G4 and H3

**Files:** Modify `install.sh`, `tests/install.test.sh`.

**Interfaces:** the head tracks `cli_blocked` (1 when bash is too old, or git, curl or cmp is missing while the CLI half is wanted, else 0). The closing line in `mode=all` is the existing `--cli-only` one only when `cli_blocked` is 0, else the line the other modes print. When `skip_note=1` and `scope` is `project`, the head adds `install: --scope project needs claude (Claude Code), which is not installed` to the missing list (so exit 1, nothing installed); `--scope user` is untouched.

- [ ] **Step 1: Write the failing tests.** Change `t_default_with_claude_missing_a_tool_stops`: for a hide list containing `git`, the last stderr line is `$closing`, not `$closing_all`. Add `t_default_missing_curl_does_not_advise_cli_only` (hide `claude` and `curl`: `install: curl is not installed`, last line `$closing`, no `--cli-only` in stderr) and `t_default_scope_project_without_claude_is_refused` (hide `claude`, `--scope project`: exit 1, the message above, nothing under `$in_dir/home/.local`, `curl-calls` empty); `t_default_scope_user_without_claude_still_installs`.

- [ ] **Step 2: Run to verify they fail.** `bash tests/run.sh install`. Expected: FAIL at `t_default_with_claude_missing_a_tool_stops` (`git: closing line`).

- [ ] **Step 3: Implement** as in Interfaces; bash-3.2 syntax only in the head.

- [ ] **Step 4: Run to verify they pass.** `bash tests/run.sh install` → `all cases passed`.

- [ ] **Step 5: Commit** — `fix(install): keep --cli-only advice to when it can work, refuse --scope project without claude (#452)`.

### Task 5: Messages for F5 and G5, and the help text for H2 and J1

**Files:** Modify `install.sh`, `tests/install.test.sh`.

**Interfaces:**
- F5, in `cli_home`: `~/codeo is a git checkout; set CODEO_HOME to the directory codeo should keep its files in, or run install.sh --plugin-only to install the plugins alone`.
- G5, in `cli_stage`: a 404 (`rc` 2) on a file that is not one of the optional three dies `<repo-path> is not in <tag>; releases before v1.0.12 do not ship the codeo command; to install that release's plugins run install.sh --plugin-only --version <tag>; nothing changed`.
- Help (J1): where DESCRIPTION says the run names every missing tool, it says it names every missing tool it can find before the release is resolved, and that sha256sum or shasum is checked once the release's `SHA256SUMS` is fetched, since a release that publishes none needs neither. The H2 sentence stays as it is.

- [ ] **Step 1: Write the failing tests.** Change `t_cli_home_is_git_checkout_refused` and `t_cli_missing_required_file_refused` to the new messages (for the latter, a release with `.devcontainer/codeo-host.sh` omitted). Add `t_help_states_what_sha256sums_covers`: `--help` contains `the completions are generated by the downloaded codeo`, `installed unchecked`, and `once the release's SHA256SUMS is fetched`.

- [ ] **Step 2: Run to verify they fail.** `bash tests/run.sh install`. Expected: FAIL at `t_cli_home_is_git_checkout_refused`.

- [ ] **Step 3: Implement** as in Interfaces.

- [ ] **Step 4: Run to verify they pass.** `bash tests/run.sh install` → `all cases passed`.

- [ ] **Step 5: Commit** — `fix(install): name --plugin-only in the refusals it fixes, and say what the help checks (#452)`.

### Task 6: The host-command transcripts at v1.3.0, and the README's plain command run as written (H4, H5, J2)

**Files:** Modify `tests/install.test.sh`, `docs/installing.md`, `docs/updating.md`.

**Interfaces:** the `cli-*` scenarios of `scenario_lines`, `t_installing_transcript_lists_files_in_install_order` and the other `cli_names` fixtures use `in_release v1.3.0` (the tags file then makes `v1.3.0` the latest). `t_readme_install_command_runs` runs every README command as written, in the default mode, against `in_release v1.0.13` and `in_release v1.0.14` fixtures; its curl stub serves `install.sh` for the `main/install.sh` URL and `exec`s the standard stub (moved to `$in_dir/bin/curl-stub`) for anything else. It asserts exit 0, `in_err` empty and `install: done - ` or `install: nothing changed - ` in stdout.

- [ ] **Step 1: Write the failing tests** as in Interfaces: the fixture version change and the removal of the `--plugin-only` rewrite. Add scenario `cli-missing-curl` (`in_mode=''; in_release v1.3.0; in_hide curl; in_run`) to `cli_names`.

- [ ] **Step 2: Run to verify they fail.** `bash tests/run.sh install`. Expected: FAIL at `t_installing_transcript_lists_files_in_install_order` (`docs/installing.md transcript differs from a run`).

- [ ] **Step 3: Update the pages.** `docs/installing.md`: in the plain-run transcript and in the paragraph after it, every `v1.0.14` becomes `v1.3.0` (the release line, the `done` line, the re-run sentence and its with-plugins form `install: nothing changed - codeo command v1.3.0, codeo v1.3.0, user scope, superpowers 7.0.2`). `docs/updating.md` line 9: the plain-run sentence names `v1.3.0` in `install: release v1.3.0` and the summary line. The `--plugin-only` transcripts keep `v1.0.13`/`v1.0.14`.

- [ ] **Step 4: Run to verify they pass.** `bash tests/run.sh install readme` → `all cases passed`.

- [ ] **Step 5: Commit** — `test(install): run the README's commands as written and quote a release that ships every file (#452)`.

### Task 7: `docs/installing.md` (documentation)

**Files:** Modify `docs/installing.md`, `tests/install.test.sh`.

**What the page says afterwards** (each pinned by a new case `t_installing_*` that greps the page, written first and failing):
- Options: the paragraph that says a run "replaces whatever command is at that path" now says a plain or `--cli-only` run refuses when `~/.local/bin/codeo` is not codeo's own (another project's command, a fork's, or no codeo command), exit 1, nothing fetched or written; the two messages quoted; `--plugin-only` and `--replace-command` as the two ways on; what makes a command codeo's own (Decisions, Q1). `--replace-command` appears in the options list and the usage line, and cannot be combined with `--plugin-only`.
- Requirements and Options: the sentence on missing tools says "names every missing tool it can find before the release is resolved" and that `sha256sum` or `shasum` is checked once `SHA256SUMS` is fetched; the `--cli-only` advice in the quoted closing line is shown for the case where git, curl and cmp are present, and the other closing line for the case where one is missing; `--scope project` without `claude` is refused with the message quoted.
- The `~/codeo` git-checkout sentence quotes the new F5 message; a plain `--version` before v1.0.12 is refused with the G5 message (new sentence beside `--version`).
- The set-up hint: "written for the first time", not "newly written".
- A sentence says which release the transcripts come from: host-command transcripts, `v1.3.0`; `--plugin-only` transcripts, `v1.0.13` and `v1.0.14`; a release before v1.1.0 prints the no-checksum note, the skipped-file notes and the completion notes the transcripts leave out.
- The Mermaid chart is the one under Flow above (skip note before the CLI files, the guard node). `t_installing_chart_puts_the_skip_note_before_the_cli_files` pins the order: in the chart block the line containing `skip note` comes before the line containing `stage:`.

- [ ] **Step 1:** write the page-pin cases. **Step 2:** `bash tests/run.sh install` fails at the first of them. **Step 3:** edit the page. **Step 4:** `bash tests/run.sh install readme` → `all cases passed` (the inline `install:` lines on the page are checked against scenario runs by `readme_install_prose`; the new messages need a scenario each in `cli_names`: `cli-foreign-launcher`, `cli-scope-project-noclaude`, `cli-old-release-refused`). **Step 5:** commit `docs/installing.md tests/install.test.sh` — `docs(install): describe the launcher guard, the corrected messages and the transcripts' release (#452)`.

### Task 8: `docs/updating.md` (documentation)

**Files:** Modify `docs/updating.md`, `tests/install.test.sh`.

**What the page says afterwards:** line 7 and line 9 say a plain run refuses (it does not replace) an adopted project's command, and name `--plugin-only` and `--replace-command`; line 9's transcript sentence says it was taken from `v1.3.0`; the `--version` sentence (line 24) says it goes back to any release from v1.0.12, and that an older one takes `--plugin-only --version`, with the G5 message. Pin: `t_updating_describes_the_guard_and_the_version_floor` greps for `--replace-command` and `v1.0.12`.

- [ ] **Steps 1-5** as Task 7 (test first and failing; edit; `bash tests/run.sh install readme` → `all cases passed`; commit `docs/updating.md tests/install.test.sh` — `docs(install): say what a plain run does to an adopted project's command (#452)`).

### Task 9: `docs/setting-up.md`, `.devcontainer/README.md`, `README.md` (documentation)

**Files:** Modify those three pages, `tests/install.test.sh`.

**What the pages say afterwards:** in each of `docs/setting-up.md` ("One `codeo` command serves one project per machine", line 121) and `.devcontainer/README.md` (line 686, "One `codeo` command per machine"), one sentence: `install.sh` refuses to replace that project command and says to run `--plugin-only`, or `--replace-command` when the replacement is meant. `README.md`, after the plain command (line 32), one sentence with the same two ways on. Pin: `t_pages_say_the_installer_refuses_another_projects_command` greps all three for `--replace-command`.

- [ ] **Steps 1-5** as Task 7; proof `bash tests/run.sh install readme` → `all cases passed`; commit `docs/setting-up.md .devcontainer/README.md README.md tests/install.test.sh` — `docs: say install.sh refuses another project's codeo command (#452)`.

### Task 10: Changelog fragment and the whole suite

**Files:** Create `changelog.d/452.md`.

Header lines `Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes`, a blank line, then one bullet per user-visible change, each ending `(#452)`: the guard and `--replace-command`; the hint on first writes only; the rollback; the three message changes (F5, G4, G5) and `--scope project` without `claude`; the pages' transcripts and release.

- [ ] **Step 1: Write the fragment.**
- [ ] **Step 2: Prove it and everything else.** `bash tests/changelog.test.sh` → exit 0; `bash tools/shellcheck.sh` → exit 0; `bash tests/run.sh` → exit 0, no failing file.
- [ ] **Step 3: Commit** `changelog.d/452.md` — `docs: changelog entry for #452`.

## Self-review

- Criteria: guard and test (Tasks 1); no hint on a same-release second run (already true, pinned by `t_cli_path_hint`, plus Task 3); F5/G4 messages (Tasks 4-5); statements in `--help`, `docs/installing.md`, `docs/updating.md` match runs and transcripts name their release (Tasks 5-8); stderr asserted and README command run as written (Task 6, the stderr half already on `main`); each item fixed or recorded: all twelve are fixed or pinned, and nothing is left for the issue's `Out of Scope`.
- Open for you to check at the gate: J1 closed by wording (Global Constraints); the restore of a replaced symbolic link recreates the link, not a copy of its content.
