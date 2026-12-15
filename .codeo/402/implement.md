# Issue #402 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/402 |
| Branch | `feat/402-install-codeo-host-command-man` |
| Updated | 2026-12-15 |

## Where this stands

Round 1 done. The six tasks are built and reviewed; hand off to `/codeo:qc`. Q1-Q2 (overlaps with #416) were answered *proceed and coordinate*.

## Questions

### Q1 — `glob:.devcontainer/README.md`: proceed beside #416, sequence after it, or re-scope?

**Why it matters:** #416 (branch `feat/416-improve-codeo-meta-pool-role`, assignee kbajpai, step `init`, waiting on its plan questions Q4-Q5) lists `.devcontainer/README.md` in its footprint, and so does this plan (Task 6). This plan rewrites only the install one-liner under *Installing the `codeo` command* (line ~252); #416 is about `codeo meta` and the pool role, so its edits are most likely in other sections. The answer decides whether Task 6 touches that file or leaves it, and whether this branch waits.
**Options:** proceed and coordinate (recommended: the two edits are in different sections and git merges them) · sequence after #416 · re-scope (drop `.devcontainer/README.md` from this plan and leave its one-liner for later).

**Answer:** Proceed & Coordinate for both

### Q2 — `glob:tests/script-help.test.sh`: proceed beside #416, sequence after it, or re-scope?

**Why it matters:** #416 also lists `tests/script-help.test.sh`. This plan changes two lines in it (Task 1: the `install.sh` environment list at line 80 and its reader at line 86); #416 most likely edits the `codeo-host.sh` entries. The answer decides whether Task 1 edits the file now.
**Options:** proceed and coordinate (recommended: different lines, a clean merge) · sequence after #416 · re-scope (leave `CODEO_HOME` out of the `install.sh` environment list, which the help text would then contradict).

**Answer:** Proceed & Coordinate for both

## Notes

- `exclusive:` is `none` in this plan, so no lease is involved. #359 and #420 share no path with this plan.

## Outcome

### Round 1

2026-12-15

Built the plan's six tasks through `superpowers:subagent-driven-development`, every implementer and reviewer on `sonnet`. Each task passed its task review; Task 4 and Task 6 took one fix round each; the whole-branch review said ready to merge, with no Critical or Important finding.

- **Task 1** (`151d993`): `--cli-only` / `--plugin-only` flags, the new usage line, help listing `CODEO_HOME`, the two `tests/script-help.test.sh` lines.
- **Task 2** (`b07fb9a`): `in_release` fixture and a `curl` stub in `tests/install.test.sh`.
- **Task 3** (`7e49d71`): stage, verify against `SHA256SUMS`, then install the `codeo` command, man page and six helpers; 404 rules as in `cmd_update`.
- **Task 4** (`2d329a7`, fix `0952384`): completions from the staged `codeo`, idempotent re-runs, `-L` before `cmp`, PATH and set-up hints; the fix reports a failed write by its destination path.
- **Task 5** (`47b4545`): default mode, the mode-dependent prerequisite matrix, `--plugin-only` that writes nothing else; summary line with both halves.
- **Task 6** (`78e9950`, fix `88d6944`): `docs/quickstart.md`, `docs/installing.md`, `docs/updating.md`, `docs/home-checkout.md`, `README.md`, `.devcontainer/README.md` (install section only) and `changelog.d/402.md`.

**Documentation pages changed:** the six above, plus the changelog entry.

**Build:** the `shell` suite's `build` is `true`; it exited 0. The full test suites are `/codeo:qc`'s to run (the implementers ran `bash tests/install.test.sh`, `bash tests/run.sh shellcheck script-help` and, for Task 6, the full `bash tests/run.sh` once green; one `doctor.test.sh` failure in the first full run did not repeat and passed alone).

**Deviations from the plan, and why:**
- `tests/quickstart.test.sh` was also changed (not in the plan's footprint): it pinned the old hand-written quick-start one-liner, so its cases now expect `install.sh | bash -s -- --cli-only`.
- `.devcontainer/README.md`: besides the one-liner, one paragraph in the same install section was reworded, because it described the removed one-liner and was false for `install.sh`. Nothing outside that section changed (#416 overlap, Q1-Q2: proceed and coordinate).
- Plan ruling: "twelve files" means the eight fetched files; `install.sh` appears only in `SHA256SUMS`. In Task 3, `main` ran `install_cli` only for `--cli-only` until Task 5 widened it. The plan's own text still says "12 files" (the plan is not edited here).
- Task fixture: the stub tag list uses a hex-like sha (`a`), because `resolve_release` needs one.
- The commits' author is `tester <tester@example.com>`, set by one implementer with `-c` because the repository had no git identity configured; amend if another identity is wanted.

**Deferred minors (from the task reviews, none blocks merge):** the help text and `cli_dest` comment wording; the sums stub's robustness nits; no test asserts the CLI half runs before the plugin half; a plugin failure after the CLI was installed prints claude's last line without saying the CLI stayed (the plan fixes that behaviour); `docs/updating.md` ~L192 "even then" is about `codeo update` and is accurate.

## Log

- 2026-12-15 — Q1-Q2 raised · cost: codeo 1.1.1 · 1m · sonnet-5-5 18k in + 773k cached / 3k out · time: model 0m06s · tools 0m24s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m30s · on linux-x86_64
- 2026-12-15 — implemented: 6 tasks, 9 commits · cost: codeo 1.1.1 · 168m · sonnet-5-5 1.2M in + 24.1M cached / 148k out · time: model 97m25s · tools 1m00s · network 0m00s · engineer 69m25s · idle 0m00s · wall 167m50s · on linux-x86_64
