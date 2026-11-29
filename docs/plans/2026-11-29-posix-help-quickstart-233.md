# POSIX-like help, a man page and a quick start Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `codeo` and the host scripts it wraps answer `-h`/`--help` and `help <command>` the way a POSIX tool does (stdout, exit 0, seven fixed sections), ship a `codeo(1)` man page that `codeo update` refreshes, and add `docs/quickstart.md` from a bare host to a running `codeo home`.

**Architecture:** Each tool keeps its help text in itself, as a `help_text` function of heredocs under one fixed layout, checked before any argument validation or side effect, so help never touches the network, Docker or `$CODEO_HOME`. Usage errors shrink to a usage line plus a "Try … --help" line on stderr, exit 2. The man page is a hand-written roff file, `.devcontainer/codeo.1`, installed by the install line and fetched by `codeo update` as a sixth, non-fatal download; tests compare it with the help text so the two cannot drift. Every host file exists twice (live and under `templates/containers/`), and `scripts/containers.sh --check` is the proof the pair still match.

**Tech Stack:** bash (3.2-clean for `codeo-container.sh`, `codeo-host.sh`, `codeo-track.sh` and `install.sh`'s pre-guard part; 4.3 for `codeo` and `codeo-sandbox.sh`), roff man macros, Markdown with Mermaid, the shell tests under `tests/`.

**Spec:** `.codeo/233/issue.md` (the issue's Q1-Q6) and `.codeo/233/plan.md` (this plan's Q1-Q5, all answered "go with your picks"). No separate reference doc: the decisions are the ones below.

## Global Constraints

- **Invariants:** the project configures none (`.invariants` is unset), so there is nothing to check this plan against.
- **No shared environment:** `.environment.resource` is unset; no task carries `Needs lease:`. The lock's `host` is `container`, so the one task the engineer runs on their own machine (Task 17) carries `Runs on: the engineer's host`.
- **Proofs:** the `shell` suite has no single-test filter (no `filter` in `.codeo/config.json`), so a task's proof is the test file it writes or extends, run with `bash`, which must end `all cases passed`; Tasks 1, 8 and 18 also run the whole suite, `bash tests/run.sh`. A task that edits a host file also runs `bash scripts/containers.sh --check`, which must exit 0: it renders `templates/containers/` and compares each managed file with the live one.
- **The help layout** (every tool, every command): seven headings, exactly `NAME`, `SYNOPSIS`, `DESCRIPTION`, `OPTIONS`, `EXIT STATUS`, `ENVIRONMENT`, `EXAMPLES`, each alone on a line at column 0, in that order, each followed by text indented two spaces, one blank line between sections. `ENVIRONMENT` says `  none` where there is none. `-h, --help` is listed under `OPTIONS`. Printed to stdout, exit 0, nothing on stderr, no call to `docker`, `sbx`, `git`, `gh`, `curl` or `claude`, and no read of `$CODEO_HOME`.
- **`--help` anywhere** among a command's arguments, before a `--`, prints that command's help and exits 0, before any argument is validated. After a `--` an argument that begins with `-` is a usage error (no positional of any tool begins with `-`), so `codeo rm 5 -- --help` exits 2. A lone `--` is otherwise dropped.
- **Usage errors:** exit 2, nothing on stdout, stderr = the usage (`usage: <tool> …`, the called command's own synopsis line when one was named) then `Try '<tool> --help' for more information.`; when a message is given it stays the last stderr line. `codeo-container.sh` keeps `usage: codeo-container.sh home` as a substring of its usage (`tests/cmd-mode.test.sh` pins it).
- **Behaviour is unchanged:** no command changes what it does, and exit 2 for a usage error stays. Only text and the new `-h`/`help <command>`/`--` forms change.
- **Two copies:** `.devcontainer/codeo`, `codeo-container.sh`, `codeo-host.sh`, `codeo-track.sh`, `.sbx/codeo-sandbox.sh` and the new `.devcontainer/codeo.1` each have a copy under `templates/containers/` that differs only by `@CODENAME@` (for `codeo-<N>`, `~/codeo`, `codeo-home`), `@REPO_SLUG@` (for `kbajpai/codeo`) and `@BASE_BRANCH@` (for `main`). The command name `codeo`, the `codeo-container.sh` style script names and every `CODEO_*` name stay literal. `codeo-host.sh` is byte-identical to its template. Every edit is made in both, in the same task.
- **`codeo-host.sh`'s no-network rule:** `tests/host.test.sh` fails when a non-comment line contains `curl`, `wget`, `dig` or `nslookup`; its help text, which is non-comment lines, avoids those words.
- **Versions:** `CODEO_VERSION` stays `1.0.12` (the release is #234). The man page's `.TH` line reads `codeo 1.0.12`; a test ties it to `CODEO_VERSION`, and the release checklist's step 6 names it.
- **Man page install directory:** `$HOME/.local/share/man/man1`, the directory `man` derives from a `PATH` that holds `~/.local/bin`. Plan Q1's option A said "honouring `$XDG_DATA_HOME`"; that is dropped, because `man` does not consult it and the install line could not honour it either.
- **Footprint against other workflows:** `#220` (Q5: proceed and coordinate) changes `tests/codeo-command.test.sh`, `tests/install.test.sh`, `tests/sandbox.test.sh` and `tests/cmd-mode.test.sh`. Start each round with `git merge origin/main`, keep edits to those four files to the cases a task names, and put every new case in a new file (`tests/codeo-help.test.sh`, `tests/script-help.test.sh`, `tests/manpage.test.sh`, `tests/quickstart.test.sh`). `#198` shares no file.
- **No skill is touched** (`skills/**` is not in any task), so the change takes no `skill:` lease.
- **Documentation:** this change moves `.devcontainer/README.md`, `README.md`, `.sbx/README.md`, `docs/container-templates.md`, `docs/home-checkout.md`, `docs/release-checklist.md` and adds `docs/quickstart.md` and `changelog.d/233.md`; Tasks 9-16 own them, one task per page. There is no wiki module.
- **Ordering:** build order is the dependency order: code (1-8), then the guide and the pages (9-16), then the host check and the full run (17-18).

## Review Focus

- `codeo rm 5 -- --help`, `codeo default sandbox -- --force`: exit 2, nothing run (after `--` everything is a positional).
- `codeo issue 5 --help` when `~/codeo` is a git checkout, `HOME` is unset or `CODEO_HOME` points nowhere: still exit 0 (help never calls `home_dir`, `ensure_home` or `curl`).
- `codeo update` when `codeo.1` is a 404, empty, or not roff: the scripts and `codeo` are installed, one `codeo: note:` line explains, exit 0, no man page written; a failed script download still changes nothing, man page included.
- A project's rendered man page and help: no `@…@` placeholder survives (`scripts/containers.sh` renders them with `perl`; a missed one prints `@CODENAME@-<N>` to a user).
- `install.sh --help` with `jq`, `gh` and `claude` missing and bash 3.2: exit 0, sectioned, before the prerequisite check.
- A flag written `\-\-rebuild` in roff but `--rebuild` in the help: the drift test normalises roff escapes, so it neither misses a flag nor reports a false one.

## File Structure

| File | Change |
|---|---|
| `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo` | `wants_help`, `strip_dashdash`, `short_usage`, `help_text`, `cmd_help [<command>]`; `main` dispatch; `cmd_update` and its man page step |
| `.devcontainer/codeo-container.sh`, `.sbx/codeo-sandbox.sh`, `.devcontainer/codeo-host.sh`, `.devcontainer/codeo-track.sh` and their templates | each: `-h`/`--help`, `--`, `help_text`, short usage with the "Try" line |
| `install.sh` | sectioned `--help` on stdout, `--` |
| `.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo.1` | new: the `codeo(1)` page |
| `scripts/containers.sh` | header comment only: the managed list names `codeo.1` |
| `tests/fixtures/help-harness.sh` | new: stubs and `h_run`, shared by the new tests |
| `tests/codeo-help.test.sh`, `tests/script-help.test.sh`, `tests/manpage.test.sh`, `tests/quickstart.test.sh` | new |
| `tests/codeo-command.test.sh`, `tests/cmd-mode.test.sh`, `tests/sandbox.test.sh`, `tests/install.test.sh`, `tests/readme.test.sh` | the cases that pin the old help, usage and update text |
| `docs/quickstart.md` | new |
| `.devcontainer/README.md`, `README.md`, `.sbx/README.md`, `docs/container-templates.md`, `docs/home-checkout.md`, `docs/release-checklist.md`, `changelog.d/233.md` | Tasks 10-16 |

```mermaid
flowchart TD
    A["codeo args"] --> B{first word}
    B -- none --> U["short usage, exit 2"]
    B -- "help | -h | --help" --> H["help [command] to stdout, exit 0"]
    B -- "--version | -v" --> V["codeo version, exit 0"]
    B -- known command --> D{"--help or -h before any --?"}
    B -- other --> U
    D -- yes --> HC["that command's help to stdout, exit 0, nothing run"]
    D -- no --> E{"after --: any argument starting with - ?"}
    E -- yes --> U
    E -- no --> F["validate arguments"]
    F -- bad --> U
    F -- ok --> G["run the command"]
```

```mermaid
sequenceDiagram
    participant U as codeo update
    participant R as raw URL
    participant T as $CODEO_HOME/.update.*
    U->>R: download 4 scripts and codeo (each non-empty, starts #!)
    U->>R: download .devcontainer/codeo.1
    alt man page missing, empty or not roff
        U-->>U: note on stderr, no man page written
    end
    U->>T: all downloads in a fresh directory
    U->>U: install the 4 scripts to $CODEO_HOME
    U->>U: install codeo.1 to ~/.local/share/man/man1 (note on failure)
    U->>U: replace codeo last, atomically
```

---

### Task 1: The help framework in `codeo`, the overview and `codeo help`

**Files:**
- Create: `tests/fixtures/help-harness.sh`, `tests/codeo-help.test.sh`
- Modify: `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo`, `tests/codeo-command.test.sh`

**Interfaces:**
- Produces, in `tests/fixtures/help-harness.sh` (sourced, never run): `h_setup` (scratch dir `$h_dir`, stub `docker sbx git gh curl claude flock jq` in `$h_dir/bin` that append `"${0##*/} $*"` to `$h_dir/calls` and exit 1, `HOME=$h_dir/home`), `h_run <script-path> [args…]` (runs `bash <script-path> args` under `env -i HOME=$h_dir/home PATH=$h_dir/bin:/usr/bin:/bin CODEO_HOME=$h_dir/codeo`, sets `h_status`, `h_out`, `h_err`), `h_headings <text>` (prints the column-0 all-uppercase lines of `<text>`), `h_fail <case> <message>` (counts a failure), `h_finish` (prints `all cases passed` or exits 1).
- Produces, in `codeo`: `wants_help "$@"` (0 when `-h` or `--help` appears before any `--`), `strip_dashdash "$@"` (sets array `ARGS`: the arguments with the first `--` dropped; calls `usage` when an argument after it begins with `-`), `short_usage [<message>]` (replaces `usage`'s body: stderr gets `usage: codeo <command> [args]`, or the called command's synopsis line when the global `cur_cmd` is set, then `Try 'codeo --help' for more information.`, then the message when given; exit 2), `help_text <name>` (prints the help of `overview` or a command to stdout), `cmd_help [<command>]`.

- [ ] **Step 1: Write the failing tests** in `tests/codeo-help.test.sh` (sources the harness; a `cases=(…)` array and a loop, as the other test files do):
  - `case_overview_forms_agree`: `--help`, `-h` and `help` each give status 0, empty stderr, empty `calls`, identical stdout; `h_headings` of it equals the seven headings in order; the stdout names every command (`home issue shell open list rm go done default update help`) and `--version`.
  - `case_overview_has_the_path_hint_only_when_off_path`: with `$HOME/.local/bin` not on `PATH` the stdout ends with the line `export PATH="$HOME/.local/bin:$PATH"` (as `t_help_lists_commands` expects today); with it on `PATH` there is no such line. A command's own help (Task 2) never has it.
  - `case_help_about_help`: `help help` and `help --help` print a help whose `NAME` line is `  codeo help - show help for codeo or one of its commands`.
  - `case_help_needs_nothing`: `--help` exits 0 with `HOME` unset, with `CODEO_HOME` set to a directory holding a `.git`, and with `$h_dir/codeo` absent; `calls` stays empty.
  - `case_dashdash`: `default -- sandbox` exits 0 and `default` then prints `sandbox`; `default sandbox -- --force` and `default -- --help` exit 2.
  - `case_usage_is_short`: for `""` (no argument), `frob`, `help frob`, `frob --help`, `help rm extra`, `--help rm`, `--version x`: status 2, empty stdout, stderr exactly two lines, `usage: codeo <command> [args]` then `Try 'codeo --help' for more information.`.
  - `case_every_variable_is_documented`: every `CODEO_[A-Z_]+` the script reads (`grep -oE '\$\{?CODEO_[A-Z_]+' .devcontainer/codeo`, minus `CODEO_VERSION`) appears in the overview's `ENVIRONMENT` section.
  - `case_every_command_has_a_page_of_help`: the labels of `main`'s `case` (`grep -oE '^ +[a-z|-]+\) cmd_'`) equal the command list above plus `version`, so a command added without help text fails here.
