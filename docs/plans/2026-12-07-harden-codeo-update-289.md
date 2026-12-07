# Harden `codeo update` — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `codeo update` installs only what it verified, never runs a file from the current directory, gives up on a hung fetch, rolls back and exits 130 when Ctrl-C lands inside the final `mv`, and `--check` reports a missing or stale completion file; the help, man page and docs say what the code does (#289; F2, F3, F8, F9, F14–F19 of #262's QC).

**Architecture:** All code changes are in `cmd_update` and its helpers in the template `templates/containers/.devcontainer/codeo`, rendered to `.devcontainer/codeo` by `scripts/containers.sh --force`; the tests drive the rendered copy. Every download goes through one `fetch_curl` helper that holds the two timeouts. `SHA256SUMS` is fetched with its HTTP status read, so only a 404 means "none published". The plugin line reads the plugin registry itself with `jq` instead of running `codeo-root.sh`. `upd_swap` treats an interrupted `mv` as an interrupt. `--check` runs the already-identical installed `codeo` to compare the completions.

**Tech Stack:** bash 4.3+, `jq`, `curl`, the repository's `tests/*.test.sh` pattern (`tests/codeo-command.test.sh` and its `curl` and `mv` stubs).

**Spec:** none; the issue (`.codeo/289/issue.md`) and the answers to Q1–Q5 in `.codeo/289/plan.md` are the design.

## Global Constraints

