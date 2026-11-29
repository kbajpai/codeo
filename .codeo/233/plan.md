# Issue #233 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/233 |
| Branch | `docs/233-make-codeo-command-s-help` |
| Updated | 2026-11-29 |

## Where this stands

Round 1, done. Q1-Q5 are answered ("go with your picks") and the plan is approved and committed: `docs/plans/2026-11-29-posix-help-quickstart-233.md`. Next step: `/codeo:implement`. Exploration covered the host command, the four scripts it wraps, `install.sh`, the tests that pin their help, the docs that quote it and the templates. The calls I will make unless you object are under `## Notes`.

What exploration found that shapes the questions:

- `codeo` is installed by one `curl` line and nothing else (`install.sh` installs the plugins only), and `codeo update` downloads exactly five files and refuses to leave anything but `codeo` beside it in the install directory. A man page is a sixth file, so both paths change and so do the tests that pin "five" (`tests/codeo-command.test.sh`).
- `codeo`, `codeo-container.sh`, `codeo-track.sh` and `codeo-sandbox.sh` each exist twice, in `.devcontainer/` (or `.sbx/`) and under `templates/containers/`, differing by placeholders. Every help edit is made twice. `codeo-host.sh` must stay byte-identical to its template (tested).
- `install.sh`'s help is already one stdout line with exit 0, pinned by exact equality in `tests/install.test.sh`. The README's install options must all appear in `--help` (tested).
- The command is called `codeo` in every adopting project; only container names use the codename. So one man page name serves all projects.
- No man tooling exists in the repository or the dev container image (`man` is present here, `groff` and `mandoc` are not), so the page is hand-written roff and the tests check its structure, not its rendering.

## Questions

### Q1 — How does the man page reach the host, and where does its source live?

**Why it matters:** `man codeo` must work "after the documented install line", and `codeo update` must refresh it. Today that line downloads one file and `codeo update` downloads five and fails if anything but `codeo` is left in the install directory. The choice decides what changes in `cmd_update`, the install line in three docs, and the tests that pin the count.

- **A. A `codeo.1` roff file in the repository, downloaded like a script.** Source `.devcontainer/codeo.1`; the install line gains a second `curl` into `~/.local/share/man/man1/codeo.1`; `codeo update` downloads it as a sixth file into the same directory (honouring `$XDG_DATA_HOME`), and the man page is replaced atomically like the scripts. A failed man page download warns and does not fail the update. A test keeps its sections and flags in step with `codeo help`. Simple to read and review; a second file to keep in step.
- **B. `codeo` carries the roff and writes it itself.** A heredoc in the script, and a command (`codeo man --install`, say) writes it; the install line becomes the download plus that call, and `update` calls it after replacing `codeo`. One file to download and no drift between script and page, but it adds a command, puts about 150 lines of roff inside a bash script, and is harder to review or lint.
- **C. Generate the page from the help text** at build time. Needs a tool the repository does not have (`help2man`, `pandoc`); rejected on that ground.

I recommend A: the page is a reviewable document, `update` stays a list of downloads, and the drift test is cheap.

**Options:** A (recommended) · B · no preference, you pick.

**Answer:**
A: a `codeo.1` roff file in the repository, downloaded like a script. As recommended. Given in the conversation: "go with your picks".

### Q2 — Do `codeo-host.sh` and `codeo-track.sh` get `-h`/`--help` too?

**Why it matters:** the issue's scope (your answer to its Q2) names `codeo`, the scripts it wraps (`codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh`) and `install.sh`, but the third acceptance criterion lists only `codeo-container.sh`, `codeo-sandbox.sh` and `install.sh`. `codeo-host.sh` is only ever run by the other two scripts; `codeo-track.sh` is documented as a command people type (`.devcontainer/README.md`, "The tracking comment") and the skills call it.

**Options:** all five scripts and `install.sh`, each with the seven sections (ENVIRONMENT says "none" where there is none) — about 20 lines each, and tested the same way (recommended) · only the three the criterion names, leaving `codeo-host.sh` and `codeo-track.sh` as they are · the three plus `codeo-track.sh`.

**Answer:**
All five scripts and `install.sh`, each with the seven sections. As recommended. Given in the conversation: "go with your picks".

### Q3 — Do projects that adopt the container templates get the man page too?

**Why it matters:** an adopting project's `codeo update` downloads from its own repository (`@REPO_SLUG@`, `@BASE_BRANCH@`), so once `codeo update` fetches a sixth file, a project whose repository has no `codeo.1` gets a 404. It also decides whether `templates/containers/.devcontainer/codeo.1` exists, and `scripts/containers.sh` would then render and check it as a managed file (so `/codeo:doctor`'s `containers` line reports a project that has not re-rendered).

