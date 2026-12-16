# Issue #402 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/402 |
| Branch | `feat/402-install-codeo-host-command-man` |
| Updated | 2026-12-16 |

## Where this stands

Round 9 done: Copilot's `install.sh:385` finding is fixed and tested, CI is green on `macos` and every shard at `6230c66`, all seven criteria are met and nothing blocking is open. Verdict: clear, forward to `/codeo:close`.

## Questions

### Q1 — `README.md` / `glob:README.md`: proceed beside #416, sequence after it, or re-scope?

`overlap.sh 402` printed two lines for #416: `416	README.md` and `416	glob:README.md`. #416 (branch `feat/416-improve-codeo-meta-pool-role`, assignee kbajpai, step `qc (working)`, its latest QC round back to `/codeo:plan`) names `README.md` in its footprint; this branch adds two lines to `README.md`'s install paragraph (`git diff e10ce4b..HEAD --stat -- README.md`: 2 insertions). #416's own footprint already records `beside #402 — README.md, a skills-table row against an install paragraph (Q6)`, so the two edits are in different regions.

Options: *proceed and coordinate* (recommended: different regions of the file; whichever merges second re-runs `sync-main.sh`) · *sequence after #416* · *re-scope*.

**Answer:** Proceed & Coordinate

## Notes

- `overlap.sh 402` printed nothing: no overlap with another workflow in flight.
- `overlap.sh --outside 402` printed `tests/quickstart.test.sh`: the branch changed a file outside its footprint. `plan.md` has one round, so by rule this is not blocking; the engineer should know. The change is right (the test pinned the removed one-liner); the plan's footprint left the file out. `implement.md` records it as a deviation.

## Outcome

### Round 1 — 2026-12-15

Graded base: e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad

`sync-main.sh --abort-on-conflict` exit 0: `sync-main: the branch already contains origin/main`.

**Scope.** `scope.sh origin/main HEAD` exit 0:

```
scope: suite shell needed for unclassified paths:
  .codeo/402/implement.md
  .codeo/402/init.md
  .codeo/402/plan.md
  README.md
  changelog.d/402.md
  install.sh
suite.shell=true
```

No `deploy=` line: there is no shared environment (`.environment.resource` is unset), so step 9 does not apply.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Tests.** Suite `shell`, `bash tests/run.sh`, whole suite (the diff changes `install.sh`, which every acceptance criterion depends on): exit 1.

```
=== FAIL: wiki-fingerprint.test.sh
FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]
1 case(s) failed
failed: wiki-fingerprint.test.sh
```

Every other test file passed. The failing case is an 8-second wall-clock bound on a walk of 5,300 ignored files; this branch changes nothing under `tests/wiki-fingerprint.test.sh` or the wiki scripts (`git diff e10ce4b..HEAD` shows neither), and the full run shared the machine with the independent review agent. Run alone, twice: `bash tests/run.sh wiki-fingerprint` printed `all cases passed` both times. Recorded as a load-dependent timing failure, not a finding on this diff; the next round's full run is the evidence that it does not repeat.

**Acceptance criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | With `claude`: CLI, man page, completions and both plugins at one tag, verified against `SHA256SUMS` | met | `t_default_installs_cli_and_plugins`, `t_cli_version_matches_plugin_version`; `main` resolves the release once and feeds both halves (`install.sh` `main`); the independent review ran a default install with a stub `claude` |
| 2 | `--cli-only` succeeds without `claude` or `jq` | met | `t_cli_only_installs_without_claude_or_jq` (hides both, empty stderr, no `claude` call) |
| 3 | No `claude`, plain run: CLI, man page, completions and one skip note | met | `t_default_without_claude_skips_plugins`, `t_default_without_claude_needs_neither_jq_nor_gh` |
| 4 | `--plugin-only` installs only the plugins, nothing under `~/.local/bin` or `~/.local/share` | met | `t_plugin_only_writes_nothing_else` (no `curl`/`cmp`/hash tool, a `~/codeo/.git`, before/after file lists, `curl-calls` empty) |
| 5 | `SHA256SUMS` mismatch or non-404 failure: non-zero, installed files unchanged | met | `t_cli_sums_mismatch_changes_nothing` (bad hash on the last file and on the man page, old `codeo` kept), `t_cli_sums_other_failures_refuse` (HTTP 500, exit 28, exit 6) |
| 6 | Re-run at the same version is a no-op, exit 0 | met | `t_cli_rerun_is_a_noop` (no `wrote`, same mtimes), `t_default_rerun_is_a_noop`; the independent review re-ran a default install: `install: nothing changed - codeo command v1.1.1, codeo v1.1.1, user scope, superpowers 7.0.2` |
| 7 | `docs/quickstart.md` and `docs/installing.md` use `install.sh` as the single command; tests pass cleanly | not met — the pages name `install.sh` as the one command (`t_quickstart_has_one_install_command`, `t_installing_documents_the_modes`), but `docs/installing.md` and `docs/updating.md` print output that is not what a default run prints (F1, F2), and the one full run above was not clean (a load-dependent timing case that passes alone) | F1, F2; the full run's evidence above |

**Documentation check.** Pages the diff changes: `docs/quickstart.md`, `docs/installing.md`, `docs/updating.md`, `docs/home-checkout.md`, `README.md`, `.devcontainer/README.md`, `changelog.d/402.md`. No issue number, "now", "no longer" or "used to" appears in the added page text (grep over the added lines: no hits). Option names, file locations, the `SHA256SUMS` 404 versus refusal rule, `CODEO_HOME` and the exit codes match `install.sh --help` and the CLI block. Two sample transcripts are wrong for a plain run (F1, F2) and one sentence misleads (F3). `docs/troubleshooting.md` and the doctor remedy line are untouched, as the plan says. The plan names no diagram that needs rendering beyond the Mermaid flowchart in `docs/installing.md`, which has no render step configured and reads correctly.

**Review (independent, opus; unlabelled, no agy cue).** Strengths: nothing is written until every file verifies; the sums rule matches `cmd_update` (confirmed against a real curl for the 404 case); the completion bytes match what `codeo update` writes, so `update` does not keep rewriting them; older releases degrade to a note. No Critical or Important code defect.

**Findings.**

- **F1 — blocking, `/codeo:implement`'s.** `docs/installing.md` (the host command transcript, ~L47-60) lists the `wrote` lines as `codeo`, `codeo.1`, both completions, then the six helpers, then `done`. `install.sh` writes them in `cli_paths` order: `codeo`, the six helpers, `codeo.1`, then the two completions (`install.sh` L369-371, the rename loop ~L465), and prints the `~/.local/bin is not on your PATH` and `for man codeo and tab completion…` hint lines before the summary; the transcript leaves those out. A user comparing their output with the page sees a different transcript. Cause: the transcript was written from the plan's file list, not from a run.
- **F2 — blocking, `/codeo:implement`'s.** `docs/updating.md` ~L9-L20 and ~L24-L38 open with "Run the install command again" and show two transcripts that end `install: done - codeo v1.0.14, user scope, superpowers 7.0.2`, with no host-command lines. A plain run now prints `install: done - codeo command v1.0.14, codeo v1.0.14, user scope, superpowers 7.0.2` (and `wrote` lines when a file changes). Those transcripts are what a `--plugin-only` run prints. Cause: the test that pins these blocks runs under `--plugin-only`, so it kept passing while the page's claim changed. Label them as `--plugin-only` runs, or show the plain-run output.
- **F3 — blocking only in that it rides with F1 and F2, `/codeo:implement`'s.** `docs/quickstart.md` ~L101 (step 4) says `codeo` "downloads its scripts into `~/codeo` the first time it needs them"; step 3's installer has already put them there. Not false (a missing script is still fetched), but it contradicts the new step 3. Reword to say they are already installed and fetched only when missing.
- **F4 — non-blocking, `/codeo:implement`'s.** `install.sh` ~L437-439: `cli_newdoc` is set whenever the man page or a completion is written, so "set your shell up once" is printed again on every release upgrade, while `docs/installing.md` says it appears when they were "newly written". The hint also names a repository path (`docs/quickstart.md#3-…`) that a `curl | bash` user has no checkout of; a URL would work. Cosmetic.
- **F5 — non-blocking, `/codeo:plan`'s (the plan mandates it).** With `CODEO_HOME` unset and `~/codeo` a git checkout, a plain run now stops before the plugins too (`install.sh` ~L287-288), so a user who only wanted the plugin update is blocked, and the message does not name `--plugin-only`. The plan's Global Constraints fix this behaviour and its message; the engineer may want `--plugin-only` named in it.
- **F6 — non-blocking, `/codeo:plan`'s (the plan mandates it).** The rename loop (`install.sh` ~L489-500) places `codeo` first and has no rollback, so a failure partway through leaves new `codeo` with some old helpers. `codeo update` installs `codeo` last and rolls back. The plan promises "nothing changed" only for refusals before the first write, and a failure after the temporary files exist is rare.
- **F7 — non-blocking, footprint.** `tests/quickstart.test.sh` is outside `plan.md`'s footprint (see Notes).

