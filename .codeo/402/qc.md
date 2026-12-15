# Issue #402 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/402 |
| Branch | `feat/402-install-codeo-host-command-man` |
| Updated | 2026-12-15 |

## Where this stands

Round 1 done: the build passes, the full suite has one unrelated timing failure that passes alone, the acceptance criteria are met except the documentation one, and the documentation check found three pages that print or say something untrue. Verdict: back to `/codeo:implement`.

## Questions

None.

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

## Log

- 2026-12-15 — round 1: back to implement (F1-F3 blocking) · cost: codeo 1.1.1 · 33m · opus-5-5 346k in + 4.1M cached / 21k out · sonnet-5-5 249k in + 2.7M cached / 8k out · time: model 28m59s · tools 4m19s · network 0m00s · engineer 0m00s · idle 0m00s · wall 33m18s · on linux-x86_64