**Options:** yes — add the page to `templates/containers/` as a managed file, and make the man page download non-fatal in any case so a project that has not re-rendered still updates (recommended) · no — codeo's own repository only, with the man page step skipped when the project's repository lacks it, at the cost of two behaviours in `update`.

**Answer:**
Yes: the page goes into `templates/containers/` as a managed file, and the man page download is non-fatal. As recommended. Given in the conversation: "go with your picks".

### Q4 — Which route does the quick start lead with?

**Why it matters:** "a bare macOS or Linux host to a running `codeo home`" has two routes with different prerequisites. The container route needs Docker (and `flock`, `jq`, `gh`, bash 4.3 on macOS); the sbx route needs the `sbx` tool, its login and secrets, and VS Code Remote-SSH (`.sbx/README.md`). Lead with both and the guide doubles in length and stops being quick.

**Options:** the container route as the main path, with a short "or use a sandbox" section that links to `.sbx/README.md` (recommended) · both routes written out in full, side by side · the container route only.

**Answer:**
The container route as the main path, with a short sandbox section linking to `.sbx/README.md`. As recommended. Given in the conversation: "go with your picks".

### Q5 — #220 changes four of the test files this plan changes. How do the two coordinate?

**Why it matters:** `#220` (`fix/220-make-shell-tests-deterministic-under`, assignee `kbajpai`, step `qc`, sent back to `/codeo:plan` by its first QC round) changes `glob:tests/codeo-command.test.sh`, `glob:tests/install.test.sh`, `glob:tests/sandbox.test.sh` and `glob:tests/cmd-mode.test.sh` (the tokens `overlap.sh` prints). This plan has to edit the help and usage cases in each of them (about forty cases in `tests/codeo-command.test.sh` alone), and add new cases that use the helpers #220 may be rewriting. Whichever merges second resolves the conflicts.