**Issues filed:** none.

**Routing.** The three documentation findings (F1-F3) are `/codeo:implement`'s: the plan asks for pages that describe what the installer does, and the code does what the plan says, so the plan is not at fault; F4 can ride in the same round; F5 and F6 are decisions the engineer may want to take into a later issue.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-15

(after implement.md round 2, `b0668c6`)

Graded base: e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad

`sync-main.sh --abort-on-conflict` exit 0: `sync-main: the branch already contains origin/main`. `overlap.sh 402` printed nothing. `overlap.sh --outside 402` printed `tests/quickstart.test.sh` (F7 of round 1, unchanged).

**Scope.** `scope.sh origin/main HEAD` exit 0: `suite.shell=true` (unclassified paths: `install.sh`, `README.md`, `changelog.d/402.md` and the dossiers). No `deploy=` line: no shared environment.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Tests.** Suite `shell`, `bash tests/run.sh`, whole suite: exit 1, two files failed:

```
=== FAIL: doctor.test.sh
FAIL: expected exit 0, got 1: ok config: config.json is valid
=== FAIL: wiki-fingerprint.test.sh
FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]
failed: doctor.test.sh wiki-fingerprint.test.sh
```

Root cause (Phase 1): the machine was overloaded while the suite ran (`uptime` printed `load average: 19.03, 29.44, 36.41` on 8 CPUs, with other sessions running), and both failing cases are timing- or process-count-dependent. This diff changes neither test nor anything either one runs: `git diff e10ce4b..HEAD --stat` touches only `install.sh`, `tests/install.test.sh`, `tests/quickstart.test.sh`, `tests/script-help.test.sh`, docs and the changelog. Each passes when run alone in this pass: `bash tests/run.sh doctor` printed `all cases passed` (it took 6m 35s under the load), and `bash tests/run.sh wiki-fingerprint` printed `all cases passed`. Round 1's full run failed the same `wiki-fingerprint` case under load and passed alone twice. Recorded as load-dependent failures, not findings on this diff; but a full run that exits 0 has not been seen yet on this branch, so the next round's full run must be taken on a quiet machine.

**Acceptance criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | With `claude`: CLI, man page, completions and both plugins at one tag, verified against `SHA256SUMS` | met | `t_default_installs_cli_and_plugins`, `t_cli_version_matches_plugin_version`; the independent review ran a default install with a stub `claude`: all 10 files and both plugins |
| 2 | `--cli-only` succeeds without `claude` or `jq` | met | `t_cli_only_installs_without_claude_or_jq`; the review ran it with `claude`, `jq` and `gh` hidden: exit 0 |
| 3 | No `claude`, plain run: CLI, man page, completions and one skip note | met | `t_default_without_claude_skips_plugins`, `t_default_without_claude_needs_neither_jq_nor_gh` |
| 4 | `--plugin-only`: plugins only, nothing under `~/.local/bin` or `~/.local/share` | met | `t_plugin_only_writes_nothing_else` |
| 5 | `SHA256SUMS` mismatch or non-404 failure: non-zero, installed files unchanged | met | `t_cli_sums_mismatch_changes_nothing`, `t_cli_sums_other_failures_refuse`; the review ran a v1.0.14 release with a bad hash over a good v1.0.13 install: exit 1, old `codeo` and `codeo-host.sh` kept with their mtimes |
| 6 | Re-run at the same version is a no-op, exit 0 | met | `t_cli_rerun_is_a_noop`, `t_default_rerun_is_a_noop`; the review's re-runs printed `nothing changed`, exit 0, no mtime moved |
| 7 | `docs/quickstart.md` and `docs/installing.md` use `install.sh` as the single command; tests pass cleanly | not met — the pages name `install.sh` as the one command, but two transcripts and one sentence still describe a run's output wrongly (G1, G2), and the full run was not clean (load-dependent, above) | G1, G2; the full run above |

**Documentation check.** Round 1's F1 (order of the `wrote` lines) is fixed in `docs/installing.md` and pinned by `t_installing_transcript_lists_files_in_install_order`; F2's four `docs/updating.md` transcripts and the project-scope one in `docs/installing.md` are now labelled as `--plugin-only` output; F3 reads correctly in `docs/quickstart.md`. The added page text has no issue number, "now", "no longer" or "used to" (grep over the added lines: no hits, apart from `the installer in step 3` and similar wording that is present tense). What is still untrue is in G1 and G2.

**Review (independent, opus; unlabelled, no agy cue).** No Critical defect in the installer. It ran `install.sh` against a scratch HOME on the test harness for the mismatch, HTTP 500, older-release, default, `--cli-only` and re-run cases and confirmed the behaviour the criteria ask for.

**Findings.**

