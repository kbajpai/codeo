# Issue #451 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/451 |
| Branch | `fix/451-fix-usage-sh-aborting-non` |
| Owner | kbajpai |
| Updated | 2026-12-17 |

## Where this stands

Branch `fix/451-fix-usage-sh-aborting-non` cut off `main` at `6d7dad7a456ec3264dcbac334114c1dcd267d034`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-17 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/451 — Fix usage.sh aborting on a non-ISO --since or an offset ts, and close the #359 fixture and doc leftovers |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/451-fix-usage-sh-aborting-non` off `main` at `6d7dad7` |
| Board | Ready → In progress |

**Problem.** `/codeo:qc` recorded non-blocking leftovers when #359 (PR #447) recorded agy tokens and duration. The one a user can hit (F1): `usage.sh`, and so `clock.sh snap`, aborts on a non-ISO `--since` or on a record line whose `ts` carries a `+HH:MM` offset. QC's reading, not yet reproduced, is that `usage.sh` keeps its own narrower `epoch` beside `lib/epoch.jq` and `codeo_agy_rows` is not guarded with `|| agy_rows='[]'` (`scripts/usage.sh:59`, `:64`); confirm it first. Four smaller gaps: F2 `tests/fixtures/agy/cached-sample.json` holds a `/home/dev/.gemini/...` path and a conversation id; F3 `docs/handoff.md` (~line 543, "tokens per model, subagents included") omits agy rows; F4 the `lib/agy-runs.sh` comment overstates what one `printf` guarantees for concurrent appends; plus Copilot's unresolved thread on `tests/fixtures/agy/cache.sh`, to read, judge and fix or answer in the fixture.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With a record file whose line has an offset `ts` such as `2026-12-15T10:00:00+01:00`, `usage.sh <step>` and `clock.sh snap` exit 0 and still print the non-agy usage.
- [ ] With a non-ISO `--since`, `usage.sh` fails with one `codeo:`-style message naming the bad value, or accepts it; it never aborts with a bare `jq` error. A test covers each case.
- [ ] `tests/fixtures/agy/cached-sample.json` contains no `/home/` path and no conversation id, and the tests that read it still pass.
- [ ] `docs/handoff.md` says agy rows are included in the cost line.
- [ ] The `lib/agy-runs.sh` comment no longer claims more than one `printf` guarantees.
- [ ] The Copilot thread on `tests/fixtures/agy/cache.sh` is answered in the change: fixed, or a line in the fixture says why it stands.

**Out of scope.** Changing what is recorded for agy runs or how `usage.sh` prices tokens; other agy work (#362 is its own spike).

**Open at intake.** F1's cause is QC's reading, not a reproduced root cause. The Copilot thread (https://github.com/kbajpai/codeo/pull/447#discussion_r4938144380) is to be read and judged at plan time. F2 keeps only `usage`, `duration_seconds` and `num_turns` in the fixture.

## Log

- 2026-12-17 — initialized: branch fix/451-fix-usage-sh-aborting-non off main at 6d7dad7a456ec3264dcbac334114c1dcd267d034 · cost: codeo 1.3.0 · 0m · sonnet-5-5 23k in + 300k cached / 3k out · time: model 0m18s · tools 0m00s · network 0m11s · engineer 0m00s · idle 0m00s · wall 0m29s · on linux-x86_64
