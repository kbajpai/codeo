# Issue #368 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/368 |
| Branch | `feat/368-replace-mktemp-u-wiki-sh` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

The draft is written to `.codeo/368/plan-draft.md` (uncommitted, a working file) and waits for the engineer's approval, a change request or a rejection. No question is open. After approval: write `docs/plans/2026-12-12-private-index-portable-update-368.md`, commit the footprint, run `overlap.sh`, write the outcome.

## Questions

None. The issue leaves three choices to the plan, and each has one sensible answer that the draft states under Global Constraints for the engineer to accept or change at the approval gate: where the index directory's cleanup lives, how `codeo update` makes its path absolute once `readlink -f` is gone, and what `cpu_count` accepts.

## Notes

- 2026-12-12 — shape: an implementation plan under `docs/plans/`, no reference doc (three scoped edits, no standing decision). Overlays `plan-shape`, `proof-of-done` and `wiki-rules` are absent, so the generic shape and the default proof (suite `shell`, no filter: `bash tests/run.sh <pattern>`) apply.
- 2026-12-12 — prototype, in a scratch directory outside the repository: `clone_tree` with the index in a `mktemp -d` directory and an `EXIT` trap inside the command substitution left nothing behind on success, on a failing `add -A` (exit 1, `codeo: cannot stage the pages in the wiki clone`) and on `TERM` during `write-tree` (exit 143). `resolve_link` followed by `cd -P`/`pwd -P` printed the same path as `readlink -f` for a bare name, a relative link and a two-link relative chain.
- 2026-12-12 — found while reading: `readlink -f` also made the path absolute; `resolve_link` alone would give `self_dir=codeo` for `bash codeo update`. The plan covers it (Task 2, case 3).
- 2026-12-12 — in flight: #334, #355 and #365, all at `plan`. None of their footprint or changed files is in this plan's footprint, so no overlap question is raised. #365 (GNU-only `date`) is the separate issue #368 names as out of scope.
- 2026-12-12 — `engineering:system-design` and `engineering:architecture` are not installed; neither applies (no new component, no technology choice), and the one design choice is recorded as options under Global Constraints.
- 2026-12-12 — agy not asked for.

### Footprint

```
files:      scripts/wiki.sh, tests/wiki.test.sh, templates/containers/.devcontainer/codeo, .devcontainer/codeo, templates/containers.manifest, tests/codeo-command.test.sh, tests/run.sh, tests/run.test.sh, changelog.d/368.md, docs/plans/2026-12-12-private-index-portable-update-368.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-12 — draft written, waiting for approval: .codeo/368/plan-draft.md · cost: codeo 1.1.1 · 4m · fable-5-2 114k in + 1.5M cached / 25k out · time: model 4m00s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 4m14s · on linux-x86_64
