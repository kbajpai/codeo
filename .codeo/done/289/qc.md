# Issue #289 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/289 |
| Branch | `fix/289-harden-codeo-update-refuse-any` |
| Updated | 2026-12-07 |

## Where this stands

Round 5 graded the tree with F11 and F12 fixed and `origin/main` (#307) merged in: the build and the whole suite pass (`suite=0`), every acceptance criterion is met, and the independent review found no Critical or Important issue. The remaining findings are non-blocking documentation precision. Verdict: clear, forward to `/codeo:close`.

## Questions

None.

## Notes

- `overlap.sh 289` printed one line not yet raised: `293	docs/updating.md`. #293 (`fix/293-fix-open-doctor-ruleset-documentation`, kbajpai, at `qc`, sent back to `/codeo:implement` in its round 1) changed `docs/updating.md`, which its footprint does not list. Not raised here because this round stops at the conflict; `/codeo:implement` step 2a and the next `qc` pass run `overlap.sh` again and raise it if it still prints.

## Outcome

### Round 1 — 2026-12-07

**Commands.**

```
$ bash scripts/sync-main.sh --abort-on-conflict
sync-main: conflict: .devcontainer/codeo
sync-main: conflict: .devcontainer/codeo.1
sync-main: conflict: templates/containers.manifest
sync-main: conflict: templates/containers/.devcontainer/codeo
sync-main: conflict: templates/containers/.devcontainer/codeo.1
(exit 2)
$ git log --oneline c075be9..origin/main
ecbe9ce fix: home builds from the local checkout only on the base branch, and the image check names a working rebuild (#292) (#313)
423f6ba fix: authorize records the login add sends, so a pool host needs no install (#299) (#311)
```

The merge was aborted by the script and the tree is as before. No build, suite, review or documentation check ran: a conflict ends the pass at step 2. Both merged issues were planned beside this one (plan Q6 for #292, implement Q1 for #299, proceed and coordinate), so this conflict is the expected one.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | With the `SHA256SUMS` fetch returning 404, `codeo update` proceeds with the note; returning 500 or timing out, it exits non-zero with "nothing changed" and installs nothing. | not yet checkable — pass stopped at step 2 | — |
| 2 | `codeo update` and `codeo update --check`, run from a directory holding a `.devcontainer/scripts/codeo-root.sh`, never execute that file. | not yet checkable — pass stopped at step 2 | — |
| 3 | A fetch that hangs ends within the timeout. | not yet checkable — pass stopped at step 2 | — |
| 4 | A signal during the last `mv` leaves every installed file unchanged and exits 130. | not yet checkable — pass stopped at step 2 | — |
| 5 | `--check` exits 100 when a completion file is missing or stale. | not yet checkable — pass stopped at step 2 | — |
| 6 | `docs/updating.md` and `changelog.d/262.md` no longer contain the two wording defects above. | not yet checkable — pass stopped at step 2 | — |
| 7 | The documented behaviour of `CODEO_RAW_URL` matches what the code does for a branch. | not yet checkable — pass stopped at step 2 | — |
| 8 | The suite passes. | not yet checkable — pass stopped at step 2 | — |

**Findings.**

- **F1 — blocking, `/codeo:implement`'s.** The branch does not merge with `origin/main`: conflicts in `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `templates/containers.manifest`, `.devcontainer/codeo` and `.devcontainer/codeo.1`. Merge `origin/main` (`/codeo:implement` step 2a), resolve the two templates against both changes' intent, then regenerate rather than hand-merge the generated files: `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, as the plan's Q6 answer says. Then run the suite.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-07

Graded base: ecbe9ceaaac68ae6648393b578ff500240fb422a

The sync printed `sync-main: the branch already contains origin/main`, so there is no `Behind:` line and nothing else changed on main since the round 1 conflict was resolved.

**Commands.**

```
$ bash scripts/overlap.sh 289          -> (nothing), exit 0
$ bash scripts/overlap.sh --outside 289 -> (nothing), exit 0
$ bash scripts/scope.sh origin/main HEAD
scope: suite shell needed for unclassified paths: .codeo/289/*.md, CHANGELOG.md, changelog.d/289.md,
  templates/containers.manifest, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1
suite.shell=true
$ true                                  (the shell suite's build)  -> exit 0
$ bash tests/run.sh
=== FAIL: init.test.sh
FAIL: doctor's fail lines are not just the ruleset rows, plugin-pin and plugin-allow: ... fail image: the image was built from a different Dockerfile than this clone's ...
failed: init.test.sh
(exit 1)
```

Every other test file passes. `init.test.sh` fails identically on a clean worktree of `origin/main` (checked in `/codeo:implement` round 2 and this pass's reviewer ran `tests/codeo-command.test.sh` whole: all cases passed), so it is environmental and not this change's: it needs the network and the host image. No project invariants file is configured and the overlay has no further rules (`overlay.sh qc invariants-extra`: exit 3). The diff is 12 files outside `.codeo/` (1476 lines in all), listed by `git diff origin/main...HEAD --stat`; `overlap.sh --outside` finds no file outside the footprint.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | 404 on `SHA256SUMS` proceeds with the note; 500 or timeout refuses with "nothing changed". | met | `upd_fetch_sums` (`templates/containers/.devcontainer/codeo`, reads `%{http_code}` and the curl exit separately); `t_update_sums_fetch_failure_refuses` (500, timeout, curl exit 6, update and `--check`), `t_update_no_sums_is_one_note`; the reviewer also ran real curl against a local server: 200 loads, 404 none, 500 refused, hang refused with "timed out", refused connection "curl exit 7" |
| 2 | `update` and `update --check` never execute a cwd `codeo-root.sh`. | met | `upd_plugin_root` only tests the file's existence; `t_update_never_runs_the_projects_root_script` (sentinel script, `CODEO_ROOT` and registry routes, update and `--check`), `t_plugin_root_matches_codeo_root_sh` (8 registry scenarios) |
| 3 | A fetch that hangs ends within the timeout. | met | `fetch_curl` (`--connect-timeout 10 --max-time 60`) carries every download, `t_every_fetch_has_timeouts`; `t_update_hung_fetch_ends_within_the_timeout` (stubbed curl; the real-curl hang was run by the reviewer: refused after `--max-time`) |
| 4 | A signal during the last `mv` leaves every installed file unchanged and exits 130. | met | `upd_swap`; `t_update_interrupt_inside_mv_changes_nothing` (every move position 1-8, the last included, and TERM), `t_update_signal_during_swap_changes_nothing` |
| 5 | `--check` exits 100 when a completion file is missing or stale. | met | `upd_comp_stale`; `t_check_missing_completion_is_a_change`, `t_check_stale_completion_is_a_change`, `t_check_completion_not_listed_when_a_file_differs`, `t_check_quiet_completion_exit_code` |
| 6 | The two wording defects are gone. | met | `grep -n "the files it downloaded\|codeo --check" docs/updating.md CHANGELOG.md` finds nothing (`changelog.d/262.md` was compiled into `CHANGELOG.md`, line 62 now says `codeo update --check`); `t_updating_docs_have_no_known_wording_defects` |
| 7 | The documented `CODEO_RAW_URL` behaviour matches the code for a branch. | met | code `cmd_update` skips the sums with one note; help, `codeo.1`, `.devcontainer/README.md` line 293 and `docs/updating.md` line 227 say the same; `t_update_raw_url_skips_the_sums`, `t_update_raw_url_with_an_adopted_command_skips_the_sums` |
| 8 | The suite passes. | met, bar one environmental failure | `bash tests/run.sh` above: only `init.test.sh` fails, and it fails the same way on `origin/main` |

**Documentation check.** `docs/updating.md`, `.devcontainer/README.md`, the `update` help and `codeo.1` all describe the new behaviour and agree with each other, the flowchart matches the code, and no page leads with "now"/"no longer" except as quoted output. Two defects are in them (F1, F2). The plan said the change moves `docs/updating.md`, the README and the man page, and the diff does touch all three.

**Findings** (the independent review is quoted in plain text: "With fixes"; no Critical issue).

- **F1 — blocking, `/codeo:implement`'s.** `docs/updating.md` line 98 says a `codeo update` that cannot reach the network "ends with `codeo: could not download <url>; nothing changed` (or `could not fetch SHA256SUMS: timed out`)". That is not what the code prints. In codeo's own repository `upd_resolve`'s `git ls-remote` fails first with `codeo: cannot read the releases: check the network and try again`; in an adopted project the `SHA256SUMS` fetch fails first with `could not fetch SHA256SUMS: curl exit 6` (DNS) or `7` (refused) or `timed out`; `could not download <url>` appears only once the sums were fetched (or skipped) and a later file fails. The paragraph also sits under `## When an update fails`, which is about `install.sh`, between two `install.sh` paragraphs, so the paragraph after it ("A plain update run from your home folder that fails at the add step…") now reads as if it were about `codeo update`. Root cause is the documentation task, which wrote the messages from the plan's description rather than from the code; the code and the plan are right. Fix: say it in the real terms (one `codeo:` error line, nothing changed, exit 1, naming each real message or none of them) and move the paragraph under `## Updating the codeo host command` where `codeo update` is described. A page that says something untrue is the thing criterion 7 and the plan's documentation task exist to prevent, so it blocks.
- **F2 — non-blocking, `/codeo:implement`'s.** "An interrupt at any point restores everything" is stated in `docs/updating.md` (install paragraph, line 219), the `update` help (line 648) and `codeo.1` (line 2917), and `docs/updating.md` says it prints `codeo: interrupted; nothing was changed`. That message and the rollback exist only inside `upd_swap`. Before the swap the trap is a plain `exit 130` with no message (nothing was installed, so nothing is left to restore); after it, while the completions are written or the plugin line is printed, an interrupt exits 130 with the new files kept. Limit the claim to "before or during the install", in all three places, then re-run the stamp.
- **F3 — non-blocking, `/codeo:implement`'s.** Under `--check` the completion notes still say "was not updated" (`upd_comp_note` line 2384, the `HOME is not set` notes at lines 2425 and 2531), the same wording problem the issue fixed for the man page (`upd_man_note` line 1999 already says "would not be updated"); `t_check_home_unset_notes_and_lists_nothing` locks the wrong wording in. Cause: the Task 6 `would not be updated` change covered the man-page note only.
- **F4 — non-blocking, `/codeo:implement`'s.** `upd_plugin_root` compares the registry's `projectPath` with `pwd -P`, while `codeo-root.sh` uses the git toplevel (outside a git clone it takes only entries without a `projectPath`), yet its comment says it repeats the rule of `codeo-root.sh`. The two differ only when the directory is not the root of a git clone, which is rare because the plugin line prints only when `.devcontainer/scripts/codeo-root.sh` exists relative to the current directory; the parity test always runs at the clone root, so it cannot see the difference. Make the comment say what is true, or add the scenario.
- **F5 — non-blocking, `/codeo:implement`'s.** `t_update_hung_fetch_ends_within_the_timeout` exercises the curl stub's `--max-time`, which proves `fetch_curl` passes the flag but not that real curl stops. The reviewer's run against a real server shows it does; a test with a real local server would close the gap. Optional.

Declined by the reviewer as out of scope and accepted here: skipping verification under `CODEO_RAW_URL` even for a release tag (the issue allowed "skip with a note"); an adopted project's 404 installing unverified with no note (earlier behaviour, unchanged); the 60-second total cap on a slow link (the value is the plan's); a tampered 404 (signing is out of scope); concurrent runs and symlinked scripts (out of scope per the issue). No issue was filed from this pass.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-07

Graded base: ecbe9ceaaac68ae6648393b578ff500240fb422a

The sync printed `sync-main: the branch already contains origin/main`: no `Behind:` line.

**Commands.**

```
$ bash scripts/overlap.sh 289           -> (nothing), exit 0
$ bash scripts/overlap.sh --outside 289 -> (nothing), exit 0
$ bash scripts/scope.sh origin/main HEAD
scope: suite shell needed for unclassified paths: .codeo/289/*.md, CHANGELOG.md, changelog.d/289.md,
  templates/containers.manifest, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1
suite.shell=true
$ true                                   (the shell suite's build) -> exit 0
$ bash tests/run.sh
=== FAIL: init.test.sh
failed: init.test.sh
(exit 1)
```

Every other test file passes; `init.test.sh` fails the same way on a clean worktree of `origin/main` (environmental: it needs the network and the host image), as at round 2. The independent reviewer also ran `tests/codeo-command.test.sh` whole: all cases passed. No invariants file is configured and the overlay has no further rules.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | 404 on `SHA256SUMS` proceeds with the note; 500 or timeout refuses with "nothing changed". | met | `upd_fetch_sums`; `t_update_sums_fetch_failure_refuses` (500, timeout, curl exit 6, update and `--check`: exit 1, exact message, installed files unchanged, one curl call), `t_update_no_sums_is_one_note` |
| 2 | `update` and `update --check` never execute a cwd `codeo-root.sh`. | met | `upd_plugin_root` only tests existence; `t_update_never_runs_the_projects_root_script`, `t_plugin_root_matches_codeo_root_sh` (8 scenarios) |
| 3 | A fetch that hangs ends within the timeout. | met | `fetch_curl` carries every download, `t_every_fetch_has_timeouts`; `t_update_hung_fetch_ends_within_the_timeout` (stubbed curl); the reviewer's earlier real-curl run against a local server (round 2) and this round's read of `fetch_curl` agree |
| 4 | A signal during the last `mv` leaves every installed file unchanged and exits 130. | met | `upd_swap`; `t_update_interrupt_inside_mv_changes_nothing` (moves 1-8, TERM), `t_update_signal_during_swap_changes_nothing` |
| 5 | `--check` exits 100 when a completion file is missing or stale. | met | `upd_comp_stale`; `t_check_missing_completion_is_a_change`, `t_check_stale_completion_is_a_change`, `t_check_completion_not_listed_when_a_file_differs` |
| 6 | The two wording defects are gone. | met | `grep -n "the files it downloaded\|codeo --check" docs/updating.md CHANGELOG.md` finds nothing; `t_updating_docs_have_no_known_wording_defects` |
| 7 | The documented behaviour of `CODEO_RAW_URL` matches the code for a branch. | met | `cmd_update` skips the sums with one note in both modes; help, `codeo.1`, README and `docs/updating.md` agree; `t_update_raw_url_skips_the_sums`, `t_update_raw_url_with_an_adopted_command_skips_the_sums` |
| 8 | The suite passes. | met, bar one environmental failure | `bash tests/run.sh` above |

**Round 2 findings.** F1 (blocking in round 2) — fixed by `6852ce4`: the network-failure paragraph is under `## Updating the codeo host command` and names the messages the code prints (`cannot read the releases`; `could not fetch SHA256SUMS: timed out`, `curl exit N`, `HTTP N`; `could not download <url>` for a later file). F2 (partly) — fixed in `docs/updating.md`, the help and `codeo.1`, but not in the README (F6 below). F3, F4 — fixed by `6852ce4` (the `--check` completion notes say "would not be updated"; the `upd_plugin_root` comment says what is true). F5 — left, as the implementer said it would be.

**Documentation check.** `docs/updating.md`, the `update` help and `codeo.1` agree with the code, including every quoted message. `.devcontainer/README.md` does not on one sentence (F6).

**Findings.**

- **F6 — blocking, `/codeo:implement`'s.** `.devcontainer/README.md` line 233 (the `codeo update` paragraph) says "an interrupt at any point, inside a move too, restores everything and exits 130, or 143 for SIGTERM". That is the claim F2 asked to limit: an interrupt after the swap (while completions are written or the plugin line prints) keeps the new files, and one before it has nothing to restore and prints nothing (`trap 'exit 130' INT`, `cmd_update`). Round 3's fix changed the three other places and missed the README, which the plan's Task 7 also names, so the pages now contradict each other and the code. Fix: use the before/during/after wording of `docs/updating.md`, and run the usual `man-embed`/stamp/force only if a template changes (the README is not generated).
- **F7 — non-blocking, `/codeo:implement`'s.** `docs/updating.md` line 217 reads as if the whole run is bounded by the 10 and 60 second limits, and that "the first failure is reading the releases". The release lookup (`upd_git`) is bounded by `timeout 20` only where `timeout` is installed, which stock macOS lacks. The lookup predates this change, so the code is outside the issue; the sentence should say the lookup gives up after 20 seconds where `timeout` exists.
- **F8 — non-blocking, `/codeo:implement`'s.** The `else` branch at `templates/containers/.devcontainer/codeo` line 2537 (the "were not updated" text under `if [[ -n "$upd_check" ]]`) can never run: the block is already inside the `gets -eq 0 && -n upd_check` test. Harmless; the same dead branch exists in `upd_comp_note` (round 3's own note).
- **F9 — non-blocking, `/codeo:implement`'s.** `update --help` ENVIRONMENT does not list `CODEO_ROOT` or `CLAUDE_CONFIG_DIR`, which the plugin line now depends on; both are in the overview help and `docs/updating.md`, so this is an omission, not a falsehood.
- **F10 — non-blocking.** `t_update_hung_fetch_ends_within_the_timeout`'s name claims more than a stub can show (same as F5); a second Ctrl-C during the rollback kills a `mv` inside `upd_undo` and reports "update failed part-way" with exit 130, which is accurate. Recorded, no action.

Declined by the reviewer as out of scope and accepted here: concurrent runs, signing `SHA256SUMS`, pre-release tags, symlinked scripts; `plugin_root` in `cmd_issue` and `go` (outside `codeo update`); a non-atomic cross-filesystem `mv` during rollback (earlier behaviour); the `-q` and non-executable behaviour changes (documented and tested). No issue was filed from this pass.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-07

Graded base: ecbe9ceaaac68ae6648393b578ff500240fb422a

The sync printed `sync-main: the branch already contains origin/main`: no `Behind:` line.

**Commands.**

```
$ bash scripts/overlap.sh 289           -> (nothing), exit 0
$ bash scripts/overlap.sh --outside 289 -> (nothing), exit 0
$ bash scripts/scope.sh origin/main HEAD
scope: suite shell needed for unclassified paths: .codeo/289/*.md, CHANGELOG.md, changelog.d/289.md,
  templates/containers.manifest, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1
suite.shell=true
$ true                                   (the shell suite's build) -> exit 0
$ bash tests/run.sh
=== FAIL: init.test.sh
failed: init.test.sh
(exit 1)
$ grep -rn "at any point" .devcontainer/README.md docs/updating.md templates/containers/.devcontainer/codeo templates/containers/.devcontainer/codeo.1  -> (nothing)
$ grep -n "the files it downloaded\|codeo --check" docs/updating.md CHANGELOG.md                                                             -> (nothing)
```

Every other test file passes; `init.test.sh` fails the same way on a clean worktree of `origin/main` (environmental: it needs the network and the host image), as at rounds 2 and 3. The reviewer ran `tests/codeo-command.test.sh` whole: all cases passed. No invariants file is configured and the overlay has no further rules.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | 404 on `SHA256SUMS` proceeds with the note; 500 or timeout refuses with "nothing changed". | met | `upd_fetch_sums`; `t_update_sums_fetch_failure_refuses` (500, timeout, curl exit 6, update and `--check`), `t_update_no_sums_is_one_note`, the adopted 500 case |
| 2 | `update` and `update --check` never execute a cwd `codeo-root.sh`. | met | `upd_plugin_root` only tests existence; `t_update_never_runs_the_projects_root_script`, `t_plugin_root_matches_codeo_root_sh` (8 scenarios) |
| 3 | A fetch that hangs ends within the timeout. | met | every curl goes through `fetch_curl` (`--connect-timeout 10 --max-time 60`), `t_every_fetch_has_timeouts`; `t_update_hung_fetch_ends_within_the_timeout` (stubbed curl) |
| 4 | A signal during the last `mv` leaves every installed file unchanged and exits 130. | met | `upd_swap`; `t_update_interrupt_inside_mv_changes_nothing` (moves 1-8, TERM), `t_update_signal_during_swap_changes_nothing` |
| 5 | `--check` exits 100 when a completion file is missing or stale. | met | `upd_comp_stale`; `t_check_missing_completion_is_a_change`, `t_check_stale_completion_is_a_change` |
| 6 | The two wording defects are gone. | met | the grep above; `t_updating_docs_have_no_known_wording_defects` |
| 7 | The documented behaviour of `CODEO_RAW_URL` matches the code for a branch. | met | `cmd_update` skips the sums with one note in both modes; help, `codeo.1`, README and `docs/updating.md` agree; `t_update_raw_url_skips_the_sums`, `t_update_raw_url_with_an_adopted_command_skips_the_sums` |
| 8 | The suite passes. | met, bar one environmental failure | `bash tests/run.sh` above |

**Round 3 findings.** F6 (blocking in round 3) — fixed by `c7c08a6` (the README now has the three interrupt cases); F7 — fixed (`docs/updating.md` says the release lookup gives up after 20 seconds where `timeout` exists). F8, F9, F10 stay open as recorded non-blocking items.

**Documentation check.** `docs/updating.md`, `.devcontainer/README.md`, the help's DESCRIPTION and `codeo.1` now agree on interrupts; the help's EXIT STATUS lines do not (F11).

**Findings.**

- **F11 — blocking, `/codeo:implement`'s.** The `update` help's EXIT STATUS says `130  interrupted by SIGINT (nothing was changed)` and `143  interrupted by SIGTERM (nothing was changed)` (`templates/containers/.devcontainer/codeo` lines 676-677). After `upd_swap` the trap is a plain `exit 130`/`exit 143`: an interrupt while the completions are written or the plugin line is printed keeps the new files, as the same help's DESCRIPTION (lines 648-650), `docs/updating.md`, the README and the code all say. The parenthetical is what F2 asked to remove in three places; round 3 fixed the DESCRIPTION and missed this line. Fix: drop "(nothing was changed)" or say "(nothing was changed unless the install had finished)"; this is a template edit, so re-run `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `--force` once, afterwards.
- **F12 — non-blocking, `/codeo:implement`'s.** The help DESCRIPTION (lines 649-650) says an interrupt before the install "installs nothing and exits the same way", which reads as printing the message too; before the install it exits 130/143 without a message, as `docs/updating.md` says. Say "exits 130 or 143 without a message". Same template edit as F11, so do both together.
- **F13 — non-blocking.** `docs/updating.md`'s flowchart puts "verify every file" before "download the eight files" (the code downloads each file then verifies it) and box E's "or is not executable" does not apply to `codeo.1`; "eight files identical" is seven when the man page cannot be downloaded; `changelog.d/289.md` lists four commands whose downloads got timeouts and several more got them; the README's environment table does not list `CODEO_ROOT`; `upd_plugin_root` can match a `projectPath` where `codeo-root.sh` would not, in a non-git directory. All descriptive slips or omissions, none a quoted message or a contradiction. Recorded; no action needed in this change.
- F8, F9 and F10 from round 3 are unchanged and stay non-blocking.

Declined by the reviewer as out of scope and accepted here: concurrent runs; signing `SHA256SUMS` and a forged 404; pre-release tags; symlinked scripts; verification off under `CODEO_RAW_URL` even for a release URL (the issue left it open and all four places say so); other commands still running the clone's `codeo-root.sh` (outside `codeo update`); a second Ctrl-C during rollback; the older "X are new, are still old" wording; `git ls-remote`'s `timeout` where it is missing. No issue was filed from this pass.

**Verdict: back to `/codeo:implement`.**

### Round 5 — 2026-12-07

Graded base: efd08307b136f351df78c0652c6a34840b4753b7

The sync printed `sync-main: the branch already contains origin/main`: no `Behind:` line. (The `implement` round 5 had merged #307, which makes `tests/init.test.sh` independent of the host image.)

**Commands.**

```
$ bash scripts/overlap.sh 289           -> (nothing), exit 0
$ bash scripts/overlap.sh --outside 289 -> (nothing), exit 0
$ bash scripts/scope.sh origin/main HEAD
scope: suite shell needed for unclassified paths: .codeo/289/*.md, CHANGELOG.md, changelog.d/289.md,
  templates/containers.manifest, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1
suite.shell=true
$ true                                   (the shell suite's build) -> exit 0
$ bash tests/run.sh
all cases passed
(exit 0)
```

The whole suite passes, `init.test.sh` included. No invariants file is configured and the overlay has no further rules (`overlay.sh qc invariants-extra`: exit 3). `$ENV_RESOURCE` is not set, so there is no environment block. The reviewer also ran `tests/codeo-command.test.sh` (all cases passed) and `tools/man-embed.sh --check` (passed).

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | 404 on `SHA256SUMS` proceeds with the note; 500 or timeout refuses with "nothing changed". | met | `upd_fetch_sums`; `t_update_sums_fetch_failure_refuses` (500, timeout, curl exit 6, update and `--check`: exit 1, exact message, installed files unchanged, no temporary directory left, one curl call), `t_update_no_sums_is_one_note`, `t_update_adopted_project_sums_500_refuses` |
| 2 | `update` and `update --check` never execute a cwd `codeo-root.sh`. | met | `upd_plugin_root` only tests existence; `t_update_never_runs_the_projects_root_script` (planted script, `CODEO_ROOT` and registry routes, update and `--check`), `t_plugin_root_matches_codeo_root_sh` (8 scenarios) |
| 3 | A fetch that hangs ends within the timeout. | met | every curl goes through `fetch_curl` (`--connect-timeout 10 --max-time 60`), `t_every_fetch_has_timeouts`; `t_update_hung_fetch_ends_within_the_timeout` (stubbed curl) |
| 4 | A signal during the last `mv` leaves every installed file unchanged and exits 130. | met | `upd_swap`; `t_update_interrupt_inside_mv_changes_nothing` (moves 1-8, the last being `codeo`, and TERM), `t_update_signal_during_swap_changes_nothing` |
| 5 | `--check` exits 100 when a completion file is missing or stale. | met | `upd_comp_stale`; `t_check_missing_completion_is_a_change`, `t_check_stale_completion_is_a_change`, `t_check_completion_not_listed_when_a_file_differs` |
| 6 | The two wording defects are gone. | met | `grep -n "the files it downloaded\|codeo --check" docs/updating.md CHANGELOG.md` finds nothing (checked in round 4, the files unchanged since except the help text); `t_updating_docs_have_no_known_wording_defects` |
| 7 | The documented behaviour of `CODEO_RAW_URL` matches the code for a branch. | met | `cmd_update` skips the sums with one note in both modes; help, `codeo.1`, README and `docs/updating.md` agree; `t_update_raw_url_skips_the_sums`, `t_update_raw_url_with_an_adopted_command_skips_the_sums` |
| 8 | The suite passes. | met | `bash tests/run.sh` above: `all cases passed`, exit 0 |

**Round 4 findings.** F11 (blocking in round 4) — fixed by `fcceda5`: the EXIT STATUS lines now read "nothing was changed unless the install had finished". F12 — fixed in the same commit (the DESCRIPTION says an interrupt before the install exits 130 or 143 without a message). F8, F9, F10, F13 stay recorded as non-blocking.

**Documentation check.** `docs/updating.md`, `.devcontainer/README.md`, the `update` help (DESCRIPTION and EXIT STATUS) and `codeo.1` agree on interrupts, timeouts, `--check` notes and `CODEO_RAW_URL`, and every quoted message is one the code prints in the case described. The reviewer found no page that contradicts another or the code on a point a reader would act on wrongly.

**Findings.** Every one is non-blocking and `/codeo:implement`'s unless said otherwise; none is Critical or Important by the reviewer's grading, and none sends the change back on its own.

- **F14 — non-blocking.** An interrupt during the `--version` tag lookup is swallowed (reviewer-reproduced with `timeout 20 sleep 3 … || rc=$?` and SIGINT sent to the process group; not re-run in this pass). `upd_resolve` runs before the traps are set and `upd_git` wraps git in GNU `timeout`, which moves into its own process group, so Ctrl-C reaches bash but not git, and on the `--version` path (`upd_git ls-remote --exit-code … || rc=$?`) bash carries on and installs. The no-`--version` path (inside `$(...)`) exits 130. The code predates this branch; the new documentation sentence "an interrupt before the install exits the same way with nothing installed" (`docs/updating.md`, help, `codeo.1`, README) is untrue in that one window, but only a person who presses Ctrl-C in the two seconds of a tag lookup meets it. Fix when convenient: `timeout --foreground`, or set the traps before `upd_resolve`.
- **F15 — non-blocking.** The `update` help's ENVIRONMENT omits `CODEO_ROOT` and `CLAUDE_CONFIG_DIR` (both read for the plugin line; documented in the overview help, `codeo.1` and `docs/updating.md`, absent from the README's variable table); and its `CODEO_REPO_URL` entry does not say it is read only in codeo's own repository, as `codeo.1` and the README do. (F9 of round 3, widened.)
- **F16 — non-blocking.** The completion-only `--check` output (`Would install <shell> completion`, then `codeo vX (files refreshed)` and `1 file would change`) is not described as such, and the prose still defines `Hit` as "identical to the installed file" where an identical but non-executable script is now a `Get`; only the flowchart and the changelog fragment mention the rule. A reader's confusion, not a wrong instruction.
- **F17 — non-blocking.** `changelog.d/289.md` lists four commands whose downloads got timeouts; `shell`, `serve`, `rm` and override recording got them too. Incomplete, not false. EXIT STATUS 130/143 omits the case where a rollback itself fails; that message names the files, so no one would act on it wrongly.
- F8, F10 and F13 from earlier rounds are unchanged and stay non-blocking.

Declined by the reviewer as out of scope and accepted here: `CODEO_RAW_URL` skipping verification even for a release URL (documented identically in all four places); an adopted project's 404 installing unverified with no note (earlier behaviour); a forged 404 (signing is out of scope); `plugin_root` and `home_clone` in other commands; `ensure_home` and `ensure_tracker` downloading unverified from `main` (pre-existing); concurrent runs, pre-release tags and symlinked scripts; a second interrupt during rollback; the 60-second cap on a slow link. No issue was filed from this pass; the non-blocking findings above are for `/codeo:triage`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-07 — round 1: stopped at step 2, merge conflict with origin/main (#292, #299) in the codeo templates, back to /codeo:implement · cost: codeo 1.1.0 · 1m · opus-5-5 322k in + 706k cached / 3k out
- 2026-12-07 — round 2: graded the merged tree, criteria 1-8 met, F1 blocking (untrue error messages in docs/updating.md), back to /codeo:implement · cost: codeo 1.1.0 · 7m · opus-5-5 295k in + 4.5M cached / 24k out · sonnet-5-5 167k in + 1.1M cached / 5k out
- 2026-12-07 — round 3: criteria 1-8 met, F1-F4 fixed, F6 blocking (README still says an interrupt at any point restores everything), back to /codeo:implement · cost: codeo 1.1.0 · 11m · opus-5-5 345k in + 3.2M cached / 20k out · sonnet-5-5 29k in + 1.2M cached / 5k out
- 2026-12-07 — round 4: criteria 1-8 met, F6 and F7 fixed, F11 blocking (help EXIT STATUS still says an interrupt changes nothing), back to /codeo:implement · cost: codeo 1.1.0 · 8m · opus-5-5 402k in + 3.9M cached / 22k out · sonnet-5-5 27k in + 2M cached / 4k out
- 2026-12-07 — round 5: criteria 1-8 met, F11 and F12 fixed, no blocking finding, whole suite passes, clear · cost: codeo 1.1.0 · 8m · opus-5-5 462k in + 3.7M cached / 26k out · sonnet-5-5 25k in + 998k cached / 4k out