**Options:** *proceed and coordinate* — start from `origin/main` and merge it at the start of each round, and put new cases in new files where that is possible (recommended; #220 is back in planning, so waiting on it has no end date) · *sequence after #220* — this plan waits until #220 is merged · *re-scope* — leave `tests/sandbox.test.sh`, `tests/cmd-mode.test.sh` and `tests/install.test.sh` out and give `codeo-container.sh`, `codeo-sandbox.sh` and `install.sh` their help in a follow-up issue.

**Answer:**
Proceed and coordinate: merge `origin/main` at the start of each round. As recommended. Given in the conversation: "go with your picks".

## Notes

**Calls I will make unless you object** (each is a default the issue left open; none changes what the issue asks for):

1. **One page, `codeo(1)`.** It has a subsection per command (`home`, `issue`, `shell`, `open`, `list`, `rm`, `go`, `done`, `default`, `update`, `help`, `--version`) and a SEE ALSO naming the scripts. No page per command and none for the scripts: they get `--help`.
2. **`-h`/`--help` anywhere among a command's arguments** prints that command's help to stdout, exits 0 and runs nothing (checked before any argument validation, before `ensure_home`, before any network call). `codeo help <command>` prints the same text. `codeo help <unknown>` is a usage error. `--` ends option parsing in every tool; since no positional starts with `-`, it is accepted and ends the flag scan (`codeo rm -- 5` works, `codeo rm 5 -- --force` is a usage error).
3. **A usage error** writes `usage: codeo <command> [args]` (the command's own synopsis line when a command was named) and `Try 'codeo --help' for more information.` to stderr, exits 2 and writes nothing to stdout. The messaged form (`codeo: --rebuild applies only to a container, …`) keeps its message as the last stderr line. The tests that pin the full list in stderr (`t_help_names_kind_flags`, `t_usage_and_help_list_yes`, `t_usage_and_help_list_go_and_done`, `t_help_and_usage_list_version`) are rewritten to pin the new text, as Q5 of the issue allowed. `usage: codeo-container.sh home` stays a substring of that script's usage (`tests/cmd-mode.test.sh` pins it), as does `usage: codeo-sandbox.sh`'s exact line for a bare call.
4. **Bash levels do not move.** `codeo-container.sh`, `codeo-host.sh`, `codeo-track.sh` stay bash 3.2 clean, `codeo` and `codeo-sandbox.sh` 4.3, and `install.sh` parses `-h` before its bash and tool checks, as it does now (a test pins that).
5. **`CODEO_VERSION` stays 1.0.12.** The release is #234. The man page's `.TH` line carries the version too, so the release checklist's step 6 gains the man page as a place the version moves, and a test compares it to `CODEO_VERSION`.
6. **The quick start** is `docs/quickstart.md` plus a short "Quick start" pointer in the README's `## Start here` (not a new `##` heading: `tests/readme.test.sh` pins the heading list). It covers the prerequisites per OS (macOS: Homebrew bash 4.3+, `flock`, `jq`, `gh`, Docker; Linux; Windows through WSL2), the zsh and bash profile line for `~/.local/bin`, the plugin install, the `codeo` install, `codeo home`, and a first issue. A test extracts every `codeo …` line in its fenced blocks and checks that `codeo` accepts it (argument validation only, with the stubs the command tests already use).
7. **Whether `man` finds `~/.local/share/man` by itself** differs by host (man-db derives it from `PATH` entries; macOS may need a `MANPATH` line). I can check Linux in this container only (and `man` here has no renderer); the macOS check is a task the engineer runs on their host, marked `Runs on: the engineer's host`, and the quick start carries the `MANPATH` line if it turns out to be needed.
8. **One PR.** The change is one body of work (help in code, the page, the guide, the docs and tests that pin them).
9. **Changelog:** `changelog.d/233.md`. No invariants document is configured, no shared environment (no lease marker), no `wiki` module.

**Footprint against other workflows.** `#198` (`feat/198-stop-run-files-intake-drafts`, step `init`) touches skills, `scripts/intake.sh`, `docs/dossier.md` and `docs/skills*.md`: no overlap with the files above. `#220` overlaps as Q5 says. This change touches nothing under `skills/**`, so it takes no `skill:` lease.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-11-29-posix-help-quickstart-233.md` (committed) |
| Shape | a plan under `docs/plans/`, 18 checkbox tasks, each with its own proof command; no separate reference doc, the decisions are in the plan |

**Decisions.** Help lives in each tool as a `help_text` function under one seven-section layout (`NAME`, `SYNOPSIS`, `DESCRIPTION`, `OPTIONS`, `EXIT STATUS`, `ENVIRONMENT`, `EXAMPLES`), checked before any validation or side effect. `-h`/`--help` anywhere before a `--` prints that command's help, exit 0; after `--` an argument starting with `-` is a usage error. A usage error is the usage plus a `Try '<tool> --help'` line, exit 2, nothing on stdout. All of `codeo`, the four host scripts and `install.sh` get this (Q2). The man page is a hand-written `.devcontainer/codeo.1`, fetched by the install line and by `codeo update` as a sixth, non-fatal download into `~/.local/share/man/man1` (Q1; `$XDG_DATA_HOME` dropped because `man` does not read it); it is a managed template file, so adopting projects get it (Q3). The quick start leads with the container route (Q4). `CODEO_VERSION` stays 1.0.12 (release is #234). Tests: new files for every new case, edits to the four files shared with #220 limited to cases that pin the old text (Q5, proceed and coordinate).

**Options rejected.** A man page written by the script itself (`codeo man --install`) and one generated from the help text (needs `help2man` or `pandoc`); help for only the three scripts the acceptance criterion names; leaving the man page out of the templates; a sandbox-first or two-route quick start; sequencing after, or re-scoping around, #220.

**Documentation the plan changes.** `docs/quickstart.md` (new), `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/container-templates.md`, `docs/home-checkout.md`, `docs/release-checklist.md`, `changelog.d/233.md`. No wiki module.

**Intake questions resolved here.** None (intake's Q1-Q6 were answered before filing). `engineering:system-design` and `engineering:architecture` were not installed; their structure was applied directly. Work found and not filed: none.


### Footprint

```
files:      .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/codeo-container.sh, .devcontainer/codeo-host.sh, .devcontainer/codeo-track.sh, .sbx/codeo-sandbox.sh, install.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo-host.sh, templates/containers/.devcontainer/codeo-track.sh, templates/containers/.sbx/codeo-sandbox.sh, scripts/containers.sh, tests/fixtures/help-harness.sh, tests/codeo-help.test.sh, tests/script-help.test.sh, tests/manpage.test.sh, tests/quickstart.test.sh, tests/codeo-command.test.sh, tests/cmd-mode.test.sh, tests/sandbox.test.sh, tests/install.test.sh, tests/readme.test.sh, tests/containers.test.sh, docs/quickstart.md, README.md, .devcontainer/README.md, .sbx/README.md, docs/container-templates.md, docs/home-checkout.md, docs/release-checklist.md, changelog.d/233.md, docs/plans/2026-11-29-posix-help-quickstart-233.md
wiki:       none
exclusive:  none
sequenced:  beside #220 — tests/codeo-command.test.sh, tests/install.test.sh, tests/sandbox.test.sh, tests/cmd-mode.test.sh (Q5)
```

## Log

- 2026-11-29 — Q1-Q5 raised · cost: 6m · fable-5-2 76k in + 638k cached / 5k out · sonnet-5-5 313k in + 6.2M cached / 44k out
- 2026-11-29 — planned: docs/plans/2026-11-29-posix-help-quickstart-233.md · cost: 25m · fable-5-2 76k in + 638k cached / 5k out · sonnet-5-5 396k in + 9M cached / 105k out
