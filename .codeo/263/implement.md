# Issue #263 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/263 |
| Branch | `feat/263-ship-bash-zsh-completions-codeo` |
| Updated | 2026-12-03 |

## Where this stands

Round 1, done. All four tasks of `docs/plans/2026-12-03-shell-completions-263.md` are built and reviewed; the whole-branch review says ready to merge. The build (`true`, the `shell` suite's build) passes. Next: `/codeo:qc`.

## Questions

None.

## Notes

- No shared environment is configured, so no lease was taken and nothing was deployed.
- Minors left for `/codeo:qc` to see (none blocks): the zsh case label `done)` is unquoted in the generated zsh script, which could not be run here (no zsh); `docs/home-checkout.md:19` still reads "its scripts and its man page: `codeo update`" and does not name the completions (no task of the plan names that page); `docs/container-templates.md:38` and the `updating.md` sentence order lack the completion caveat; a renamed command's `update` still rewrites the two fixed completion files; the zsh flag check in `tests/completion.test.sh` matches by substring.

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