- **Rendered files.** Edit only `templates/containers/.devcontainer/codeo` and `.../codeo.1`; never `.devcontainer/codeo` or `.devcontainer/codeo.1` by hand. After every edit to a template run `bash scripts/containers.sh --force` (CONTRIBUTING.md, *Editing a container template*); after editing `codeo.1` run `bash tools/man-embed.sh` first. The last task runs `bash scripts/containers.sh --stamp` once, so the revision moves once for the whole change.
- **No new variable.** The timeouts are two plain variables at the top of `codeo` (`fetch_connect_timeout=10`, `fetch_max_time=60`), not `CODEO_*` settings (`tests/env-docs.test.sh` would demand documentation). Tests shorten them by `sed` on a copy of `codeo`, as `adopt_command` already edits one.
- **Q1 A.** With `CODEO_RAW_URL` set, `SHA256SUMS` is not fetched and `update` prints `codeo: note: CODEO_RAW_URL is set; the downloads were not verified` (none under `-q`). Without it: 200 loads the sums; **404** is "none published" and keeps today's note (`this release publishes no SHA256SUMS; the downloads were not verified`; none for an adopted project); any other status, a timeout or any other `curl` failure refuses with `codeo: could not fetch SHA256SUMS: <HTTP 500 | timed out | curl exit N>; nothing changed`, exit 1, under `--check` too.
- **Q2 A.** The plugin line reads `$CODEO_ROOT`, else the `codeo@codeo` entries of `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json`, with the rule of `.devcontainer/scripts/codeo-root.sh` (first entry whose `projectPath` resolves to `$PWD` physically, else the first with no `projectPath`; an entry with no `installPath` never qualifies; the root must hold `scripts/lock.sh`). Nothing under `$PWD` is executed. The file `.devcontainer/scripts/codeo-root.sh` is only tested for existence, as the "this directory is a codeo project" signal; no `git` runs in the directory.
- **Q3 A.** `CHANGELOG.md` line 62 (v1.1.0) gets `codeo update --check` in place of `codeo --check`, a stated exception to "`CHANGELOG.md` is edited only by `tools/changelog.sh assemble`" (CONTRIBUTING.md:45) for correcting a released line; `changelog.d/289.md` records it. The v1.1.0 GitHub Release notes are not touched.
- **Q4 A.** `--check` compares the completions only when all eight downloaded files equal the installed ones; it then runs the installed `codeo` (identical to the release's) with `completion bash|zsh` into its staging directory and lists `Would install <shell> completion` for a missing or differing file. When any of the eight differs it exits 100 as before and does not list completions.
- **Q5 A.** `codeo home`, `issue` and `open`'s two `curl` calls (`.devcontainer/codeo:892`, `:916`) use `fetch_curl` too.
- **Interrupt model.** A `mv` that fails with status 130 or 143, or any failed `mv` while the INT/TERM trap has recorded a signal, is an interrupt: roll back, one line `codeo: interrupted; nothing was changed`, exit 130 or 143.
- **Not changed:** `home_clone` and `plugin_root` (they run scripts of the clone the engineer names), concurrent updates, signing, pre-release tags, symlinked installed scripts (the issue's Out of Scope). `docs/dev-environment-sbx-evaluation.md:466`'s `CODEO_RAW_URL=…/feat/…` command starts working again and needs no edit.
- **Invariants:** none configured for this project, so there is no invariants document to check against.
- **Documentation** (named per task): `docs/updating.md`, `.devcontainer/README.md`, the `update` help and `codeo.1`, `changelog.d/289.md`, `CHANGELOG.md` line 62. No wiki module is configured. Task 7 owns all of them.
- **Tests** run under `set -euo pipefail`: no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`). Plain bash, no Python (CONTRIBUTING.md): the hang is proved with the `curl` stub, not a socket. Each new case is added to the `cases=( … )` list at the end of `tests/codeo-command.test.sh`.
- **Proof of done.** The `shell` suite has no single-test `filter`, so each task is proved by `bash tests/run.sh codeo-command` (that file only; prints `all cases passed`, exit 0) plus, where a task touches them, the other files it names. Before the code of a task, the same command must fail with the case names the task lists. The last task runs `bash tests/run.sh`.
- **No shared environment** is configured: no task carries a lease marker. No task runs on the engineer's host.
- **Order:** code tasks 1–6 first, documentation in Task 7, render-and-prove in Task 8.

```mermaid
flowchart TD
    A[codeo update / --check] --> B{CODEO_RAW_URL set?}
    B -- yes --> N1[note: not verified; no SHA256SUMS fetch]
    B -- no --> C[fetch SHA256SUMS: status and curl exit]
    C -- 200 --> L[load sums; verify every file]
    C -- 404 --> N2[note: release publishes none; silent for an adopted project]
    C -- other status, timeout, curl error --> R[refuse: could not fetch SHA256SUMS; nothing changed]
    N1 --> D[download the eight files]
    N2 --> D
    L --> D
    D --> E{any file differs, or is not executable?}
    E -- yes --> F[--check: list, exit 100 / update: swap, 130 on interrupt]
    E -- no --> G{--check?}
    G -- no --> H[write missing or stale completions]
    G -- yes --> I{completion missing or stale?}
    I -- yes --> J[Would install ...; exit 100]
    I -- no --> K[already the newest; exit 0]
```

## Review Focus

- A `500`, a `curl` failure and a timeout on `SHA256SUMS` refuse; `404` proceeds with the note; `CODEO_RAW_URL` never fetches it (Task 2).
- A `codeo-root.sh` in the current directory is not run by `update` or `update --check`, and the plugin line still answers as `codeo-root.sh` would (Task 3).
- An interrupt at every one of the eight `mv`s leaves every installed file unchanged and exits 130 (Task 4).
- `--check` is still read-only: the completion run writes only under its staging directory (Task 5).
- `-q` prints nothing at all for completion notes; a fixture "current" host now has current completions, so the existing "exit 0 when current" cases stay meaningful (Tasks 5, 6).

---

### Task 1: One `curl` helper with timeouts

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (constants near the top; `fetch_curl` before `upd_fetch`; `upd_fetch` at the current line 2143; the two calls at 892 and 916)
- Test: `tests/codeo-command.test.sh` (the `curl` stub in `update_setup`; new cases `t_every_fetch_has_timeouts`, `t_update_hung_fetch_ends_within_the_timeout`)

**Interfaces:**
- Produces: `fetch_curl <curl args…>` — runs `curl --connect-timeout "$fetch_connect_timeout" --max-time "$fetch_max_time" "$@"`; the two variables are set at the top of `codeo` to 10 and 60.
- The `curl` stub learns: (a) a file `hang_<name>` in `$cm_dir` makes it sleep for its `--max-time` argument (300 s when none was given) and exit 28, as `curl` does; (b) nothing else changes yet.

- [ ] **Step 1: Write the failing tests.**
  - `t_every_fetch_has_timeouts`: `update_setup`, run `update`, and `codeo home` with no scripts in `$cm_home` (the path that downloads at line 892; read `t_home_downloads_*` cases for the setup), then require that every line `curl …` in `$cm_dir/calls` contains `--connect-timeout 10` and `--max-time 60`.
  - `t_update_hung_fetch_ends_within_the_timeout`: `update_setup`; copy `$cm_dir/inst/codeo` to itself with `sed` setting `fetch_connect_timeout=1` and `fetch_max_time=2`; `touch "$cm_dir/hang_codeo-pool.sh"`; run `update` under `timeout 30` (the absolute `timeout`, found with `command -v` before `cm_run`; the stub's PATH has none). Require exit 1, a stderr line `codeo: could not download …codeo-pool.sh; nothing changed`, the installed files unchanged (`update_snapshot`), and an elapsed `SECONDS` under 15.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh codeo-command`. Expected: exit 1; `FAIL t_every_fetch_has_timeouts` (a call without the flags) and `FAIL t_update_hung_fetch_ends_within_the_timeout` (the stub sleeps 300 s because no `--max-time` arrives, so `timeout` kills it: exit 124).
- [ ] **Step 3: Implement.** Add the two variables and `fetch_curl`, with a comment that every download goes through it; make `upd_fetch` and the two other `curl` calls use it, keeping `-fsSL -o … 2>/dev/null`. Render: `bash scripts/containers.sh --force`.
- [ ] **Step 4: Run to see them pass.** Run: `bash tests/run.sh codeo-command`. Expected: `all cases passed`, exit 0.
- [ ] **Step 5: Commit** the template, `.devcontainer/codeo` and the test with `fix: give every codeo download a connect and a total timeout (#289)`.

### Task 2: Only a 404 means "no SHA256SUMS"

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`cmd_update`'s `SHA256SUMS` block; new `upd_fetch_sums`)
- Test: `tests/codeo-command.test.sh` (the `curl` stub; `t_update_no_sums_is_one_note`, `t_update_adopted_project_without_sums_is_silent`; new cases)

**Interfaces:**
- Produces: `upd_fetch_sums` — downloads `$upd_base/SHA256SUMS` to `$upd_tmp/SHA256SUMS` with `fetch_curl -sSL -o … -w '%{http_code}'` (no `-f`), and returns 0 loaded, 1 none published (404; the stray body is removed), dying with the refusal above otherwise.
- The `curl` stub learns: `status_<name>` in `$cm_dir` holds an HTTP status; when `-w` is among the arguments the stub prints the status (default `200`) after writing the body, writes no body for a status other than 200, and `exit_<name>` holds an exit code the stub returns instead (28 for a timeout). The existing `fail` file keeps meaning "exit 22 for a `-f` call".

- [ ] **Step 1: Update and write the failing tests.**
  - `t_update_no_sums_is_one_note` and `t_update_adopted_project_without_sums_is_silent` serve a **404** (`echo 404 >"$cm_dir/status_SHA256SUMS"`) instead of `echo SHA256SUMS >"$cm_dir/fail"`; same expectations (the note once; silence for the adopted project).
  - New `t_update_sums_fetch_failure_refuses`: for each of `500` (status), timeout (`echo 28 >"$cm_dir/exit_SHA256SUMS"`) and `curl exit 6` (`exit_… 6`): run `update`, require exit 1, one stderr line `codeo: could not fetch SHA256SUMS: HTTP 500; nothing changed` (`timed out`; `curl exit 6`), `update_snapshot` unchanged, no `.update.*` left, and no download of any of the eight files (`calls` has no other `curl` line). The same under `--check` (exit 1, not 100).
  - New `t_update_raw_url_skips_the_sums`: with `CODEO_RAW_URL=https://example.test/x/` and a `body_SHA256SUMS` that would refuse (a wrong hash), `update` succeeds, `calls` has no `SHA256SUMS` fetch, stderr is exactly the `CODEO_RAW_URL is set` note; with `-q` stderr is empty.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh codeo-command`. Expected: exit 1; `FAIL t_update_sums_fetch_failure_refuses` (the update installs), `FAIL t_update_raw_url_skips_the_sums` (a mismatch refusal or a fetch), and the two updated cases pass already.
- [ ] **Step 3: Implement.** In `cmd_update`: `if [[ -n "${CODEO_RAW_URL:-}" ]]; then upd_note "CODEO_RAW_URL is set; …"; elif upd_fetch_sums; then upd_sums_load; else [[ branch mode ]] || upd_note "this release publishes no SHA256SUMS; …"; fi`. Render: `bash scripts/containers.sh --force`.
- [ ] **Step 4: Run to see them pass.** Run: `bash tests/run.sh codeo-command`. Expected: `all cases passed`, exit 0.
- [ ] **Step 5: Commit** with `fix: codeo update refuses unless SHA256SUMS is a 200 or a 404; CODEO_RAW_URL skips it with a note (#289)`.

### Task 3: The plugin line never runs a file from the current directory

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`upd_plugin_line`; new `upd_plugin_root`)
- Test: `tests/codeo-command.test.sh` (`skew_project`; new cases)

**Interfaces:**
- Produces: `upd_plugin_root` — prints the installed plugin root or nothing, by the rule in Global Constraints (Q2 A); needs `jq` (nothing without it, as today).

- [ ] **Step 1: Write the failing tests.**
  - `skew_project` stops writing a `codeo-root.sh` stub that prints the plugin root; it writes a `codeo-root.sh` that only touches `$cm_dir/ran` when run (the "is a project" file) and sets the root through `CODEO_ROOT="$cm_dir/plug"`, with `$cm_dir/plug/scripts/lock.sh` created; `cm_run` already passes `CODEO_ROOT`. The existing `t_update_skew_line` and `t_check_skew_line_is_last` keep their expectations.
  - New `t_update_never_runs_the_projects_root_script`: after `skew_project`, `update` and `update --check` (variants: with the registry route and with `CODEO_ROOT`) leave `$cm_dir/ran` absent, and the skew line is still printed.
  - New `t_plugin_root_matches_codeo_root_sh`: a project directory that is a real git clone (`git init`, with the real `.devcontainer/scripts/codeo-root.sh` copied in), a registry file at `$cm_dir/h/.claude/plugins/installed_plugins.json` and plugin directories with distinct versions. For each of: (a) an entry whose `projectPath` is the project; (b) the same entry with a trailing slash; (c) only another project's entry; (d) only an entry with no `projectPath`; (e) (a) and (d) together; (f) an entry with no `installPath`; (g) `CODEO_ROOT` set to a good root; (h) `CODEO_ROOT` set to a directory without `scripts/lock.sh`. The test runs the real `codeo-root.sh` in the project (`env -i HOME="$cm_dir/h" PATH=/usr/bin:/bin bash …`; its output is the root, or it fails) and `codeo update` from it (`cm_cwd`), and requires the plugin version in the `update` line to be the version of the root the script printed, or no plugin clause when the script failed. The real `git` is on that path; the `update` run keeps the stub `git` (the plugin root code runs none).
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh codeo-command`. Expected: exit 1; `FAIL t_update_never_runs_the_projects_root_script` (`ran` exists) and, for the reworked `skew_project`, `FAIL t_update_skew_line`, `FAIL t_check_skew_line_is_last` (no installed-plugin clause, since the old code finds the root through the stub script only).
- [ ] **Step 3: Implement** `upd_plugin_root` and use it in `upd_plugin_line` in place of the `bash .devcontainer/scripts/codeo-root.sh` call; keep the `[[ -f .devcontainer/scripts/codeo-root.sh ]]` test as the signal. A comment names `.devcontainer/scripts/codeo-root.sh` as the rule it repeats and the test that keeps them equal. Render: `bash scripts/containers.sh --force`.
- [ ] **Step 4: Run to see them pass.** Run: `bash tests/run.sh codeo-command`. Expected: `all cases passed`, exit 0.
- [ ] **Step 5: Commit** with `fix: codeo update reads the plugin registry instead of running the project's codeo-root.sh (#289)`.

### Task 4: Ctrl-C inside the final `mv` exits 130

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`upd_swap`'s move loop)
- Test: `tests/codeo-command.test.sh` (the `mv` stub; new case `t_update_interrupt_inside_mv_changes_nothing`)

**Interfaces:**
- The `mv` stub learns `mv_int_at`: a call number; on that call it signals its parent with INT and exits 130 **without moving**, as a Ctrl-C that kills `mv` does.

- [ ] **Step 1: Write the failing test.** For `n` in 1..8 (as `t_update_signal_during_swap_changes_nothing`): `update_setup`, `echo "$n" >"$cm_dir/mv_int_at"`, `update`; require exit 130, stderr exactly `codeo: interrupted; nothing was changed`, one line, `update_snapshot` unchanged, no leftovers. One more run with TERM (`mv_int_at` with the signal name in the file's second word, as `mv_sig_at` does) at call 3: exit 143.
- [ ] **Step 2: Run to see it fail.** Run: `bash tests/run.sh codeo-command`. Expected: exit 1; `FAIL t_update_interrupt_inside_mv_changes_nothing`: `INT in mv 1: exit 1, want 130`, stderr `codeo: update failed: codeo-container.sh could not be installed; nothing was changed`.
- [ ] **Step 3: Implement.** In the `else` of the `if mv -f …` in `upd_swap`: take `rc=$?`; when `rc` is 130 or 143 set `upd_sig=${upd_sig:-$rc}`; when `upd_sig` is non-empty add the index to `moved` (so the backup of the interrupted file is put back too) and fall through to the existing `[[ -z "$upd_sig" ]] || upd_undo "interrupted; nothing was changed" "$upd_sig"`; otherwise the two existing branches (a failed man page is a note, any other file is the "could not be installed" refusal). Render: `bash scripts/containers.sh --force`.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh codeo-command`. Expected: `all cases passed`, exit 0 (the existing `t_update_failure_at_any_mv_changes_nothing` still gives exit 1 for a plain failure).
- [ ] **Step 5: Commit** with `fix: a Ctrl-C inside the last mv of codeo update rolls back and exits 130 (#289)`.

### Task 5: `--check` reports a missing or stale completion

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`upd_completions` split; the `gets -eq 0` branch of `cmd_update`)
- Test: `tests/codeo-command.test.sh` (`update_same_everything`; `t_check_exits_0_when_current` and neighbours; new cases)

**Interfaces:**
- Produces: `upd_comp_stale <shell> <codeo-path>` — generates the completion into `$upd_tmp` exactly as `upd_completions` does (`CODEO_NO_MAN_PAGE=1`, non-empty, first line `#`), and returns 0 when the target file is missing or differs, 1 when identical or when it cannot be generated (the existing note is printed once). `upd_completions` uses it for its write loop, so both go through one generator.
- `--check` output when the eight files are identical and a completion is stale: one `Would install <shell> completion` line per stale shell, then `codeo v<ver> (files refreshed)`, then `1 file would change; run codeo update` (`N files …`), then the plugin line, exit 100.

- [ ] **Step 1: Write the failing tests.**
  - `update_same_everything` also writes the two completion files, by running the installed copy: `CODEO_NO_MAN_PAGE=1 HOME="$cm_dir/h" "$cm_dir/inst/codeo" completion bash >…` and `zsh` into the paths `update_comp_bash`/`update_comp_zsh` name, mode 644, so a "current" host is current. The existing `t_check_exits_0_when_current`, `t_check_adopted_project`, `t_check_man_page_problem_is_a_note`, `t_check_quiet_is_exit_code_only` and the cases built on `check_setup` keep their expectations.
  - New `t_check_missing_completion_is_a_change`: from `check_setup`, remove the bash completion → `--check` and `--dry-run` exit 100; stdout exactly `Would install bash completion`, `codeo v<old> (files refreshed)`, `1 file would change; run codeo update`; stderr empty; `check_listing` unchanged; `expect_check_clean`.
  - New `t_check_stale_completion_is_a_change`: write `# stale` into the zsh file; same, for zsh. Both stale: `2 files would change`.
  - New `t_check_completion_not_listed_when_a_file_differs`: a differing script and a missing completion → exit 100, `1 file would change` (the script), no `completion` in stdout, no `completion` call in `calls`.
  - New `t_check_quiet_completion_exit_code`: missing completion with `-q` → exit 100, no output.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh codeo-command`. Expected: exit 1; `FAIL t_check_missing_completion_is_a_change` (exit 0 and `codeo is already the newest version`) and the stale case alike; the others pass.
- [ ] **Step 3: Implement** `upd_comp_stale`, refactor `upd_completions` onto it, and in the `gets -eq 0` branch, under `upd_check`, collect the stale shells (with `HOME` unset: the existing note, nothing stale), print the lines above and `exit "$UPD_AVAILABLE"`; with none stale keep today's output. Render: `bash scripts/containers.sh --force`.
- [ ] **Step 4: Run to see them pass.** Run: `bash tests/run.sh codeo-command`. Expected: `all cases passed`, exit 0.
- [ ] **Step 5: Commit** with `fix: codeo update --check reports a missing or stale completion as a change (#289)`.

### Task 6: The smaller F16 and F19 items

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`upd_comp_note`, the HOME-unset completion note, `upd_undo`, `upd_man_note`, the `cmp` loop in `cmd_update`)
- Test: `tests/codeo-command.test.sh` (`t_update_completion_*`, `t_update_rollback_failure_names_files`, `t_check_man_page_problem_is_a_note`; new cases)

- [ ] **Step 1: Write the failing tests.**
  - `t_update_quiet_silences_completion_notes`: with a `codeo` body whose `completion` fails (as `t_update_completion_failure_keeps_the_update_successful` sets up) and with `HOME` unset (as `t_update_completion_home_unset`), `update -q` has empty stderr and exit 0; without `-q` the notes stay.
  - `t_update_rollback_failure_names_files` expects `codeo-sandbox.sh is new, codeo-container.sh, codeo-host.sh, codeo-track.sh, codeo-serve.sh, codeo-pool.sh, codeo.1, codeo are still old; run codeo update again to finish`; new `t_update_rollback_failure_one_each`: a run whose rollback can restore all but one file where one file is still old (two moves failing so that one is new and one old) reads `X is new, Y is still old`.
  - `t_check_man_page_problem_is_a_note` expects `…; the man page would not be updated` under `--check` (and `was not updated` stays for `update`: `expect_man_note` unchanged).
  - New `t_update_non_executable_identical_script_is_installed`: an installed script identical to the download but mode 644 → `--check` lists it `Would get:N`, exit 100; `update` prints `Get:N`, and the installed file is mode 755 afterwards. An identical man page (mode 644) stays a `Hit`.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh codeo-command`. Expected: exit 1; the four above fail (`-q` prints the notes; `are new`; `was not updated`; `Hit`).
- [ ] **Step 3: Implement.** `upd_comp_note` and the HOME-unset note go through `upd_note` (silent under `-q`); `upd_undo` words the two lists with a small `upd_be <n>` (`is` for 1, else `are`); `upd_man_note` ends `would not be updated` when `upd_check` is set; the identical test becomes `cmp -s … && { [[ $name == codeo.1 || -x $inst ]]; }`. Render: `bash scripts/containers.sh --force`.
- [ ] **Step 4: Run to see them pass.** Run: `bash tests/run.sh codeo-command`. Expected: `all cases passed`, exit 0.
- [ ] **Step 5: Commit** with `fix: codeo update -q silences completion notes, one-file rollback wording, executable check, --check man note (#289)`.

### Task 7: Documentation and the changelog

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (the `update` help text, lines 611–680), `templates/containers/.devcontainer/codeo.1`, `docs/updating.md`, `.devcontainer/README.md`, `CHANGELOG.md` (line 62)
- Create: `changelog.d/289.md`
- Test: `tests/manpage.test.sh`, `tests/codeo-help.test.sh`, `tests/man-embed.test.sh`, `tests/links.test.sh`, `tests/codeo-command.test.sh`

**What each says afterwards** (the *why* stays in this plan; pages describe what the system does):

- **Help and `codeo.1`** (`update`): DESCRIPTION says releases, `--version` and "a host ahead of the latest release" apply "in codeo's own repository", and an adopted project follows its base branch with no releases; names the `SHA256SUMS` rule (only a 404 means none; `CODEO_RAW_URL` skips verification, with a note), the 10 s connect and 60 s total timeouts, and that `--check` also reports a missing or differing completion when the eight files are identical. EXIT STATUS: 1 adds "`SHA256SUMS` that cannot be fetched"; 100 says "a newer release, the same version with a differing file, a missing or differing completion, or (in codeo's own repository) a host ahead of the latest release"; 130/143 unchanged. ENVIRONMENT: `CODEO_RAW_URL` "the whole base URL … ; no release is looked up and `SHA256SUMS` is not checked"; `CODEO_REPO_URL` "the git repository the release tags are read from; the files come from kbajpai/codeo at that tag".
- **`docs/updating.md`:** line 144 loses the fragment (`… and its man page `codeo.1`.`); line 185's "A host that was installed from `main` …" and line 187's "a host ahead of the latest release" are scoped to codeo's own repository with one sentence for an adopted project; line 187 adds the completion condition and the "only when the eight files are identical" sentence; the `-q` paragraph says the completion notes are silenced too; the `SHA256SUMS` paragraph (208) is rewritten to the 200/404/other rule and the `CODEO_RAW_URL` skip; the all-or-nothing paragraph (210) says an interrupt at any point, including inside a move, restores everything and exits 130; the plugin-line paragraph (212) says it reads the plugin registry and never runs a script of the project; the `CODEO_RAW_URL`/`CODEO_REPO_URL` sentence (218) states both; the flowchart (line ~150) follows the diagram in this plan's Global Constraints section; the fetch timeouts get one sentence under *When an update fails*.
- **`.devcontainer/README.md`:** lines 224, 237, 275, 284–285 follow the same scoping and the two variables' text.
- **`CHANGELOG.md` line 62:** `codeo --check` → `codeo update --check`, nothing else.
- **`changelog.d/289.md`:** header `Safe to bump mid-workflow: yes`, then bullets (each ending `(#289)`): `SHA256SUMS` only 404 is "none", other failures refuse, `CODEO_RAW_URL` skips it with a note; the plugin line no longer runs a file from the current directory; every download has timeouts; an interrupt inside the last `mv` exits 130; `--check` reports completions; `-q` silences completion notes and the other small items; the corrected v1.1.0 line.

- [ ] **Step 1: Write the failing check.** `bash tests/run.sh codeo-command` has no case for prose, so add `t_update_help_scopes_releases_to_codeos_own_repository` (the `update` help contains `in codeo's own repository` before `--version`, `CODEO_RAW_URL` and `SHA256SUMS is not checked`, `completion`). Expected failure before the edit: that case.
- [ ] **Step 2: Run to see it fail.** Run: `bash tests/run.sh codeo-command`. Expected: exit 1; `FAIL t_update_help_scopes_releases_to_codeos_own_repository`.
- [ ] **Step 3: Edit** the help text and `codeo.1` in the templates, then `bash tools/man-embed.sh`, then `bash scripts/containers.sh --force`; edit the three docs and write `changelog.d/289.md`. A Mermaid diagram that changes is the one in `docs/updating.md`.
- [ ] **Step 4: Prove.** Run: `bash tests/run.sh codeo-command && bash tests/run.sh manpage && bash tests/run.sh codeo-help && bash tests/run.sh man-embed && bash tests/run.sh links && bash tests/run.sh changelog`. Expected: each prints `all cases passed`, exit 0. Also `grep -c 'the files it downloaded' docs/updating.md` prints `0` and `grep -c 'codeo --check' CHANGELOG.md` prints `0`.
- [ ] **Step 5: Commit** with `docs: codeo update — checksums, timeouts, completions in --check, releases scoped to codeo's own repository (#289)`.

### Task 8: Stamp, render and the whole suite

**Files:**
- Modify (generated): `templates/containers.manifest`, the stamps in `templates/containers/.devcontainer/codeo` and `codeo.1`, `.devcontainer/codeo`, `.devcontainer/codeo.1`

- [ ] **Step 1: Run to see what is out of date.** Run: `bash tests/run.sh template-manifest`. Expected: exit 1, naming the two templates changed without a new revision.
- [ ] **Step 2: Stamp and render.** Run: `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force`. Expected: exit 0 each; `git status --short` shows only the files in the Footprint.
- [ ] **Step 3: Prove.** Run: `bash scripts/containers.sh --check && bash tools/man-embed.sh --check && bash tests/run.sh`. Expected: no `containers:` line other than `ok`, `tools/man-embed.sh --check` exits 0, and the last line is `all cases passed` with exit 0.
- [ ] **Step 4: Acceptance walk.** For each acceptance criterion of the issue, name the case that proves it in `implement.md`: 404/500/timeout (Task 2), no execution of the cwd script (Task 3), hang ends (Task 1), `mv` signal 130 (Task 4), `--check` 100 for a completion (Task 5), the two wording defects (Task 7: the two `grep -c` lines), `CODEO_RAW_URL` documentation (Task 7), the suite (this task).
- [ ] **Step 5: Commit** the stamps, manifest and rendered files with `chore: stamp and render the codeo template after #289`.
