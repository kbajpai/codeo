# Issue #451 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/451 |
| Branch | `fix/451-fix-usage-sh-aborting-non` |
| Updated | 2026-12-17 |

## Where this stands

Done. Tasks 1-5 of `docs/plans/2026-12-17-usage-since-offset-ts-451/` are committed on the branch; each passed its own spec and quality review. The build (`true`) passes. Next: `/codeo:qc`.

## Questions

None.

## Notes

- Task 6 of the plan (the whole suite and `tools/shellcheck.sh`) was not run here: this step builds only and never grades its own work, so the full suite, the acceptance criteria and the code review are left to `/codeo:qc`. Each implementer ran its own focused tests and `tools/shellcheck.sh` before committing (all green); the end-to-end reproduction was re-run by hand and gave the expected results.
- The whole-branch review the sub-skill ends with was left to `/codeo:qc`'s independent review, for the same reason.
- Minor review notes, none actioned: `usage.sh` hides the cause of an unreadable agy record behind one warning; the stub `agy` in `tests/agy-cache-verdict.test.sh` also counts `--version`; `docs/handoff.md` and `docs/clock.md` new sentences could be reflowed or reordered.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-17-usage-since-offset-ts-451.md` (committed `2e496c4`) |
| Commits | `01eb47b` usage.sh · `bd0becb` clock.sh · `6251989` cache.sh verdict · `bb8127f` fixture · `a843101` comment, docs, changelog |
| Build | shell suite `build`: `true`, exit 0 |
| Base | `origin/main` already contained; `overlap.sh 451` printed nothing |

**Built.** `scripts/usage.sh` includes `lib/epoch.jq` (its own narrow `epoch` is gone), checks a given `--since` up front (`usage.sh: --since is not an ISO-8601 time: <value>`, exit 1), compares transcript timestamps as epoch seconds, and leaves the agy rows out with one warning when the record cannot be read. `scripts/clock.sh snap` has the same check (`clock.sh:` prefix). `tests/fixtures/agy/cache.sh` never writes `yes`; `no` only when the second run has cached tokens and cached exceeds input or the total sums them; `tests/agy-cache-verdict.test.sh` (new) covers Copilot's numbers and four more cases. `cached-sample.json` keeps `usage`, `duration_seconds`, `num_turns` and `cache.sh` writes it so. The `lib/agy-runs.sh` comment claims best effort only.

**Documentation changed.** `docs/handoff.md` (agy rows in the cost line, the `--since` rule), `docs/clock.md` (the `--since` rule), `tests/fixtures/agy/README.md`, and the new `changelog.d/451.md`.

**Deviations from the plan.** Task 6 not run here (see Notes). `2>/dev/null` on `codeo_agy_rows` in `usage.sh` (an implementer's addition) keeps the warning the only stderr line; accepted at review. `changelog.d/` did not exist and was created with the fragment.

## Log

- 2026-12-17 — implemented: tasks 1-5, build passes · cost: codeo 1.3.0 · 25m · sonnet-5-5 454k in + 8.4M cached / 47k out · time: model 24m15s · tools 0m14s · network 0m03s · engineer 0m00s · idle 0m00s · wall 24m32s · on linux-x86_64
