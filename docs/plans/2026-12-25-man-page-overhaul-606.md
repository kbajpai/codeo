# `codeo(1)` Man Page Overhaul Implementation Plan (#606)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `codeo.1` and the `codeo help` texts describe every command, flag, exit code, variable and file that
`codeo` accepts or uses, the page is easy to scan, and `mandoc -T lint` prints nothing.

**Architecture:** One page, grouped with `.SS` subsections. The help texts are fixed first, because completions are
generated from them and `tests/manpage.test.sh` compares the page with them. The page is then restructured, then
completed, then cleaned of roff problems. Each step is pinned by a test written before the change.

**Tech Stack:** roff (`man` macros), bash 3.2+, `mandoc`, the repository's bash test suites.

**Spec:** https://github.com/kbajpai/codeo/issues/606 (answers to the planning questions: `.codeo/606/plan.md`, Q1-Q5)

## Global Constraints

- Behaviour, flags and exit codes do not change. Output changes only in help texts and generated completions.
- One page, `codeo.1`. Top-level `.SH` list stays: NAME, SYNOPSIS, DESCRIPTION, COMMANDS, OPTIONS, EXIT STATUS,
  ENVIRONMENT, FILES, EXAMPLES, SEE ALSO.
- Reorganise and tighten wording; **drop no fact**.
- Edit only `templates/containers/.devcontainer/{codeo,codeo.1}`. The `.devcontainer/` copies are generated:

  ```bash
  bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check
  ```

  Tests read the `.devcontainer/` copies, so run this after every template edit and before every test run.
  Commit the templates, the copies and `templates/containers.manifest` together.
- The template keeps its `@CODENAME@`, `@REPO_SLUG@` and `@BASE_BRANCH@` placeholders; never write `codeo` where a
  placeholder stands now.
- Help texts keep their seven headings. New `OPTIONS` rows use the existing shape (two spaces, flag, optional
  `<value>`, two or more spaces, description), which `comp_options` parses.
- No `groff` is added to the dev image.
- Documentation pages under `docs/`: none changes. The change moves no behaviour, and no Markdown page was found
  to contradict the page.
- No invariants document and no shared environment are configured.

## Review Focus

- An adopter with a 30-character codename: the rendered page should still give no `mandoc` warning.
- A line that starts with `.` or `'` after rewrapping is read as a roff request: its text should still render.
- A renderer at 80 columns meeting a long `\fB...\fR` token (the XDG path, a synopsis): it should wrap, not overflow.
- `codeo <command> --caps x --help`, `--host x --help`, `--runtime x --help`: should print help, as today.
- Tab after `--runtime`, `--host`, `--caps` or `--interval`: should not offer positional values.

## File Structure

| File | Change |
|---|---|
| `templates/containers/.devcontainer/codeo` | help texts; value-flag lists in `comp_bash` and `comp_zsh`; embedded page (generated) |
| `templates/containers/.devcontainer/codeo.1` | the page |
| `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers.manifest` | generated |
| `tests/completion.test.sh` | expected flags per command; value flags |
| `tests/manpage.test.sh` | guards a-e; `flat` helper; content assertions |
| `changelog.d/606.md` | release note |

---

### Task 1: Help texts and completions list every accepted flag

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`help_text`, `comp_bash`, `comp_zsh`)
- Test: `tests/completion.test.sh`, `tests/manpage.test.sh`

**Interfaces:**
- Produces: help `OPTIONS` rows for every public flag; Task 2's page checks read them.

- [ ] **Step 1: Write the failing tests**

In `tests/completion.test.sh`, add `case_each_command_offers_exactly_its_flags` (and list it in `cases`). For each
command, `complete_with codeo <cmd> -` must equal this set, sorted, plus `-h` and `--help`:

