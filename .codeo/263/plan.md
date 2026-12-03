# Issue #263 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/263 |
| Branch | `feat/263-ship-bash-zsh-completions-codeo` |
| Updated | 2026-12-03 |

## Where this stands

Round 1. Q1-Q4 are answered (all the recommended option). The plan is drafted in `.codeo/263/plan-draft.md` (four tasks) and waits for the engineer's approval; nothing under `docs/plans/` is written yet.

## Questions

### Q1 — Do the completions ship as two more downloaded files, or does `codeo` print them itself?

**Why it matters:** it decides how many files the change touches and whether the completions can ever disagree with the installed command.

**Options:**

- **A. `codeo completion bash|zsh` prints the script (my recommendation).** The two completion scripts live inside `codeo` itself, as the help texts do. The install line gains two redirects after the `chmod` (`codeo completion bash > …`, `codeo completion zsh > …`), and `codeo update` runs the *new* `codeo` to rewrite both files after it has moved it into place; a failure there is one stderr note, as for the man page. Nothing new is downloaded, so there is nothing new for `SHA256SUMS`, `templates/containers.manifest`, the template stamps or #260's verification to cover, an adopted project's rendered `codeo` gets completions with no extra managed file, and the completions always match the command that wrote them. The cost: a twelfth command (`completion`) with its own help page, man-page entry and tests, and it reads "installed by the install line" as "written by the command the install line installs" — not a download beside the man page.
- **B. Two static files, downloaded like the man page.** `.devcontainer/completions/codeo.bash` and `_codeo` (with their templates) are fetched by the install line and by `codeo update`, exactly as `codeo.1` is. This is the closest reading of the issue's words. The cost: two more managed template files (manifest lines, stamps, `scripts/containers.sh`'s managed list, `docs/container-templates.md`, `docs/setting-up.md`), two more entries in `tools/release.sh`'s `COVERED` list and the test that keeps it equal to `update`'s list, a longer install line (two more `curl`s), and a test that has to keep two separate files in step with `help_text`.
- **C. Both:** static files as in B, plus `codeo completion <shell>` printing the same text. I do not recommend it: two sources for one text.

Under any option the completions are checked by a test against `help_text`, so a command or flag added later without its completion fails the suite.

**Answer:**
A. `codeo completion bash|zsh` prints the script; the install line and `codeo update` write the files from it. You said: "Go with your recommendations".

### Q2 — Where are the files installed, and does anything ever edit a shell profile?

**Why it matters:** "next to the man page" fixes the neighbourhood (`~/.local/share`) but not the paths, and the paths decide whether completion works with no further step. bash-completion loads a file from its user directory on demand; zsh has no per-user directory it reads by default, so zsh always needs one line in `~/.zshrc`.

**Options:**

- **A. Standard per-user paths, and codeo never edits a profile (my recommendation).** bash: `~/.local/share/bash-completion/completions/codeo`, which bash-completion 2 loads by itself the first time `codeo <Tab>` is pressed. zsh: `~/.local/share/zsh/site-functions/_codeo`, with one documented line for `~/.zshrc` (`fpath=(~/.local/share/zsh/site-functions $fpath)` before `compinit`). The quick start gains that line beside the `PATH` and `MANPATH` lines it already has, plus a line for a bash without bash-completion (`source` the file). `codeo help`'s overview does not nag about it (it nags about `PATH` only, because without `PATH` nothing works).
- **B. As A, and the install line / `codeo update` also append the zsh `fpath` line to `~/.zshrc` when it is missing.** Works with no manual step, but codeo then writes a file it does not own, on every machine, and has to recognise its own line to stay idempotent. I do not recommend it.
- **C. Other paths you prefer** — say which.

Honouring `XDG_DATA_HOME` is not planned under A: the man page path does not honour it either, and the two should stay side by side.

**Answer:**
A. Standard per-user paths (`~/.local/share/bash-completion/completions/codeo`, `~/.local/share/zsh/site-functions/_codeo`); codeo never edits a shell profile; the zsh `fpath` line is documented. You said: "Go with your recommendations".

### Q3 — How much is completed beyond the criterion's "the commands and each command's flags"?

**Why it matters:** it sets the size of the two scripts and whether pressing Tab ever runs `docker` or `sbx`.

**Options:**

