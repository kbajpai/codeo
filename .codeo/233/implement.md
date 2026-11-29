# Issue #233 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/233 |
| Branch | `docs/233-make-codeo-command-s-help` |
| Updated | 2026-11-29 |

## Where this stands

Round 3 (send-back from qc round 2), done. F10 and F11 are fixed, with the F12 minors that hold. The build passes, `bash tests/run.sh` ended `all cases passed` and `bash scripts/containers.sh --check` exits 0 at `cdc6424`. Next step: `/codeo:qc`.

## Questions

### Q1 — #198 changed `README.md`, a file this change also changes. How do we handle it?

**Why it matters:** `overlap.sh 233` printed `198	README.md`. #198 (`feat/198-stop-run-files-intake-drafts`, assignee kbajpai, step implement, waits `/codeo:qc`) has a one-line change in `README.md` (the `/codeo:issue` draft path becomes `.codeo/intake/new-<slug>.<login>/issue.md`, around line 333). This branch edits `README.md` in several places (a quick start subsection, Installing and Updating, the managed list, the `24 written, 1 kept` transcript), and round 2 touches it again for F6 and F7. #198 does not list `README.md` in its footprint, so neither plan raised it. The two edits are on different lines, so a textual conflict is unlikely, and whichever branch merges second takes a clean or trivial merge.

- **A. Proceed and coordinate** — carry on; keep this change out of the `/codeo:issue` section of `README.md`, and let the second to merge resolve any conflict. Costs nothing now (recommended).
- **B. Sequence after #198** — wait for #198 to merge, then sync and carry on. Safe, but this branch stops until then.
- **C. Re-scope** — drop the `README.md` edits from this change. Not possible: the issue requires the README link to the quick start.

**Options:** A (recommended) · B · C · no preference, you pick.

**Answer:**
A — proceed and coordinate. As recommended. Given in the conversation: "Go with your pick".

## Notes

