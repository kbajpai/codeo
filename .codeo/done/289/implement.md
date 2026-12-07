# Issue #289 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/289 |
| Branch | `fix/289-harden-codeo-update-refuse-any` |
| Updated | 2026-12-07 |

## Where this stands

Round 5 is done: F11 (blocking) and F12 of `qc.md` round 4 are fixed in `fcceda5` and pushed, and `origin/main` (#307) is merged in. Nothing is open; the next step is `/codeo:qc`.

## Questions

### Q1 — Overlap with #299: seven files shared, including `codeo`, `codeo.1` and `tests/codeo-command.test.sh`

**Why it matters:** #299 (`fix/299-codeo-serve-authorize-refuses-pool`, assignee kbajpai, at `init`, waiting on `/codeo:plan`, no changed files yet) pushed a footprint after this plan's Q6 and Q7 were answered. It lists seven files this plan also changes: `glob:.devcontainer/README.md`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1` and `glob:tests/codeo-command.test.sh`. Neither is an exclusive resource, so nothing locks. Q6 settled the same shape for #292 as *proceed and coordinate*, so the answer decides whether the same rule is applied to #299 and recorded in the footprint's `sequenced:` line, or whether this round waits.
**Options:**
- **A — proceed and coordinate (my pick).** As for #292: whichever branch merges second rebases, re-runs `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `--force`, and re-runs the suite. #299's edits concern `codeo serve authorize` and the pool, a different part of `codeo` from `cmd_update`.
- **B — sequence after #299.** Nothing of #299 is built yet and it waits on its own plan, so this would hold the round for an unknown time.
- **C — re-scope.** Drop the `.devcontainer/README.md` edits from Task 7; the code files still overlap, so it removes one of seven.

**Answer:**
Proceed & Coordinate (the engineer, in the session on 2026-12-07): option A, proceed and coordinate.

### Q2 — Overlap with #293: `docs/updating.md`

**Why it matters:** `overlap.sh 289` prints `293	docs/updating.md`. #293 (`fix/293-fix-open-doctor-ruleset-documentation`, assignee kbajpai, at `qc`, waiting on `/codeo:implement` after its round 1) now changes `docs/updating.md`, a file its footprint did not list when plan Q7 was answered (that question covered `templates/containers.manifest` only). This branch rewrites the `codeo update` sections and flowchart of the same page (Task 7). #293's change there is one line (one insertion, one deletion), so a textual conflict is unlikely unless it touches the lines this branch rewrote.
**Options:**
- **A — proceed and coordinate (my pick).** Whichever branch merges second merges `docs/updating.md` and reads the page once for wording that no longer matches the code; no code or generated file is involved.
- **B — sequence after #293.** It is already at `qc` and was sent back, so the wait is not known; for one doc line it is not worth holding this round.
- **C — re-scope.** Not possible: the page is Task 7's and the issue's criterion 6 names it.

**Answer:**
Proceed & Coordinate (the engineer, in the session on 2026-12-07): option A, proceed and coordinate.

### Q3 — Overlap with #312: `templates/containers.manifest`

**Why it matters:** `overlap.sh 289` prints `312	templates/containers.manifest`. #312 (`feat/312-add-agy-antigravity-cli-opt`, assignee kbajpai, at `init`, waiting on `/codeo:plan`, no changed files yet) lists `glob:templates/containers.manifest` in its footprint, and its own dossier already records `beside #289 — templates/containers.manifest (Q8)`. This round's F2 and F3 edit the `codeo` template and `codeo.1`, so the manifest rows are rewritten again by `containers.sh --stamp`. The manifest is generated, so a merge conflict is only a stamp or hash row.
**Options:**
- **A — proceed and coordinate (my pick).** As for #292, #293 and #299: whichever branch merges second takes the other's rows and re-runs `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `--force`.
- **B — sequence after #312.** #312 has not started its plan, so this would hold the round for an unknown time over one generated file.
- **C — re-scope.** Not possible: the rows follow from the `codeo` template this issue changes.

**Answer:**
A (the engineer, in the session on 2026-12-07): option A, proceed and coordinate.

## Outcome

**Built.**
- Task 1 (`e9a652e`): `fetch_curl` (`--connect-timeout 10 --max-time 60`, two plain variables, no new `CODEO_*` setting) carries every download: `upd_fetch` and the two `codeo home`/`issue`/`open` script downloads. Cases `t_every_fetch_has_timeouts` and `t_update_hung_fetch_ends_within_the_timeout`.
- Task 2 (`8760485`): `upd_fetch_sums` reads the HTTP status: 200 loads, 404 is "none published" (existing note, silent for an adopted project), anything else refuses with `could not fetch SHA256SUMS: <HTTP n | timed out | curl exit N>; nothing changed`, `--check` included. `CODEO_RAW_URL` skips the fetch with one note.
- Task 3 (`0ca856b`, `7553e2b`): `upd_plugin_root` reads `$CODEO_ROOT` or the plugin registry with `jq` by `codeo-root.sh`'s rule; the project's script is only tested for existence, never run. `CODEO_ROOT` is documented in the help overview and `codeo.1` (the env-docs tests required it); the embedded man page was re-embedded.
- Task 4 (`6a2d807`): a `mv` that fails with 130 or 143 (or while a signal is recorded) rolls back and exits 130/143 with `interrupted; nothing was changed`.
- Task 5 (`f47370d`): `upd_comp_stale` shared by `update` and `--check`; with all eight files identical `--check` lists `Would install <shell> completion` and exits 100. The test fixture's "current" host now has current completions (its `cm_sys` links `awk`).
- Task 6 (`9cdaa0e`): `-q` silences the completion notes, `upd_be` gives `is`/`are` in the rollback message, a non-executable identical script is a `Get` (installed 755), `--check` man note says `would not be updated`, and a `--check` case with `HOME` unset.
- Task 7 (`47111a0`): the `update` help, `codeo.1`, `docs/updating.md` (flowchart included), `.devcontainer/README.md`, `CHANGELOG.md` line 62 (`codeo update --check`) and `changelog.d/289.md`.
- Task 8 (`5d429e2`): `man-embed`, `containers.sh --stamp` (`codeo` 48, `codeo.1` 24) and `--force`.
- Fix wave (`229b12d`), from the final review: cases pinning the two doc wording fixes, `CODEO_RAW_URL` with an adopted command and an adopted 500, a tighter help assertion, the flowchart's hash-mismatch edge, and shorter SHA256SUMS sentences.

**Documentation pages changed.** `docs/updating.md`, `.devcontainer/README.md`, the `update` help, `codeo.1`, `CHANGELOG.md` (line 62 only), `changelog.d/289.md`. No wiki module.

**Build.** The `shell` suite's `build` is `true`: passes.

**Proofs run.** `bash tests/run.sh codeo-command` after every code task (implementers' reports) and on the final tree; `containers.sh --check` and `tools/man-embed.sh --check` exit 0; the whole `bash tests/run.sh` after Task 8: every file passes except `init.test.sh` (doctor ruleset rows and an image-drift row, which need the network and the host image), which fails identically on a clean worktree of `origin/main`.

**Deviations from the plan.**
- `CODEO_ROOT` help and man entries (Task 3) and the `awk` link in the test sandbox (Task 5) were not in the plan; the repo's own tests forced them.
- The plan's `t_update_rollback_failure_one_each` is covered by `mv_fail_at "2 3"`.
- Deferred as Minor, none blocking: the `cmd_update` header comment wraps with a short last line (reflowing it would have meant a second stamp); parity scenarios for a symlinked or empty `projectPath` in `t_plugin_root_matches_codeo_root_sh`; the `-q` plus `--check` combination is not pinned by its own case; on a noexec mount every script would read as a `Get` forever (environmental, not documented).
- Overlap: #292, #293 and #299 were proceeded beside, as answered (plan Q6, Q7, implement Q1). Whoever merges second re-runs `man-embed.sh`, `containers.sh --stamp` and `--force`.

**Rulings I made.**
- Pre-flight: the plan's vague `one_each` rollback case was left to the implementer; cost if wrong: a missing singular-wording case (it was added).
- No other ruling beyond the minors above; none needed a stop.

### Round 2 — 2026-12-07
(send-back from qc.md round 1)

**Built.** No code change beyond the merge. QC's round 1 stopped on a conflict with `origin/main`, which gained #292 (`ecbe9ce`) and #299 (`423f6ba`).
- Conflicts: `templates/containers/.devcontainer/codeo` and `codeo.1` (only the `codeo-template` stamp lines: this branch 48/24, main 49/25), `.devcontainer/codeo`, `.devcontainer/codeo.1` and `templates/containers.manifest`. Resolved by keeping main's stamp in the two templates, taking main's copy of the three generated files, then `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` (`codeo` 50, `codeo.1` 26) and `bash scripts/containers.sh --force`, so the generated files and the manifest come from the merged templates. No conflict marker remains in any of the five.
- Re-check against main's changes: the two templates also changed in main (#292 `codeo home`, #299 `codeo serve authorize`) merged without textual conflict outside the stamps; `docs/updating.md` and `tests/codeo-command.test.sh` changed on both sides and merged cleanly.

**Documentation pages changed.** None in this round.

**Build.** The `shell` suite's `build` is `true`: passes.

**Proofs run.** The whole `bash tests/run.sh` on the merged tree: every file passes except `init.test.sh`, which fails the same way on a clean worktree of `origin/main` (doctor ruleset rows and the image-drift row).

**Overlap.** #293 now changes `docs/updating.md` (Q2, answered: proceed and coordinate). Whoever merges second reads that page once for wording.

### Round 3 — 2026-12-07
(send-back from qc.md round 2)

**Checked against the code first.** F1-F4 each held: `docs/updating.md` named `could not download <url>` as the no-network message, which only a later file's failure prints; the "interrupt at any point" claim goes beyond `upd_swap`; the `--check` HOME-unset note said "was not updated"; the `upd_plugin_root` comment said it repeats `codeo-root.sh`'s rule where it compares `pwd -P`. F5 (a hang test against real curl) is optional and the reviewer's own run against a real server already shows real curl stops; not done, no plan change.

**Built** (`6852ce4`).
- F1: the network-failure paragraph moved from `## When an update fails` (about `install.sh`) into `## Updating the codeo host command`, just before the all-or-nothing paragraph, and names the real messages: `cannot read the releases` (codeo's own repository), `could not fetch SHA256SUMS: timed out` / `curl exit N` / `HTTP N` (an adopted project), `could not download <url>; nothing changed` (a later file). Each exits 1 with nothing changed.
- F2: "at any point" became "during the install" in `docs/updating.md`, the `update` help and `codeo.1`; an interrupt before the install exits 130/143 having installed nothing, and one after it keeps the new files.
- F3: the `HOME is not set` completion notes say "would not be updated" under `--check` (`upd_comp_note` is called only by `upd_completions`, which never runs under `--check`, so its `--check` branch is unreachable and has no case of its own); `t_check_home_unset_notes_and_lists_nothing` expects the new wording; the `--check` sentence in `docs/updating.md` says it.
- F4: the `upd_plugin_root` comment says it compares `projectPath` with `pwd -P`, where `codeo-root.sh` uses the git toplevel, and that the two agree at the clone root, the only place the project's script is found. No behaviour change.
- Generated files: `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `--force` run once after the edits; `man-embed.sh --check` and `containers.sh --check` exit 0.

**Documentation pages changed.** `docs/updating.md`, the `update` help, `codeo.1`.

**Build.** The `shell` suite's `build` is `true`: passes.

**Proofs run.** `codeo-command`, `man-embed`, `manpage` and `containers` each end `all cases passed` (the implementer's run; the whole suite is `/codeo:qc`'s). A stray `…codeo-command.test.sh.failed: No such file` line after it comes from a temp-file cleanup race with the implementer's earlier killed runs, not a failure.

**Deviations from the plan.** None. **Overlap.** #312 on `templates/containers.manifest` (Q3, answered: proceed and coordinate); whoever merges second re-runs `man-embed.sh`, `containers.sh --stamp` and `--force`.

### Round 4 — 2026-12-07
(send-back from qc.md round 3)

**Checked against the code first.** F6 held: `.devcontainer/README.md` said "an interrupt at any point … restores everything", which `cmd_update`'s traps contradict (before the install nothing is installed and nothing is printed; after it the new files are kept), and round 3's fix had changed the other three places and missed it. F7 held: `upd_git` bounds the lookup with `timeout 20` only where `timeout` exists.

**Built** (`c7c08a6`, documentation only).
- F6: the README sentence now reads "an interrupt during the install, inside a move too, restores everything and exits 130, or 143 for SIGTERM; one before the install exits the same way with nothing installed, and one after it keeps the new files", the same three cases as `docs/updating.md`, the help and `codeo.1`.
- F7: `docs/updating.md` says the release lookup gives up after 20 seconds where `timeout` is installed.
- Not done, as non-blocking and recorded by QC: F8 (a dead `else` text in the `--check` HOME-unset branch, harmless), F9 (`CODEO_ROOT` and `CLAUDE_CONFIG_DIR` in the `update --help` ENVIRONMENT; documented in the overview help and `docs/updating.md`), F10 (test name; a second Ctrl-C during rollback). F8 and F9 are template edits, which would mean another stamp for no behaviour change; they are open for a later issue if wanted.

**Documentation pages changed.** `.devcontainer/README.md`, `docs/updating.md`. No template, man page or generated file changed, so no re-embed or stamp: `bash scripts/containers.sh --check` exits 0.

**Build.** The `shell` suite's `build` is `true`: passes.

**Proofs run.** `links`, `env-docs`, `containers`, `codeo-help` and `readme` each end `all cases passed`; the whole suite is `/codeo:qc`'s.

**Deviations from the plan.** None. **Overlap.** `overlap.sh 289` prints nothing; #312 on `templates/containers.manifest` was answered in round 3 (Q3).

### Round 5 — 2026-12-07
(send-back from qc.md round 4)

**Base merge.** `sync-main.sh` merged `origin/main` (1 commit, `efd0830`, #307: `tests/init.test.sh` made independent of the host image, with its changelog fragment, plan and dossier under `.codeo/done/307`). It touches none of this branch's files, so nothing to re-check; `overlap.sh 289` prints nothing.

**Checked against the code first.** F11 held: the `update` help's EXIT STATUS said `130 interrupted by SIGINT (nothing was changed)` and the same for 143, while `cmd_update`'s trap after `upd_swap` is a plain `exit 130`/`exit 143` that keeps the new files. F12 held: the DESCRIPTION said an interrupt before the install "exits the same way", which reads as printing the message; it is silent.

**Built** (`fcceda5`, `templates/containers/.devcontainer/codeo` and its generated files).
- F11: the EXIT STATUS lines read `(nothing was changed unless the install had finished)`.
- F12: the DESCRIPTION says an interrupt before the install "installs nothing and exits 130 or 143 without a message".
- `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` (`codeo` 55) and `--force` run once after the edit; `man-embed.sh --check` and `containers.sh --check` exit 0.
- Not done, as recorded by QC: F13 (descriptive slips in the flowchart, "eight files" and the changelog fragment's command list, the README environment table, `upd_plugin_root` in a non-git directory), and F8, F9, F10.

**Documentation pages changed.** The `update` help (the template and its rendered copy). No page under `docs/` changed.

**Build.** The `shell` suite's `build` is `true`: passes.

**Proofs run.** `codeo-command`, `codeo-help`, `manpage`, `man-embed`, `containers` and `env-docs` each end `all cases passed`; the whole suite is `/codeo:qc`'s.

**Deviations from the plan.** None.

## Log

- 2026-12-07 — Q1 raised (overlap with #299) · cost: codeo 1.1.0 · 1m · sonnet-5-5 16k in + 1.4M cached / 3k out
- 2026-12-07 — implemented: Tasks 1-8 and a final-review fix wave, build passes · cost: codeo 1.1.0 · 215m · sonnet-5-5 1.3M in + 45M cached / 197k out
- 2026-12-07 — round 2: merged origin/main (#292, #299), resolved five stamp conflicts, Q2 raised (overlap with #293 on docs/updating.md) · cost: codeo 1.1.0 · 12m · sonnet-5-5 160k in + 3.5M cached / 6k out
- 2026-12-07 — round 2: merged origin/main, resolved five stamp conflicts, build passes · cost: codeo 1.1.0 · 0m · sonnet-5-5 1k in + 283k cached / 2k out
- 2026-12-07 — round 3: Q3 raised (overlap with #312 on templates/containers.manifest) · cost: codeo 1.1.0 · 0m · sonnet-5-5 12k in + 611k cached / 2k out
- 2026-12-07 — round 3: F1-F4 fixed (6852ce4), build passes · cost: codeo 1.1.0 · 31m · sonnet-5-5 202k in + 3M cached / 15k out
- 2026-12-07 — round 4: F6 and F7 fixed (c7c08a6, docs only), build passes · cost: codeo 1.1.0 · 1m · sonnet-5-5 13k in + 1.3M cached / 3k out
- 2026-12-07 — round 5: F11 and F12 fixed (fcceda5), merged origin/main (#307), build passes · cost: codeo 1.1.0 · 5m · sonnet-5-5 14k in + 1.9M cached / 4k out