- **G1 — blocking, `/codeo:implement`'s.** `docs/updating.md:9` says a plain run prints the plugin lines "preceded by the host command's `install: wrote <path>` lines". A plain run prints `install: release vX` first, then the `wrote` lines, then (when `~/.local/bin` is not on `PATH`) the two PATH lines and, when the man page or a completion was written, the `for man codeo and tab completion…` line, then the plugin lines. The PATH lines print on a re-run too. A reader comparing an update's output line by line sees a different order and three unmentioned lines. Evidence: the review's run of a 1.0.13 to 1.0.14 plain update printed `release`, six `wrote` lines plus the bash completion, the two PATH lines, the shell-setup line, then `superpowers already installed…`, `codeo v1.0.13 -> v1.0.14 (user scope)`, `install: done - codeo command v1.0.14, codeo v1.0.14, …`.
- **G2 — blocking, `/codeo:implement`'s.** `docs/installing.md:45-48` and `:65`: the sample block opens with `# install: release v1.0.14 and the note that the plugins were skipped come first`, a line the script never prints; the real first two lines are `install: release v1.0.14` and `install: host Claude plugins skipped: claude is not installed (the containers install their own)`. The sentence above it says the half prints "the release, then one line for each file", leaving the skip note out, and line 65 says a same-version re-run "prints `install: nothing changed - codeo command v1.0.14`" when it also prints `release`, the skip note and, with `~/.local/bin` off `PATH`, the two PATH lines before it. The test removes the two first lines before comparing, which is why it stayed green. Show the real first two lines in the block and say what a re-run prints.
- **G3 — non-blocking, `/codeo:implement`'s.** `tests/install.test.sh`, `readme_install_prose`: the first `grep -E '^install: '` reads the whole pipe, so the second `grep -oE '`install: …`'` gets no input, and the inline-code `install:` lines in `docs/installing.md` and `docs/updating.md` are never checked against a run (the code is at the base too, but this change adds several such lines). Evidence from the review: `printf 'a\n`install: x`\n' | { grep -E '^install: ' || true; grep -oE '`install: [^`]*`' | tr -d '`' || true; }` prints nothing. Worth fixing in the same round, since it is how G1 and G2 got through.
- **G4 — non-blocking, `/codeo:plan`'s (the plan fixes the text).** `install.sh` ~L191-192 and `docs/installing.md` ~L129: in a plain run the missing-tools message always ends "or run install.sh --cli-only to install the codeo command alone", but `--cli-only` also needs `git`, `curl` and `cmp`; with `curl` missing the advice cannot help (evidence: with `claude` and `curl` hidden, `install: curl is not installed` then the `--cli-only` advice).
- **G5 — non-blocking, `/codeo:plan`'s.** A plain `install.sh --version v1.0.8` (or any release up to v1.0.8, which lacks `.devcontainer/codeo-track.sh`; v1.0.5 and v1.0.6 also lack `.sbx/codeo-sandbox.sh`) now exits 1 with `install: could not fetch .devcontainer/codeo-track.sh: HTTP 404; nothing changed` and never reaches the plugins, where it used to install them; the error does not mention `--plugin-only`, and `docs/updating.md:24` still says `--version` is how you go back to an older release. The plan's required set (Q1, option A) is what makes `codeo-track.sh` required. `--plugin-only --version v1.0.8` still works and the documented example, v1.0.13, works. The engineer may want `codeo-track.sh` optional like `codeo-serve.sh`, or the error to name `--plugin-only`.
- **G6 — non-blocking** (F4 of round 1, again). The "set your shell up once" hint reprints whenever a completion or the man page is rewritten.
- **F5, F6, F7 of round 1** stand as written there (non-blocking, the plan's, and the footprint note).

**Issues filed:** none.

**Routing.** G1 and G2 are wrong descriptions of what the script prints, found on a second reading of the same pages; they go back to `/codeo:implement`, with G3 in the same round so the transcripts are checked. G4 and G5 are decisions in the plan's text; the engineer decides whether they deserve a plan round or an issue.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-15

(after implement.md round 3, `a9ed3f9`)

Graded base: e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad

`sync-main.sh --abort-on-conflict` exit 0: `sync-main: the branch already contains origin/main`. `overlap.sh 402` printed `416	README.md` and `416	glob:README.md` on the first pass of this round; Q1 asked, you answered *Proceed & Coordinate*, and on this pass it printed nothing. `overlap.sh --outside 402` printed `tests/quickstart.test.sh` (F7 of round 1, unchanged; `plan.md` has one round, so not blocking).

**Scope.** `scope.sh origin/main HEAD` exit 0: `suite.shell=true` (unclassified paths: `install.sh`, `README.md`, `changelog.d/402.md` and the dossiers). No `deploy=` line: no shared environment. `git diff origin/main...HEAD --stat`: 16 files changed, 1758 insertions, 86 deletions.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Tests.** Suite `shell`, `bash tests/run.sh`, whole suite, twice:
- First run, started at `load average: 22.93` (other sessions on the machine): exit 1, one file failed: `=== FAIL: wiki-fingerprint.test.sh` / `FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`. Root cause (Phase 1): the case times a walk of 300 ignored `.gitignore` files against an 8-second wall-clock bound (`tests/wiki-fingerprint.test.sh:537`), and the machine was oversubscribed; the diff touches neither this test nor any script it runs (`git diff e10ce4b..HEAD --stat -- tests/wiki-fingerprint.test.sh scripts` is empty). `bash tests/run.sh wiki-fingerprint` alone at `load average: 7.31` printed `all cases passed` (1m10s). It is the same case that failed in round 1 and, with `doctor`, in round 2.
- Second full run, started at `load average: 3.39`: `all cases passed`, exit 0 (7m 40s; `load average: 7.96` at the end).
`bash tests/install.test.sh` is part of that run: passed.

**Acceptance criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | With `claude`: CLI, man page, completions and both plugins at one tag, verified against `SHA256SUMS` | met | `t_default_installs_cli_and_plugins`, `t_cli_version_matches_plugin_version`; the review ran a default install with stubs and a bad hash over a good install (exit 1, old files kept) |
| 2 | `--cli-only` succeeds without `claude` or `jq` | met | `t_cli_only_installs_without_claude_or_jq` |
| 3 | No `claude`, plain run: CLI, man page, completions and one skip note | met | `t_default_without_claude_skips_plugins` |
| 4 | `--plugin-only`: plugins only, nothing under `~/.local/bin` or `~/.local/share` | met | `t_plugin_only_writes_nothing_else` |
| 5 | `SHA256SUMS` mismatch or non-404 failure: non-zero, installed files unchanged | met | `t_cli_sums_mismatch_changes_nothing`, `t_cli_sums_other_failures_refuse`; the review's run: `does not match SHA256SUMS; nothing changed`, exit 1, installed `codeo` still v1.0.14 |
| 6 | Re-run at the same version is a no-op, exit 0 | met | `t_cli_rerun_is_a_noop`, `t_default_rerun_is_a_noop` |
| 7 | `docs/quickstart.md` and `docs/installing.md` use `install.sh` as the single command; `tests/install.test.sh` and `bash tests/run.sh` pass cleanly | not met — the pages name `install.sh` and the second full run is clean, but `docs/updating.md:9` still says something untrue about a plain run's output (H1) | H1; the second full run above |

**Documentation check.** G1, G2 and G3 of round 2 are fixed: the `docs/installing.md` plain-run block opens with the real release line and skip note and matches a run exactly, the re-run sentence names the lines a re-run prints, and `readme_install_prose` now reads the inline `install:` spans (seven host-command scenarios feed them). The reviewer ran a stubbed plain run and confirmed the `docs/installing.md` block, in order. The added page text has no issue number, "now", "no longer" or "used to" (grep over the added lines). What is still untrue is H1.

**Review (independent, opus; unlabelled, no agy cue).** No Critical defect. It confirmed all-or-nothing verification with a stubbed bad hash, the mode-dependent prerequisites, that completions are built by the staged `codeo` with `CODEO_NO_MAN_PAGE=1` and write nothing outside the stage directory, and that the `docs/installing.md` plain-run transcript matches a run.

**Fixed findings, recapped.**
- G1 (blocking in round 2) — fixed by a9ed3f9: `docs/updating.md` now says what a plain run prints and in what order.
- G2 (blocking in round 2) — fixed by a9ed3f9: `docs/installing.md` shows the real first two lines and says what a re-run prints.
- G3 (non-blocking in round 2) — fixed by a9ed3f9: the inline `install:` spans are now checked against runs.

**Findings.**
- **H1 — blocking, `/codeo:implement`'s.** `docs/updating.md:9` says of a plain run: "Its last line is `install: done - codeo command v1.0.14, codeo v1.0.14, user scope, superpowers 7.0.2`". A plain run that changes the plugins ends with `install: restart any Claude Code sessions already open to load the plugins` after the `done` line (the transcripts on the same page and in `docs/installing.md` show it), and the `done` line's versions follow the run (v1.0.13 on the page's downgrade example). A reader comparing an update's output line by line is told the wrong last line. Evidence: the review's stubbed v1.0.13 to v1.0.14 plain run ended `install: codeo v1.0.13 -> v1.0.14 (user scope)` / `install: done - codeo command v1.0.14, codeo v1.0.14, user scope, superpowers 7.0.2` / `install: restart any Claude Code sessions already open to load the plugins`; my own read of `docs/updating.md:12-21` shows the same order. `t_readme_install_blocks_match_the_script` checks only that the quoted line appears in some run, not a claim about which line is last. Say "its summary line is" instead of "its last line is".
- **H2 — non-blocking, `/codeo:implement`'s.** `install.sh:50`, the `--help` text, says "Every file is checked against the release's SHA256SUMS before the first one is written". The completions are generated from the staged `codeo`, not checked, and a release whose `SHA256SUMS` answers 404 is not checked at all (a note says so). `docs/installing.md` states this correctly; the help overstates.
- **H3 — non-blocking, `/codeo:implement`'s.** In the default mode on a host without `claude`, `--scope project` is accepted and silently ignored (`want_plugins=0` skips `enter_project`, `install.sh:797`); only the skip note prints.
- **H4 — non-blocking, `/codeo:implement`'s (tests).** `t_installing_transcript_lists_files_in_install_order` compares stdout only and never asserts that stderr is empty, so a stderr note the page leaves out would not fail it; `t_readme_install_command_runs` rewrites the README's plain command to `--plugin-only`, so the documented plain command is never run as written (the plain run is covered by `t_default_*`).
- **H5 — non-blocking, `/codeo:implement`'s.** The pages' example transcripts say `release v1.0.14`; the real v1.0.14 has no `SHA256SUMS`, `codeo-serve.sh`, `codeo-pool.sh` or `completion` subcommand, so a real run of it prints the no-sums note and "not in v1.0.14; skipped" notes the pages leave out. The fixture's synthetic v1.0.14 has all of them, which is why the tests pass. Only matters to a reader who takes the version literally.
- **G5 of round 2, widened — non-blocking, `/codeo:plan`'s.** A plain `install.sh --version vX` fails for every release before v1.0.12, not only up to v1.0.8: `.devcontainer/codeo` is missing before v1.0.8 and `codeo-host.sh` before v1.0.12 (`git cat-file -e v1.0.10:.devcontainer/codeo-host.sh` fails), so `cli_stage` exits 1 with `could not fetch .devcontainer/codeo-host.sh: HTTP 404; nothing changed` and the plugin half never runs. `docs/updating.md:24` still presents `--version` as how you go back to an older release; the documented example (v1.0.13) works and `--plugin-only --version` still works. The plan's required file set causes it.
- **G4, F4 (the relative `docs/quickstart.md` path in the set-up hint, also G6), F5, F6, F7** stand as written in earlier rounds (non-blocking, the plan's, except F7's footprint note).
- Considered and not raised: the all-or-nothing guarantee does not cover an `mv` failing partway through the rename loop (F6); plugins are installed from `claude`'s marketplaces, not checked against `SHA256SUMS`: the criterion reads as the CLI files, and the docs say so.

**Issues filed:** none.

**Routing.** H1 is one untrue sentence in a page this change wrote; it goes back to `/codeo:implement` together with H2 (one help sentence) and H4 (test assertions) so the next pass is the last. H5 is page wording that can ride along. H3 and the widened G5 are for the engineer to decide on: G5 needs a plan round or an issue, since the plan fixes the required file set.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-16

(after implement.md round 4, `d1e2177`)

Graded base: 3a444d6ff53c9c0185684fae5ece9e8f79c34c43

`sync-main.sh --abort-on-conflict` exit 0: `sync-main: the branch already contains origin/main` (implement round 4 merged `3a444d6`). `overlap.sh 402` printed nothing (Q1 of round 3 stays answered: *Proceed & Coordinate*). `overlap.sh --outside 402` printed `tests/quickstart.test.sh` (F7 of round 1, unchanged; `plan.md` has one round, so not blocking).

**Scope.** `scope.sh origin/main HEAD` exit 0: `suite.shell=true` (unclassified paths: the dossiers, `README.md`, `changelog.d/402.md`, `install.sh`). No `deploy=` line: no shared environment. `git diff origin/main...HEAD --stat`: 16 files changed, 1840 insertions, 86 deletions.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Tests.** `bash tests/run.sh` (whole): one failure, `review.test.sh`: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `1 case(s) failed`, run exit 1. This branch does not touch `review.test.sh` or `review.sh` (`git diff origin/main...HEAD --stat -- tests/review.test.sh` is empty). The case fails the same way when `bash tests/review.test.sh` runs alone on this branch and in a worktree of `origin/main`, so it is this container's, not the change's, and under qc-02 it is not a finding. Every other suite passed, including `install`, `script-help`, `quickstart`, `readme`, `shellcheck` and `pipefail-safe`. The reviewer also ran `bash tests/install.test.sh`, `tests/quickstart.test.sh` and `tests/script-help.test.sh`: `all cases passed` each.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | With `claude`: CLI, man page, completions and both plugins at one tag, verified against `SHA256SUMS` | met | `t_default_installs_cli_and_plugins`, `t_cli_version_matches_plugin_version` |
| 2 | `--cli-only` succeeds without `claude` or `jq` | met | `t_cli_only_installs_without_claude_or_jq`; the reviewer's stubbed run installed all ten files, exit 0 |
| 3 | No `claude`, plain run: CLI, man page, completions, one skip note | met | `t_default_without_claude_skips_plugins`; the reviewer's run printed the note once |
| 4 | `--plugin-only` writes nothing under `~/.local` | met | `t_plugin_only_writes_nothing_else`; `install_cli` is never called in that mode |
| 5 | Sums mismatch or non-404 sums failure: non-zero, installed files unchanged | met | `t_cli_sums_mismatch_changes_nothing`, `t_cli_sums_other_failures_refuse`; the reviewer's runs: tampered file `does not match SHA256SUMS; nothing changed`, HTTP 500 `could not fetch SHA256SUMS: HTTP 500; nothing changed`, rc 1, hashes unchanged |
| 6 | Re-run at the same version is a no-op, exit 0 | met | `t_cli_rerun_is_a_noop`, `t_default_rerun_is_a_noop`; the reviewer saw no mtime move |
| 7 | `quickstart.md` and `installing.md` use `install.sh`; `tests/install.test.sh` passes; `tests/run.sh` clean | met | both pages name `install.sh` (`docs/quickstart.md:64`); `install.test.sh` passes whole; the one `run.sh` failure is the container's `review.test.sh` case above, identical on `origin/main` |

**Round 3's findings.** H1 (blocking in round 3) — fixed by `d1e2177`: `docs/updating.md:9` now says "Its summary line is `install: done - …`" and that the restart line follows it. H2 fixed: the `--help` text says the completions are generated by the downloaded `codeo` and that a release with no `SHA256SUMS` installs unchecked. H4 fixed (stderr asserted in `t_installing_transcript_lists_files_in_install_order`). H5 partly fixed, see J2.

**Documentation check.** `docs/installing.md`'s no-`claude` transcript matches a run line for line (reviewer). The added lines have no issue number, "now", "no longer" or "used to" (grep over the added lines of the pages, `README.md`, `.devcontainer/README.md`: only `changelog.d/402.md` and the plan carry `(#402)`, as the fragment form requires). Remaining untruths are J1, J2 and J4.

#### Review (independent, opus; unlabelled, no agy cue)

No blocking defect. Reviewer's findings, all non-blocking:

- **J1 — non-blocking, `/codeo:implement`'s.** `docs/installing.md` says the run names every missing tool, and the `--help` text says the same; `install.sh:177-183` checks git, curl and cmp up front but the hash tool only after the release is resolved and `SHA256SUMS` fetched (`install.sh:350-351`). Evidence: with neither `curl` nor `sha256sum`, the first run printed only `install: curl is not installed`; the second, after curl was added, `install: release v1.1.2` then `install: neither sha256sum nor shasum is installed; nothing changed`. Two runs to find two tools.
- **J2 — non-blocking, `/codeo:implement`'s.** `docs/installing.md` and `docs/updating.md:9` show a `v1.0.14` transcript. The real v1.0.14 publishes no `SHA256SUMS`, `codeo-serve.sh` or `codeo-pool.sh`, and its `codeo` has no `completion` command: a real run printed the no-sums note, two `not in v1.0.14; skipped` lines and `install: the bash completion was not written: codeo completion bash exited 2` (zsh likewise), and wrote six files. Round 4's sentence names the skipped files and the no-sums note but not the completion note. Use a release that has every file in the example, or document the completion note.
- **J3 — non-blocking, `/codeo:plan`'s.** A file the `SHA256SUMS` lists that answers 404 (`codeo-serve.sh`, `codeo-pool.sh`, `codeo.1`) is skipped with a note (`install.sh:383-390`), as the plan says, although a release whose sums list a file and does not serve it is inconsistent. A man page already installed from another version stays. `codeo update` refuses a man page the sums omit.
- **J4 — non-blocking, `/codeo:implement`'s.** The Mermaid chart in `docs/installing.md` (`G -- no, default mode --> I[one skip note]`, lines 38-40) puts the skip note after the CLI files; the code (`install.sh:800`) and every transcript print it right after the release line.
- **J5 — non-blocking, `/codeo:plan`'s.** Placement is atomic per file, not for the set: an `mv` failing or a signal partway through the rename loop leaves some files new and some old, with no rollback (`install.sh:490-501`). F6 of round 1, restated; the help and docs claim "nothing changed" only for refusals before placement.

Considered and not raised: the plugins are not checked against `SHA256SUMS` (the docs say so, `docs/installing.md:228`); the 4.3 and 3.2 syntax claims were read, not run, no such bash being available (the tests fake the version).

**Findings that stand from earlier rounds** (non-blocking, the plan's unless noted): G4, G5 (widened: a plain `--version` before v1.0.12 fails on a missing file), H3, F4/G6, F5, F6, F7.

**Issues filed:** none.

**Routing.** No finding is blocking and the change meets all seven criteria, so it goes forward. J1, J2 and J4 are page and help wording the engineer may take with the earlier non-blocking list, or file; none sends the change back on its own.

**Verdict: clear — forward to `/codeo:close`.**

### Round 5 — 2026-12-16

(after implement.md round 5, `e9ddf2b`; also grades `3ae7c17`)

Graded base: 7cfb06874ed63c9391a3b7e6c4aad523c7ea7bf2

`sync-main.sh --abort-on-conflict` exit 0: `sync-main: the branch already contains origin/main`. `overlap.sh 402` printed nothing. `overlap.sh --outside 402` printed `tests/quickstart.test.sh` (F7 of round 1, unchanged; `plan.md` has one round, so not blocking).

**Scope.** `scope.sh origin/main HEAD` exit 0: `suite.shell=true`. No `deploy=` line: no shared environment. `git diff origin/main...HEAD --stat`: 17 files changed, 1960 insertions, 86 deletions.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Tests (Linux, this container).** `bash tests/run.sh` (whole): one failure, `review.test.sh`: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `1 case(s) failed`, exit 1: the same container-only case as round 4, identical on `origin/main`, not in this diff. Everything else passed, `install`, `script-help`, `quickstart` and `readme` included. **CI on `4454fb8`:** `containers`, `shellcheck`, `tests` and the six shards pass; `qc-verdict` fails on the live dossier, as it must until close archives it; `macos` was still pending.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | With `claude`: CLI, man page, completions and both plugins at one tag, verified against `SHA256SUMS` | met | `t_default_installs_cli_and_plugins`, `t_cli_version_matches_plugin_version` (Linux run above) |
| 2 | `--cli-only` succeeds without `claude` or `jq` | met | `t_cli_only_installs_without_claude_or_jq` |
| 3 | No `claude`, plain run: one skip note | met | `t_default_without_claude_skips_plugins` |
| 4 | `--plugin-only` writes nothing under `~/.local` | met | `t_plugin_only_writes_nothing_else` |
| 5 | Sums mismatch or non-404 failure: non-zero, files unchanged | met | `t_cli_sums_mismatch_changes_nothing`, `t_cli_sums_other_failures_refuse` |
| 6 | Re-run at the same version is a no-op, exit 0 | met | `t_cli_rerun_is_a_noop`, `t_default_rerun_is_a_noop` |
| 7 | Docs use `install.sh`; `tests/install.test.sh` and `tests/run.sh` pass cleanly | not met — `tests/install.test.sh` aborts on macOS (K1) | K1; `tests/mac-check.sh:30` runs `^install.test` |

**The merge (`e9ddf2b`).** Checked by the reviewer and by `bash tests/script-help.test.sh` (`all cases passed`): `tool_variables` keeps `main`'s `scripts/meta.sh` row and the branch's `install.sh) CLAUDE_CONFIG_DIR CODEO_HOME`; `README.md` and `.devcontainer/README.md` carry exactly the branch's hunks over `main`, nothing dropped or doubled. **`3ae7c17`:** the `-eq` comparisons are right for BSD `wc`'s padding; no other count in this change's tests compares padded `wc` output as a string.

**Documentation check.** No page changed since round 4 except through the merge, which kept them as above. The added page lines carry no "now", "no longer" or "used to" (only the plan file under `docs/plans` matches).

#### Review (independent, opus; unlabelled, no agy cue)

- **K1 — blocking, `/codeo:implement`'s.** `tests/install.test.sh:2031, 2093, 2151, 2160, 2257, 2263` use GNU-only `sed -i '<script>' <file>`. BSD `sed` reads the script as `-i`'s backup suffix and the file name as the script, so it fails, and under `set -euo pipefail` the first one (line 2031) aborts the file: no case after it runs on macOS. `tests/mac-check.sh:30` lists `^install.test`, so the `macos` job runs it. Evidence: the `macos` job of run 49709620374 printed `2s install.test.sh`, `=== FAIL: install.test.sh`, the two `wc -l` FAIL lines `3ae7c17` fixes, then `sed: 1: "/var/folders/jn/h2s6tv7 ...": invalid command code f` and `failed: install.test.sh`. The six lines came in with this branch (`2d329a7`, `7e49d71`; `git log -S"sed -i" origin/main..HEAD`) and are unchanged since, so the pending run will fail the same way. Cause: the tests were written for GNU `sed`; the plan's portability rule for `hits.awk`-style code was not applied to the test fixtures. What must change: every `sed -i` this change added edits the file portably (`sed … >tmp && mv tmp file`, or `sed -i.bak … && rm …bak`), and `install.test.sh` passes in the `macos` job.

The reviewer found nothing else blocking.

**Earlier findings that stand** (non-blocking): J1-J5 of round 4, G4, G5, H3, F4/G6, F5, F6, F7.

**Issues filed:** none.

**Routing.** K1 is a defect in this change's own test file on a platform CI checks; it goes back to `/codeo:implement`. After the fix, `/codeo:qc` reads the `macos` job's result for the new head.

**Verdict: back to `/codeo:implement`.**

### Round 6 — 2026-12-16

(after implement.md round 6, `602ad92`)

Graded base: 7cfb06874ed63c9391a3b7e6c4aad523c7ea7bf2

`sync-main.sh --abort-on-conflict` exit 0: `sync-main: the branch already contains origin/main`. `overlap.sh 402` printed nothing. `overlap.sh --outside 402` printed `tests/quickstart.test.sh` (F7, unchanged, not blocking on a one-round plan).

**Scope.** `scope.sh origin/main HEAD` exit 0: `suite.shell=true`; no `deploy=` line, no shared environment. `git diff origin/main...HEAD --stat`: 17 files changed, 2033 insertions, 86 deletions.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Tests (Linux, this container).** `bash tests/run.sh` (whole): exit 1, one failure, `review.test.sh`: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, the same container-only case as rounds 4 and 5, identical on `origin/main`, not in this diff. Every other suite passed, `install` included.

**CI on `de91d61`** (run 49818568412): `containers`, `shellcheck`, `tests` and the six shards pass; `qc-verdict` fails on the live dossier, as expected. `macos` **failed**: `178s install.test.sh`, `=== FAIL: install.test.sh`, `FAIL t_cli_relative_codeo_home: stdout: install: release v1.1.1 …`, `FAIL t_cli_relative_codeo_home: unnormalised: …`, `failed: install.test.sh`, `mac-check: suites FAILED (726s)`. The file now runs to the end on macOS (the run before K1's fix stopped after 2-3 s on `sed: 1: … invalid command code f`), and every other case passes there, the six `in_sed` cases included.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | With `claude`: CLI, man page, completions and both plugins at one tag, verified against `SHA256SUMS` | met | `t_default_installs_cli_and_plugins`, `t_cli_version_matches_plugin_version` (Linux and macOS) |
| 2 | `--cli-only` succeeds without `claude` or `jq` | met | `t_cli_only_installs_without_claude_or_jq` |
| 3 | No `claude`, plain run: one skip note | met | `t_default_without_claude_skips_plugins` |
| 4 | `--plugin-only` writes nothing under `~/.local` | met | `t_plugin_only_writes_nothing_else` |
| 5 | Sums mismatch or non-404 failure: non-zero, files unchanged | met | `t_cli_sums_mismatch_changes_nothing`, `t_cli_sums_other_failures_refuse` |
| 6 | Re-run at the same version is a no-op, exit 0 | met | `t_cli_rerun_is_a_noop`, `t_default_rerun_is_a_noop` |
| 7 | Docs use `install.sh`; `tests/install.test.sh` and `tests/run.sh` pass cleanly | not met — `t_cli_relative_codeo_home` fails in the `macos` job (L1) | L1; run 49818568412 |

**Round 5's finding.** K1 (blocking in round 5) — fixed by `602ad92`: `in_sed` replaces all six `sed -i` calls and the CRLF edits pass a literal carriage return; the `macos` run above passes all six cases that use it.

**Documentation check.** No page changed this round. The added page lines carry no "now", "no longer" or "used to".

#### Review (independent, opus; unlabelled, no agy cue)

- **L1 — blocking, `/codeo:implement`'s.** `tests/install.test.sh` `t_cli_relative_codeo_home` compares the `install: wrote` lines with `$in_dir/rel/dir/…` and `$in_dir/rel2/dir/…`. On macOS `$TMPDIR` lies under `/var`, a symbolic link to `/private/var`; `in_run` starts `install.sh` under `env -i`, which drops `PWD`, so the child bash takes `PWD` from `getcwd()`, the physical path, and `cli_home` (`install.sh:273-286`) builds `/private/var/…/rel/dir`. The scratch directory keeps its logical `/var/…` path, so the two string comparisons fail (the `-x` check passes: same directory). Cause confirmed here: in a symlinked directory, `env -i bash -c 'echo $PWD'` printed the real path and `bash -c 'echo $PWD'` the link path. `install.sh` is right (with an inherited `PWD` it reports the directory as the user named it); the test's expectation is wrong under any symlinked scratch directory. What must change: the case (or the scratch directory the file makes) uses the physical path for its expectation, and `install.test.sh` passes in the `macos` job.
- **L2 — non-blocking, `/codeo:implement`'s.** `docs/installing.md` says "A refusal changes nothing, not even the files that verified" without limiting it to download and verification refusals; a write or `mv` that fails during placement (`install.sh:484-501`) can leave directories made or a half-applied set. J5 of round 4, now with the page sentence named.
- H3 restated by the reviewer (`--scope project` silently unused without `claude`); stands as recorded.

Considered and not raised: `tests/install.test.sh:1847` uses GNU `sed`'s `\x01`, but that line predates this change (an ancestor of the base) and does not run today (no page has an `install:` prose line with a `<…>` placeholder).

**Earlier findings that stand** (non-blocking): J1-J5, G4, G5, H3, F4/G6, F5, F6, F7.

**Issues filed:** none.

**Routing.** L1 keeps the `macos` job red on this change's own test file; it goes back to `/codeo:implement`. After the fix, `/codeo:qc` reads the `macos` job on the new head before grading.

**Verdict: back to `/codeo:implement`.**

### Round 7 — 2026-12-16

(after implement.md round 7, `064ee23`)

Graded base: 7cfb06874ed63c9391a3b7e6c4aad523c7ea7bf2

`sync-main.sh --abort-on-conflict` exit 0: `sync-main: the branch already contains origin/main`. `overlap.sh 402` printed nothing. `overlap.sh --outside 402` printed `tests/quickstart.test.sh` (F7, unchanged, not blocking on a one-round plan).

**Scope.** `scope.sh origin/main HEAD` exit 0: `suite.shell=true`; no `deploy=` line, no shared environment. `git diff origin/main...HEAD --stat`: 17 files changed, 2104 insertions, 87 deletions.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Tests (Linux, this container).** `bash tests/run.sh` (whole): exit 1, one failure, `review.test.sh`: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, the same container-only case as rounds 4-6, identical on `origin/main`, not in this diff. Every other suite passed, `install` included.

**CI on `7e6cfd3`** (run 49823582586, `headSha` `7e6cfd30515071a7e9d1347ad7cbe3fc645210f8`, conclusion `success`): `containers`, `shellcheck`, `shard 1/6` to `shard 6/6`, `macos` and `tests` all `success`. The `macos` log: `162s install.test.sh`, `mac-check: suites ok (674s)`. `qc-verdict` fails on the live dossier, as it must until close archives it.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | With `claude`: CLI, man page, completions and both plugins at one tag, verified against `SHA256SUMS` | met | `t_default_installs_cli_and_plugins`, `t_cli_version_matches_plugin_version` (Linux here; Linux shards and `macos` in CI) |
| 2 | `--cli-only` succeeds without `claude` or `jq` | met | `t_cli_only_installs_without_claude_or_jq` |
| 3 | No `claude`, plain run: one skip note | met | `t_default_without_claude_skips_plugins` |
| 4 | `--plugin-only` writes nothing under `~/.local` | met | `t_plugin_only_writes_nothing_else` |
| 5 | Sums mismatch or non-404 failure: non-zero, files unchanged | met | `t_cli_sums_mismatch_changes_nothing`, `t_cli_sums_other_failures_refuse` |
| 6 | Re-run at the same version is a no-op, exit 0 | met | `t_cli_rerun_is_a_noop`, `t_default_rerun_is_a_noop` |
| 7 | Docs use `install.sh`; `tests/install.test.sh` and `tests/run.sh` pass cleanly | met | `docs/quickstart.md:64`, `docs/installing.md`; `install.test.sh` passes here and in CI's `macos` job; CI run 49823582586 runs the whole suite green across six shards; the one local failure is the container's `review.test.sh` case above |

**Round 6's finding.** L1 (blocking in round 6) — fixed by `064ee23`: `scratch=$(cd "$(mktemp -d)" && pwd -P)`; the `macos` job passes `t_cli_relative_codeo_home`, and the reviewer reproduced the old failure and the fix on Linux with a symlinked `TMPDIR`.

**Documentation check.** No page changed this round. The added page lines carry no "now", "no longer" or "used to"; the reviewer checked the pages' claims (output order, the no-mtime claim, each mode's prerequisites, the refusal semantics) against the code and found them accurate.

#### Review (independent, opus; unlabelled, no agy cue)

No blocking defect. The reviewer checked every path the test builds from `$scratch` (`in_dir`, `HOME`, `in_cwd`, `CLAUDE_CONFIG_DIR`, `STUB_DIR`, the stub's `projectPath`, `git rev-parse --show-toplevel`): all physical now, none compared against a logical path.

- **M1 — non-blocking, `/codeo:implement`'s.** A local `shellcheck tests/install.test.sh` prints SC2088, SC2034 (`others`, line 503) and SC2143 notes; the CI `shellcheck` job passes, so the test files are outside its scope. Lint only.
- **M2 — non-blocking.** J5/L2 restated: an `mv` failing partway through the rename loop (`install.sh:490-501`) leaves earlier files updated.

**Earlier findings that stand** (non-blocking): J1-J5, L2, G4, G5, H3, F4/G6, F5, F6, F7.

**Issues filed:** none.

**Routing.** No blocking finding; all seven criteria met; CI green at this head on Linux and macOS.

**Verdict: clear — forward to `/codeo:close`.**

### Round 8 — 2026-12-16

(after implement.md round 8, `8e7800b`, answering Copilot's review of #449)

Graded base: 7cfb06874ed63c9391a3b7e6c4aad523c7ea7bf2

`sync-main.sh --abort-on-conflict` exit 0: `sync-main: the branch already contains origin/main`. `overlap.sh 402` printed nothing. `overlap.sh --outside 402` printed `.claude/hooks/session-start.sh`, `docs/troubleshooting.md`, `scripts/codeo-init.sh`, `scripts/doctor.sh`, `tests/doctor.test.sh`, `tests/init.test.sh`, `tests/session-start-hook.test.sh` and the earlier `tests/quickstart.test.sh` (F7): see N1.

**Scope.** `scope.sh origin/main HEAD` exit 0: `suite.shell=true`; no `deploy=` line, no shared environment. `git diff origin/main...HEAD --stat`: 24 files changed, 2245 insertions, 95 deletions. No invariants file and no overlay rules (`overlay.sh qc invariants-extra` and `qc wiki-rules` exit 3).

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Tests (Linux, this container).** `bash tests/run.sh` (whole): exit 1, one failure, `review.test.sh`: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, the same container-only case as rounds 4-7, identical on `origin/main`, not in this diff. Every other suite passed, `install`, `init`, `session-start-hook` and `doctor` included.

**CI on `29b2003`** (run 49834696471, `headSha` `29b2003d98925672a265489a584dc6a23c405959`): `macos`, `shellcheck`, `containers` and shards 1, 3, 4, 5, 6 `success`. Shard 2 and the `tests` check it feeds are `failure`: `FAIL build_adds_the_devcontainer_metadata_label: unexpected note … printf: write error: Broken pipe` in `cmd-mode.test.sh`. Cause (Phase 1): `.devcontainer/codeo-container.sh:640` pipes `printf 'FROM …'` into `docker build -`; when the test's docker stub exits before reading its stdin, `printf` takes a broken pipe, the `if !` reads the build as failed and prints the `no devcontainer.metadata` note the case forbids. Neither file is in this branch's diff (`git diff --quiet origin/main...HEAD` on the script: unchanged; last changed by #438), the same shard passed at `7e6cfd3`, and `bash tests/cmd-mode.test.sh` passed 5 of 5 runs here. `qc-verdict` fails on the live dossier, as it must until close archives it. See N2.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | With `claude`: CLI, man page, completions and both plugins at one tag, verified against `SHA256SUMS` | met | `t_default_installs_cli_and_plugins`, `t_cli_version_matches_plugin_version` |
| 2 | `--cli-only` succeeds without `claude` or `jq` | met | `t_cli_only_installs_without_claude_or_jq` |
| 3 | No `claude`, plain run: one skip note | met | `t_default_without_claude_skips_plugins` |
| 4 | `--plugin-only` writes nothing under `~/.local` | met | `t_plugin_only_writes_nothing_else` |
| 5 | Sums mismatch or non-404 failure: non-zero, files unchanged | met | `t_cli_sums_mismatch_changes_nothing`, `t_cli_sums_other_failures_refuse` |
| 6 | Re-run at the same version is a no-op, exit 0 | met | `t_cli_rerun_is_a_noop`, `t_default_rerun_is_a_noop` |
| 7 | Docs use `install.sh`; `tests/install.test.sh` and `tests/run.sh` pass cleanly | met — `install.test.sh` passes here and in the `macos` job; the whole suite passes here except the container-only `review.test.sh` case above and, in CI, shard 2's unrelated `cmd-mode.test.sh` race (N2), which needs a re-run | `docs/quickstart.md:64`, `docs/installing.md`; CI run 49834696471 |

**Round 7's items.** The macOS job passes `t_cli_relative_codeo_home` at this head too (L1 stays fixed).

**Copilot's four points (blocking in no QC round; raised on the pull request).** Each is verified fixed by the tests that exercise it:
- Callers: `scripts/codeo-init.sh:162` runs `install.sh --plugin-only --scope … [--version …]`, `.claude/hooks/session-start.sh:30` runs `bash install.sh --plugin-only`, and `scripts/doctor.sh:306` prints `… | bash -s -- --plugin-only --version <ref>`. The parser takes the flag in any order and with `--scope` and `--version` (only `--cli-only` conflicts), so every combination the callers use parses. `the_wizard_installs_the_plugins_only`, `tests/session-start-hook.test.sh` and `tests/doctor.test.sh` pin them; the reviewer removed each flag in a scratch worktree and the matching test failed every time (8 failures for the hook).
- `CODEO_HOME`: `in_setup` runs `unset CODEO_HOME`; `t_setup_clears_an_exported_codeo_home` fails without it, and `CODEO_HOME=<dir> bash tests/install.test.sh` passes with `<dir>` never created.
- Hint: `install.sh:439` prints `https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#3-install-the-codeo-command`; `docs/quickstart.md:61` is that heading, and the test and `docs/installing.md:62` match.
- Launcher: documented in `docs/installing.md` and `docs/updating.md` (Q4, option A); no guard. Option B is Later work in close.md's `## Notes`.

**Documentation check.** The added lines carry no "now", "no longer" or an issue number. The two new paragraphs are true against `install_cli` (`install.sh` ~L457-501 replaces any file at `~/.local/bin/codeo` whose bytes differ) and `docs/setting-up.md` ~L120. N3 is the one inconsistency.

#### Review (independent, opus; unlabelled, no agy cue)

No blocking defect. Parser, placement, hint, tests and macOS portability checked (the new `install.test.sh` case uses the physical `$scratch`; `init` and `session-start-hook` are not in `mac-check`); no caller that wants only plugins is left in scripts, hooks, lib, skills or templates; no test leaks a write outside its scratch directory.

- **N1 — non-blocking, `/codeo:implement`'s.** The seven files `overlap.sh --outside` lists are outside the plan's footprint: the plan never named the callers of `install.sh`. The engineer answered implement Q3 to proceed without a plan round, and `plan.md` has no `### Round 2`, so by rule this is not blocking.
- **N2 — non-blocking, not this change's.** `cmd-mode.test.sh` `build_adds_the_devcontainer_metadata_label` is a race in `codeo-container.sh:640` (cause above), failing intermittently on CI shard 2 and so on the required `tests` check for this head; a re-run of the failed job is the way past it. It is not in this diff, so it is not a finding against it: it is Later work, `Later work:` for triage, with no issue number: make the `docker build -` stdin write tolerate a stub that does not read it, or have the test's stub drain stdin.
- **N3 — non-blocking, `/codeo:implement`'s (source: reviewer).** Other pages still show a plain `install.sh` for a project install, which the new "an adopted project always runs it with `--plugin-only`" sentences contradict: `docs/updating.md:79` (`install.sh --scope project` "changes nothing", true of the plugin half only), `docs/updating.md:237`, `docs/troubleshooting.md:486` (`install.sh --scope project` three times) and `docs/installing.md:154-157` (`--scope project` shown as a plain run). Those lines predate this change; the inconsistency is the new "always" beside them.
- **N4 — non-blocking, `/codeo:implement`'s (source: reviewer).** `.claude/hooks/session-start.sh:28-29` says `--plugin-only` keeps the hook from overwriting "a project's own launcher". The hook is tracked only in codeo's own repository (`git ls-files`: `.claude/hooks/session-start.sh`) and runs only in hosted sessions, so the stated reason does not apply there; the flag is still right (plugins only, as before). Only the comment is off.
- **N5 — non-blocking, `/codeo:implement`'s (source: reviewer).** `changelog.d/402.md` does not say a plain `install.sh`, which adopted projects used to update plugins, now also replaces `~/.local/bin/codeo`; `docs/updating.md` ~L116 sends readers to the changelog first.
- **N6 — non-blocking, a design risk the spec is silent on (source: reviewer).** `install.sh` ~L476-483 replaces a launcher rendered for another repository without a guard or a note beyond `install: wrote`. Already Later work (option B) in close.md.
- **N7 — non-blocking (dossier form).** `dossier-check.sh` reports `drift implement.md [send-back-link] round 8 carries no "(send-back from <file> round <k>)"`: round 8 answers a review recorded as a Notes line, not a `close.md` round, and says so in its parenthesis.

**Earlier findings that stand** (non-blocking): J1-J5, L2, G4, G5, H3, F4/G6, F5, F6, F7, M1, M2.

**Issues filed:** none.

**Routing.** No blocking finding; all seven criteria are met. One thing is owed before the merge, not by this skill: the `tests` check is red on an unrelated shard-2 race and needs its failed job re-run.

**Verdict: clear — forward to `/codeo:close`.**

### Round 9 — 2026-12-16

(after implement.md round 9, `a6df4e5`, answering Copilot's comment r4948270088)

Graded base: 7cfb06874ed63c9391a3b7e6c4aad523c7ea7bf2

`sync-main.sh --abort-on-conflict` exit 0: `sync-main: the branch already contains origin/main`. `overlap.sh 402` printed nothing. `overlap.sh --outside 402` printed the same eight paths as round 8 (N1, unchanged: `plan.md` has no `### Round 2`, so not blocking).

**Scope.** `scope.sh origin/main HEAD` exit 0: `suite.shell=true`; no `deploy=` line, no shared environment. `git diff origin/main...HEAD --stat`: 24 files changed, 2350 insertions, 95 deletions.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Tests (Linux, this container).** `bash tests/run.sh` (whole): exit 1, one failure, `review.test.sh`: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, the same container-only case as rounds 4-8, identical on `origin/main`, not in this diff. Every other suite passed, `install` included.

**CI on `6230c66`** (run 49842145265, `headSha` `6230c6642f53656c407a39460e15f1d431e4070b`, conclusion `success`): `containers`, `shellcheck`, all six shards, `macos` and `tests` `success`. `qc-verdict` fails on the live dossier, as it must until close archives it. The shard-2 `cmd-mode.test.sh` failure of round 8 (N2) did not recur on this head, which fits a timing race.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | With `claude`: CLI, man page, completions and both plugins at one tag, verified against `SHA256SUMS` | met | `t_default_installs_cli_and_plugins`, `t_cli_version_matches_plugin_version`; and a listed file that cannot be fetched is now refused, not skipped (`t_cli_listed_optional_file_404_refused`) |
| 2 | `--cli-only` succeeds without `claude` or `jq` | met | `t_cli_only_installs_without_claude_or_jq` |
| 3 | No `claude`, plain run: one skip note | met | `t_default_without_claude_skips_plugins` |
| 4 | `--plugin-only` writes nothing under `~/.local` | met | `t_plugin_only_writes_nothing_else` |
| 5 | Sums mismatch or non-404 failure: non-zero, files unchanged | met | `t_cli_sums_mismatch_changes_nothing`, `t_cli_sums_other_failures_refuse`, `t_cli_listed_optional_file_404_refused` |
| 6 | Re-run at the same version is a no-op, exit 0 | met | `t_cli_rerun_is_a_noop`, `t_default_rerun_is_a_noop` |
| 7 | Docs use `install.sh`; `tests/install.test.sh` and `tests/run.sh` pass cleanly | met — `install.test.sh` passes here and in the `macos` job; the whole suite passes here except the container-only `review.test.sh` case above, and CI's `tests` check is green on this head | `docs/quickstart.md:64`, `docs/installing.md`; CI run 49842145265 |

**Copilot's comment r4948270088** (a 404 for a file `SHA256SUMS` lists must be refused): fixed by `a6df4e5`. `install.sh` ~L388 dies with `<path> is listed in SHA256SUMS but could not be fetched: HTTP 404; nothing changed` when the sums are loaded and list the path, and skips with the note when they omit it or do not exist. The reviewer walked every combination (sums listing the path, sums not listing it, no sums, a non-404 failure, a required file that 404s) and confirmed the `cli_sums` keys are the repo paths `cli_paths` uses (`tools/release.sh` writes them without `./`), that the `${cli_sums[$f]-}` form is the one `cli_verify` already uses under `set -u`, and that no file can be installed or skipped unverified while sums exist. Mutation checks in a scratch worktree: removing the guard fails `t_cli_listed_optional_file_404_refused` (exit, message, `skipped` note and a written file, for each file); loosening it to `cli_have_sums -eq 0` fails `t_cli_old_release_skips_serve_and_pool`. Both tests use only `[[ ]]`, `rm -f` and `in_sed`, so they run under BSD tools, and the `macos` job passes them.

**Documentation check.** The two changed sentences in `docs/installing.md` (~L68 and ~L152) are true against the code. No "now", "no longer" or issue number in the added lines. `--help` does not mention optional files, so it is not contradicted.

#### Review (independent, opus; unlabelled, no agy cue)

No blocking defect and no new finding. Set aside by the reviewer, all pre-existing or outside this diff: a stale helper left in `CODEO_HOME` when an older release skips an unlisted file; `codeo serve` fetching helpers from `main` (the codeo command's behaviour, the reason for the guard); the plugin half.

**Findings that stand** (all non-blocking, none new this round): N1 (the files outside the plan's list, accepted at implement Q3), N2 (the `cmd-mode.test.sh` race in `codeo-container.sh:640`, Later work, not this change's), N3 (other pages still show a plain `install.sh --scope project`), N4 (the session-start comment's stated reason), N5 (`changelog.d/402.md` does not mention the launcher replacement), N6 (no guard against replacing another project's launcher; Later work in close.md), N7 (the round 8 send-back parenthesis), and the earlier J1-J5, L2, G4, G5, H3, F4/G6, F5, F6, F7, M1, M2.

**Issues filed:** none.

**Routing.** No blocking finding; all seven criteria are met; CI is green on this head on Linux and macOS apart from `qc-verdict`, which `/codeo:close` clears by archiving.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-15 — round 1: back to implement (F1-F3 blocking) · cost: codeo 1.1.1 · 33m · opus-5-5 346k in + 4.1M cached / 21k out · sonnet-5-5 249k in + 2.7M cached / 8k out · time: model 28m59s · tools 4m19s · network 0m00s · engineer 0m00s · idle 0m00s · wall 33m18s · on linux-x86_64
- 2026-12-15 — round 2: back to implement (G1-G2 blocking) · cost: codeo 1.1.1 · 36m · opus-5-5 435k in + 3.6M cached / 24k out · sonnet-5-5 38k in + 4.4M cached / 9k out · time: model 33m37s · tools 2m11s · network 0m00s · engineer 0m00s · idle 0m00s · wall 35m48s · on linux-x86_64
- 2026-12-15 — round 3: Q1 raised (overlap with #416 on README.md) · cost: codeo 1.1.1 · 1m · opus-5-5 201k in + 676k cached / 2k out · time: model 0m21s · tools 0m13s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m34s · on linux-x86_64
- 2026-12-15 — round 3: back to implement (H1 blocking) · cost: codeo 1.1.1 · 25m · opus-5-5 145k in + 3M cached / 21k out · sonnet-5-5 36k in + 2.8M cached / 7k out · time: model 19m37s · tools 5m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 24m43s · on linux-x86_64
- 2026-12-16 — round 4: clear, forward to close · cost: codeo 1.1.1 · 7m · opus-5-5 111k in + 2M cached / 24k out · sonnet-5-5 64k in + 1.5M cached / 5k out · time: model 0m44s · tools 6m18s · network 0m00s · engineer 0m00s · idle 0m00s · wall 7m02s · on macos-arm64
- 2026-12-16 — round 5: back to implement (K1 blocking: GNU sed -i in install.test.sh fails on macOS) · cost: codeo 1.1.1 · 3m · opus-5-5 290k in + 2.4M cached / 11k out · time: model 0m30s · tools 2m46s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m16s · on macos-arm64
- 2026-12-16 — round 6: back to implement (L1 blocking: t_cli_relative_codeo_home fails on macOS's symlinked TMPDIR) · cost: codeo 1.1.1 · 8m · opus-5-5 432k in + 5.9M cached / 29k out · time: model 1m03s · tools 6m49s · network 0m00s · engineer 0m00s · idle 0m00s · wall 7m52s · on macos-arm64
- 2026-12-16 — round 7: clear, forward to close (CI green incl. macos at 7e6cfd3) · cost: codeo 1.1.1 · 4m · opus-5-5 420k in + 2.7M cached / 10k out · time: model 0m43s · tools 3m17s · network 0m00s · engineer 0m00s · idle 0m00s · wall 4m00s · on macos-arm64
- 2026-12-16 — round 8: clear, forward to close; CI shard 2 red on an unrelated cmd-mode race, needs a re-run · cost: codeo 1.1.1 · 8m · opus-5-5 377k in + 5.3M cached / 22k out · sonnet-5-5 262k in + 1.1M cached / 7k out · time: model 6m02s · tools 1m36s · network 0m00s · engineer 0m00s · idle 0m00s · wall 7m38s · on macos-arm64
- 2026-12-16 — round 9: clear, forward to close (CI green incl. macos at 6230c66) · cost: codeo 1.1.1 · 9m · opus-5-5 390k in + 1.7M cached / 8k out · sonnet-5-5 30k in + 1M cached / 602 out · time: model 7m07s · tools 2m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 9m13s · on macos-arm64