- 2026-11-29 — `sync-main.sh` at the start of the round: the branch already contained `origin/main`; `overlap.sh 233` printed nothing (the #220 overlap was raised and answered at plan, Q5: proceed and coordinate).

## Outcome

**Built** (24 commits, `cd4a786..7ae59c4`, one subagent per task on the configured subagent model, each followed by a task review, and a final whole-branch review with one fix wave):

- Help in every tool: `codeo`, `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh` and `install.sh` answer `-h`/`--help` with seven-section help on stdout and exit 0, before any validation or side effect; `codeo help <command>` and `codeo <command> --help` print one command's page; a usage error is the short usage plus a `Try '<tool> --help' for more information.` line, exit 2, nothing on stdout; `--` ends option parsing. `short_usage` takes its line from the command's own `SYNOPSIS`.
- `.devcontainer/codeo.1`, the `codeo(1)` man page, with a drift test against the help; `codeo update` downloads it as a sixth, non-fatal download and installs it to `$HOME/.local/share/man/man1/codeo.1` (a problem is one `codeo: note: …; the man page was not updated` line on stderr and the update goes on).
- `docs/quickstart.md`, from a bare host to a running `codeo home`, with a test that every `codeo …` line in it is accepted.
- Both copies of every host file (live and under `templates/containers/`), held equal by `bash scripts/containers.sh --check`.

**Documentation pages changed:** `docs/quickstart.md` (new), `README.md` (a `### Quick start for the host command` subsection, the Installing and Updating text, the managed list and the `24 written, 1 kept` transcript), `.devcontainer/README.md` (install line, update prose, a `### Help, exit codes and the manual` section with the dispatch flowchart and the variable and exit tables), `.sbx/README.md`, `docs/container-templates.md`, `docs/home-checkout.md`, `docs/release-checklist.md` (the man page's `.TH` moves with the version), `changelog.d/233.md`.

**Build result:** the configured `shell` suite's build is `true` and exits 0. Not graded here (that is `/codeo:qc`'s): the full suite was run only to confirm the tree, and ended `all cases passed`.

**Deviations from the plan, and why:**

- The man page installs to `$HOME/.local/share/man/man1` with no `$XDG_DATA_HOME` (the plan's Q1 option text said to honour it; the plan's Global Constraints already dropped it, because `man` does not read it).
- Tasks 11-16, small one-page documentation edits, were dispatched as one batch with a commit each; Task 10 had its own dispatch. Review of a batch is one unit.
- Beyond the plan's task text: `case_every_variable_is_in_some_page` now compares the exact set of `CODEO_*` each page lists (from the code, not a hand table); `codeo list` lists `CODEO_HOME`; the `codeo default` page names exit 1; track's and host's help say an option value of `-h`/`--help` prints help; a closed stderr cannot abort `codeo update` (`upd_man_note`); the quick start names the home clone and shows the `git clone`; `tests/readme.test.sh`'s `adopting-install-line` check was moved to the two-`curl` form (stricter, not weaker).
- Edits to the four files shared with #220 were limited to cases that pin the old text: `tests/codeo-command.test.sh` (help and update cases), `tests/sandbox.test.sh` (`usage_without_arguments_exits_2`), `tests/install.test.sh` (`t_help_prints_usage`, `t_help_works_without_the_prerequisites`); `tests/cmd-mode.test.sh` is untouched.
- Task 17 was not run (it is the engineer's host: `man .devcontainer/codeo.1`). The acceptance line "`man codeo` shows the page after the install line" is proved here by tests of the page's structure and of `codeo update`; a real render, and the `MANPATH` fallback on macOS, are checked on a host after the release (#234).

**Rulings made while building** (each with what it costs if wrong):

- R1: Task 1's `short_usage` printed the generic usage until Task 2 made it use the command's `SYNOPSIS` (one line per page). Wrong → a usage error shows the generic line.
- R2/R3: shared script tests match `usage: <tool>` anywhere in stderr and the Try line as the last stderr line; for command tools `-h/--help` is honoured as the first word alone or after a known command, and an unknown first word with `--help` is a usage error. Wrong → `frob --help` would be help instead of exit 2.
- R4: Tasks 11-16 batched. Wrong → a page edit got less individual review.
- R5: the man page template uses `@CODENAME@` for codename-dependent names; its SEE ALSO names only things an adopter has. Wrong → an adopter's page lacks the quick start pointer.
- R6: parked as real but cosmetic or test-strength: the loose `list --help` assertion in `t_help_lists_commands`; short-flag substring matching and per-command scoping in `tests/manpage.test.sh`; the sandbox `--yes`/`--force` position wording; the quick start commands test asserting only exit status ≠ 2; the overlap between the new `CODEO_*` table and the older three-row one in `.devcontainer/README.md`. Nothing builds on them.
- R7: an option value that looks like a help flag (`--local --help`, `--name -h`) prints help instead of being taken literally. Wrong → someone passing such a value must use another spelling; no in-repo caller does.
- Review rounds: Tasks 5, 8, 9, 10 and 11-16 each needed one fix round; Tasks 1-4, 6 and 7 were approved first time; the final whole-branch review returned "with fixes" and one fix wave, approved by a scoped re-review. The one fix not re-reviewed by a separate reviewer is Task 10's three-line README correction, which the controller checked against `track_mark` and the signal traps.

### Round 2

2026-11-29
(send-back from qc.md round 1)

**Sync:** `sync-main.sh` found the branch already containing `origin/main`. `overlap.sh 233` printed `198	README.md` (#198 edits one line of the `/codeo:issue` section); Q1, answered A (proceed and coordinate). This round leaves that section alone.

**Checked against the code before fixing:** F1-F4 hold (the lint failed on exactly the six lines; the `update` help said "nothing changed" for every failure; the README sentence and flowchart were untrue for `--help rm`, which exits 2; `cmd_open` ends in `run_script`).

**Built** (`4ecfada..d63807d`, one subagent on the configured model, then a task review: all seven fixed, no Critical or Important, three minors, one fixed):

- F1: the six `producer | grep -q` statements are here-strings; the `!` one captures the section first and keeps its meaning.
- F2: `codeo update --help` DESCRIPTION covers the man page; EXIT STATUS 1 says a failed download or check changes nothing and a failed install names the files new and old; the man page entry and both copies match.
- F3: `.devcontainer/README.md` says only `codeo` prints the SYNOPSIS line of the command run and describes each script's usage; the flowchart sends `--help`/`-h` followed by more words to exit 2.
- F4: `codeo open --help` EXIT STATUS adds "otherwise the status of the script that ran".
- F5: `HOME` in `codeo update`'s ENVIRONMENT (help and man page).
- F6: the four `codeo.1` progress lines print together, only after the page is installed (so they now follow `codeo-track.sh`); the part-way failure message names the man page only when it was installed; the update tests pin the order.
- F7: the three unconditional "so `man codeo` works" sentences are conditional, with a `MANPATH` pointer to the quick start.

**Documentation pages changed:** `.devcontainer/README.md`; the help text and `codeo.1` in both copies.

**Not done, and why:** F8 (no `man` renderer in this container, so no render test; Task 17 stays the engineer's) and F9 (the man page `mv` can cross filesystems; recorded, nothing builds on it).

**Build result:** the `shell` suite's build is `true` and exits 0. Not graded here: the full suite was run to confirm the tree and ended `all cases passed`.

### Round 3

2026-11-29
(send-back from qc.md round 2)

**Sync:** `sync-main.sh` found the branch already containing `origin/main`; `overlap.sh 233` printed nothing (the #198 `README.md` overlap was answered at Q1, A).

**Checked against the code before fixing:** F10 holds (simulated in a temporary `HOME` with a failing `curl` for `codeo.1`: with `chmod +x` last, `codeo` is `-rw-r--r--`) and F11 holds (an installed `codeo` that predates the page fetches five files and no page). The plan's Task 9 gives the install line in the order that fails; the round changes the order (deviation below).

**Built** (`17572af..cdc6424`, one subagent on the configured model, then a scoped review: no Critical or Important issues, two minors left as they are):

- F10: the install line runs `chmod +x ~/.local/bin/codeo` straight after the `codeo` download and before the page download, in `README.md`, `.devcontainer/README.md` (both copies) and `docs/quickstart.md`; `tests/readme.test.sh` (`adopting-install-line`) and `tests/quickstart.test.sh` pin the order and fail when `chmod` comes after the page download.
- F11: `README.md` *Updating*, the `codeo update` paragraph of `.devcontainer/README.md` and `docs/quickstart.md` say that an installed `codeo` that predates the man page does not fetch it, so `codeo update` is run a second time.
- F12 minors (1), (3), (4), (5), (8), (9), (10): the man page described as covering the same commands as the help; the quick start's Docker, repository and `MANPATH` wording; the indent in `codeo open --help` (both copies); the `kinds:` line described as printed after `add`, `mark` or a missing or unknown subcommand; `install.sh`'s "Every message line starts with `install: `".

**Documentation pages changed:** `README.md`, `.devcontainer/README.md`, `docs/quickstart.md`; `install.sh` and the `codeo open` help text in both copies.

**Deviation from the plan:** Task 9's install line is in the order `mkdir`, `curl codeo`, `chmod +x`, `curl codeo.1`; the plan has `chmod +x` last. Wrong → an adopter whose base branch has no `codeo.1` would be left with a non-executable `codeo`.

**Not done, and why:** F12 (2), (6) and (7) (progress-line timing prose, the `Try` line's target, two exit-status list gaps: wording that does not change what a reader does); F8 and F9 from round 1. The scoped review's two minors: the `.devcontainer/README.md` install lines are not pinned by a test, and the historical `CHANGELOG.md:89` entry shows the old line.

**Build result:** the `shell` suite's build is `true` and exits 0. Not graded here: the implementer's full run ended `all cases passed`, and `bash scripts/containers.sh --check` exits 0.

## Log

- 2026-11-29 — implemented: plan docs/plans/2026-11-29-posix-help-quickstart-233.md, 24 commits cd4a786..7ae59c4, build passed, full suite and containers check passed · cost: 71m · sonnet-5-5 1.8M in + 56.9M cached / 343k out
- 2026-11-29 — round 2: send-back from qc round 1, F1-F7 fixed, Q1 answered, build passed, full suite and containers check passed · cost: 21m · sonnet-5-5 235k in + 4.3M cached / 31k out
- 2026-11-29 — round 3: send-back from qc round 2, F10 and F11 fixed with the F12 minors that hold, build passed, full suite and containers check passed · cost: 3m · sonnet-5-5 130k in + 2.3M cached / 14k out
