# Shell completions for `codeo` (#263) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tab completes `codeo`'s commands and each command's flags in bash and zsh; the completions are installed by the install line, refreshed by `codeo update`, and a failure to install them never fails an update.

**Architecture:** A new command, `codeo completion bash|zsh`, prints the completion script. The script is generated at run time from `help_text` (the commands from the overview's `Commands:` list, each command's flags and values from its `OPTIONS` section), so it cannot drift from the help. The install line and `codeo update` write its output to the standard per-user directories next to the man page. `codeo update` runs the *newly installed* `codeo` to do so, in one function called from one line.

**Tech Stack:** bash 4.3+ (the command); bash 3.2-compatible output for bash, plain `#compdef` zsh output; bash tests under `tests/`.

**Spec:** `.codeo/263/init.md` (`## Outcome`: the three acceptance criteria) and `.codeo/263/plan.md` Q1-Q4. No separate reference doc.

```mermaid
flowchart LR
  H["help_text (the one source)"] --> C["codeo completion bash|zsh"]
  C -->|install line| F1["~/.local/share/bash-completion/completions/codeo"]
  C -->|install line| F2["~/.local/share/zsh/site-functions/_codeo"]
  U["codeo update: new codeo installed"] -->|runs the new codeo| C
  U -->|a failure is one stderr note| N["exit 0"]
```

## Global Constraints

- **Q1 (A):** completions come from `codeo completion bash|zsh`. No completion file is downloaded, so nothing is added to `templates/containers.manifest`'s file list (its revision lines are re-stamped for the two edited templates), to `tools/release.sh`'s `COVERED` list or to the container managed-file list.
- **Q2 (A):** bash: `~/.local/share/bash-completion/completions/codeo`; zsh: `~/.local/share/zsh/site-functions/_codeo`. `XDG_DATA_HOME` is not honoured, like the man page. codeo never edits a shell profile: the zsh `fpath` line is documented, not written.
- **Q3 (A):** static words only: the commands, each command's flags and values (`default`'s `container`/`sandbox`, `help`'s command names), no issue numbers. Tab never runs `codeo`, `docker`, `sbx` or `git`. The bash output uses only `complete`, `compgen`, `COMP_WORDS`, `COMP_CWORD` and `COMPREPLY`, so it loads in bash 3.2 with no bash-completion package. After a `--` nothing is offered.
- **Q4 (A):** `cmd_update` gains one function, `upd_completions`, called from one line after codeo is moved into place, with its own note function `upd_comp_note`. #260 (not started), #262 and #264 (both at `init`, nothing changed) all edit `cmd_update`; this change touches nothing else in it, except the expected-output lines of the update tests (Task 2).
- **A failure to install completions never fails an update.** No `die`, no non-zero status: every step of `upd_completions` is inside an `if` or ends `|| true`, one stderr line `codeo: note: <what>; the <shell> completion was not updated` per shell. Each shell is independent: a failure in bash's leaves zsh's.
- **The edited templates are the source.** `templates/containers/.devcontainer/codeo` and `.../codeo.1` are edited, then `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force` re-number and re-render `.devcontainer/codeo`, `.devcontainer/codeo.1` and `templates/containers.manifest`; `bash scripts/containers.sh --check` must exit 0. Never edit a rendered copy by hand.
- **Two runs for an older `codeo`** (Q4's consequence, answered "document here"): a `codeo` installed before this change does not know `completion`, so the first `codeo update` installs the new `codeo` and prints a note for each shell (the old codeo's `update` does not run `upd_completions`; the note appears from the second run on if the new `codeo` fails). The docs say: run `codeo update` a second time. #264 stays about the man page only.
- **No invariants document, no shared environment, no `Needs lease:` task, no task on the engineer's host** (the lock's host is `container`; every task is proved by the suite in this checkout). No `skills/**` file and no `tests/*-skill.test.sh` is touched, so no `exclusive` resource.
- **Documentation moved:** `docs/quickstart.md` (install line, the zsh `fpath` line, the update paragraph), `.devcontainer/README.md` (both install lines, the update paragraph, the commands table), `docs/setting-up.md` (the project install line), `docs/updating.md` (the update paragraph), `docs/container-templates.md` (the audit table row for the man page path), `.devcontainer/codeo.1` through its template. The `README.md` landing page names no install line for `codeo` and is untouched.
- **My calls, not yours:** the final `updated codeo, its four scripts and its man page` line is left as it is (completions are named by their own `installing`/`installed` lines); the `completion` command takes exactly one argument, `bash` or `zsh`.

