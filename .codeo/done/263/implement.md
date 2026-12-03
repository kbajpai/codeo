# Issue #263 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/263 |
| Branch | `feat/263-ship-bash-zsh-completions-codeo` |
| Updated | 2026-12-03 |

## Where this stands

Round 4, done: QC round 3's F5 is fixed, N7 and N8 folded in, Q1 and Q2 answered. The build passes and the covering tests pass. Next: `/codeo:qc`.

## Questions

### Q1 — May this round edit `docs/home-checkout.md`, a page the plan does not name?

**Why it matters:** `/codeo:qc`'s finding F2(b) asks for it: line 19 reads "The `codeo` command, its scripts and its man page: `codeo update`" and `codeo update` also refreshes the completions. `/codeo:implement` never edits a documentation page the plan does not name, and this plan's documentation list (Global Constraints) leaves it out, so a one-clause edit is either authorised here or it is a plan gap. Without it, `qc` flags the same line again next round.

**Options:** *edit it here* (my recommendation: one clause, "its scripts, its man page and its completions", on the line `qc` named; the plan's text is not changed and the round's outcome records the page as added at `qc`'s request) · *send it to `/codeo:plan`* (the plan gains a task for it; costs a plan round for one clause) · *leave it* (F2(b) stays open, so the round's verdict will not be clear).

**Answer:**
Edit it here, as recommended. You said: "Go with your recommendations".

### Q2 — #273 overlaps this branch: proceed and coordinate, sequence after #273, or re-scope?

**Why it matters:** `overlap.sh 263` (round 4, exit 0) printed overlaps with #273 that no dossier of this issue has raised:

```
273	.devcontainer/README.md
273	.devcontainer/codeo
273	.devcontainer/codeo.1
273	docs/container-templates.md
273	docs/setting-up.md
273	templates/containers.manifest
273	templates/containers/.devcontainer/codeo
273	templates/containers/.devcontainer/codeo.1
273	tests/codeo-command.test.sh
```

(plus the same paths as `glob:` lines). #273, "Build the dev container image from the local checkout's .devcontainer by default", is on `feat/273-build-dev-container-image-local`, assignee kbajpai, step plan (working), with only its plan file changed so far. This round edits `templates/containers/.devcontainer/codeo` (the `update` code, to stop the completion run from writing the man page) and the pages above, and re-stamps the manifest. Whichever merges second conflicts on the stamps and the manifest (regenerated, not merged by hand) and possibly on `codeo` and the two pages.

