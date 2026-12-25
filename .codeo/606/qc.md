# Issue #606 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/606 |
| Branch | `docs/606-review-overhaul-codeo-1-man` |
| Updated | 2026-12-25 |

## Where this stands

Round 2 is stopped at step 2, before the build and the suites: an overlap with #607 needs an answer (Q1). Round 1's
findings F1-F9 are reported fixed in `8073bb8`; that is not graded yet.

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

## Notes

- Out of scope, to file later with `/codeo:issue` from a home checkout: `tests/script-progress.test.sh`
  `t_wiki_progress` fails wherever `GIT_CONFIG_GLOBAL` is set, as this dev container sets it
  (`.devcontainer/devcontainer.json:14`): git then ignores the test's `$HOME/.gitconfig` and its `insteadOf` rewrite.
- Out of scope, to file later: `codeo gate <Tab>` does not offer `run` or `config`.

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

## Log

- 2026-12-25 — round 1: back to /codeo:implement, 6 blocking findings · cost: codeo 1.9.0 · 13m · opus-5-6 590k in + 4.2M cached / 34k out · sonnet-5-6 250k in + 1.3M cached / 9k out · time: model 6m33s · tools 6m25s · network 0m31s · engineer 0m00s · idle 0m00s · wall 13m29s · on linux-aarch64
- 2026-12-25 — round 2 stopped at step 2: Q1 raised (overlap with #607) · cost: codeo 1.9.0 · 0m · opus-5-6 312k in + 682k cached / 3k out · time: model 0m22s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m30s · on linux-aarch64