## Review Focus

- `codeo completion fish`, `codeo completion` and `codeo completion bash zsh` exit 2 with the short usage and print nothing on stdout.
- `codeo <Tab>` at the first word offers the commands plus `-h --help --version -v`; `codeo help <Tab>` offers the command names; `codeo default <Tab>` offers `container sandbox`; `codeo update -<Tab>` offers `-h --help`.
- `codeo rm 5 --<Tab>` after a `--` offers nothing; a word that is not a command (`codeo nosuch --<Tab>`) offers nothing and never errors.
- `HOME` unset, an unwritable completion directory, a new `codeo` that prints nothing or exits non-zero: `codeo update` still exits 0 with its other files installed.
- A `codeo update` pointed (`CODEO_RAW_URL`) at an older `codeo` with no `completion` command: one note per shell, exit 0, existing completion files untouched.

---

## File Structure

| File | Change |
|---|---|
| `templates/containers/.devcontainer/codeo` | `cmd_completion` and its generators, the `completion` help page, the overview's `Commands:` line and dispatch, `upd_completions` and `upd_comp_note`, the `update` help text |
| `templates/containers/.devcontainer/codeo.1` | the `codeo completion` entry under `COMMANDS`, the `update` entry's sentence, the `FILES` section's two paths |
| `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers.manifest` | re-rendered / re-stamped by `containers.sh`, never edited by hand |
| `tests/completion.test.sh` | new: the generated scripts, behaviour of the bash script, drift against the help |
| `tests/codeo-command.test.sh` | the `update` cases (Task 2) and the `completion` argument checks |
| `tests/codeo-help.test.sh`, `tests/manpage.test.sh` | the command list gains `completion` |
| `tests/quickstart.test.sh` | the install-line case keeps its assertions and gains the completion paths |
| `docs/quickstart.md`, `.devcontainer/README.md`, `docs/setting-up.md`, `docs/updating.md`, `docs/container-templates.md` | Task 3 |
| `changelog.d/263.md` | new |

### Task 1: `codeo completion bash|zsh`

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (then re-render), `templates/containers/.devcontainer/codeo.1`
- Create: `tests/completion.test.sh`
- Modify: `tests/codeo-help.test.sh` (`commands` and the per-command cases that enumerate it), `tests/manpage.test.sh` (`commands`), `tests/codeo-command.test.sh` (the argument-check case list at line ~321)

