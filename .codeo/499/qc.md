# Issue #499 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/499 |
| Branch | `feat/499-enhance-codeo-list-codeo-ls` |
| Owner | kbajpai |
| Updated | 2026-12-20 |

## Where this stands

Round 2, finished: the pass ran on the merged tree (`2e9c24a`), agy reviewed the diff, no finding is blocking, and the verdict is clear. Round 1 (a merge conflict with `main`) is recapped under F1 in round 2.

## Questions

None.

## Notes

- The conflict is the overlap `plan.md` Q7/Q8 named (#500, *proceed and coordinate*): #500 merged to `main` first, as `aef151a fix: codeo go starts the container when init recovers from a permission denial (#500) (#503)`.
- QC fixes nothing (qc-01). What is below is a description of the conflict, not a resolution.

## Outcome

### Round 1 — 2026-12-20

#### Commands run

```
$ bash .devcontainer/scripts/role.sh --check qc          → exit 0
$ bash <plugin>/scripts/lock.sh verify              → lock: verified #499 as kbajpai (exit 0)
$ bash <plugin>/scripts/sync-main.sh --abort-on-conflict
sync-main: conflict: .devcontainer/codeo
sync-main: conflict: templates/containers.manifest
sync-main: conflict: templates/containers/.devcontainer/codeo
exit 2   (the merge was aborted; `git status --short` is empty and HEAD is 7352676, as before)
```

`implement.md`'s outcome (Round 1, 2026-12-20, commit 7352676) was read first: it is written and nothing in it is pending.

The rest of step 2 and steps 3-11 did not run: `overlap.sh`, `scope.sh`, the diff, the build, the suites, the independent review and the documentation check all judge a tree that a merge from `main` would replace.

Files `main` changed since this branch's merge base (`6a97f68`), from `git diff HEAD...origin/main --stat`:

```
 .devcontainer/README.md
 .devcontainer/codeo                                 | 12 +-
 changelog.d/500.md
 docs/troubleshooting.md
 templates/containers.manifest                       |  2 +-
 templates/containers/.devcontainer/codeo            | 12 +-
 tests/codeo-command-go-done-serve.test.sh           | 64 ++++++-
 .codeo/done/500/…, docs/plans/2026-12-19-codeo-go-recovered-denial-500*.md
 14 files changed, 768 insertions(+), 15 deletions(-)
```

Of these, this branch also changed `.devcontainer/README.md` (it is not in the conflict list: git merged it) and the three conflicting files. `docs/troubleshooting.md`, `changelog.d/500.md` and `tests/codeo-command-go-done-serve.test.sh` are not changed by this branch.

#### Acceptance criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | `codeo ls` and `codeo list` work identically, including `--help`, `codeo help ls`, bash/zsh completions and the man page | not yet checkable — pass stopped at step 2 | — |
| 2 | Default output renders aligned columns (container/sandbox name, workspace volume or sandbox path, state/uptime, branch/working-tree state, home container), preserving ownership filtering, legacy `unowned` handling and exit status `1` on partial failure | not yet checkable — pass stopped at step 2 | — |
| 3 | `codeo ls --verbose` / `--full` prints the extended details without mutating or starting stopped environments | not yet checkable — pass stopped at step 2 | — |
| 4 | `-h`/`--help`, `man-embed.sh --check`, `containers.sh --check`, `tools/shellcheck.sh`, `tests/mac-check.sh` and `bash tests/run.sh` (`codeo-command`, `script-help`) pass | not yet checkable — pass stopped at step 2 | — |

#### Documentation check

Not run (pass stopped at step 2).

#### Findings

- **F1 — blocking — `/codeo:implement`'s.** The branch does not merge with `origin/main`: `git merge` of `origin/main` (`aef151a`, #500) conflicts in `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo` and `templates/containers.manifest`. The code does what the plan says, and the plan already named this overlap (Q7/Q8) and what to do when the second branch merges: resolve each file against both changes' intent, and re-run `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force` so the rendered copies and the manifest stamp are regenerated, not hand-merged. Root cause is read from the diffs of the two sides, not debugged: #500 changed `templates/containers/.devcontainer/codeo` by 12 lines (the `cmd_go` recovery path) and the manifest by one line (the stamp and hash), while this branch changed `cmd_list`, `short_usage`, `help_text` and the dispatch in the same file and moved the same stamp. The manifest line is a stamp/hash both sides moved, so it is regenerated, never merged by hand.

#### Review

Not run: step 7 judges the diff of a tree that the merge replaces.

#### Routing

Back to `/codeo:implement`: run `bash scripts/sync-main.sh` (step 2a), resolve the three files named above, re-render, and re-run the gates on the merged tree (`tests/codeo-command-go-done-serve.test.sh` is #500's and now runs against this branch's `codeo`, so it joins the covering suites). Record the files and how each was resolved in a new `### Round 2` of `implement.md`.

`bash tests/run.sh` on this tree has one failure that is not this branch's: `review.test.sh › run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (`exit: want [15] got [127]`), which `implement.md` shows fails identically on a clean `origin/main` in this container because `rm` resolves to the container's rm-guard wrapper. It is noted here so the next round is not surprised by it; it is not a finding against this change.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-20

Reviewer asked for: `agy` alone, so no Claude reviewer was dispatched.

Graded base: aef151a811c35b7d830273675a2e4663e7637a3c

(`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`, exit 0, so there is no `Behind:` line and no `also changed on main:` list: round 1's conflict was resolved by `b033d1a`, which `/codeo:implement` round 2 made.)

#### Commands run

```
$ bash .devcontainer/scripts/role.sh --check qc          → exit 0
$ bash <plugin>/scripts/lock.sh verify                   → lock: verified #499 as kbajpai
$ bash <plugin>/scripts/sync-main.sh --abort-on-conflict → sync-main: the branch already contains origin/main (exit 0)
$ bash <plugin>/scripts/overlap.sh 499                   → nothing printed, exit 0
$ bash <plugin>/scripts/overlap.sh --outside 499         → nothing printed, exit 0
$ git diff origin/main...HEAD --stat                     → 19 files changed, 2041 insertions(+), 168 deletions(-)
$ bash <plugin>/scripts/scope.sh origin/main HEAD
scope: suite shell needed for unclassified paths:
  .codeo/499/implement.md  .codeo/499/init.md  .codeo/499/plan.md  .codeo/499/qc.md
  changelog.d/499.md  templates/containers.manifest
  templates/containers/.devcontainer/codeo  templates/containers/.devcontainer/codeo.1
suite.shell=true   (exit 0; no `deploy=` line: no environment is configured)
```

The only suite is `shell`: build `true`, test `bash tests/run.sh`, not parallel. No invariants file, no shared environment and no `wiki` module are configured, and the overlay prints no further rules (`overlay.sh qc invariants-extra` and `wiki-rules` exit 3): the criteria, the diff and `docs/` are the whole standard. `overlap.sh` found no overlap with another workflow, and nothing is outside the plan's footprint.

#### Build

```
$ true    (suite shell's build)   → exit 0
```

#### Suites

```
$ bash tests/run.sh
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
failed: review.test.sh
full-exit=1
$ bash tests/mac-check.sh        → all cases passed; mac-check: suites ok (334s); exit 0
$ bash tools/man-embed.sh --check      → exit 0
$ bash scripts/containers.sh --check   → every file "ok", exit 0
$ bash tools/shellcheck.sh             → exit 0
```

Every suite of `tests/run.sh` passed except the one `review.test.sh` case above, so the `codeo-command`, `script-help`, `codeo-help`, `manpage`, `completion`, `template-manifest` and `containers` suites passed, and so did #500's `codeo-command-go-done-serve` test, now running against this branch's `codeo`. No narrow run replaced a full one.

**Root cause of the failing case (Phase 1 only).** The case puts a one-line `rm` shim first on `PATH` that does `exec "$real_rm" "$@"`, where `real_rm=$(command -v rm)`. In this container `command -v rm` is `/workspaces/.claude/rm-guard/<id>/rm`, a stand-in that Claude Code puts first on `PATH` for its own shell commands (its header says it runs "the next rm on PATH"). With the shim in front of it, that lookup does not find `/usr/bin/rm` and the guard exits 127. The case passes where `rm` is the plain `/usr/bin/rm`. It fails identically on a clean checkout of `origin/main` here (`bash tests/run.sh '^review.test'` on a worktree of `origin/main`: the same line, exit 1), and this branch changes neither `tests/review.test.sh` nor `scripts/review.sh` (`git diff origin/main...HEAD --stat` lists neither).

#### Acceptance criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | `codeo ls` and `codeo list` work identically, including `--help`, `codeo help ls`, bash/zsh completions and the man page | met | Dispatch `list \| ls) cmd_list` (`.devcontainer/codeo:4354`); `codeo ls --nope` and `codeo list --nope` both print their own usage and exit 2; `codeo help list` and `codeo help ls` differ only in the command name and one line saying `ls` is the same command; the overview row `ls          alias of list`; `codeo completion bash` offers `ls` and `--verbose --full -h --help`, `codeo completion zsh` has `'ls:alias of list'` and both flags; `codeo.1` lines 71-72 give `codeo list …, codeo ls` and the alias sentence. Tests: `t_ls_help_forms`, `t_ls_is_list`, `t_ls_usage_survives_a_early_reader`, the `codeo-help`, `manpage` and `completion` suites (all passed). |
| 2 | Default output renders aligned columns (name, workspace volume or sandbox path, state/uptime, branch/working-tree state, home container), keeping ownership filtering, legacy `unowned` handling and exit status `1` on partial failure | met, for the container rows; a sandbox's working-tree state is `-` by decision (see F5) | `list_table` (aligned columns), `list_row`/`list_probe` (TREE, BRANCH, state, uptime) and the home row; tests `t_list_header_and_alignment`, `t_list_rows`, `t_list_kind_column`, `t_list_workspace_column`, `t_list_up_age`, `t_list_tree_state`, `t_list_shows_own_home_first`, `t_list_never_shows_another_owners_home`, `t_list_shows_only_own_and_legacy`, `t_list_shows_an_unlabelled_container_as_unowned`, `t_list_skips_another_owners_legacy_named_container_without_exec`, `t_list_one_down_nothing_shown`, `t_list_docker_down`, `t_list_sbx_down`, `t_list_inspect_failure_keeps_rows` (exit 1 kept), `t_list_empty`, all in `tests/codeo-command.test.sh` and passing. |
| 3 | `codeo ls --verbose` / `--full` prints image, freshness, labels and mounts, resources and lock summary without mutating or starting stopped environments | met | `list_row` runs, in a running container only, `docker exec … image-check.sh` (read-only, prints one line and "exits 0 whatever the state", no writes or network) and `docker exec … cat .codeo/active`; the host side adds `docker inspect`, one `docker stats --no-stream`, `docker volume inspect`/`ls`. Tests: `t_list_verbose_columns`, `t_list_verbose_details`, `t_list_verbose_freshness_and_lock`, `t_list_verbose_resources`, `t_list_verbose_stopped_branch_from_volume_label`, `t_list_verbose_orphan_volumes`, `t_list_verbose_orphan_volumes_only`, `t_list_volume_listing_failure`, and `t_list_verbose_changes_nothing` (no `docker start\|run\|stop\|rm\|pull\|build\|volume rm\|create`, no `sbx run\|rm\|stop\|exec`, no download), all passing. |
| 4 | `-h`/`--help`, `man-embed.sh --check`, `containers.sh --check`, `tools/shellcheck.sh`, `tests/mac-check.sh` and `bash tests/run.sh` (including `codeo-command` and `script-help`) pass | met, with one failing case that is not this change's (F4) | The four named gates and `mac-check` exit 0 (above); `bash tests/run.sh` has the one `review.test.sh` failure that is identical on `origin/main` in this container and caused by the container's `rm` wrapper; the `codeo-command` and `script-help` suites passed. |

#### Documentation check

The plan named `.devcontainer/README.md` (command table row and the `list` paragraph), `docs/quickstart.md`, `.sbx/README.md` and the changelog fragment; the diff changes all four, plus `codeo.1` and the help text. The `list` paragraph, its two samples (default and `--verbose`, including the `volume` row with NAME `-`), the TREE and BRANCH wording (a sandbox's TREE is always `-` and its branch is read from the clone), the exit-status row, `docs/quickstart.md`'s sample and `.sbx/README.md:45` match what the code does. No page speaks of the issue: the `#<N>` strings are sample rows and `changelog.d/499.md` is the one file where an issue number belongs. One sentence is wrong: `.sbx/README.md:78` (F2).

#### Review — agy

Run through `review.sh` (`manifest qc`, then `run qc`; `repoContext` false): `criteria.md` 889 bytes (from the issue body), `diff.patch` 171999 bytes (`git diff <merge-base> HEAD`, `.codeo` excluded), `description.txt` 72 bytes. Exit 0. agy's summary: the change meets all four criteria, no blocking findings, three non-blocking items. Each was checked against the code before it was classified.

- **A1** (`source: agy`) — contradictory sandbox TREE sentence at `.sbx/README.md:78`. **Confirmed**, see F2.
- **A2** (`source: agy`) — `image-check.sh` exiting non-zero would discard FRESH (`|| out=""` at `.devcontainer/codeo:2256`). **Not a defect:** the script's own header says it "Prints one line … and exits 0 whatever the state", so the fallback only fires when the `docker exec` itself fails, where `-` is the right cell. Recorded, no action.
- **A3** (`source: agy`) — `list_lock_text` drops a final line with no trailing newline when a sandbox's `.codeo/active` is read by redirection (`.devcontainer/codeo:2215`). **Confirmed** with the loop run on `printf 'issue: 5\nuser: a\nhost: b\nstarted: 2026'` (`st=[]`), see F3.

#### Findings

- **F1 (blocking in round 1) — fixed by `b033d1a`.** The branch conflicted with `origin/main` (#500) in the launcher template, its render and the manifest; round 2 of `implement.md` resolved the stamp conflict and regenerated the render. This round merged cleanly with nothing to sync.
- **F2 — non-blocking — `/codeo:implement`'s** (`source: agy`, verified). `.sbx/README.md:78` says that for a sandbox row "TREE and BRANCH are read from that clone (`-` with no clone)". A sandbox's TREE is always `-` (`list_probe`, `.devcontainer/codeo:2173-2180`), and the same file's line 45, `.devcontainer/README.md`, the help text and `codeo.1` all say so. The sentence went stale when `08cc0bd` stopped reading a sandbox clone's tree. It misstates behaviour in one place and is right in four, so it does not stop the merge.
- **F3 — non-blocking — `/codeo:implement`'s** (`source: agy`, verified). `list_lock_text` skips a last line that has no newline when it reads a sandbox's `.codeo/active` by redirection, so LOCK shows `-` for that sandbox. `lock.sh` always writes the file with a trailing newline (`printf '%s\n'` and a here-document), so only a hand-edited file reaches it; the fix is `while IFS= read -r line || [[ -n "$line" ]]`.
- **F4 — non-blocking — owned by neither skill.** `review.test.sh › run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails here (`exit: want [15] got [127]`) because of the container's rm-guard wrapper, identically on `origin/main`. Not a finding against this change (qc-02); a CI run outside this container should show it passing. It is recorded because the criterion names `bash tests/run.sh`.
- **F5 — non-blocking — `/codeo:plan`'s, recorded for the engineer, not a defect.** A sandbox's working-tree state (TREE) is `-`, while criterion 2 reads "branch/working-tree state". The plan asked for a host read of the clone; `implement` round 1 removed it (`08cc0bd`) because `git status` on a sandbox-writable clone can run its configured filters on the host. The code does what the engineer's Q5 answer said (`git status` inside the container's `docker exec`); the plan's extra host read was what changed. A sandbox's tree state needs a read made inside the sandbox, which is a new piece of work, not this change's.
- Deferred minors from `implement.md` round 1 (the C1 code point under `LC_ALL=C`, an inspect label with a TAB, test gaps) are recorded there and are not raised again.

No issue was filed by this pass.

#### Routing

Clear: no blocking finding. F2 and F3 are small `/codeo:implement` fixes that may ride with the pull request or follow it; F4 and F5 need nothing from this change.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-20 — round 1: stopped at the sync, conflict with #500 in 3 files, back to implement · cost: codeo 1.4.0 · 69m · opus-5-5 308k in + 347k cached / 1k out · sonnet-5-5 435k in + 15.5M cached / 63k out · time: model 25m44s · tools 6m00s · network 0m04s · engineer 36m48s · idle 0m00s · wall 68m36s · on linux-x86_64
- 2026-12-20 — round 2: clear, agy reviewed, 0 blocking · cost: codeo 1.4.0 · 26m · opus-5-5 235k in + 3.2M cached / 8k out · sonnet-5-5 239k in + 2.3M cached / 10k out · agy 71k in + 106k cached / 42k out (40k thinking, 4m27s, 1 run) · time: model 7m22s · tools 1m39s · network 0m02s · engineer 16m14s · idle 0m00s · wall 25m17s · on linux-x86_64