| Command | Flags besides `-h`, `--help` |
|---|---|
| `home` | `--engine --rebuild --verbose` |
| `issue` | `--allow-privileged --caps --container --engine --host --override --rebuild --runtime --sandbox --verbose --worktree --yes` |
| `shell`, `open` | `--container --override --runtime --sandbox --worktree` |
| `list`, `ls` | `--full --verbose` |
| `rm` | `--container --force --override --runtime --sandbox --worktree` |
| `go` | `--allow-privileged --caps --container --engine --host --runtime --sandbox --verbose --worktree --yes` |
| `done` | `--container --runtime --sandbox --worktree` |
| `project` | `--base --codename --repo --unset` |
| `update` | `--cli-only --color=always --color=auto --color=never --check --dry-run --quiet -q --version` |
| `serve` | `--caps --plain` |
| `gate` | `--dry-run --interval --no-merge --once --project --sources` |
| `default`, `engine`, `completion`, `help` | none |

`--print-path` and `--pool-rows` are internal and appear in no set. Update the `codeo rm 5 -` expectation in
`case_bash_behaviour` to match. In `case_bash_color_depth_and_value_flags` add: `codeo go --runtime ""` offers
exactly `container` and `worktree`; `codeo go --host ""`, `codeo go --caps ""`, `codeo serve add --caps ""` and
`codeo gate watch --interval ""` offer nothing.

In `tests/manpage.test.sh`, add guard (b), `case_help_synopsis_flags_are_in_options`: for `overview` and every
command in `$commands`, each `--flag` found in the whole `SYNOPSIS` section (all its lines) starts an `OPTIONS` row
of the same help text, alone or in a comma list such as `--verbose, --full`. `--version` and `--help` count for the
overview. `--color=...` matches the `--color=WHEN` row.

- [ ] **Step 2: Run them and see them fail**

Run: `bash tests/completion.test.sh; bash tests/manpage.test.sh`
Expected: FAIL lines naming `--worktree`, `--runtime`, `--host`, `--caps`, `--interval`, `--once`, `--sources`.

- [ ] **Step 3: Fix the help texts**

- `SYNOPSIS`: add `--worktree` to the `--container|--sandbox` group and `[--runtime container|worktree]` to `issue`,
  `shell`, `open`, `rm`, `go`, `done`; add `[--host <name>] [--caps <c1,c2,...>]` to `issue` and `go`; add
  `[--caps <c1,c2,...>]` to `serve add`.
- `OPTIONS`: add the matching rows. `--worktree`: a native git worktree. `--runtime <container|worktree>`: the
  same choice as `--container` or `--worktree`. `--host <name>`: start on that pool host (`local` is this machine).
  `--caps <c1,c2,...>`: a host that has these capability tags; for `serve add`, the tags the host is given.
  `--host` and `--caps` do not apply to a sandbox. In `gate`, add rows that begin `--interval <s>`, `--once` and
  `--sources`.
- Prose: the overview and command `NAME`/`DESCRIPTION` lines that say "container or sandbox" also name worktrees
  (`open`, `shell`, `rm`, `done`, `list` overview lines; the page `NAME` wording is
  `work a GitHub issue in a dev container, an sbx sandbox or a git worktree`). `codeo default` still accepts only
  `container` and `sandbox`; do not change that.
- `serve`: the `pool.conf` line is `<name> <user> <address> <port> [caps=<c1,c2>]`.
- `open`: replace `/workspaces/codeo-N` and `codeo-N` with the `@CODENAME@-N` form.
- Overview and `issue`/`go` `ENVIRONMENT`: add `CODEO_WORKTREE_ROOT` where the command reads it.
- `comp_bash` and `comp_zsh`: add `--runtime`, `--host`, `--caps`, `--interval` to both value-flag lists (the
  `skip=1` case and the `prev` case). `--runtime` completes `container worktree`, as `--engine` completes
  `claude agy`.

- [ ] **Step 4: Regenerate, run the tests, fix pinned strings**

Run the pipeline command from Global Constraints, then `bash tests/run.sh`.
Expected: exit 0. A test that pins an old usage or help line is updated to the new line, and nothing else in it.

- [ ] **Step 5: Commit**

`fix(cli): list every accepted flag in help and completions (#606)`