- [ ] **Step 2: Run to verify it fails**

Run: `bash tests/codeo-help.test.sh`
Expected: FAIL (the cases above report, e.g. `FAIL case_overview_forms_agree: --help gave status 0 but two sections are missing`), and the file ends with a non-zero exit.
- [ ] **Step 3: Write `tests/fixtures/help-harness.sh`** to the interface above.
- [ ] **Step 4: Implement the framework in `.devcontainer/codeo`.** `main` sets `cur_cmd=<command>`, and for every command except `help`, `-h`, `--help`, `--version`, `-v` first calls `wants_help "$@"` (then `help_text "$cur_cmd"`, exit 0) and then `strip_dashdash "$@"` before the `cmd_*` call, which receives `"${ARGS[@]}"` (bash 4.3: an empty array under `set -u` is an error before 4.4, so expand it as `${ARGS[@]+"${ARGS[@]}"}`). `help|-h|--help` as the first word: no further argument gives the overview; `help <command>` gives that command's help, `help <unknown>` or more than one argument is `short_usage`. `help_text overview` and `help_text help` are the two texts this task writes (layout in Global Constraints; the overview's `DESCRIPTION` lists the eleven commands with the summaries `codeo help` prints today, and its `ENVIRONMENT` lists `CODEO_HOME`, `CODEO_RAW_URL`, `CODEO_REPO_URL`, `CODEO_TRACK`, `CODEO_CONTEXT`, `CODEO_SBX`, `CODEO_SBX_IMAGE`, `CODEO_HOME_CLONE`); the other ten names return the placeholder text Task 2 replaces, so the dispatch compiles. The PATH hint moves after the overview only. Update the header comment: "add a command by writing `cmd_<name>`, its `help_text` entry and its dispatch label."
- [ ] **Step 5: Mirror it into `templates/containers/.devcontainer/codeo`**, then run `bash scripts/containers.sh --check`; it must exit 0.
- [ ] **Step 6: Update the pinned old text in `tests/codeo-command.test.sh`:** `t_help_lists_commands` (the words, the PATH line and `warns on stderr`/`exits 1` now come from the overview: keep the first two, drop the third), and rewrite `t_help_names_kind_flags`, `t_usage_and_help_list_yes`, `t_usage_and_help_list_go_and_done` and `t_help_and_usage_list_version` so each asserts its strings against `help` stdout only (Task 2 adds the per-command pages those strings move to), and asserts the usage error is the short form.
- [ ] **Step 7: Run the proofs**

