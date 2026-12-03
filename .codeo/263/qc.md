# Issue #263 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/263 |
| Branch | `feat/263-ship-bash-zsh-completions-codeo` |
| Updated | 2026-12-03 |

## Where this stands

Round 2, done: back to `/codeo:implement`. The suite passes and all three criteria are met; one documentation statement (F4, which lines `codeo update` prints when a completion fails to install) is untrue and blocks. Nothing is open.

## Questions

None.

## Notes

- The sync merged one `main` commit (#257's wording corrections). It touched the same two documentation files as this branch, on other lines; no conflict.
- The independent reviewer (opus) said "With fixes": its Important finding (the zsh half is never executed in a test) is recorded below as N1, non-blocking, because the plan accepted a skipped `zsh -n` where zsh is absent; its documentation findings are F1 and F2.

## Outcome

### Round 1 — 2026-12-03

Graded base: c1c2808eb54595f921d775bc6a61a6c0dd4fba57
Behind: merged 1 commit(s) from origin/main before grading

**Commands run and their output.**
- `bash scripts/sync-main.sh --abort-on-conflict`: `sync-main: merged origin/main (1 commit(s))`, `sync-main: also changed on main: .devcontainer/README.md`, `sync-main: also changed on main: docs/container-templates.md`. Both files were re-read against this branch's edits: different lines, no conflict (the base commit changed the `--late` paragraph and a toolchain paragraph in the README, and two "line" → "check" wordings in container-templates.md).
- `bash scripts/overlap.sh 263`: nothing printed, exit 0. `bash scripts/overlap.sh --outside 263`: nothing printed, exit 0.
- `bash scripts/scope.sh origin/main HEAD`: `scope: suite shell needed for unclassified paths:` (.codeo/263/*.md, changelog.d/263.md, templates/containers.manifest, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1), `suite.shell=true`.
- Build: the `shell` suite's build is `true`; exit 0.
- Test: `bash tests/run.sh`, exit 0, last output line `all cases passed` (5m53s).
- Overlays: `invariants-extra` and `wiki-rules` both exit 3 (none). No invariants file, no shared environment, no `wiki` module.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Tab completes the commands and each command's flags. | met for bash; the zsh script is generated and read but not executed (no zsh in this environment) | `tests/completion.test.sh` `case_bash_behaviour` and `case_every_flag_of_every_command_is_completed` (passes in the full suite); the reviewer also drove `_codeo` by hand for the Review Focus cases |
| They are installed and refreshed by `update`. | met | `t_update_installs_completions` (`tests/codeo-command.test.sh:1852`); the install-line assertions in `tests/quickstart.test.sh:237-240`; the reviewer's unstubbed run of `codeo update` with `CODEO_RAW_URL=file://…` wrote both files, mode 644, byte-identical to the install line's output |
| A failure to install them leaves the update successful. | met | `t_update_completion_failure_keeps_the_update_successful`, `…_empty_output_is_refused`, `…_not_a_comment_is_refused`, `…_unwritable_directory`, `…_home_unset` (all in the full suite, exit 0) |

**Documentation check.** Pages changed: `docs/quickstart.md`, `.devcontainer/README.md`, `docs/setting-up.md`, `docs/updating.md`, `docs/container-templates.md`, `.devcontainer/codeo.1`. The plan names each, and the changed lines carry no issue number, "now" or "no longer". The install line is identical in the four places it appears. The findings below are untrue or stale statements in those pages.

**Findings.**
- **F1 — blocking — implement's.** The activation instructions do not deliver completion in two common setups. `docs/quickstart.md` (the paragraph after the `MANPATH` block) and `.devcontainer/README.md` (the install-line prose, ~line 110): (a) they say to add the `fpath` line "before `autoload -U compinit && compinit`", but a stock macOS `~/.zshrc` has no `compinit`, so a user who adds only the `fpath` line gets no completion; say to add both lines when `compinit` is not already there. (b) They say bash-completion "loads the file by itself", which holds for bash-completion 2.x with `XDG_DATA_HOME` unset or `~/.local/share` only; Homebrew's 1.x (for the bash 3.2 this script targets) never reads the user directory, and a custom `XDG_DATA_HOME` moves it. Name 2.x and give the `source` line as the fallback for anything else. Cause: the plan's Task 3 text prescribed the `fpath`-before-`compinit` line and "bash-completion loads it", and the implementer wrote exactly that; the statements are untrue for those setups.
- **F2 — blocking — implement's.** Statements about what `codeo update` does and what the page says are stale. (a) `.devcontainer/README.md:116` and `docs/updating.md:142` list "every" line `update` prints (each `installing`/`installed` pair, the man page's four lines, the last line) and omit the four new lines between `installed codeo` and the last line (`installing bash completion`, `installed bash completion`, `installing zsh completion`, `installed zsh completion`). (b) `docs/home-checkout.md:19` still reads "The `codeo` command, its scripts and its man page: `codeo update`"; it refreshes the completions too (`implement.md` named this gap). (c) `codeo completion --help` and the `codeo.1` entry say values are completed "for `codeo default` and `codeo help`" (`completion` also completes `bash` and `zsh`), and the `codeo.1` FILES entries say the completion files are "written by `codeo completion bash`/`zsh`" when that command prints them and the install line or `codeo update` writes them. Edit the template `codeo` and `codeo.1`, then `bash scripts/containers.sh --stamp`, `--force`, `--check`.
- **N1 — non-blocking — plan's.** The zsh script is never executed in a test: `case_zsh_script_is_valid` checks the first and last lines and greps for flag text, and `zsh -n` is skipped when zsh is absent; `.github/workflows/ci.yml` installs no zsh (whether the runner image carries one is not checked here). The plan accepted the skip (its ruling is in `implement.md`). A CI step that installs zsh and a case that puts the file on `fpath`, runs `compinit` and checks what `_describe` is handed would give criterion 1 executed evidence for zsh; a follow-up issue, not this one.
- **N2 — non-blocking — plan's.** A renamed command's `update` still writes the fixed `completions/codeo` and `_codeo` (the docs tell the reader to skip them on install, not on update); `upd_completions` could skip when `${self##*/}` is not `codeo`.
- **N3 — non-blocking — implement's.** Values are offered again after one is given (`codeo default container <Tab>`, `codeo completion bash <Tab>`, `codeo help home <Tab>`), and `codeo shell <Tab>` does not offer `home`.
- **N4 — non-blocking — implement's.** The install line's `> file` truncates the file before `codeo completion` runs, so a failing `codeo completion` leaves an empty file and skips the zsh step; `codeo update`'s `mv` is copy-then-delete across filesystems (the man page shares that). The zsh `done)` case label is unquoted (zsh untestable here), the zsh flag check in `tests/completion.test.sh` matches by substring, `case_the_script_runs_nothing` can only see stub calls (the script uses `compgen` alone), and `case_bash_behaviour` has no `rm 5 --` assertion.
- Earlier, recorded in `implement.md` and the reviewer's report, carried here: `docs/container-templates.md:38` lacks the completion-redirect caveat for another file name.

Reviewer's verdict, in plain text: "Ready to merge? With fixes". It found no Critical issue, confirmed the update path with an unstubbed end-to-end run, and judged `upd_completions` unable to fail the update.

**Routing.** F1 and F2 are documentation and help-text wording only; none needs a new plan. N1-N4 go to `/codeo:triage` once the dossier is archived.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-03

Graded base: c1c2808eb54595f921d775bc6a61a6c0dd4fba57

**Commands run and their output.**
- `bash scripts/sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (no `also changed on` lines).
- `bash scripts/overlap.sh 263`: nothing printed, exit 0.
- `bash scripts/overlap.sh --outside 263`: printed `docs/home-checkout.md`, exit 0. The path is outside the plan's footprint; implement's round 2 added it with the engineer's answer to Q1 (`implement.md`, "edit it here"). The plan's `### Round` count is 1, so by rule this is not blocking; one clause, recorded as F3 below.
- `bash scripts/scope.sh origin/main HEAD`: `scope: suite shell needed for unclassified paths:` (.codeo/263/*.md, changelog.d/263.md, templates/containers.manifest, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1), `suite.shell=true`.
- Build: the `shell` suite's build is `true`; exit 0.
- Test: `bash tests/run.sh`, exit 0, last output line `all cases passed`.
- Overlays: `invariants-extra` and `wiki-rules` both exit 3 (none); no invariants file, no shared environment, no `wiki` module.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Tab completes the commands and each command's flags. | met for bash; the zsh script is generated and read but not executed (no zsh in this environment, and none could be fetched) | `tests/completion.test.sh` (`case_bash_behaviour`, `case_every_flag_of_every_command_is_completed`), in the full suite; the reviewer drove the bash script by hand |
| They are installed and refreshed by `update`. | met | `t_update_installs_completions` in `tests/codeo-command.test.sh`; the install-line assertions in `tests/quickstart.test.sh`; the reviewer's end-to-end run of `codeo update` from the base revision's `codeo` (first run writes nothing, second writes both files, mode 644) |
| A failure to install them leaves the update successful. | met | `t_update_completion_failure_keeps_the_update_successful`, `…_empty_output_is_refused`, `…_not_a_comment_is_refused`, `…_unwritable_directory`, `…_home_unset`; the reviewer's run with an unwritable zsh directory: exit 0 |

**Documentation check.** The round 1 findings F1 and F2 are fixed (below). The changed doc lines carry no issue number, "now" or "no longer" (the hits are in the plan file). `docs/home-checkout.md:19`, `docs/installing.md` and the root `README.md` say nothing that is now untrue. One statement is untrue, F4.

**Findings.**
- F1 (blocking in round 1) — fixed by `1fd0a66` and `40c7988`: the activation prose now says both zsh lines, bash-completion 2.x with its `XDG_DATA_HOME` condition, and the `source` fallback.
- F2 (blocking in round 1) — fixed by `1fd0a66` and `40c7988`: the update-output listings, `docs/home-checkout.md:19`, and the `completion` help and `codeo.1` wording.
- **F3 — non-blocking — plan's.** `docs/home-checkout.md` is outside the footprint and the plan's page list; the engineer approved the edit at Q1. Nothing to change.
- **F4 — blocking — implement's.** `.devcontainer/README.md:116` and `docs/updating.md` (the `codeo update` paragraph) say each `installing … completion` / `installed … completion` pair is printed "for a completion that was installed". The code prints `installing <shell> completion` before the `mv` (`templates/containers/.devcontainer/codeo:1477`) and `installed` only after it succeeds. When the `mv` fails, `installing` is printed and the `codeo: note:` line follows with no `installed` line. I read the code and the reviewer ran it with an unwritable directory (a `mkdir` failure prints neither, a failing `mv` prints the first line only). Either print both lines after the `mv` succeeds, as the man-page code does, or reword the two paragraphs to say `installing` is printed before each attempt; if the code changes, add a test for a failing `mv`, since `t_update_completion_unwritable_directory` covers only a failing `mkdir`. The cause is the plan's Task 2 text, which the implementer followed.
- **N5 — non-blocking — implement's.** The activation sentence says bash-completion 2.x loads the file by itself; the user directory was added in 2.8 (the reviewer's memory, not checked here), so 2.1-2.7 (Ubuntu 16.04, RHEL/CentOS 7) do not, and `BASH_COMPLETION_USER_DIR` replaces it. Say "2.8 or later". Best folded into the F4 round.
- **N2 — non-blocking — plan's (as round 1, now also the reviewer's #2).** A renamed command's `update` still writes the fixed `completions/codeo` and `_codeo`, though the docs say those files belong to the command named `codeo`; `upd_completions` could skip when `${self##*/}` is not `codeo`.
- **N1 — non-blocking — plan's (as round 1).** The zsh script is never executed in a test; the reviewer too could only read it, and could not confirm that zsh accepts the unquoted `done)` case label.
- **N3 — non-blocking — implement's (as round 1).** Values are offered again after one is given (`codeo default container <Tab>`, `codeo completion bash <Tab>`, `codeo help help <Tab>`).
- **N6 — non-blocking — implement's.** (a) "zsh finds the second only when this line is in ~/.zshrc" (`codeo completion --help`, `codeo.1:87`) is too strong: any other way of putting the directory on `fpath` works, and neither says how bash picks the file up. (b) `changelog.d/263.md:5` says one note per shell; with `HOME` unset it is one note for both. (c) The "second `codeo update`" sentence in `docs/quickstart.md` and `docs/updating.md` reads as covering only a `codeo` older than both the man page and the completions; a `codeo` with the man page but no completions needs it too. (d) The install line's `> file` leaves an empty file if `codeo completion` fails. (e) `codeo.1` lines 80 and 165 leave the hyphen in `bash-completion` and `site-functions` unescaped where lines 181 and 184 write `\-`.

Reviewer's verdict, in plain text: "Ready to merge? With fixes"; no Critical issue; its Important #1 is F4 and its Important #2 is N2.

**Routing.** F4 is a one-sentence wording fix (or a two-line code move with one test), implement's; N5 and N6(a)-(c) are the same documentation sentences and can ride the same round. N1-N3, N6(d)-(e) go to `/codeo:triage` once the dossier is archived.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-03 — qc round 1: back to implement (F1, F2 blocking; N1-N4 non-blocking) · cost: codeo 1.0.14 · 7m · opus-5-5 394k in + 4.8M cached / 26k out · sonnet-5-5 290k in + 1.9M cached / 8k out
- 2026-12-03 — qc round 2: back to implement (F4 blocking; N1-N3, N5, N6 non-blocking) · cost: codeo 1.0.14 · 9m · opus-5-5 237k in + 2.5M cached / 22k out · sonnet-5-5 146k in + 357k cached / 5k out