**Interfaces:**
- Produces: `cmd_completion <shell>` (prints the script on stdout, exit 0; a missing, unknown or extra argument is `short_usage`, exit 2); `help_text completion`; the command word `completion` in the overview's `Commands:` list (between `update` and `help`) and in `main`'s dispatch. Internal: `comp_commands` (prints `name<TAB>description` per command, from the overview), `comp_options <cmd>` (prints `flag<TAB>description` per `-`-led `OPTIONS` row except `--`, with `-h, --help` rows split into two), `comp_values <cmd>` (prints the non-`-`, non-`<` `OPTIONS` rows' first word: `container`, `sandbox`, and so on).

- [ ] **Step 1: Write `tests/completion.test.sh`** (the failing test first). It uses `tests/fixtures/help-harness.sh` (`h_setup`, `h_run`, `h_fail`, `h_finish`) and runs `.devcontainer/codeo` under `env -i`. Cases, each a function listed in a `cases=( … )` array like `tests/manpage.test.sh`:
  - `case_bash_script_is_valid`: `codeo completion bash` exits 0 with empty stderr; its first line is `# bash completion for codeo`; `bash -n` on it passes; it contains `complete -F _codeo codeo`.
  - `case_zsh_script_is_valid`: exits 0; the first line is exactly `#compdef codeo`; when `zsh` is on `PATH`, `zsh -n` passes, otherwise print `skip: no zsh` and carry on.
  - `case_bash_behaviour`: source the generated script in a `bash` subshell, set `COMP_WORDS`/`COMP_CWORD`, call `_codeo`, print `COMPREPLY`. Assert: `("codeo" "")` offers every command plus `--help --version -h -v`; `("codeo" "he")` offers `help`; `("codeo" "rm" "5" "--")` offers `--container --force --sandbox` and `-h --help` among them and nothing else; `("codeo" "help" "")` offers every command name; `("codeo" "default" "")` offers `container sandbox`; `("codeo" "rm" "--" "")` and `("codeo" "nosuch" "--")` offer nothing.
  - `case_every_flag_of_every_command_is_completed` (the drift guard): for each command in the overview's `Commands:` list, read its `OPTIONS` flags with the same awk the man-page test uses (`in_section … OPTIONS | grep -E '^  -'`), and assert every flag is in `_codeo`'s answer for `("codeo" <cmd> "-")` and appears in the zsh output.
  - `case_the_script_runs_nothing`: sourcing the bash script and calling `_codeo` under stub `docker`, `sbx`, `git`, `gh`, `curl` and `codeo` (from the harness) leaves the `calls` file empty.
  - `case_bad_arguments`: `completion`, `completion fish`, `completion bash zsh` each exit 2, stdout empty, stderr starting `usage: codeo completion`; `completion --help` and `help completion` print the same page and exit 0.

- [ ] **Step 2: Run it and see it fail.**

Run: `bash tests/run.sh completion`
Expected: FAIL, with `case_bash_script_is_valid` reporting a usage error (exit 2) for the unknown command `completion`.

- [ ] **Step 3: Implement `cmd_completion` and `help_text completion` in the template.** The help page has the seven sections the others have (`NAME`, `SYNOPSIS` `codeo completion bash|zsh`, `DESCRIPTION`, `OPTIONS` listing `bash`, `zsh`, `-h, --help` and `--`, `EXIT STATUS` 0/2, `ENVIRONMENT` (none: say so as the other no-variable pages do), `EXAMPLES` including the two install redirects); the page's `DESCRIPTION` names the two install paths of Q2 and the zsh `fpath` line. Add `completion    print the bash or zsh completion script` to the overview's `Commands:` list and `completion) cmd_completion …` to `main`'s dispatch. `cmd_completion` generates by calling `help_text` (never `codeo` itself, never a subprocess that needs the host): the bash script is one `_codeo` function with a `case` on the command word, each branch a `compgen -W "<words>" -- "$cur"`; the zsh script is a `#compdef codeo` file whose `_codeo` uses `_describe` for the commands (first word), for the flags and for the values, escaping `:` and `'` in descriptions, and ends with `if [ "$funcstack[1]" = "_codeo" ]; then _codeo "$@"; else compdef _codeo codeo; fi`.

- [ ] **Step 4: Add the man page entry.** In the template `codeo.1`, add `\fBcodeo completion\fR \fBbash\fR|\fBzsh\fR` under `COMMANDS` (between `update` and `help`, in the `.TP` form of its neighbours) and the two install paths under `FILES`.

- [ ] **Step 5: Update the command lists in the tests.** `commands` in `tests/codeo-help.test.sh` and `tests/manpage.test.sh` becomes `home issue shell open list rm go done default update completion help`; in `tests/codeo-help.test.sh` the loops over `tencommands` include `completion` where the case is valid for it (a command whose page, three help forms and usage line exist) and skip it where it needs a non-flag argument the case does not supply; `tests/codeo-command.test.sh`'s argument-check list gains `completion`.

- [ ] **Step 6: Stamp and render.**

Run: `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`
Expected: the last command exits 0 and prints `containers: ok .devcontainer/codeo` and `containers: ok .devcontainer/codeo.1`.

- [ ] **Step 7: Run the tests.**

Run: `bash tests/run.sh completion && bash tests/run.sh codeo- && bash tests/run.sh manpage && bash tests/run.sh template-manifest`
Expected: each prints `all cases passed` (or the suite's pass line) and exits 0.

- [ ] **Step 8: Commit** the two templates, the three re-rendered files and the tests, by name, as `feat: add codeo completion bash|zsh (#263)`.

### Task 2: `codeo update` writes the completions and never fails on them

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (then re-render), `tests/codeo-command.test.sh`
- Modify: `templates/containers/.devcontainer/codeo.1` (the `update` entry)

**Interfaces:**
- Consumes: `cmd_completion` (Task 1) through the installed `codeo` path `$self`.
- Produces: `upd_comp_note <shell> <what>` (one stderr line, `|| true`); `upd_completions <codeo-path>` (returns 0 always; for each of `bash` and `zsh`: runs `<codeo-path> completion <shell>` into `$upd_tmp/completion.<shell>`; accepts it only when non-empty and its first line starts with `#`; `mkdir -p` the target directory, `chmod 644`, `mv -f` into place; prints `installing <shell> completion` and `installed <shell> completion` around the move; any failure is `upd_comp_note` and the other shell goes on). With `HOME` unset: one note, `HOME is not set`, for both. It is called once, `upd_completions "$self"`, on the line after `upd_new=""` that follows `installed codeo`.

- [ ] **Step 1: Write the failing cases** in `tests/codeo-command.test.sh`, using `update_setup` (extend its curl stub so the default served `codeo` body answers `completion bash` with `# bash completion stub` and `completion zsh` with `#compdef codeo`, and make the cases that write their own `body_codeo` include the same two answers):
  - `t_update_installs_completions`: after `update`, `$HOME/.local/share/bash-completion/completions/codeo` holds the bash stub and `$HOME/.local/share/zsh/site-functions/_codeo` the zsh stub, both mode 644; stdout has `installing bash completion`, `installed bash completion`, `installing zsh completion`, `installed zsh completion`, in that order, immediately after `installed codeo`; stderr is empty; exit 0.
  - `t_update_completion_failure_keeps_the_update_successful`: the served `codeo` exits 1 for `completion`: exit 0, the final line `updated codeo, its four scripts and its man page`, two `codeo: note:` lines on stderr (one per shell), every other file installed, and a pre-existing completion file is byte-identical afterwards.
  - `t_update_completion_empty_output_is_refused`: the served `codeo` prints nothing for `completion zsh`: bash's file is written, zsh's is not, one note, exit 0.
  - `t_update_completion_unwritable_directory`: `$HOME/.local/share/bash-completion` is a regular file: one note naming the directory, zsh's file still written, exit 0.
  - `t_update_completion_home_unset`: `HOME` unset: exactly one note containing `HOME is not set`, exit 0 and the scripts installed.
  Update `t_update_prints_versions_and_each_file` and the other tests that compare `cm_out` whole so their expected stdout gains the four lines after `installed codeo`.

- [ ] **Step 2: Run and see them fail.**

Run: `bash tests/run.sh codeo-command`
Expected: FAIL: `t_update_installs_completions` reports a missing completion file, and `t_update_prints_versions_and_each_file` reports a stdout without the four new lines.

- [ ] **Step 3: Implement `upd_comp_note` and `upd_completions`** beside `upd_man_note` in the template, add the one call, and extend the `update` help page's `DESCRIPTION` (the two install paths, "a problem with a completion is one note on stderr and the update continues") and its `ENVIRONMENT` (`HOME` also names where the completions are installed). Update the man page's `update` entry the same way.

- [ ] **Step 4: Stamp, render, check.**

Run: `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`
Expected: exit 0.

- [ ] **Step 5: Run the tests.**

Run: `bash tests/run.sh codeo-command && bash tests/run.sh manpage && bash tests/run.sh codeo-help && bash tests/run.sh completion`
Expected: each exits 0.

- [ ] **Step 6: Commit** by name as `feat: codeo update refreshes the completions and never fails on them (#263)`.

### Task 3: The install lines and the documentation

**Files:**
- Modify: `docs/quickstart.md` (line ~75 and ~97), `.devcontainer/README.md` (lines ~107, ~116, ~129 and ~322), `docs/setting-up.md` (line ~155), `docs/updating.md` (line ~142), `docs/container-templates.md` (the audit table row for the man page path), `tests/quickstart.test.sh`

**Interfaces:**
- Produces: the install line, in the three places that show codeo's own and the project form: `mkdir -p` first names `~/.local/share/bash-completion/completions` and `~/.local/share/zsh/site-functions` besides the two directories it names today, and the line ends, after the existing man page `curl`, with ` && ~/.local/bin/codeo completion bash > ~/.local/share/bash-completion/completions/codeo && ~/.local/bin/codeo completion zsh > ~/.local/share/zsh/site-functions/_codeo`. The existing order (`chmod +x` before the man page fetch, the man page fetch last of the downloads) is unchanged.

- [ ] **Step 1: Write the failing assertions** in `tests/quickstart.test.sh`'s install-line case: the line still passes every existing assertion, and also contains `codeo completion bash > ~/.local/share/bash-completion/completions/codeo` and `codeo completion zsh > ~/.local/share/zsh/site-functions/_codeo`, after the `codeo.1` fetch.

- [ ] **Step 2: Run and see it fail.**

Run: `bash tests/run.sh quickstart`
Expected: FAIL: `the install line does not write the bash completion`.

- [ ] **Step 3: Edit the install lines** in the four places named under Files, using the form above (the project form keeps `<owner>/<repo>/<base>` in its two URLs).

- [ ] **Step 4: Write the prose.** `docs/quickstart.md` section 4 gains, after the `MANPATH` paragraph, the completion activation: bash needs the bash-completion package (or `source ~/.local/share/bash-completion/completions/codeo` in `~/.bashrc`); zsh needs `fpath=(~/.local/share/zsh/site-functions $fpath)` before `autoload -U compinit && compinit` in `~/.zshrc`; open a new terminal; `codeo <Tab>` then completes. The sentence about `codeo update` and an installed `codeo` that predates the man page now says it predates the man page and the completions, and still says to run `codeo update` a second time. `.devcontainer/README.md`: the install-line prose, the `codeo update` paragraph (it also writes the two completion files, a problem is one note) and the command table row gain `completion`; `docs/updating.md`'s `codeo update` paragraph says the same; `docs/container-templates.md`'s audit table adds the two completion paths beside the man page path (same reason: every adopted project's `codeo` writes them) and `docs/setting-up.md`'s paragraph around line 93-96 names them where it names the man page.

- [ ] **Step 5: Run the tests.**

Run: `bash tests/run.sh quickstart && bash tests/run.sh readme && bash tests/run.sh links && bash tests/run.sh containers`
Expected: each exits 0 (a `links` run that does not exist yet is skipped: the pattern matches no file and the command still exits 0).

- [ ] **Step 6: Commit** by name as `docs: install and document the completions (#263)`.

### Task 4: Changelog and the whole suite

**Files:**
- Create: `changelog.d/263.md`

- [ ] **Step 1: Write the changelog fragment**, in the form of `changelog.d/265.md`: the `codeo completion bash|zsh` command, the two install paths, that `codeo update` refreshes them and never fails on them, that the `~/.zshrc` `fpath` line is documented and never written, and that an older `codeo` needs a second `codeo update`; end with `(#263)`.
- [ ] **Step 2: Run the whole suite.**

Run: `bash tests/run.sh`
Expected: exits 0 and ends with the suite's all-passed line; `bash scripts/containers.sh --check` also exits 0.

- [ ] **Step 3: Commit** `changelog.d/263.md` as `docs: changelog for the completions (#263)`.

## Self-review

- Criterion 1 (Tab completes the commands and each command's flags): Task 1, `case_bash_behaviour` and the drift guard. Criterion 2 (installed and refreshed by `update`): Task 3 (the install line) and Task 2 (`t_update_installs_completions`). Criterion 3 (a failure leaves the update successful): Task 2's four failure cases.
- Type consistency: `cmd_completion`, `comp_commands`, `comp_options`, `comp_values` (Task 1) and `upd_completions`, `upd_comp_note` (Task 2) are named the same wherever they appear.
- Proportion: four tasks, no function body written out; each task ends with a runnable proof.
