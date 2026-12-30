# Issue #706 — implement

| | |
|---|---|
| Issue | [#706](https://github.com/kbajpai/codeo/issues/706) — docs: correct the branch-ruleset and doctor descriptions that are out of date |
| Branch | `docs/706-docs-correct-branch-ruleset-doctor` |
| Updated | 2026-12-29 |

## Where this stands

All tasks in `docs/plans/706-ruleset-doctor-docs.md` completed and committed. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- `#701` (PR `#715`) already corrected `CONTRIBUTING.md`'s review requirement and admin `pull_request` bypass sentence; this change fixes the remaining inaccurate `ruleset-claims`-only sentence in that paragraph plus all four other items listed in `#706`.

## Outcome

- **What was built / documentation pages changed:**
  - `CONTRIBUTING.md`: replaced the outdated statement that `/codeo:doctor` reads rulesets only for `ruleset-claims` under `local` with all seven ruleset rows (`ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags`, `ruleset-claims`).
  - `docs/setting-up.md`: noted and linked the solo-repository `ruleset-review` exception under `local` at both places where `ruleset-review` failing is described.
  - `docs/skills.md`: added `ruleset-review` to the list of `/codeo:doctor` rows that can be ⚠️, and documented what happens to `/codeo:docs wiki` when a pushed docs branch is abandoned.
  - `docs/troubleshooting.md`: qualified `gate.requireApproval: false` under **ruleset-review.** to state it only clears the row when exactly one collaborator has push access.
  - `changelog.d/706.md`: added single-bullet changelog fragment.
- **Build result:** All configured suites' build commands (`true`) exit 0.
- **Deviations from plan:** None.

## Log

- 2026-12-29 — implemented all tasks from docs/plans/706-ruleset-doctor-docs.md · cost: unavailable · time: unavailable