Run: `bash tests/codeo-help.test.sh` then `bash tests/codeo-command.test.sh` then `bash tests/run.sh`
Expected: each file ends `all cases passed` except the cases that need Task 2's texts, which are not in this task's `cases` array yet; `bash tests/run.sh` ends `all cases passed`.
- [ ] **Step 8: Commit** `tests/fixtures/help-harness.sh tests/codeo-help.test.sh tests/codeo-command.test.sh .devcontainer/codeo templates/containers/.devcontainer/codeo` as `feat(codeo): -h/--help, -- and a short usage (#233)`.

**Proof of done:** `bash tests/codeo-help.test.sh` ends `all cases passed`; `bash scripts/containers.sh --check` exits 0; `bash tests/run.sh` ends `all cases passed`.

---

### Task 2: One page of help per `codeo` command

**Files:**
- Modify: `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo`, `tests/codeo-help.test.sh`

**Interfaces:**
- Consumes: Task 1's `help_text <name>`, the layout and the harness.
- Produces: `help_text` for `home issue shell open list rm go done default update`, each `NAME` line `  codeo <command> - <summary>` (the summaries `codeo help` prints today), `SYNOPSIS` the command's exact synopsis (also what `short_usage` prints when `cur_cmd` is that command), and the `EXIT STATUS` and `ENVIRONMENT` content below.

**What each page must say:**

| Command | EXIT STATUS | ENVIRONMENT |
|---|---|---|
| `home`, `issue`, `shell` | 0; 1 a refusal or a failed download or lookup (one `codeo:` line); 2 usage; otherwise the status of the script that ran | `CODEO_HOME`, `CODEO_RAW_URL`, `CODEO_REPO_URL`, `CODEO_TRACK`, `CODEO_CONTEXT`; `issue` also `CODEO_SBX`, `CODEO_SBX_IMAGE` |
| `open` | 0; 1 the issue has no sandbox, or it is a container; 2 usage | `CODEO_HOME`, `CODEO_RAW_URL`, `CODEO_SBX`, `CODEO_SBX_IMAGE`; the description also names `CODEO_CODE`, which `codeo-sandbox.sh` reads for the VS Code program |
| `list` | 0; 1 docker or sbx could not list, or neither is installed; 2 usage | `CODEO_SBX` |
| `rm` | 0 removed or nothing to remove; 1 a refusal (unsaved work, nothing found); 2 usage; 130, 143 interrupted; otherwise the status of `codeo-sandbox.sh end` | `CODEO_HOME`, `CODEO_SBX`, `CODEO_TRACK`, `CODEO_REPO_URL` |
| `go` | 0; 1 a failed step, named as `codeo: go: <step>: <reason>` (`keychain`, `home`, `branch`, `board`, `init`, `verify`, `container`); 2 usage | `CODEO_HOME_CLONE`, `CODEO_HOME`, `CODEO_REPO_URL` |
| `done` | 0; 1 a proof failed or the removal was refused; 2 usage; otherwise `rm`'s | `CODEO_HOME_CLONE`, `CODEO_HOME`, `CODEO_REPO_URL`, `CODEO_SBX` |
| `default` | 0; 2 usage | `CODEO_HOME` |
| `update` | 0; 1 a failed download or install, nothing changed or the state named; 2 usage; 130, 143 interrupted | `CODEO_HOME`, `CODEO_RAW_URL` |

`OPTIONS` of each lists only that command's flags (`--rebuild`, `--container`, `--sandbox`, `--yes`, `--force`, `[container|sandbox]`) with one sentence each, plus `-h, --help` and `--`. `EXAMPLES` has two or three real invocations, one per line, each a command `codeo` accepts (a test runs them).

- [ ] **Step 1: Write the failing tests** in `tests/codeo-help.test.sh`:
  - `case_every_command_three_ways`: for each of the ten commands plus `help`, `<cmd> --help`, `<cmd> -h` and `help <cmd>` give status 0, empty stderr, empty `calls`, the same stdout, the seven headings in order, a `NAME` line starting `  codeo <cmd> - `, and no PATH hint.
  - `case_help_anywhere_wins_over_validation`: `issue 5 --help`, `issue abc --help`, `rm 5 6 --help`, `home --bogus -h`, `go x --help` all give that command's help, status 0, empty `calls`.
  - `case_synopsis_matches_the_usage_error`: for `issue abc`, `rm 5 6`, `go x`, `done`, `shell`: the first stderr line equals `usage: ` followed by that command's `SYNOPSIS` line (trimmed), and the second is the `Try` line.
  - `case_messaged_usage_keeps_its_message_last`: `issue 5 --sandbox --rebuild` with a git checkout at `$CODEO_HOME`'s parent still ends its stderr with `codeo: --rebuild applies only to a container, and the kind here is a sandbox`.
  - `case_exit_status_names_0_and_2`: each page's `EXIT STATUS` has a line starting `  0` and a line starting `  2`.
  - `case_examples_are_accepted`: every line of every `EXAMPLES` section is run through `h_run` with the stubs; none exits 2.
  - `case_every_variable_is_in_some_page`: each `CODEO_*` the script reads appears in the `ENVIRONMENT` of at least the command that reads it (the table above), checked for `CODEO_HOME_CLONE` in `go` and `done`, `CODEO_RAW_URL` in `update`.