- **A. Static words only (my recommendation).** First word: the eleven commands (twelve with `completion` under Q1 A), plus `-h`, `--help`, `--version`, `-v`. After a command: that command's flags from its help (`issue`: `--rebuild --container --sandbox --yes -h --help`, `rm`: `--force --container --sandbox -h --help`, and so on). After `help`: the command names. After `default`: `container` and `sandbox`. After `--`: nothing. zsh shows each command's and flag's one-line description from the help; bash shows the words. No issue numbers.
- **B. A plus issue numbers** for `shell`, `open`, `rm` and `done`, read from `codeo list` at Tab time. Helpful, but every Tab then runs `docker ps` and `sbx ls`, which takes a second or more, hangs when Docker is stopped, and `codeo list` exits 1 when one of them fails. I would file this as its own issue if you want it, not do it here.
- **C. Commands and flags only**, without `help`'s and `default`'s values. Smallest, but `codeo help <Tab>` offering nothing reads as a bug.

My calls under any option, unless you say otherwise: the bash script uses only `complete`, `compgen` and `COMP_WORDS`, so it works in macOS's bash 3.2 and without bash-completion's helper functions; neither script calls `codeo`.

**Answer:**
A. Static words only, no issue numbers; bash 3.2-compatible, no calls to `codeo` at Tab time. You said: "Go with your recommendations".

### Q4 — This change and #260, #262 and #264 all edit `cmd_update` in `.devcontainer/codeo`: proceed now, or wait?

**Why it matters:** it decides whether this plan is written against today's `cmd_update` or against the one #260 will leave behind, and who resolves the conflict.

What overlaps: `.devcontainer/codeo` and `templates/containers/.devcontainer/codeo` (`cmd_update` and the `update` help text), `.devcontainer/codeo.1` and its template, `tests/codeo-command.test.sh`, `tests/manpage.test.sh`, `docs/updating.md`, `docs/quickstart.md` and `.devcontainer/README.md`.

- **#260** (`codeo update` follows release tags and prints apt-style progress) is open and not started: no branch, no workflow. It rewrites `cmd_update` whole (stage everything, verify against `SHA256SUMS`, swap once) and names shell completions as out of its scope. Under Q1 B it would also have to cover the two new files in `SHA256SUMS`; under Q1 A it has nothing to add.
- **#262** — branch `feat/262-add-codeo-update-dry-run`, assignee kbajpai, step `init` (its `plan.md` waits on its own Q1-Q4). No footprint yet and no changed files, so what it touches is not known; its issue adds `--dry-run`/`--check` to `codeo update` and says it depends on #260.
- **#264** — branch `fix/264-one-codeo-update-should-install`, assignee kbajpai, step `init` (waits for `/codeo:plan`). No footprint yet and no changed files; its issue makes one `codeo update` install the man page on a `codeo` that predates it, which is in `cmd_update` too.

**Options:**

- **A. Proceed and coordinate (my recommendation).** Plan against today's `cmd_update`, and keep this change's part of it to one function (`upd_completions`) called from one line after `codeo` is moved into place, with its own note function, so whichever of #260, #262 and #264 merges later carries one call across. The rest of this change (the completion scripts, the install lines, the tests, the docs) does not touch what they change.
- **B. Sequence after #260.** Wait until #260 has merged and write the plan against its `cmd_update`. No conflict to resolve, but #260 has not been started, so this issue parks until it is.
- **C. Re-scope:** drop "refreshed by `update`" from this issue (install line only) and file the refresh as an issue behind #260. It leaves the second and third acceptance criteria unmet here.

One consequence under any option, the same as the man page has today: a `codeo` installed before this change does not know about completions, so its first `codeo update` installs the new `codeo` and the *second* writes the completions. #264 is the issue about that for the man page; under A here the docs would say "run it a second time" for completions too, unless you want #264's fix to cover both (then say so, and I will note it for #264's plan and leave it out of this one).

**Answer:**
A. Proceed and coordinate: one function (`upd_completions`) called from one line in `cmd_update`. The two-run consequence for an older `codeo` stays documented here and is not folded into #264. You said: "Go with your recommendations".

## Notes

- 2026-12-03 — `init.md` asked how #260 relates: it is the rewrite of `cmd_update` this change adds a step to, and it lists shell completions as out of its scope. Q4 asks how to order the two.
- 2026-12-03 — no `engineering:*` skill is installed here; their structure is applied directly where the plan needs it.


### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, tests/completion.test.sh, tests/codeo-command.test.sh, tests/codeo-help.test.sh, tests/manpage.test.sh, tests/quickstart.test.sh, docs/quickstart.md, docs/setting-up.md, docs/updating.md, docs/container-templates.md, docs/plans/2026-12-03-shell-completions-263.md, changelog.d/263.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-03 — Q1-Q4 raised · cost: codeo 1.0.14 · 2m · fable-5-2 95k in + 852k cached / 10k out
- 2026-12-03 — Q1-Q4 answered ("Go with your recommendations"); draft written, awaiting approval · cost: codeo 1.0.14 · 8m · fable-5-2 99k in + 1.1M cached / 11k out · sonnet-5-5 141k in + 978k cached / 21k out