**Proof of done:** `bash tests/run.sh` exits 0, and `bash scripts/containers.sh --check` exits 0.

---

### Task 2: Group `COMMANDS` and give `OPTIONS` one entry per flag

**Files:**
- Modify: `templates/containers/.devcontainer/codeo.1`
- Test: `tests/manpage.test.sh`

**Interfaces:**
- Consumes: Task 1's help `OPTIONS`.
- Produces: the five `.SS` titles below; Task 3 writes prose inside them.

- [ ] **Step 1: Write the failing guards**

`case_synopsis_flags_have_one_option_entry` (guard a), for both pages: collect every `--flag` on a COMMANDS tag
line (the line after `.TP`, and each further line joined to it by `.br`). Each must appear on exactly one `.TP` tag
line in OPTIONS. Also: no flag appears on two OPTIONS tag lines.

`case_commands_are_grouped` (guard e), for both pages: the `.SS` lines inside COMMANDS are exactly, in order,
`Workspaces`, `Settings`, `Host service and pool`, `Merge queue`, `Maintenance`, and no `.TP` comes before the
first `.SS`. Each command sits in its group:

| Group | Commands, in this order |
|---|---|
| Workspaces | `home issue go shell open list rm done` |
| Settings | `default engine project` |
| Host service and pool | `serve` |
| Merge queue | `gate` |
| Maintenance | `update completion help` |

Also repair `case_every_flag_is_described`, which checks no flag today: it runs `sed 's/  .*//;s/^ *//'`, which
cuts each row at its own leading spaces. Swap to `sed 's/^ *//;s/  .*//'`, and fail when a command's extracted flag
list is empty (`default`, `engine`, `completion` and `help` still yield `-h` and `--help`).

- [ ] **Step 2: Run and see them fail**

Run: `bash tests/manpage.test.sh`
Expected: FAIL for both new cases and the repaired one (`--worktree`, `--plain` without an entry, `--verbose` twice,
no `.SS`).

- [ ] **Step 3: Restructure the page**

- Add the `.SS` headings and move the command entries under them. Keep `update` before `help`:
  `case_update_entry_describes_release_tags_and_check` reads from one to the other.
- Split the long entries (`go`, `list`, `update`, `serve`, `gate`) into paragraphs with `.IP` or `.RS`/`.TP`/`.RE`
  tagged items, one topic each. For `gate`, the subcommands `run`, `next`, `watch`, `queue`, `unqueue`, `status`,
  `settings`, `config set|unset|get|show` become tagged items in the `gate` entry.
- Remove the `config set ...` and `settings --sources` entries from OPTIONS; their text moves to the `gate` entry.
  OPTIONS keeps a `\-\-sources` entry.
- OPTIONS order: `--project`, `-h, --help`, `--version, -v`, `--`; then alphabetical by long name:
  `--allow-privileged --base --caps --cli-only --codename --color --container --dry-run/--check --engine --force
  --host --interval --no-merge --once --override --plain --quiet --rebuild --repo --runtime --sandbox --sources
  --unset --verbose/--full --worktree --yes`. Every entry names the commands it applies to.
- One `--verbose, --full` entry that covers both meanings (build output for `home`, `issue`, `go`; extra columns
  for `list`).
- EXIT STATUS stays numeric; ENVIRONMENT becomes alphabetical; FILES is ordered by directory.

- [ ] **Step 4: Regenerate and run**

Run the pipeline command, then `bash tests/run.sh`. Expected: exit 0.

- [ ] **Step 5: Commit**

`docs(man): group codeo(1) commands and order its options (#606)`

**Proof of done:** `bash tests/run.sh` exits 0.

---

### Task 3: Make the content complete and current

**Files:**
- Modify: `templates/containers/.devcontainer/codeo.1`
- Test: `tests/manpage.test.sh`

**Interfaces:**
- Consumes: Task 2's groups and OPTIONS order.

- [ ] **Step 1: Write the failing assertions**