- [ ] **Step 2: Run to verify it fails**

Run: `bash tests/codeo-help.test.sh`
Expected: FAIL in each new case (the ten pages are still the Task 1 placeholder text).
- [ ] **Step 3: Write the ten `help_text` entries** in `.devcontainer/codeo` from the table; `short_usage` takes its line from the `SYNOPSIS` of `help_text "$cur_cmd"` (one source for both). Mirror into the template; the container names in prose use `codeo-<N>` in the live file and `@CODENAME@-<N>` in the template.
- [ ] **Step 4: Run the proofs**

Run: `bash tests/codeo-help.test.sh`, `bash tests/codeo-command.test.sh`, `bash scripts/containers.sh --check`
Expected: the two test files end `all cases passed`; `--check` exits 0. Restore, in `tests/codeo-command.test.sh`, the four cases Task 1 narrowed, now asserting their strings against `<cmd> --help` stdout.
- [ ] **Step 5: Commit** the five files as `feat(codeo): a page of help for every command (#233)`.

**Proof of done:** `bash tests/codeo-help.test.sh` ends `all cases passed`; `bash tests/codeo-command.test.sh` ends `all cases passed`; `bash scripts/containers.sh --check` exits 0.

---

### Task 3: `codeo-container.sh` help

**Files:**
- Create: `tests/script-help.test.sh`
- Modify: `.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo-container.sh`

**Interfaces:**
- Consumes: the harness.
- Produces: `tests/script-help.test.sh` with an array `tools=(<path> …)` that Tasks 4-6 extend, and the loops below running over it; in the script, `help_text` (stdout, the layout), `usage` (stderr: the three existing lines, then `Try 'codeo-container.sh --help' for more information.`, exit 2), a `-h`/`--help` scan in `main` before `cmd_*`, and the `--` rule. Bash 3.2: no `mapfile`, no `declare -A`, no empty-array expansion under `set -u` without the `${a[@]+"${a[@]}"}` form.

- [ ] **Step 1: Write the failing tests** in `tests/script-help.test.sh`, each looping over `tools`: `case_help_forms` (`--help`, `-h`: status 0, empty stderr, empty `calls`, seven headings in order, stdout identical for both); `case_help_wins_over_validation` (`<tool> issue x --help`, and for the one-command tools `bogus --help`: help for the tool, status 0 — for a tool with commands, an unknown command followed by `--help` is a usage error, so the case lists `codeo-container.sh frob --help` as exit 2); `case_usage_errors` (no argument and `frob`: status 2, empty stdout, last stderr line `Try '<tool> --help' for more information.`, first line starting `usage: <tool>`); `case_dashdash` (`codeo-container.sh issue -- 5 b` is not a usage error with the stubs; `issue 5 b -- --yes` is, status 2); `case_every_variable_is_documented` (each `CODEO_[A-Z_]+` the script reads appears in its `ENVIRONMENT`; for `codeo-container.sh`: `CODEO_REPO_URL`, `CODEO_TRACK`, `CODEO_CONTEXT`, `CODEO_HOST`); `case_exit_status_names_0_and_2`.
- [ ] **Step 2: Run to verify it fails**

