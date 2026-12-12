# Issue #368 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/368 |
| Branch | `feat/368-replace-mktemp-u-wiki-sh` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Plan approved by the engineer on 2026-12-12 and written to `docs/plans/2026-12-12-private-index-portable-update-368.md` (unstaged). Nothing is open; the next step is `/codeo:implement`.

## Questions

None. The issue leaves three choices to the plan, and each has one sensible answer that the draft states under Global Constraints for the engineer to accept or change at the approval gate: where the index directory's cleanup lives, how `codeo update` makes its path absolute once `readlink -f` is gone, and what `cpu_count` accepts.

## Notes

- 2026-12-12 — shape: an implementation plan under `docs/plans/`, no reference doc (three scoped edits, no standing decision). Overlays `plan-shape`, `proof-of-done` and `wiki-rules` are absent, so the generic shape and the default proof (suite `shell`, no filter: `bash tests/run.sh <pattern>`) apply.
- 2026-12-12 — prototype, in a scratch directory outside the repository: `clone_tree` with the index in a `mktemp -d` directory and an `EXIT` trap inside the command substitution left nothing behind on success, on a failing `add -A` (exit 1, `codeo: cannot stage the pages in the wiki clone`) and on `TERM` during `write-tree` (exit 143). `resolve_link` followed by `cd -P`/`pwd -P` printed the same path as `readlink -f` for a bare name, a relative link and a two-link relative chain.
- 2026-12-12 — found while reading: `readlink -f` also made the path absolute; `resolve_link` alone would give `self_dir=codeo` for `bash codeo update`. The plan covers it (Task 2, case 3).
- 2026-12-12 — in flight: #334, #355 and #365, all at `plan`. None of their footprint or changed files is in this plan's footprint, so no overlap question is raised. #365 (GNU-only `date`) is the separate issue #368 names as out of scope.
- 2026-12-12 — `engineering:system-design` and `engineering:architecture` are not installed; neither applies (no new component, no technology choice), and the one design choice is recorded as options under Global Constraints.
- 2026-12-12 — agy not asked for.


## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-12-private-index-portable-update-368.md` (unstaged, approved by the engineer 2026-12-12) |
| Shape | implementation plan under `docs/plans/`; no reference doc (three scoped edits, no standing decision) |

**Decisions.** (1) `clone_tree` keeps its index in a `mktemp -d` directory removed by an `EXIT` trap inside the command substitution that captures the tree id (also `INT` 130, `TERM` 143); rejected: explicit `rm -rf` on both paths (leaks on interrupt) and a trap in wiki.sh's main shell (collides with `stage`'s). (2) `codeo update` uses `resolve_link` (copied from `codeo-serve.sh`) plus `upd_self` (`cd -P`/`pwd -P`) so the path stays absolute; rejected: `realpath`, python/perl. Template revision 88 → 89. (3) `tests/run.sh` `cpu_count`: `nproc`, then `sysctl -n hw.ncpu`, then `2`, positive integers only.

**Documentation.** No page under `docs/`, README or man page moves; only `changelog.d/368.md`. No wiki module.

**Open at the hand-off.** Nothing. No overlap with #334, #355 or #365 (`overlap.sh 368` printed nothing); no exclusive resource, no lease. agy not asked for; no `/codeo:issue` filed; `engineering:*` skills unavailable and not needed.

### Footprint


```
files:      scripts/wiki.sh, tests/wiki.test.sh, templates/containers/.devcontainer/codeo, .devcontainer/codeo, templates/containers.manifest, tests/codeo-command.test.sh, tests/run.sh, tests/run.test.sh, changelog.d/368.md, docs/plans/2026-12-12-private-index-portable-update-368.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-12 — draft written, waiting for approval: .codeo/368/plan-draft.md · cost: codeo 1.1.1 · 4m · fable-5-2 114k in + 1.5M cached / 25k out · time: model 4m00s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 4m14s · on linux-x86_64
- 2026-12-12 — planned: docs/plans/2026-12-12-private-index-portable-update-368.md · cost: codeo 1.1.1 · 7m · fable-5-2 125k in + 1.8M cached / 29k out · sonnet-5-5 118k in + 20k cached / 564 out · time: model 4m30s · tools 0m25s · network 0m00s · engineer 2m17s · idle 0m00s · wall 7m12s · on linux-x86_64