Add `flat() { tr '\n' ' ' | tr -s ' '; }` to the test (phrase checks go through it, so wrapping cannot break them).
Add `case_content_is_complete`, for both pages:

| Section | Must contain (normalised text) |
|---|---|
| NAME | `git worktree` |
| DESCRIPTION | `worktree`, `codeo project`, `codeo gate`, `pool` |
| COMMANDS | `--print-path`, `--pool-rows`, `caps=` |
| EXAMPLES | `codeo project`, `codeo engine`, `codeo gate`, `codeo serve hosts`, `--worktree`, `--caps`, `codeo home --verbose` |
| ENVIRONMENT | `CODEO_NO_MAN_PAGE`, `TMPDIR` |
| FILES | `codeo-worktree.sh`, `projects.json`, `gate.json`, `pool.conf`, `worktrees` |
| SEE ALSO | `codeo-worktree.sh` |

Also assert that the sentence naming `--print-path` and the one naming `--pool-rows` each contain `internal`.

- [ ] **Step 2: Run and see it fail**

Run: `bash tests/manpage.test.sh`. Expected: FAIL lines for `case_content_is_complete`.

- [ ] **Step 3: Write the content**

Check each statement against `templates/containers/.devcontainer/codeo` before writing it.

- DESCRIPTION: the three workspace kinds, multi-project use, host pools, the merge queue.
- `shell`, `open`, `list`, `rm`, `done`: cover worktrees wherever the code does (`detect_kind`, `host_kinds`,
  `cmd_list`); say how a kind is chosen when more than one exists.
- `issue`, `go`: what `--host` and `--caps` do, including the `workspace.runtime` and `workspace.capabilities`
  defaults from `.codeo/config.json` (`workspace_cfg_defaults`).
- `serve`: `pool.conf` has an optional fifth field `caps=<c1,c2>`; capability tags match
  `^[a-z][a-z0-9_-]{0,23}$` with no duplicates.
- Internal flags, one sentence each: `--print-path` in the `open` entry, `--pool-rows` in the `list` entry, each
  saying it is internal, used by the pool, and not run by hand.
- ENVIRONMENT: add `CODEO_NO_MAN_PAGE` (when non-empty, no command installs the missing man page) and `TMPDIR`
  (where `update --check` stages downloads). Add one paragraph naming the variables `codeo` sets for the programs it
  runs, as internal and not to be set by hand: `CODEO_CHECKOUT`, `CODEO_ISSUE_QUIET_POOL_NOTE`, `CODEO_LAUNCH`,
  `CODEO_POOL_HOLDER_KIND`, `CODEO_PROJECT_CODENAME`.
- FILES: `codeo-worktree.sh` is downloaded the first time a worktree command needs it. **Do not** write that
  `codeo update` refreshes it: it downloads six scripts, and this is not one. Add entries for
  `$XDG_CONFIG_HOME/codeo/projects.json`, `$XDG_CONFIG_HOME/codeo/gate.json`, `$CODEO_SERVE_HOME/pool.conf` and the
  worktree root.
- EXAMPLES: one `.TP` or commented group per area, with at least:
  `codeo issue 42 \-\-worktree`, `codeo go 42 \-\-caps gpu`, `codeo home \-\-verbose`, `codeo project add`,
  `codeo project use backend`, `codeo engine agy`, `codeo serve add buildbox me@buildbox.example \-\-caps gpu`,
  `codeo serve hosts`, `codeo gate status`, `codeo gate run 12 \-\-dry\-run`.
- SEE ALSO: add `codeo-worktree.sh`.

- [ ] **Step 4: Regenerate and run**

Run the pipeline command, then `bash tests/run.sh`. Expected: exit 0.

- [ ] **Step 5: Commit**

`docs(man): cover worktrees, projects, pools and gate in codeo(1) (#606)`

**Proof of done:** `bash tests/run.sh` exits 0.

---

### Task 4: Roff hygiene and a silent lint

**Files:**
- Modify: `templates/containers/.devcontainer/codeo.1`
- Test: `tests/manpage.test.sh`

