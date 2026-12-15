# Issue #402 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/402 |
| Branch | `feat/402-install-codeo-host-command-man` |
| Updated | 2026-12-15 |

## Where this stands

Round 3 stopped at step 2: `overlap.sh 402` printed a new overlap with #416 on `README.md` (Q1). The round's checks wait for the answer; nothing was graded yet.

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

## Log

- 2026-12-15 — round 1: back to implement (F1-F3 blocking) · cost: codeo 1.1.1 · 33m · opus-5-5 346k in + 4.1M cached / 21k out · sonnet-5-5 249k in + 2.7M cached / 8k out · time: model 28m59s · tools 4m19s · network 0m00s · engineer 0m00s · idle 0m00s · wall 33m18s · on linux-x86_64
- 2026-12-15 — round 2: back to implement (G1-G2 blocking) · cost: codeo 1.1.1 · 36m · opus-5-5 435k in + 3.6M cached / 24k out · sonnet-5-5 38k in + 4.4M cached / 9k out · time: model 33m37s · tools 2m11s · network 0m00s · engineer 0m00s · idle 0m00s · wall 35m48s · on linux-x86_64
- 2026-12-15 — round 3: Q1 raised (overlap with #416 on README.md) · cost: codeo 1.1.1 · 1m · opus-5-5 201k in + 676k cached / 2k out · time: model 0m21s · tools 0m13s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m34s · on linux-x86_64
