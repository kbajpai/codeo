# Issue #499 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/499 |
| Branch | `feat/499-enhance-codeo-list-codeo-ls` |
| Owner | kbajpai |
| Updated | 2026-12-20 |

## Where this stands

Round 1 stopped at step 2: merging `origin/main` into this branch conflicts in three files, so nothing was built, run or graded. The merge was aborted and the tree is as it was. The change goes back to `/codeo:implement` to resolve the conflict; `/codeo:qc` then re-runs from step 0.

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

## Log

- 2026-12-20 — round 1: stopped at the sync, conflict with #500 in 3 files, back to implement · cost: codeo 1.4.0 · 69m · opus-5-5 308k in + 347k cached / 1k out · sonnet-5-5 435k in + 15.5M cached / 63k out · time: model 25m44s · tools 6m00s · network 0m04s · engineer 36m48s · idle 0m00s · wall 68m36s · on linux-x86_64
