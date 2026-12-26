# Issue #665 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/665 |
| Branch | `fix/665-close-codeo-docs-docs-branch` |
| Updated | 2026-12-26 |

## Where this stands

Round 2, after a send-back from `/codeo:qc` (qc.md round 1: F1, F2, F4 blocking, and F3). The round 2
draft waits at the review gate: `.codeo/665/plan-draft.md` (uncommitted, a working file). On
approval it becomes `docs/plans/2026-12-26-close-docs-leftovers-665-round-2.md`. No new question.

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

### Q2 — How does #665 go on beside #677 on `changelog.d/677.md`?

**Why it matters:** decides whether round 2 is implemented now, waits for #677, or drops its
changelog change. #677 (`fix/677-gate-cannot-merge-solo-repository`, kbajpai, step qc) overlaps:
`changelog.d/677.md`, inside the footprint's `changelog.d/**`.
**Options:** proceed and coordinate · sequence after #677 · re-scope.

**Answer:**
(chosen at the question prompt, 2026-12-26) Proceed and coordinate.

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

- Round 2, decided without a question: F2 is reported by `remove` from a marker `publish` writes
  at exit 22 (not by a skill-only rule, which would miss a `remove` run by hand); F3 keeps rule
  docs-07 and prints a different line that names `/codeo:docs wiki`; F1 drops the prune. F5, F6 and
  F7 ride along.
- #676 and #677 overlap only as already answered in `qc.md` Q1 and Q2 (proceed and coordinate).

### Footprint

```
files:      scripts/docs-branch.sh, tests/docs-branch.test.sh, skills/docs/SKILL.md, tests/docs-skill.test.sh, tests/clock-skills.test.sh, docs/wiki.md, docs/skills.md, docs/handoff.md, docs/home-checkout.md, docs/clock.md, docs/plans/2026-12-26-close-docs-leftovers-665.md, docs/plans/2026-12-26-close-docs-leftovers-665-round-2.md, changelog.d/**
wiki:       none
exclusive:  skill:docs
sequenced:  beside #676 — docs/skills.md and glob:changelog.d/** (qc Q1); beside #677 — glob:changelog.d/** (qc Q2); beside #677 — changelog.d/677.md (Q2)
```

## Outcome

Plan: `docs/plans/2026-12-26-close-docs-leftovers-665.md`, approved 2026-12-26. Shape: an
implementation plan under `docs/plans`, with no separate reference doc, since no architectural
choice is made.

**Decisions.**
- F14: the pushed branch is reported with its delete command and never deleted (Q1). Rejected:
  ask then delete; delete automatically.
- F12: wiki step 0 runs first after a docs branch push; the wiki is advised only when in scope with
  publishing on. Rule docs-07's text is unchanged.
- F13: `open` refuses an existing stamped branch, and cleans up after a failed `git worktree add`.
- F15: the skill states exit 1 for a refusing commit hook, pinned by a test.

**Documentation pages the plan changes:** `docs/wiki.md`, `docs/skills.md`, `docs/handoff.md`,
`docs/home-checkout.md`, `docs/clock.md`, and `changelog.d/665.md`.

## Log

- 2026-12-26 — Q1 raised and answered at the question prompt; draft at the review gate · cost: codeo 1.12.0 · 6m · fable-5-2 133k in + 1.4M cached / 25k out · time: model 4m15s · tools 0m06s · network 0m00s · engineer 1m35s · idle 0m00s · wall 5m56s · on linux-x86_64
- 2026-12-26 — planned: docs/plans/2026-12-26-close-docs-leftovers-665.md · cost: codeo 1.12.0 · 11m · fable-5-2 147k in + 1.7M cached / 27k out · sonnet-5-6 139k in + 333k cached / 3k out · time: model 4m39s · tools 0m08s · network 0m11s · engineer 6m21s · idle 0m00s · wall 11m19s · on linux-x86_64
- 2026-12-26 — round 2 draft at the review gate, no question raised · cost: codeo 1.12.0 · 1m · fable-5-2 324k in + 688k cached / 11k out · time: model 1m52s · tools 0m00s · network 0m06s · engineer 0m00s · idle 0m00s · wall 1m58s · on linux-x86_64
