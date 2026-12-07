# Issue #289 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/289 |
| Branch | `fix/289-harden-codeo-update-refuse-any` |
| Updated | 2026-12-07 |

## Where this stands

Round 2 (send-back from `qc.md` round 1) has done its first work: `origin/main` (#292, #299) is merged into the branch, the five conflicts (only the `codeo-template` and `codeo.1` stamp lines and the manifest rows) are resolved by taking main's stamps and re-running `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` (`codeo` 50, `codeo.1` 26) and `--force`, and the whole suite gives the same result as `origin/main` (only `init.test.sh` fails, on both). The round is stopped at step 2a on Q2, an overlap with #293 on `docs/updating.md` that `overlap.sh` now prints; answer it and re-invoke `/codeo:implement`.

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

## Log

- 2026-12-07 — Q1 raised (overlap with #299) · cost: codeo 1.1.0 · 1m · sonnet-5-5 16k in + 1.4M cached / 3k out
- 2026-12-07 — implemented: Tasks 1-8 and a final-review fix wave, build passes · cost: codeo 1.1.0 · 215m · sonnet-5-5 1.3M in + 45M cached / 197k out
- 2026-12-07 — round 2: merged origin/main (#292, #299), resolved five stamp conflicts, Q2 raised (overlap with #293 on docs/updating.md) · cost: codeo 1.1.0 · 12m · sonnet-5-5 160k in + 3.5M cached / 6k out
