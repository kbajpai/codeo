# Issue #246 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/246 |
| Branch | `feat/246-move-ci-s-actions-checkout` |
| Updated | 2026-11-29 |

## Where this stands

Round 1. Exploration is done. `.github/workflows/ci.yml` pins `actions/checkout@v4` at lines 21 (`tests`) and 30 (`qc-verdict`, with `fetch-depth: 0`); there is no other `uses:` line in the repository and no test reads the workflow file. Upstream, the tags `v5`, `v6` and `v7` all declare `using: node24` in `action.yml` (read with `gh api` on 2026-11-29; `v7` is at `3d3c42e`, release v7.0.1). Q1 and Q2 were asked with the question tool and are answered. The draft plan is at `.codeo/246/plan-draft.md`, waiting for the engineer's approval; nothing is written under `docs/plans/` until then.

## Questions

### Q1 — Which `actions/checkout` release do both pins move to?

**Why it matters:** `v5`, `v6` and `v7` all run on Node 24, so each clears the annotation. `v5` changes only the runtime; `v6` moves the checkout token out of `.git/config` into a separate file; `v7` also refuses to check out a fork's pull request under `pull_request_target` and `workflow_run`. `ci.yml` uses neither trigger and runs no authenticated git after the checkout, so none of these changes what the two jobs do; the choice decides only how soon the next bump comes.
**Options:** v7 · v6 · v5.
**My recommendation:** v7, the latest major.

**Answer:**
v7. (Engineer, with the question tool, 2026-11-29: chose "v7 (Recommended)".)

### Q2 — How is the first acceptance criterion evidenced, given that CI runs only on a pull request?

**Why it matters:** "A CI run on a pull request shows no Node.js 20 deprecation annotation" can be observed only after `/codeo:close` opens the pull request: `ci.yml` runs on `pull_request` and on pushes to `main`, nothing else. Either the plan proves the pin statically (the pinned tag's `action.yml` says `using: node24`, the field the annotation is generated from) and names the command that reads the pull request run's annotations once it exists, or `ci.yml` also gains a `workflow_dispatch` trigger so the workflow can run on the branch first, which widens the issue beyond "bump only" and is still not a run on a pull request.
**Options:** static proof now, the run's annotations read at close · add `workflow_dispatch`.
**My recommendation:** static proof now, the run read at close.

**Answer:**
Static proof now, the run's annotations read at close. (Engineer, with the question tool, 2026-11-29: chose "Static now, run at close (Recommended)".)

## Notes

- Kept as today without a question: the pin stays a floating major tag (`@v7`, as `@v4` was). Pinning a commit SHA is a different policy and outside "bump only" (`issue.md` Q2).
- `/codeo:plan`'s `plan-shape`, `proof-of-done` and `wiki-rules` overlay points are not defined in this project (exit 3), so the generic shape and the default proof apply.

- 2026-11-29 — approved by the engineer; the plan is written to `docs/plans/2026-11-29-checkout-node24-246.md`, unstaged.

### Footprint

```
files:      .github/workflows/ci.yml, changelog.d/246.md, docs/plans/2026-11-29-checkout-node24-246.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Outcome

_Pending — written at the hand-off._

## Log
