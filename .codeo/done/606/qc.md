# Issue #606 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/606 |
| Branch | `docs/606-review-overhaul-codeo-1-man` |
| Updated | 2026-12-25 |

## Where this stands

Round 4 is written under `## Outcome`: clear, forward to `/codeo:close`. Nothing is open.

## Questions

### Q1 — #607 also changes `templates/containers.manifest`: how should the two proceed?

`overlap.sh` printed `#607` with `glob:templates/containers.manifest` and `templates/containers.manifest`. #607 is on
`docs/607-remove-wiki-refresh-codeo-close`, assignee kbajpai, step `plan`, waiting for `/codeo:implement`; its branch
has not changed the file yet. Its own dossier already records `beside #606` for both tokens. The file is generated: this
branch changes the `.devcontainer/codeo` and `.devcontainer/codeo.1` rows, and #607 plans neither of those files.

**Why it matters:** proceeding lets this round be graded now, and whichever branch merges second merges `main` and
re-runs `scripts/containers.sh --stamp`. Sequencing holds this issue, which is built, behind one that is not started.
**Options:** proceed and coordinate (recommended) · sequence after #607 · re-scope.

**Answer:**
Proceed and coordinate. (The engineer's words in the conversation, transcribed by qc on 2026-12-25.)

### Q2 — Criteria 4 and 7 name macOS, and nothing has been checked there: how should this pass close?

Criterion 4 asks that `man codeo` render cleanly at 80 columns "on Linux and macOS", and criterion 7 that
`bash tests/mac-check.sh` pass. Here the page was rendered with `mandoc` on Linux, and `mac-check.sh` passed on Linux
aarch64 only. CI's `macos` job runs `mac-check.sh` on pull requests and `main`, so it has not run for this branch; it
is not a required check, and it renders nothing.

**Why it matters:** a clear verdict would otherwise rest on two criteria nobody has seen hold on a Mac.
**Options:** run both on a Mac, from a checkout of this branch, and paste the results: `man -l .devcontainer/codeo.1`
(or `mandoc -a .devcontainer/codeo.1`) in an 80-column terminal, and `bash tests/mac-check.sh` (recommended) · accept
the Linux results, leaving the Mac suite to CI on the pull request and the rendering unchecked.

**Answer:**
Run on a Mac. The engineer pasted the runs from `~/Downloads/codeo-606` (Darwin arm64); they are quoted in round 4.
(Transcribed by qc on 2026-12-25.)

## Notes

- Out of scope, to file later with `/codeo:issue` from a home checkout: `tests/script-progress.test.sh`
  `t_wiki_progress` fails wherever `GIT_CONFIG_GLOBAL` is set, as this dev container sets it
  (`.devcontainer/devcontainer.json:14`): git then ignores the test's `$HOME/.gitconfig` and its `insteadOf` rewrite.
- Out of scope, to file later: `codeo gate <Tab>` does not offer `run` or `config`.
- Out of scope, to file with `/codeo:issue` from a home checkout: `pool_run` sends `--runtime worktree` whenever the
  pool holder is a worktree, whatever kind flag was given, so `codeo rm <N> --container` (with `--force`, unsaved work
  too) can remove a pool host's worktree. Found by reading; not run.

## Outcome

### Round 1 — 2026-12-25

Graded base: 087a6b95e18ea2adb146c98cd0a64ee361e8d67f

Graded head `a3a90eb9`. The branch already contained `origin/main`. `overlap.sh 606` printed nothing. No invariants
file, overlay rules, wiki or shared environment. Review by Claude.

`scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`,
`suite.mac=true` (each for the unclassified `.codeo/606/*` and `changelog.d/606.md`). All four builds are `true`: exit 0.

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash tools/man-embed.sh --check` | exit 0 |
| `bash tests/run.sh` | exit 1: `failed: script-progress.test.sh` (7 `t_wiki_progress` lines) |
| `bash tests/mac-check.sh` (on Linux aarch64, bash 5.3.9) | exit 1: the same file |
| the same two, `GIT_CONFIG_GLOBAL` unset, `CODEO_TEST_JOBS=10` | `all cases passed`; `mac-check: suites ok (161s)`; both exit 0 |
| `script-progress.test.sh` on a clone of `087a6b95` | exit 1, the same failures |
| `mandoc -T lint` on both pages | exit 0, no output |
| `mandoc -T ascii -O width=80 .devcontainer/codeo.1` | 1077 lines, none over 80 columns |

`man` in this container is the "system has been minimized" stub, so the page was rendered with `mandoc` only. The `mac`
suite's runner is macOS and no Mac was available. zsh is not installed, so zsh completion was read, not run.

| Criterion | Verdict | Settled by |
|---|---|---|
| Every command, flag, exit code, variable and file accurately documented | not met | F1-F6 |
| Help lists every flag; `pool.conf` described as read; completion offers added flags | met | `completion.test.sh`, `codeo-help.test.sh`, `manpage.test.sh` pass; reviewer compared parsers. `--project` and `--` are read as global options, see F9 |
| `NAME`, `DESCRIPTION`, prose and `EXAMPLES` cover the listed features | met | `manpage.test.sh` `case_content_is_complete`; rendered `EXAMPLES` |
| `.SS` subsections; renders cleanly at 80 columns on Linux and macOS | not yet checkable — macOS not rendered | five `.SS` in `COMMANDS`; Linux `mandoc` render above; the plan's Task 6 is the engineer's |
| `mandoc -T lint` prints nothing for both pages | met | the run above |
| Literal flags and filenames use `\-`; no raw `✓`/`✗` | met | `case_no_unescaped_hyphens_or_non_ascii`; no non-ASCII byte in either page |
| The five check commands pass | not yet checkable — `mac-check.sh` ran only on Linux | all five pass with `GIT_CONFIG_GLOBAL` unset; two fail with it set, on the base too (F10) |

Documentation: `docs/` is unchanged, as the plan says. `docs/setting-up.md` tells the engineer to run `codeo serve sync`,
which the page contradicts (F1); the page is the wrong one.

#### Findings

All page paths are `templates/containers/.devcontainer/codeo.1`.

- **F1, blocking, implement.** `:473-487` puts `serve sync` among verbs of which "None of them is run by hand". It is a
  user command (synopsis, help, completion), and the controller-only list at `:466` omits it (`codeo-serve.sh:1397`).
- **F2, blocking, implement.** The `CODEO_OWNER` entry (`:965-974`) is wrong for worktrees and `workspace.runtime`: the
  reviewer ran `issue 5 br --worktree` with a `sandbox` default and it asked who the caller is and printed no Docker
  message. "The other serve verbs … do not ask" omits `sync`, which asks (`codeo-serve.sh:1400`).
- **F3, blocking, implement.** `codeo project` `add`, `list`, `use`, `remove` and `current` appear only in the synopsis
  (`:392-408`); what each does is not said.
- **F4, blocking, implement.** `EXIT STATUS` gives no `gate` meaning for 1: a failed gate, a trial merge conflict, or an
  absent `config get` key (`scripts/gate.sh:15,27-28`).
- **F5, blocking, implement.** `CODEO_GATE_HEARTBEAT` (`gate.sh:386`) and `CODEO_TEST_JOBS` (`gate.sh:1319`) are read by
  `codeo gate` and are not on the page.
- **F6, blocking, implement.** "Success; for rm, removed or nothing to remove" (`:843`, and the `rm` help) is false:
  `codeo rm` dies, exit 1, when there is nothing to remove (`codeo:4444`, `:4530`; `codeo-worktree.sh:672`). The line is
  older than this branch, but the first criterion requires exit codes to be accurate.
- **F7, non-blocking, implement.** Inaccurate page statements: `go`/`done` also use the registered project's path as a home
  checkout (`codeo:5689`); `gate watch` sleeps only after an idle or errored cycle, not "every `--interval`" (`:523`).
  Reviewer's, not re-checked: an unanswering pool host does not always stop `go` (`:179`); `--allow-privileged` does not
  say container only (`:724`); `serve-projects.conf` is also written on the controller (`:1172`).
- **F8, non-blocking, implement.** Help and prose that lag the page (reviewer's, not re-checked): completion description,
  `hosts --plain` `[caps]`, `list` row order and pool rows, the overview's helper scripts, and `CODEO_WORKTREE_ROOT`
  missing from `shell`, `open`, `list`, `rm` and `done` help.
- **F9, non-blocking, implement.** Command help does not list the global `--project` (only `gate` does), and `project` and
  `gate` help have no `--` row.
- **F10, non-blocking, plan.** `t_wiki_progress` fails in this container because of `GIT_CONFIG_GLOBAL`; not this change's.
  See Notes.
- **F11, non-blocking, plan.** `tests/env-allow.tsv` changed outside the footprint; the rows became stale once the
  variables were documented, so the footprint should name it.
- **F12, non-blocking, implement.** `manpage.test.sh`'s lint case skips without `mandoc`, and CI installs none, so CI may
  not enforce the lint criterion (reviewer's, not re-checked).

To change: fix F1-F6 in the template page (and F6's help line), regenerate, and re-run the checks. F7-F9 are text in the
same files and cheap to take in the same round.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-25

Graded base: 087a6b95e18ea2adb146c98cd0a64ee361e8d67f

Graded head `b347a91b` (code as of `8073bb8`; later commits are dossiers). The branch already contained `origin/main`.
`overlap.sh 606` first printed `#607` on `templates/containers.manifest`; Q1 answered it, and it now prints nothing.
`overlap.sh --outside 606` printed `tests/env-allow.tsv`. No invariants file, overlay rules, wiki or shared
environment. Review by Claude.

`scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`,
`suite.mac=true`. All four builds are `true`. The two shell suites ran side by side, with `CODEO_TEST_JOBS=10`.

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash tools/man-embed.sh --check` | exit 0 |
| `bash tests/run.sh` | exit 1: `failed: script-progress.test.sh` (7 `t_wiki_progress` lines) |
| `bash tests/mac-check.sh` (on Linux aarch64, bash 5.3.9) | exit 1: the same file, `mac-check: suites FAILED (163s)` |
| the same two, `GIT_CONFIG_GLOBAL` unset | `all cases passed`; `mac-check: suites ok (161s)`; both exit 0 |
| `script-progress.test.sh` on a clone of `087a6b95` | exit 1, 7 `FAIL` lines |
| `mandoc -T lint` on both pages | exit 0, no output |
| `mandoc -T ascii -O width=80 .devcontainer/codeo.1` | 1136 lines, none over 80 columns |

| Criterion | Verdict | Settled by |
|---|---|---|
| Every command, flag, exit code, variable and file accurately documented | not met | F13-F15 |
| Help lists every flag; `pool.conf` described as read; completion offers added flags | met | `completion.test.sh`, `codeo-help.test.sh`, `manpage.test.sh` pass; reviewer sourced the bash completion. zsh was not run (not installed). `help update`'s text is wrong, see F13 |
| `NAME`, `DESCRIPTION`, prose and `EXAMPLES` cover the listed features | met | `manpage.test.sh` |
| `.SS` subsections; renders cleanly at 80 columns on Linux and macOS | not yet checkable — macOS not rendered | Linux `mandoc` render above; the plan's Task 6 is the engineer's |
| `mandoc -T lint` prints nothing for both pages | met | the run above |
| Literal flags and filenames use `\-`; no raw `✓`/`✗` | met | `manpage.test.sh`; no non-ASCII byte in the page |
| The five check commands pass | not yet checkable — `mac-check.sh` ran only on Linux | all five pass with `GIT_CONFIG_GLOBAL` unset; two fail with it set, on the base too (F10) |

Documentation: `docs/` is unchanged, as the plan says, and nothing read there contradicts the page.

#### Findings

Recap of round 1, checked against the fix's diff: F1 (blocking in round 1) — fixed by 8073bb8. F2 (blocking in round
1) — fixed by 8073bb8. F3 (blocking in round 1) — fixed by 8073bb8. F4 (blocking in round 1) — fixed by 8073bb8. F5
(blocking in round 1) — fixed by 8073bb8. F6 (blocking in round 1) — fixed by 8073bb8. F7-F9 (non-blocking) — changed
by 8073bb8.

Page paths below are `templates/containers/.devcontainer/codeo.1`. F13-F15 were not found in round 1.

- **F13, blocking, implement.** `--cli-only` is said to skip more than it does (`:693-706`, and `help update`): both
  put the home checkout fast-forward and the drift hints under "unless `--cli-only`". Only `upd_sync_plugin` tests the
  flag (`codeo:4859`); `upd_sync_homes` and `upd_drift_summary` run regardless (`codeo:5514-5515`). A user passing it
  to leave the checkout alone still has it fast-forwarded.
- **F14, blocking, implement.** `OPTIONS --force` (`:811-813`) says removal happens "when the check cannot run",
  including for a sandbox. `codeo-sandbox.sh:637-662` refuses with `--force` too when the sandbox cannot be started
  or fetched, or origin cannot be fetched. The `rm` prose also omits that a sandbox is checked (`:341`).
- **F15, blocking, implement.** `privileged.json`, the permanent opt-in that `--allow-privileged` stands in for
  (`codeo-container.sh:1246-1263`), is nowhere on the page: not in `FILES`, under `XDG_CONFIG_HOME` or at the option.
  The first criterion asks for every file.
- **F16, non-blocking, implement.** `EXIT STATUS` 100 (and `help update`) omits a host plugin or home checkout that
  would be updated (`codeo:4867,4959,4984`). The `update` section says it.
- **F17, non-blocking, implement.** Smaller page gaps: the plugin sync happens only in codeo's own repository
  (`codeo:4859`, checked); `CODEO_HOST` has no entry (read by `codeo-container.sh:299`, checked). Reviewer's, not
  re-checked: `GH_CONFIG_DIR` and the `GIT_AUTHOR_*` fallbacks have none; `codeo-worktree.sh` is not refreshed by
  `update`, unsaid; `FILES` omits `container.*` under `.codeo/config.json`; exit 1 of `list` and `serve check`; the
  `CODEO_SERVE_HOME` default for another project; `gate run --no-merge` also needs `gate.mode` local.
- **F18, non-blocking, implement.** From `implement.md` round 2's own list, not re-checked here: completion
  description omits `gate`'s values; `help rm` says less than the page about `--force --container`; `issue` with `gh`
  and Docker both down on a pooled controller reports `gh`; the `sync` paragraph omits the serve volume refresh;
  `help gate` omits `CODEO_GATE_HEARTBEAT` and `CODEO_TEST_JOBS`.
- **F10, non-blocking, plan.** `t_wiki_progress` under `GIT_CONFIG_GLOBAL`, unchanged; not this change's.
- **F11, non-blocking, plan.** `tests/env-allow.tsv` is still outside the footprint.
- **F12, non-blocking, implement.** The lint case still skips without `mandoc`; `manpage.test.sh` guards only the dev
  image.

To change: fix F13-F15 in the template page (and F13's help text), regenerate, and re-run the checks. F16-F17 are text
in the same files and cheap to take in the same round.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-25

Graded base: 087a6b95e18ea2adb146c98cd0a64ee361e8d67f

Graded head `56c192bc` (code as of `11d0e30`). The branch already contained `origin/main`. `overlap.sh 606` printed
nothing; `overlap.sh --outside 606` printed `tests/env-allow.tsv`. No invariants file, overlay rules, wiki or shared
environment. Review by Claude.

`scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`,
`suite.mac=true`. All four builds are `true`. The two shell suites ran side by side, with `CODEO_TEST_JOBS=10`.

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash tools/man-embed.sh --check` | exit 0 |
| `bash tests/run.sh` | exit 1: `failed: script-progress.test.sh` (7 `t_wiki_progress` lines) |
| `bash tests/mac-check.sh` (on Linux aarch64, bash 5.3.9) | exit 1: the same file, `mac-check: suites FAILED (163s)` |
| the same two, `GIT_CONFIG_GLOBAL` unset | `all cases passed`; `mac-check: suites ok (161s)`; both exit 0 |
| `script-progress.test.sh` on a clone of `087a6b95` | exit 1, 7 `FAIL` lines |
| `mandoc -T lint` on both pages | exit 0, no output |
| `mandoc -T ascii -O width=80 .devcontainer/codeo.1` | 1208 lines, 1 over 80 columns (F19) |

| Criterion | Verdict | Settled by |
|---|---|---|
| Every command, flag, exit code, variable and file accurately documented | not met | F20, F21 |
| Help lists every flag; `pool.conf` described as read; completion offers added flags | met | `completion.test.sh`, `codeo-help.test.sh`, `manpage.test.sh` pass. zsh was not run (not installed) |
| `NAME`, `DESCRIPTION`, prose and `EXAMPLES` cover the listed features | met | `manpage.test.sh` |
| `.SS` subsections; renders cleanly at 80 columns on Linux and macOS | not met | F19, on Linux; macOS was not rendered |
| `mandoc -T lint` prints nothing for both pages | met | the run above |
| Literal flags and filenames use `\-`; no raw `✓`/`✗` | met | `manpage.test.sh`; no non-ASCII byte in the page |
| The five check commands pass | not yet checkable — `mac-check.sh` ran only on Linux | all five pass with `GIT_CONFIG_GLOBAL` unset; two fail with it set, on the base too (F10) |

Documentation: `docs/` is unchanged, as the plan says.

#### Findings

Recap: F13 (blocking in round 2) — fixed by a2e298d. F14 (blocking in round 2) — fixed by a2e298d and 11d0e30. F15
(blocking in round 2) — fixed by a2e298d. F16-F18 (non-blocking) — changed by the same two commits.

Page paths below are `templates/containers/.devcontainer/codeo.1`.

- **F19, blocking, implement.** The `privileged.json` example (`:1339-1340`) is joined with `\c` into one unbreakable
  word and renders 89 columns wide at width 80. Added by `a2e298d`. `manpage.test.sh` renders the page but checks no
  line width, which is why the suite passes.
- **F20, blocking, implement.** With the issue's holder on a pool host, the page is wrong about the kind flag
  (`:370-375`): `rm <N> --container` does not stop when that host has only a worktree. `pool_run` passes `--runtime
  worktree` whenever the holder is a worktree (`codeo:2924`) and `cmd_rm` returns through it before any kind check, so
  the worktree is removed, with `--force` even with unsaved work. The behaviour is older than this branch and out of
  scope (see Notes); the page has to say what happens. Found by reading; not run.
- **F21, blocking, implement.** `CODEO_GATE_MAC_HOST` (`:1018-1020`) says the gate runs `tests/mac-check.sh` on the
  Mac. It runs the project's `suites[]` with `runner: "macos"` (`scripts/gate.sh:1447-1461`), and with none matching
  does not use the Mac. A reader of another project would believe they had Mac coverage. The claim is older than this
  branch; the first criterion asks for accurate entries.
- **F22, non-blocking, implement.** `:82-84` says another owner's `<codename>-<N>` container is refused;
  `resolve_name` ignores it and the new owner-qualified name is used. Older than this branch.
- **F23, non-blocking, implement.** Reviewer's, not re-checked: `list` sorts by kind group before number and host
  (`:322-330` and its help); `gate --project` changes to the recorded checkout and exits 2 without one, unsaid;
  `config set` lists keys without their values; `serve install` needs Docker and the home image; `uninstall` also
  deletes `docker-config` on macOS; `home`, `go`, `done` also run on an unconfigured host.
- **F24, non-blocking, implement.** Reviewer's, not re-checked: exit 4 for a bad `CODEO_HOST_MODE` in `gate` and exit 0
  for `gate watch` on a signal; `help issue`'s pool refusal omits worktrees; `serve add` registering projects, the
  `CODEO_TRACK` entry, `update --version` keeping the serve or pool script and `.compose-<container>.yml` are unsaid.
- **F10, non-blocking, plan.** `t_wiki_progress` under `GIT_CONFIG_GLOBAL`, unchanged; not this change's.
- **F11, non-blocking, plan.** `tests/env-allow.tsv` is still outside the footprint.
- **F12, non-blocking, implement.** The lint case still skips without `mandoc`.

To change: fix F19-F21 in the template page, add a width check to `manpage.test.sh`, regenerate, and re-run the checks.
F22-F24 are text in the same files and cheap to take in the same round.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-25

Graded base: 087a6b95e18ea2adb146c98cd0a64ee361e8d67f

Graded head `04d0a70e` (code as of `03661f9`; nothing outside `.codeo/` changed up to `817f7bb`). The branch already
contained `origin/main`. `overlap.sh 606` printed nothing; `overlap.sh --outside 606` printed `tests/env-allow.tsv`.
No invariants file, overlay rules, wiki or shared environment. Review by Claude.

`scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`,
`suite.mac=true`. All four builds are `true`. The two shell suites ran side by side, with `CODEO_TEST_JOBS=10`.

| Command, here (Linux aarch64, bash 5.3.9) | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash tools/man-embed.sh --check` | exit 0 |
| `bash tests/run.sh` | exit 1: `failed: script-progress.test.sh` (7 `t_wiki_progress` lines) |
| `bash tests/mac-check.sh` | exit 1: the same file, `mac-check: suites FAILED (165s)` |
| the same two, `GIT_CONFIG_GLOBAL` unset | `all cases passed`; `mac-check: suites ok (160s)`; both exit 0 |
| `script-progress.test.sh` on a clone of `087a6b95` | exit 1, 7 `FAIL` lines |
| `mandoc -T lint` on both pages | exit 0, no output |
| `mandoc -T ascii` and `-T utf8`, `-O width=80` | 1251 lines each, none over 80 columns; no non-ASCII byte in the page |

The engineer's runs on macOS (Darwin arm64, bash 5.3.20 first on the path and 3.2.57 as the system's), pasted into the
conversation:

| Command | Result |
|---|---|
| `bash tests/mac-check.sh` | `bash -n` ok on 7 scripts; 27 of 27 files ok; `all cases passed`; `mac-check: suites ok (232s)` |
| `git log --oneline -1` (run after it) | `817f7bb (HEAD -> docs/606-review-overhaul-codeo-1-man, origin/…)` |
| `mandoc -T ascii -O width=80 .devcontainer/codeo.1 \| col -b \| awk 'length > 80'` | no output |
| `mandoc -a .devcontainer/codeo.1` | ran and returned; the engineer pasted it without reporting a problem |

`man -l`, the command this pass and the plan's Task 6 first named, does not exist on macOS.

| Criterion | Verdict | Settled by |
|---|---|---|
| Every command, flag, exit code, variable and file accurately documented | met | the review found nothing blocking; F25-F29 are small gaps |
| Help lists every flag; `pool.conf` described as read; completion offers added flags | met | `completion.test.sh`, `codeo-help.test.sh`, `manpage.test.sh`. zsh was not run here |
| `NAME`, `DESCRIPTION`, prose and `EXAMPLES` cover the listed features | met | `manpage.test.sh` |
| `.SS` subsections; renders cleanly at 80 columns on Linux and macOS | met | the Linux renders above and the engineer's two `mandoc` runs; `groff` rendered neither |
| `mandoc -T lint` prints nothing for both pages | met | the run above |
| Literal flags and filenames use `\-`; no raw `✓`/`✗` | met | `manpage.test.sh`; no non-ASCII byte |
| The five check commands pass | met | the first three here; `mac-check.sh` on macOS; `run.sh` here with `GIT_CONFIG_GLOBAL` unset (F10) |

Documentation: `docs/` is unchanged, as the plan says, and the review found no summary that contradicts the page.

#### Findings

Recap: F19 (blocking in round 3) — fixed by e3e587c. F20 (blocking in round 3) — fixed by e3e587c and 03661f9. F21
(blocking in round 3) — fixed by e3e587c. F22-F24 (non-blocking) — changed by the same two commits.

- **F25, non-blocking, implement.** A stray `)` ends the `EXIT STATUS` 4 entry (checked).
- **F26, non-blocking, implement.** `EXIT STATUS` 4 names `shellcheck` but not a suite's failed preflight or a missing
  Docker in general (reviewer's).
- **F27, non-blocking, implement.** The `CODEO_HOME` default is given for `@CODENAME@` only; another project's uses its
  own codename (reviewer's).
- **F28, non-blocking, implement.** `DOCKER_HOST` has no entry; with `container.dockerSocket` the socket its `unix://`
  value names is the one mounted (`codeo-container.sh:1630`, checked). Graded as Docker's variable, not one of codeo's.
