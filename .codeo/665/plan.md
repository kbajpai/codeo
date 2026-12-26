# Issue #665 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/665 |
| Branch | `fix/665-close-codeo-docs-docs-branch` |
| Updated | 2026-12-26 |

## Where this stands

Q1 is answered and the draft plan is written. It waits at the review gate for the engineer's
approve, change or reject: `.codeo/665/plan-draft.md` (uncommitted, a working file). On approval it
becomes `docs/plans/2026-12-26-close-docs-leftovers-665.md`.

## Questions

### Q1 — What happens to a `docs/refresh-*` branch left on origin after exit 22 and a revert (F14)?

**Why it matters:** decides whether `scripts/docs-branch.sh` gains a write to origin (a branch
delete), with its header, tests and the skill's wording, or only prints one more line.
**Options:**
- (recommended) Report it: `diff` and `publish` print one `docs:` line on the no-change exit when
  origin has the branch, naming it and the delete command. Nothing on origin is deleted by codeo.
- Ask, then delete: the skill asks, and on a yes a new `remove <wt> --origin` deletes it on origin.
- Delete automatically on the no-change exit.

**Answer:**
(chosen at the question prompt, 2026-12-26) Report it (Recommended).

## Notes

- No other workflow is in flight (`inflight.sh --except 665`, 2026-12-26), so no overlap question.
- Decided without a question, each with one sensible reading of the issue:
  - F12: wiki step 0 runs first even after a docs branch was pushed; the `wiki not published` line
    and `/codeo:docs wiki` in the closing block appear only when the wiki was in scope with
    publishing on. Rule docs-07's text does not change.
  - F13: `open` refuses when the stamped branch already exists, so the branch it deletes after a
    failed `git worktree add` is always its own.
  - F15: a test pins that a refusing `pre-commit` hook is exit 1.
- `engineering:system-design` and `engineering:architecture` were not needed: no new component and
  no technology choice.

### Footprint

```
files:      scripts/docs-branch.sh, tests/docs-branch.test.sh, skills/docs/SKILL.md, tests/docs-skill.test.sh, tests/clock-skills.test.sh, docs/wiki.md, docs/skills.md, docs/handoff.md, docs/home-checkout.md, docs/clock.md, docs/plans/2026-12-26-close-docs-leftovers-665.md, changelog.d/**
wiki:       none
exclusive:  skill:docs
sequenced:  none
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-26 — Q1 raised and answered at the question prompt; draft at the review gate · cost: codeo 1.12.0 · 6m · fable-5-2 133k in + 1.4M cached / 25k out · time: model 4m15s · tools 0m06s · network 0m00s · engineer 1m35s · idle 0m00s · wall 5m56s · on linux-x86_64