- [ ] **Step 1: Write the failing guards**

`case_no_unescaped_hyphens_or_non_ascii` (guard c), for both pages, ignoring `.\"` comment lines:
- no byte outside printable ASCII and tab (`LC_ALL=C grep`);
- after deleting every `\-`, no `--` followed by a letter anywhere;
- after deleting every `\-`, no `-` left inside a bold or italic span (`\fB...` or `\fI...` up to the next `\fR`,
  `\fP`, `\fB` or `\fI`) or in the arguments of `.B`, `.I`, `.BR`, `.IR`, `.BI`.

English compounds in plain text (`read-only`, `per-owner`) stay as plain `-`.

`case_mandoc_lint_is_silent` (guard d): for both pages, `mandoc -T lint <page>` exits 0 and prints nothing on
either stream; without `mandoc`, print `skip: no mandoc` and pass.

Update `case_no_placeholder_survives_a_render` so its `codeo-home` and `~/codeo` checks read the normalised text
(`sed 's/\\-/-/g'`), or escaping would hide a hard-coded name from them. Switch other phrase checks that would
break across lines to `flat`.

- [ ] **Step 2: Run and see them fail**

Run: `bash tests/manpage.test.sh`
Expected: FAIL for both guards (unescaped hyphens, `✓`/`✗`, `STYLE: input text line longer than 80 bytes`).

- [ ] **Step 3: Clean the source**

- Wrap every source line to 80 bytes or fewer, breaking at sentence ends first, then at clause boundaries. A
  continuation line never starts with `.` or `'` (put `\&` before it if it must). Long `.B` synopsis lines are
  split with `\c` or one macro line per part.
- Escape hyphens in flags, filenames, paths, command and script names, and container and volume names.
- Replace `✓` and `✗` with the words "a check mark" and "a cross".
- Fix any other note `mandoc -T lint` prints.

- [ ] **Step 4: Regenerate, lint, render**

Run the pipeline command, then:

```bash
mandoc -T lint templates/containers/.devcontainer/codeo.1
mandoc -T lint .devcontainer/codeo.1
mandoc -T ascii -O width=80 .devcontainer/codeo.1 | col -b | awk 'length > 80'
bash tests/run.sh
```

Expected: the first three print nothing; the suite exits 0. Then read the whole 80-column render once, checking
tag indentation and `.SS` spacing.

- [ ] **Step 5: Commit**

`docs(man): make codeo(1) pass mandoc lint and escape its hyphens (#606)`

**Proof of done:** `mandoc -T lint .devcontainer/codeo.1` prints nothing and `bash tests/run.sh` exits 0.

---

### Task 5: Release note and full checks

**Files:**
- Create: `changelog.d/606.md`

- [ ] **Step 1: Write the fragment**

```markdown
- `codeo(1)` is reorganised into grouped sections and now covers worktrees, projects, pool capability tags and every flag; `codeo help` and Tab completion list `--worktree`, `--runtime`, `--host`, `--caps` and the `gate watch` flags (#606).
```

- [ ] **Step 2: Run every check**

```bash
bash tools/man-embed.sh --check
bash scripts/containers.sh --check
bash tools/shellcheck.sh
bash tests/mac-check.sh
bash tests/run.sh
```

Expected: each exits 0.

- [ ] **Step 3: Commit**

`docs(changelog): note the codeo(1) overhaul (#606)`

**Proof of done:** all five commands in Step 2 exit 0.

---

### Task 6: Look at the page on Linux and macOS

**Files:** none.

Runs on: the engineer's host

- [ ] **Step 1: Linux (`groff`)**, from a checkout of the branch, in an 80-column terminal:

```
man -l .devcontainer/codeo.1
```

Expected: no warning; flags show and copy as ASCII `-`; headings and tags line up.

- [ ] **Step 2: macOS**, from a checkout of the branch, in an 80-column terminal:

```
mandoc -a .devcontainer/codeo.1
```

Expected: the same.

**Proof of done:** the engineer says both renders look right.