- **F29, non-blocking, implement.** The `serve hosts` `STATUS` values are unexplained, and the `CODEO_POOL_TIMEOUT`
  entry's `docker did not answer` is not what `hosts` prints (reviewer's).
- **F30, non-blocking, implement.** Two help texts omit "otherwise" after "it overrides the local checkout and the
  remote" (checked).
- **F10, non-blocking, plan.** `t_wiki_progress` under `GIT_CONFIG_GLOBAL`; not this change's.
- **F11, non-blocking, plan.** `tests/env-allow.tsv` is outside the footprint.
- **F12, non-blocking, implement.** The lint case skips without `mandoc`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25 — round 1: back to /codeo:implement, 6 blocking findings · cost: codeo 1.9.0 · 13m · opus-5-6 590k in + 4.2M cached / 34k out · sonnet-5-6 250k in + 1.3M cached / 9k out · time: model 6m33s · tools 6m25s · network 0m31s · engineer 0m00s · idle 0m00s · wall 13m29s · on linux-aarch64
- 2026-12-25 — round 2 stopped at step 2: Q1 raised (overlap with #607) · cost: codeo 1.9.0 · 0m · opus-5-6 312k in + 682k cached / 3k out · time: model 0m22s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m30s · on linux-aarch64
- 2026-12-25 — round 2: back to implement (F13-F15) · cost: codeo 1.9.0 · 14m · opus-5-6 445k in + 1.3M cached / 20k out · sonnet-5-6 230k in + 2.7M cached / 12k out · time: model 13m38s · tools 0m04s · network 0m11s · engineer 0m00s · idle 0m00s · wall 13m53s · on linux-aarch64
- 2026-12-25 — round 3: back to implement (F19-F21) · cost: codeo 1.9.0 · 15m · opus-5-6 747k in + 3M cached / 24k out · sonnet-5-6 46k in + 1.8M cached / 8k out · time: model 14m53s · tools 0m06s · network 0m02s · engineer 0m00s · idle 0m00s · wall 15m01s · on linux-aarch64
- 2026-12-25 — round 4: Q2 raised (macOS not checked) · cost: codeo 1.9.0 · 15m · opus-5-6 813k in + 3.1M cached / 22k out · sonnet-5-6 39k in + 3.1M cached / 7k out · time: model 14m32s · tools 0m05s · network 0m01s · engineer 0m09s · idle 0m00s · wall 14m47s · on linux-aarch64
- 2026-12-25 — round 4: clear · cost: codeo 1.9.0 · 28m · opus-5-6 813k in + 3.1M cached / 22k out · sonnet-5-6 47k in + 4.5M cached / 14k out · time: model 15m14s · tools 0m09s · network 0m07s · engineer 12m08s · idle 0m00s · wall 27m38s · on linux-aarch64
