# Issue #263 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/263 |
| Branch | `feat/263-ship-bash-zsh-completions-codeo` |
| Updated | 2026-12-03 |

## Where this stands

Round 2, after a send-back from `/codeo:qc` round 1 (F1, F2 blocking; both verified against the code and they hold). Q1 is open: one of F2's four fixes (`docs/home-checkout.md:19`) is a page the plan does not name. Nothing is dispatched; the other fixes (the activation prose in `docs/quickstart.md` and `.devcontainer/README.md`, the two `codeo update` output listings, the `completion` help text and the `codeo.1` entries) are all in files the plan names and wait on nothing but this turn's re-invocation.

## Questions

### Q1 — May this round edit `docs/home-checkout.md`, a page the plan does not name?

**Why it matters:** `/codeo:qc`'s finding F2(b) asks for it: line 19 reads "The `codeo` command, its scripts and its man page: `codeo update`" and `codeo update` also refreshes the completions. `/codeo:implement` never edits a documentation page the plan does not name, and this plan's documentation list (Global Constraints) leaves it out, so a one-clause edit is either authorised here or it is a plan gap. Without it, `qc` flags the same line again next round.

**Options:** *edit it here* (my recommendation: one clause, "its scripts, its man page and its completions", on the line `qc` named; the plan's text is not changed and the round's outcome records the page as added at `qc`'s request) · *send it to `/codeo:plan`* (the plan gains a task for it; costs a plan round for one clause) · *leave it* (F2(b) stays open, so the round's verdict will not be clear).

**Answer:**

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

## Log

- 2026-12-03 — implemented: 4 tasks, 6 code commits, build passes · cost: codeo 1.0.14 · 40m · sonnet-5-5 594k in + 14.9M cached / 107k out
- 2026-12-03 — round 2: send-back from qc.md round 1 read and verified; Q1 raised · cost: codeo 1.0.14 · 1m · sonnet-5-5 17k in + 1.3M cached / 4k out