Run: `bash tests/script-help.test.sh`
Expected: FAIL in each case for `codeo-container.sh`.
- [ ] **Step 3: Implement `help_text`, the `main` scan and the `--` rule in `.devcontainer/codeo-container.sh`** (`SYNOPSIS` is the existing three usage lines; `EXIT STATUS`: 0; 1 a refusal, Docker unavailable or a failed step, one `codeo-container:` line; 2 usage; for `shell` the shell's own status), mirror it into the template (`codeo-<N>` becomes `@CODENAME@-<N>` in prose).
- [ ] **Step 4: Run the proofs**

Run: `bash tests/script-help.test.sh`, `bash tests/cmd-mode.test.sh`, `bash scripts/containers.sh --check`
Expected: the test files end `all cases passed`; `--check` exits 0.
- [ ] **Step 5: Commit** as `feat(codeo-container): -h/--help, -- and a short usage (#233)`.

**Proof of done:** `bash tests/script-help.test.sh` ends `all cases passed`; `bash tests/cmd-mode.test.sh` ends `all cases passed`; `bash scripts/containers.sh --check` exits 0.

---

### Task 4: `codeo-sandbox.sh` help

**Files:**
- Modify: `.sbx/codeo-sandbox.sh`, `templates/containers/.sbx/codeo-sandbox.sh`, `tests/script-help.test.sh`, `tests/sandbox.test.sh`

**Interfaces:**
- Consumes: Task 3's `tools` array and loops. Produces: the same four pieces in the script. `main` already runs only when the file is executed, so the help scan sits in `main`; the usage keeps its one line and gains the `Try 'codeo-sandbox.sh --help' …` line. `ENVIRONMENT`: `CODEO_SBX`, `CODEO_REPO_URL`, `CODEO_TRACK`, `CODEO_HOST`, `CODEO_SBX_IMAGE`, `CODEO_CODE`. `EXIT STATUS`: 0; 1 `die`, or a refusal printed on stdout; 2 usage.

- [ ] **Step 1: Add `.sbx/codeo-sandbox.sh` to `tools`** in `tests/script-help.test.sh`; run `bash tests/script-help.test.sh`. Expected: FAIL for it.
- [ ] **Step 2: Implement** the help, scan and `--` rule (`--yes` is accepted only as the third argument today; `--` must not change that), mirror into the template.
- [ ] **Step 3: Update the one pinned text in `tests/sandbox.test.sh`:** `usage_without_arguments_exits_2` expects stderr equal to the usage line; it now expects the usage line then the `Try` line.
- [ ] **Step 4: Run the proofs**

Run: `bash tests/script-help.test.sh`, `bash tests/sandbox.test.sh`, `bash scripts/containers.sh --check`
Expected: `all cases passed` twice; `--check` exits 0.
- [ ] **Step 5: Commit** as `feat(codeo-sandbox): -h/--help, -- and a short usage (#233)`.

**Proof of done:** `bash tests/sandbox.test.sh` ends `all cases passed`; `bash tests/script-help.test.sh` ends `all cases passed`; `bash scripts/containers.sh --check` exits 0.

---

### Task 5: `codeo-host.sh` and `codeo-track.sh` help

**Files:**
- Modify: `.devcontainer/codeo-host.sh`, `.devcontainer/codeo-track.sh`, their two templates, `tests/script-help.test.sh`

**Interfaces:**
- Consumes: Task 3's loops. Both scripts use `set -uo pipefail` and must stay bash 3.2 clean; `codeo-host.sh` has no `-e`, so its `main` prints help and `exit 0` explicitly. `codeo-host.sh`'s one `usage:` line gains the `Try` line; its help avoids the words in the no-network rule. `codeo-host.sh` `ENVIRONMENT`: `CODEO_OS_RELEASE`, `CODEO_MEMINFO`; `EXIT STATUS`: 0 whatever the host can or cannot tell, 2 usage. `codeo-track.sh` `ENVIRONMENT`: `CODEO_REPO_URL`, `CODEO_TRACK_HOST`, `CODEO_TRACK_NOW`, `CODEO_TRACK_TTY`; `EXIT STATUS`: `add`/`mark` 0 recorded or nothing to do, 3 not recorded; `confirm` 0 go on, 1 refused; 2 usage.

- [ ] **Step 1: Add both scripts to `tools`;** run `bash tests/script-help.test.sh`. Expected: FAIL for both.
- [ ] **Step 2: Implement** in both scripts and copy `codeo-host.sh` byte-for-byte into its template; mirror `codeo-track.sh` with `@REPO_SLUG@` where it already has it.
- [ ] **Step 3: Run the proofs**

Run: `bash tests/script-help.test.sh`, `bash tests/host.test.sh`, `bash tests/track.test.sh`, `bash scripts/containers.sh --check`
Expected: `all cases passed` three times (`tests/host.test.sh` includes the byte-identical and no-network cases); `--check` exits 0.
- [ ] **Step 4: Commit** as `feat(codeo-host,codeo-track): -h/--help, -- and a short usage (#233)`.

**Proof of done:** `bash tests/host.test.sh` ends `all cases passed`; `bash tests/track.test.sh` ends `all cases passed`; `bash tests/script-help.test.sh` ends `all cases passed`.

---

### Task 6: `install.sh` help

**Files:**
- Modify: `install.sh`, `tests/script-help.test.sh`, `tests/install.test.sh`

**Interfaces:**
- Consumes: Task 3's loops. `install.sh` is run by `curl … | bash` and checks nothing before `parse_args`, so `-h`/`--help` prints the sectioned help with `cat <<'HELP'` and `exit 0` there, in syntax bash 3.2 parses (no `[[ =~ ]]`). The usage error keeps `usage_text` and gains the `Try 'install.sh --help' for more information.` line, still prefixed `install: ` on the first line. `OPTIONS`: `--version vX.Y.Z`, `--scope user|project`, `-h, --help`. `ENVIRONMENT`: `CLAUDE_CONFIG_DIR`. `EXIT STATUS`: 0; 1 a prerequisite is missing or another failure; 2 a usage error, before any command runs. `--` is accepted and ends option parsing (nothing may follow it that begins with `-`).

- [ ] **Step 1: Add `install.sh` to `tools`;** run `bash tests/script-help.test.sh`. Expected: FAIL for it (the one-line help has no sections).
- [ ] **Step 2: Implement** in `install.sh`.
- [ ] **Step 3: Update the pinned text in `tests/install.test.sh`:** `t_help_prints_usage` and `t_help_works_without_the_prerequisites` assert stdout equals the one-line `usage_line`; they now assert stdout contains it (as the `SYNOPSIS` line) and has the seven headings; `expect_usage_error` keeps its substring checks (stderr still contains `usage_line`, starts with `install:`, stdout empty).
- [ ] **Step 4: Run the proofs**

Run: `bash tests/script-help.test.sh`, `bash tests/install.test.sh`
Expected: both end `all cases passed` (`t_readme_names_only_real_options` still passes: every README option is in `--help`).
- [ ] **Step 5: Commit** as `feat(install): a sectioned --help and -- (#233)`.

**Proof of done:** `bash tests/install.test.sh` ends `all cases passed`; `bash tests/script-help.test.sh` ends `all cases passed`.

---

### Task 7: The `codeo(1)` man page

**Files:**
- Create: `.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo.1`, `tests/manpage.test.sh`
- Modify: `scripts/containers.sh` (the header comment's managed list names `codeo.1`)

**Interfaces:**
- Consumes: the help texts of Tasks 1-2.
- Produces: one page, mode 644, `.TH CODEO 1 "2026-11-29" "codeo 1.0.12" "codeo manual"`; `.SH NAME`, `SYNOPSIS`, `DESCRIPTION`, `COMMANDS` (one `.TP` per command whose tag line is `\fBcodeo <cmd>\fR …` with the synopsis), `OPTIONS`, `EXIT STATUS`, `ENVIRONMENT`, `FILES` (`~/.local/bin/codeo`, `$CODEO_HOME` and the four scripts, `$CODEO_HOME/default`, `~/.local/share/man/man1/codeo.1`), `EXAMPLES`, `SEE ALSO` (`codeo-container.sh --help`, `codeo-sandbox.sh --help`, `docs/quickstart.md`). In the template the container names read `@CODENAME@-<N>`, the repository `@REPO_SLUG@`.

- [ ] **Step 1: Write the failing tests** in `tests/manpage.test.sh` (own `cases=(…)` loop, harness not needed): `case_page_exists_and_is_not_executable` (both copies, mode 644 in git: `git ls-files -s` prints `100644`); `case_th_names_the_version` (the `.TH` fourth field equals `codeo ` plus `CODEO_VERSION` read from `.devcontainer/codeo`, in both copies); `case_sections_in_order` (the `.SH` titles equal the list above); `case_every_command_is_described` (each command in `codeo --help`'s `DESCRIPTION` has a `\fBcodeo <cmd>` tag); `case_every_flag_is_described` (the set of `--[a-z-]+` tokens and `-[a-z]` options in every `codeo <cmd> --help` `OPTIONS` section is a subset of the page's, after normalising roff: `\-` to `-`, `\fB`, `\fI`, `\fR` removed); `case_every_variable_is_described` (each `CODEO_*` of the overview's `ENVIRONMENT` is in the page's `ENVIRONMENT`); `case_exit_codes_are_described` (the page's `EXIT STATUS` mentions `0`, `1`, `2`, `130`, `143`); `case_template_matches_the_live_page` (`bash scripts/containers.sh --check` exits 0 and its output has `containers: ok .devcontainer/codeo.1`); `case_no_placeholder_survives_a_render` (render the template with a synthetic codename `acme`, repo `acme/shop`, base `trunk` the way `scripts/containers.sh` does, and `grep -c '@[A-Z_]*@'` of the result is 0); `case_renders_when_a_renderer_exists` (when `man` and `nroff` or `mandoc` are on `PATH`, `man -l .devcontainer/codeo.1` exits 0 with no `warning` on stderr; otherwise prints `skip: no man renderer` and passes — none is installed in the dev container).
- [ ] **Step 2: Run to verify it fails**

Run: `bash tests/manpage.test.sh`
Expected: FAIL (`.devcontainer/codeo.1: No such file`).
- [ ] **Step 3: Write `.devcontainer/codeo.1`** from the help texts (the page says what the commands do; the *why* stays in the plan), then its template with the placeholders; update `scripts/containers.sh`'s header comment.
- [ ] **Step 4: Run the proofs**

Run: `bash tests/manpage.test.sh`, `bash tests/containers.test.sh`
Expected: both end `all cases passed`. If `containers.test.sh` counts the managed files, raise the count by one in the same commit.
- [ ] **Step 5: Commit** as `docs(codeo): the codeo(1) man page (#233)`.

**Proof of done:** `bash tests/manpage.test.sh` ends `all cases passed`; `bash tests/containers.test.sh` ends `all cases passed`; `bash scripts/containers.sh --check` exits 0.

---

### Task 8: `codeo update` fetches and installs the man page

**Files:**
- Modify: `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo`, `tests/codeo-command.test.sh`

**Interfaces:**
- Consumes: Task 7's `.devcontainer/codeo.1` path on the raw URL.
- Produces: `cmd_update` downloads `.devcontainer/codeo.1` as a sixth file (after `codeo`, into `$upd_tmp`, validated non-empty and first character `.`), installs it to `$HOME/.local/share/man/man1/codeo.1` (mode 644, `mkdir -p`, `mv -f`) after the four scripts and before `codeo`, and prints `downloading codeo.1`, `downloaded codeo.1`, `installing codeo.1`, `installed codeo.1`. The last line is `updated codeo, its four scripts and its man page`. Any man page failure (404, empty, first character not `.`, no `HOME`, directory not creatable, `mv` failing) is one stderr line `codeo: note: <what happened>; the man page was not updated`, no `codeo.1` lines for the failed step, the rest of the update goes on, exit 0, the last line stays `updated codeo and its four scripts`. A failed script download still changes nothing, and the man page is never installed before every script has been downloaded and validated. The partial-failure messages and the order "four scripts, then man page, then `codeo` last" are unchanged for the scripts.

- [ ] **Step 1: Write the failing tests** in `tests/codeo-command.test.sh` (`update_setup`'s `curl` stub gains a default body `.TH TEST 1` for `codeo.1`, and the stub `HOME` is `$cm_dir/home`): `t_update_installs_the_man_page` (the page is at `$cm_dir/home/.local/share/man/man1/codeo.1`, mode 644, equal to the downloaded body; the last `mv` is still onto `$cm_dir/inst/codeo`); `t_update_man_page_download_failure_is_a_note` (the stub fails only for `codeo.1`: status 0, scripts and `codeo` installed, stderr is exactly the note `codeo: note: could not download https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo.1; the man page was not updated`, last stdout line `updated codeo and its four scripts`, no page); `t_update_man_page_not_roff_is_a_note` (body `#!/bin/bash`: note `… is not a man page; the man page was not updated`); `t_update_man_dir_unwritable_is_a_note` (a file where the `man1` directory should be: note `could not install the man page into <dir>; the man page was not updated`); `t_update_script_failure_leaves_the_man_page` (a failed `codeo-track.sh` download: status 1, no page, `ls -A inst` still just `codeo`). Change the pinned expectations: `t_update_replaces_three` (six `curl -fsSL` lines), `t_update_prints_versions_and_each_file` (the new stdout sequence: the five script `downloading`/`downloaded` pairs, then `downloading codeo.1`, `downloaded codeo.1`, the version line, the four scripts' `installing`/`installed`, `installing codeo.1`, `installed codeo.1`, `installing codeo`, `installed codeo`, the new last line), and `expect_update_untouched` (also: no `codeo.1` anywhere under `$cm_dir/home`).
- [ ] **Step 2: Run to verify it fails**

Run: `bash tests/codeo-command.test.sh`
Expected: FAIL in the five new cases and the three changed ones.
- [ ] **Step 3: Implement in `cmd_update`** (and its comment block) in both copies, following the diagram above.
- [ ] **Step 4: Run the proofs**

Run: `bash tests/codeo-command.test.sh`, `bash scripts/containers.sh --check`, `bash tests/run.sh`
Expected: `all cases passed` for both test runs; `--check` exits 0.
- [ ] **Step 5: Commit** as `feat(codeo): codeo update installs the man page (#233)`.

**Proof of done:** `bash tests/codeo-command.test.sh` ends `all cases passed`; `bash tests/run.sh` ends `all cases passed`.

---

### Task 9: `docs/quickstart.md`

**Files:**
- Create: `docs/quickstart.md`, `tests/quickstart.test.sh`

**Interfaces:**
- Consumes: the finished commands. Produces the guide, status banner and a `## Contents` table first (the convention of the other `docs/` pages), with these sections: **Before you start** (what you get: the home container, then one container per issue); **1. Prerequisites** (per OS: macOS needs Homebrew `bash`, `flock`, `jq`, `gh` and Docker, with Homebrew's bash first on `PATH` because the system bash is 3.2 and `codeo` needs 4.3 or later; Linux needs the same from the distribution's packages (`flock` is in util-linux); Windows runs everything inside WSL2 as Linux); **2. Log in** (`gh auth login`, then `claude` once); **3. Install the plugins** (`curl -fsSL …/install.sh | bash`); **4. Install the `codeo` command** (the new two-`curl` line, then the profile line for zsh (`~/.zshrc`) and for bash (`~/.bashrc`, or `~/.bash_profile` on macOS), and the `man codeo` check with the `MANPATH` fallback `export MANPATH="$HOME/.local/share/man:$(manpath 2>/dev/null)"`); **5. Start the home container** (`codeo home`, then `codeo shell home`); **6. Your first issue** (`/codeo:issue` inside the container, then `codeo go <N>` or `codeo issue <N>`, then `codeo done <N>`); **Or use a sandbox** (three lines, linking `.sbx/README.md`); **When something fails** (a table: a stale `CODEO_CONTEXT` alias, bash 3.2, missing `flock`, a locked macOS keychain over SSH, `~/.local/bin` not on `PATH`, each with the one-line fix and a link to the page that explains it).

- [ ] **Step 1: Write the failing tests** in `tests/quickstart.test.sh`: `case_the_guide_exists_with_its_sections` (the `##` headings equal the list above in order); `case_every_codeo_command_is_accepted` (extract every line of a fenced `bash` or `text` block that starts `codeo `, or `codeo-container.sh `/`codeo-sandbox.sh `, replace `<N>` by `12`; run each under the harness stubs with `CODEO_HOME` holding stub scripts that exit 0; none exits 2, and at least eight lines were found); `case_commands_are_in_help` (each `codeo <word>` command name is one `codeo --help` lists); `case_install_line_matches_the_man_page_path` (the guide's install line names `~/.local/share/man/man1/codeo.1` and the `.devcontainer/codeo.1` URL); `case_links_resolve` (every relative link in the guide resolves to a file, and a `#anchor` to a heading, with the same slug rule `tests/readme.test.sh` uses).
- [ ] **Step 2: Run to verify it fails**

Run: `bash tests/quickstart.test.sh`
Expected: FAIL (`docs/quickstart.md: No such file`).
- [ ] **Step 3: Write `docs/quickstart.md`**. The mermaid diagram is a flowchart of the six steps; the page describes what the system does and links the pages that explain why.
- [ ] **Step 4: Run the proof**

Run: `bash tests/quickstart.test.sh` then `bash tests/readme.test.sh`
Expected: both end `all cases passed` (`tests/readme.test.sh`'s page list gains `docs/quickstart.md` in Task 11, so it does not check it yet).
- [ ] **Step 5: Commit** as `docs: a quick start from a bare host to codeo home (#233)`.

**Proof of done:** `bash tests/quickstart.test.sh` ends `all cases passed`.

---

### Task 10: Document `.devcontainer/README.md`

**Files:**
- Modify: `.devcontainer/README.md`, `tests/cmd-mode.test.sh` (only if a pinned README string moves)

**What it must say afterwards:**
- *Installing the `codeo` command* (line ~100-110, and the other-project copy at ~287): the install line is the two-`curl` form from Task 9 (`mkdir -p ~/.local/bin ~/.local/share/man/man1 && curl … -o ~/.local/bin/codeo … && curl … -o ~/.local/share/man/man1/codeo.1 …/.devcontainer/codeo.1 && chmod +x ~/.local/bin/codeo`; the `<owner>/<repo>/<base>` form in the other-project section); one sentence that `man codeo` then works, and `codeo help`/`--help` still ends with the PATH line.
- *The `codeo help` block* (lines ~115-128) is replaced by the three ways to ask for help (`codeo --help`, `codeo <command> --help`, `codeo help <command>`), the seven sections, and a pointer to `man codeo`; it no longer quotes the whole list (the list lives in `codeo --help` and the table below).
- A new subsection **Help, exit codes and the manual**: the three tools' (`codeo`, the four scripts, `install.sh`) `-h`/`--help`, the usage-error form, `--`, the exit-status convention (0, 1, 2, passthrough, 130, 143) and the variable table extended to every user-facing `CODEO_*` (`CODEO_HOME`, `CODEO_RAW_URL`, `CODEO_REPO_URL`, `CODEO_TRACK`, `CODEO_CONTEXT`, `CODEO_SBX`, `CODEO_SBX_IMAGE`, `CODEO_HOME_CLONE`, `CODEO_CODE`), with the flowchart from this plan's Architecture section (the `codeo args` dispatch) as Mermaid.
- `codeo update` prose (lines ~131 and ~147): five scripts plus the man page; the man page failing is a note, not a failure; the line that "A bad or missing argument … exits 2" (~149) adds that `--help` exits 0.

- [ ] **Step 1: Write the failing test** `case_devcontainer_readme_describes_the_help` in `tests/quickstart.test.sh` (run by this task and Tasks 11-12): the file contains `codeo help <command>`, `man codeo`, the install line with `codeo.1`, a `### Help, exit codes and the manual` heading and a ` ```mermaid ` block under it, every variable named above, and no longer contains the line `  codeo help                                                              show this help`.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/quickstart.test.sh`. Expected: FAIL in the new case.
- [ ] **Step 3: Edit the page** as above.
- [ ] **Step 4: Run the proof.** Run: `bash tests/quickstart.test.sh`, `bash tests/cmd-mode.test.sh`, `bash tests/readme.test.sh`. Expected: `all cases passed` three times.
- [ ] **Step 5: Commit** as `docs(devcontainer): the help, the man page and the exit codes (#233)`.

**Proof of done:** `bash tests/cmd-mode.test.sh` ends `all cases passed`; `bash tests/quickstart.test.sh` ends `all cases passed`.

---

### Task 11: Document `README.md`

**Files:**
- Modify: `README.md`, `tests/readme.test.sh`

**What it must say afterwards:**
- Under `## Start here`, after the numbered list, a `### Quick start for the host command` subsection (three sentences and a link to `docs/quickstart.md`); no new `##` heading (the list of `##` headings is pinned).
- *Installing*, line ~72 ("`install.sh` installs the two plugins and not the `codeo` host command"): adds the link to the quick start and says the host command comes with its man page.
- *Installing → Options* (~163): `install.sh --help` prints sectioned help on stdout, exit 0; exit 2 for wrong arguments.
- *Adopting codeo with containers* (~275, ~290, ~301): the transcript `init: ok containers: 23 written, 1 kept` reads `24 written, 1 kept`, the managed list adds `.devcontainer/codeo.1`, and the install line is the two-`curl` form.
- *More documentation* (~737): a bullet for `docs/quickstart.md`.

- [ ] **Step 1: Write the failing tests** in `tests/readme.test.sh`: `docs/quickstart.md` is added to its page list (so `paths`, `links` and `commands` run on it), and a case `quick-start` asserts `README.md` links `](docs/quickstart.md)` twice (Start here and More documentation), has `24 written, 1 kept`, and has no `23 written`.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/readme.test.sh`. Expected: FAIL in `quick-start`.
- [ ] **Step 3: Edit `README.md`.**
- [ ] **Step 4: Run the proof.** Run: `bash tests/readme.test.sh`, `bash tests/install.test.sh`. Expected: both `all cases passed`.
- [ ] **Step 5: Commit** as `docs(readme): the quick start, the man page and the new counts (#233)`.

**Proof of done:** `bash tests/readme.test.sh` ends `all cases passed`.

---

### Task 12: Document `.sbx/README.md`

**Files:**
- Modify: `.sbx/README.md`

**What it must say afterwards:** under *Commands* (line ~61): `codeo-sandbox.sh --help` (and `-h`) prints the seven-section help on stdout, exit 0; a usage error prints the one usage line and a `Try` line, exit 2; `--` ends options; the `codeo` command's `--help` reaches the same. The `CODEO_*` variables stay where they are.

- [ ] **Step 1: Write the failing test** `case_sbx_readme_names_the_help` in `tests/quickstart.test.sh`: `.sbx/README.md` contains `codeo-sandbox.sh --help` and `Try`.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/quickstart.test.sh`. Expected: FAIL in the new case.
- [ ] **Step 3: Edit the page.**
- [ ] **Step 4: Run the proof.** Run: `bash tests/quickstart.test.sh`, `bash tests/sandbox.test.sh`. Expected: both `all cases passed` (`tests/sandbox.test.sh` pins other lines of this README).
- [ ] **Step 5: Commit** as `docs(sbx): the sandbox script's help (#233)`.

**Proof of done:** `bash tests/sandbox.test.sh` ends `all cases passed`.

---

### Task 13: Document `docs/container-templates.md`

**Files:**
- Modify: `docs/container-templates.md`

**What it must say afterwards:** the managed list (~line 42-60) adds `.devcontainer/codeo.1`; the table of names (~33-38) says the man page name `codeo(1)` and the install path `~/.local/share/man/man1/codeo.1` stay codeo's own, like the command name; and a sentence that a project that has not re-rendered gets a note, not a failure, from `codeo update` (Q3).

- [ ] **Step 1: Write the failing test** `case_container_templates_lists_the_man_page` in `tests/quickstart.test.sh`: the page has the line `- \`.devcontainer/codeo.1\`` and the string `codeo.1`'s install path.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/quickstart.test.sh`. Expected: FAIL in the new case.
- [ ] **Step 3: Edit the page.**
- [ ] **Step 4: Run the proof.** Run: `bash tests/quickstart.test.sh`, `bash tests/readme.test.sh`. Expected: both `all cases passed`.
- [ ] **Step 5: Commit** as `docs(templates): the man page is a managed file (#233)`.

**Proof of done:** `bash tests/readme.test.sh` ends `all cases passed`.

---

### Task 14: Document `docs/home-checkout.md`

**Files:**
- Modify: `docs/home-checkout.md`

**What it must say afterwards:** the sentence at line ~19 ("The `codeo` command and its scripts: `codeo update`") says `codeo update` also refreshes the man page, and links the quick start for a first install.

- [ ] **Step 1: Write the failing test** `case_home_checkout_mentions_the_man_page` in `tests/quickstart.test.sh`: the file contains `man page` and `](quickstart.md)`.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/quickstart.test.sh`. Expected: FAIL in the new case.
- [ ] **Step 3: Edit the page.**
- [ ] **Step 4: Run the proof.** Run: `bash tests/quickstart.test.sh`, `bash tests/readme.test.sh`. Expected: both `all cases passed` (`readme.test.sh` pins the strings of this page).
- [ ] **Step 5: Commit** as `docs(home-checkout): codeo update refreshes the man page (#233)`.

**Proof of done:** `bash tests/readme.test.sh` ends `all cases passed`.

---

### Task 15: Document `docs/release-checklist.md`

**Files:**
- Modify: `docs/release-checklist.md`

**What it must say afterwards:** step 6's list of places the version moves adds "the `.TH` line of `.devcontainer/codeo.1` and of `templates/containers/.devcontainer/codeo.1` (`codeo <version>`, and the date)".

- [ ] **Step 1: Write the failing test** `case_release_checklist_moves_the_man_page_version` in `tests/quickstart.test.sh`: the checklist contains `codeo.1` and `.TH`.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/quickstart.test.sh`. Expected: FAIL in the new case.
- [ ] **Step 3: Edit the page.**
- [ ] **Step 4: Run the proof.** Run: `bash tests/quickstart.test.sh`, `bash tests/changelog.test.sh`. Expected: both `all cases passed`.
- [ ] **Step 5: Commit** as `docs(release): the man page moves with the version (#233)`.

**Proof of done:** `bash tests/changelog.test.sh` ends `all cases passed`.

---

### Task 16: The changelog entry

**Files:**
- Create: `changelog.d/233.md`

**What it must say afterwards:** one bullet in the shape of `changelog.d/227.md`: `codeo`, the four host scripts and `install.sh` answer `-h`/`--help` (and `codeo help <command>`) with seven-section help on stdout and exit 0; a usage error is a short usage plus a "Try … --help" line, exit 2; `--` ends options; `codeo(1)` ships with the install line and `codeo update` refreshes it (a failed man page download is a note); `docs/quickstart.md` is new. It says an existing install runs `codeo update` twice to get the man page (the first replaces the old `codeo`, the second fetches the page), and that nothing about what a command does changed.

- [ ] **Step 1: Write the failing test** `case_changelog_fragment_exists` in `tests/quickstart.test.sh`: `changelog.d/233.md` exists, its first line starts `- `, and `bash tools/changelog.sh cat` exits 0 and includes `codeo(1)`.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/quickstart.test.sh`. Expected: FAIL in the new case.
- [ ] **Step 3: Write the fragment.**
- [ ] **Step 4: Run the proof.** Run: `bash tests/quickstart.test.sh`, `bash tests/changelog.test.sh`. Expected: both `all cases passed`.
- [ ] **Step 5: Commit** as `docs(changelog): the help, the man page and the quick start (#233)`.

**Proof of done:** `bash tests/changelog.test.sh` ends `all cases passed`.

---

### Task 17: Check the man page renders on the engineer's host (optional)

Runs on: the engineer's host

**Files:** none changed.

The dev container has no man renderer, so the page's rendering is checked where `man` is complete. In the checkout on the host, run this one command:

```text
man .devcontainer/codeo.1
```

Expected: the page opens with `CODEO(1)` at the top, the sections in order, flags in bold, and no `warning:` line. After the release (#234) the engineer also runs the install line on a bare host and `man codeo`; if `man` finds nothing, the quick start's `MANPATH` line fixes it, and a finding goes to `/codeo:issue`.

**Proof of done:** the command above shows the page without a warning.

---

### Task 18: The whole suite

**Files:** none changed.

- [ ] **Step 1: Merge `origin/main`** (`git merge origin/main`), resolve any conflict in the four files shared with #220 keeping both sides' cases.
- [ ] **Step 2: Run the proofs**

Run: `bash scripts/containers.sh --check` then `bash tests/run.sh`
Expected: `--check` exits 0; `bash tests/run.sh` ends `all cases passed`.
- [ ] **Step 3: Run the acceptance criteria by hand** once, in the dev container: `bash .devcontainer/codeo issue --help; echo $?` prints the page and `0`; `bash .devcontainer/codeo frob; echo $?` prints the two-line usage on stderr and `2`; `bash .devcontainer/codeo-container.sh --help; echo $?`, the same for `.sbx/codeo-sandbox.sh` and `install.sh`.

**Proof of done:** `bash tests/run.sh` ends `all cases passed`.

---

## Self-review

- **Spec coverage:** AC1 and AC2 → Tasks 1-2; AC3 → Tasks 3-6 (plus the host and track scripts, Q2); AC4 → Tasks 1-6 (`case_usage_is_short`, `case_usage_errors`); AC5 → Tasks 7-8 and 10; AC6 → Tasks 9 and 11; AC7 → Task 18 and every task's proof. `--` (issue Q3) → Tasks 1-6. Templates (Q3) → Tasks 1-5, 7-8. Documentation pages → 10-15, changelog → 16.
- **Out of scope respected:** no `scripts/*.sh` help, no behaviour change, no version bump (#234).
- **Names:** `wants_help`, `strip_dashdash`, `short_usage`, `help_text`, `cur_cmd`, `ARGS`, the harness functions and the `tools` array are defined in Tasks 1 and 3 and used with those names after.