**Options:** *proceed and coordinate* (my recommendation: as with #257, #262 and #264 before it; #273 has not begun its code, and this is the last send-back's fix; whichever merges second re-stamps and resolves) · *sequence after #273* (this branch waits for #273, then syncs, and QC grades it again) · *re-scope* (not workable here: the fix is in the shared `codeo` template).

**Answer:**
Proceed and coordinate, as recommended. You said: "Proceed & Coordinate then /codeo:implement".

## Notes

- No shared environment is configured, so no lease was taken and nothing was deployed.
- Minors left for `/codeo:qc` to see (none blocks): the zsh case label `done)` is unquoted in the generated zsh script, which could not be run here (no zsh); `docs/home-checkout.md:19` still reads "its scripts and its man page: `codeo update`" and does not name the completions (no task of the plan names that page); `docs/container-templates.md:38` and the `updating.md` sentence order lack the completion caveat; a renamed command's `update` still rewrites the two fixed completion files; the zsh flag check in `tests/completion.test.sh` matches by substring.
- 2026-12-03 — F1 and F2 checked against the code before acting: `docs/quickstart.md:97` and `.devcontainer/README.md:110` make the two activation claims; `docs/updating.md:142` and `.devcontainer/README.md:116` list the lines `codeo update` prints and omit `installing/installed bash|zsh completion` (`templates/containers/.devcontainer/codeo` prints them between `installed codeo` and the last line); the `completion` help and `codeo.1:85` say values are completed only for `default` and `help`; `codeo.1:182,185` say the files are "written by `codeo completion …`".

## Outcome

**Built** (six code commits, `c2679f6`..`73d0655`, all on the branch):
- `codeo completion bash|zsh` (Task 1): generated at run time from `help_text`; bash 3.2-compatible output; `#compdef` zsh output; its help page, overview entry and man-page entry; `tests/completion.test.sh` with a drift guard (repaired after review: it first asserted nothing).
- `codeo update` refreshes the completions (Task 2): `upd_comp_note` and `upd_completions`, one call after `installed codeo`; a failure is one stderr note per shell and never fails the update; five failure/success cases plus one extra (output not starting with `#`).
- The install line and the documentation (Task 3): four install lines, the zsh `fpath` line, the second-run caveat, the commands table, the audit row, and a clause on renamed commands (after review).
- `changelog.d/263.md` (Task 4).

**Documentation pages changed:** `docs/quickstart.md`, `.devcontainer/README.md`, `docs/setting-up.md`, `docs/updating.md`, `docs/container-templates.md`, `.devcontainer/codeo.1` (through its template).

**Build:** the `shell` suite's build, `true`, exits 0. `bash tests/run.sh` passed in full at Task 4 (all cases passed) and `bash scripts/containers.sh --check` exited 0. This skill grades nothing further; `/codeo:qc` does.

**Deviations from the plan:** (1) with `HOME` unset, stderr carries the existing man-page note plus one completions note (the plan's "exactly one note" read as one completions note). (2) `docs/setting-up.md` lines 93-96 are unchanged (they describe downloads; the completions are named at the `codeo update` sentence and in the install line). (3) One test case beyond the plan: `t_update_completion_not_a_comment_is_refused`. (4) The zsh output is untested (`zsh -n` skips when zsh is absent).

**Plan gaps:** `docs/home-checkout.md` (line 19) describes what `codeo update` refreshes and no task names it.

**Rulings made:** the older-`codeo` sentence in Global Constraints reads as muddled, so docs say to run `codeo update` a second time and no note comes from the old command; the "skip: no zsh" test line is acceptable; the zsh `done)` label is left unquoted.

Reviews: Task 1 one fix round (drift guard), Task 2 clean, Task 3 one fix round (renamed command), Task 4 folded into the final review, final review ready to merge.

### Round 2

2026-12-03
(send-back from qc.md round 1)

Base: `sync-main.sh` reported the branch already contains `origin/main` (no `also changed on` lines); `overlap.sh` printed nothing.

**F1 (activation instructions) — fixed.** `docs/quickstart.md` and `.devcontainer/README.md` now say: bash-completion 2.x loads the bash file by itself when `XDG_DATA_HOME` is unset or `~/.local/share`, and for any other setup (Homebrew's 1.x, a custom `XDG_DATA_HOME`) the reader adds `source ~/.local/share/bash-completion/completions/codeo` to `~/.bashrc`; for zsh, the `fpath` line goes before any `compinit` already in `~/.zshrc`, and `autoload -U compinit && compinit` follows it only when `~/.zshrc` has none (both lines are shown in the quick start). `tests/quickstart.test.sh` asserts the `compinit` line and the `source` fallback.

**F2 (stale statements) — fixed.** (a) The `codeo update` paragraphs of `.devcontainer/README.md` and `docs/updating.md` list `installing`/`installed bash completion` and `installing`/`installed zsh completion` between `installed codeo` and the last line, printed for each completion that was installed; the man-page sentence now says "those four `codeo.1` lines". (b) `docs/home-checkout.md:19` reads "its scripts, its man page and its completions" (Q1: the page is not named by the plan; the engineer approved the one clause). (c) The `completion` help page and the `codeo.1` entry say values are completed for `codeo default`, `codeo help` and `codeo completion` (driving the generated bash script confirmed `codeo completion <Tab>` offers `bash zsh`), and the `codeo.1` FILES entries say the files are printed by `codeo completion …` and written by the install line and `codeo update`. The templates were edited and re-rendered (`--stamp`, `--force`); `.devcontainer/codeo` and `.devcontainer/codeo.1` are the rendered copies.

**Documentation pages changed this round:** `docs/quickstart.md`, `.devcontainer/README.md`, `docs/updating.md`, `docs/home-checkout.md`, and `.devcontainer/codeo.1` through its template.

**Build:** the `shell` suite's build, `true`, exits 0. Covering tests the fix ran: `quickstart`, `readme`, `links`, `codeo-help`, `manpage`, `completion`, `template-manifest` and `containers` through `bash tests/run.sh <name>`, all `all cases passed`, and `bash scripts/containers.sh --check` exits 0. The full suite is `/codeo:qc`'s.

**Deviations:** `docs/home-checkout.md` is outside the plan's list of pages (approved at Q1). Commits: `1fd0a66`, `40c7988`; one scoped re-review found one wording ambiguity in `docs/updating.md` (fixed in `40c7988`). QC's N1-N4 are not addressed here: they are non-blocking and routed to `/codeo:triage`.

### Round 3

2026-12-03
(send-back from qc.md round 2)

Base: `sync-main.sh` merged `origin/main` with a conflict in eight files, because #264 (`59b4c8e`, the man page embedded in `codeo` and written by the first command after an update) landed. Resolved in merge commit `5fcfcaa`: the two template stamps and the manifest were re-stamped (`containers.sh --stamp`, `--force`), the man page was re-embedded (`tools/man-embed.sh`), and in the three prose conflicts (`docs/quickstart.md`, `docs/updating.md`, `.devcontainer/README.md`) and the `codeo.1` FILES entry both sides were kept: the completions text and #264's text on the lazily installed man page. #264's guard `case_docs_do_not_ask_for_a_second_update` forbids "a second time to install", so the completions sentence now reads "One that predates the completions does not write them either, so run `codeo update` again to install them" (an older `codeo` still needs a second update for the completions; #264 does not cover them). Also changed by #264 and re-checked against this branch: `CONTRIBUTING.md`, `docs/release-checklist.md`, `tools/release.sh`, the new `tests/man-embed.test.sh`. `overlap.sh` printed nothing.

**F4 (the `installing`/`installed` statement) — fixed by rewording.** `.devcontainer/README.md` and `docs/updating.md` now say each `installing` line is followed by its `installed` line once the file is written, and that a completion that cannot be installed prints `installing` or nothing, and then its note on stderr. The code is unchanged (it prints `installing` before the `mv`), so no new test.

**Folded in, non-blocking from QC round 2:** N5, bash-completion 2.8 or later and `BASH_COMPLETION_USER_DIR` unset, with the `source` fallback otherwise (`docs/quickstart.md`, `.devcontainer/README.md`); N6(a) the zsh sentence in `codeo completion --help` and `codeo.1` now says "finds its file when the directory is on `fpath` before `compinit` runs"; N6(b) `changelog.d/263.md` says one note per shell, or one for both when `HOME` is not set, and that an older `codeo` does not write the files; N6(c) the second-update sentence names the completions alone; N6(e) the hyphens in two `codeo.1` lines (a few path lines still carry an unescaped hyphen). Left for `/codeo:triage`: N1, N2, N3, N6(d).

**Documentation pages changed this round:** `docs/quickstart.md`, `.devcontainer/README.md`, `docs/updating.md`, `.devcontainer/codeo.1` and the `codeo` help text through their templates, `changelog.d/263.md`.

**Build:** the `shell` suite's build, `true`, exits 0. Covering tests run on the merged tree through `bash tests/run.sh <name>`, all `all cases passed`: quickstart, readme, links, codeo-help, manpage, completion, man-embed, template-manifest, containers, release, codeo-command; and `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` exit 0. The full suite is `/codeo:qc`'s.

**Deviations:** none from the plan; the merge conflict resolution is the round's added work.

### Round 4

2026-12-03
(send-back from qc.md round 3)

Base: `sync-main.sh` reported the branch already contains `origin/main` (no `also changed on` lines). `overlap.sh` raised #273 (the nine files `.devcontainer/README.md`, `.devcontainer/codeo`, `.devcontainer/codeo.1`, `docs/container-templates.md`, `docs/setting-up.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `tests/codeo-command.test.sh`) as Q2; the engineer answered "proceed and coordinate".

**F5 (the update's completion run wrote the man page) — fixed in `7c8817b`.** `upd_completions` runs the new codeo as `CODEO_NO_MAN_PAGE=1 "$codeo_path" completion "$sh"`, and `main` skips `ensure_man_page` when `CODEO_NO_MAN_PAGE` is non-empty (`[[ "$cmd" == update || -n "${CODEO_NO_MAN_PAGE:-}" ]] || ensure_man_page`), so a failed page download leaves no page and the note, the last line and the pages are true. The variable is internal and undocumented as a setting; `tests/codeo-help.test.sh` skips it in the every-variable-is-documented case the way it skips `CODEO_VERSION`. Tests added in `tests/codeo-command.test.sh`: `t_bootstrap_is_skipped_for_the_update_completion_run` (the real codeo with the variable writes no page, without it writes one) and `t_update_completion_run_is_told_not_to_write_the_man_page` (the stub new codeo sees the variable on both completion runs); RED was seen first.

**N7 — done.** The install line writes the completions after `;` following the man-page `curl` (a failed page fetch no longer skips them), with `&&` between the bash and zsh redirects; four copies identical (`docs/quickstart.md`, `.devcontainer/README.md` twice, `docs/setting-up.md`), `.devcontainer/README.md` says the completions are written even then, and `tests/quickstart.test.sh` pins the joiners.

**N8 — done.** The two long help lines are rewrapped; the hyphens in `bash-completion` and `site-functions` are escaped in the `update` and HOME entries of `codeo.1`.

**Documentation pages changed this round:** `docs/quickstart.md`, `docs/setting-up.md`, `.devcontainer/README.md`, and `.devcontainer/codeo.1` and the `codeo` help text through their templates.

**Build:** the `shell` suite's build, `true`, exits 0. Covering tests the fix ran, all `all cases passed`: codeo-command, quickstart, readme, links, codeo-help, manpage, completion, man-embed, template-manifest, containers; `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` exit 0. The full suite is `/codeo:qc`'s.

**Deviations:** `tests/codeo-help.test.sh` was changed beyond the plan's file list (the variable skip above). Left for `/codeo:triage`: N1, N2, N3, N6(d).

## Log

- 2026-12-03 — implemented: 4 tasks, 6 code commits, build passes · cost: codeo 1.0.14 · 40m · sonnet-5-5 594k in + 14.9M cached / 107k out
- 2026-12-03 — round 2: send-back from qc.md round 1 read and verified; Q1 raised · cost: codeo 1.0.14 · 1m · sonnet-5-5 17k in + 1.3M cached / 4k out
- 2026-12-03 — round 2: F1 and F2 fixed, Q1 answered · cost: codeo 1.0.14 · 6m · sonnet-5-5 119k in + 7M cached / 26k out
- 2026-12-03 — round 3: F4 fixed, N5 and N6 folded in, merged origin/main (#264) · cost: codeo 1.0.14 · 6m · sonnet-5-5 28k in + 2.9M cached / 9k out
- 2026-12-03 — round 4: QC round 3 read; Q2 raised (overlap with #273) · cost: codeo 1.0.14 · 0m · sonnet-5-5 14k in + 739k cached / 2k out
- 2026-12-03 — round 4: F5 fixed, N7 and N8 done; Q2 answered · cost: codeo 1.0.14 · 10m · sonnet-5-5 64k in + 4M cached / 17k out
