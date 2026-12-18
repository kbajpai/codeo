# Issue #451 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/451 |
| Branch | `fix/451-fix-usage-sh-aborting-non` |
| Updated | 2026-12-17 |

## Where this stands

Round 1 done: clear. No blocking finding. Four non-blocking findings are recorded below; none sends the change back.

## Questions

None.

## Notes

- Promised later work, no issue yet (for `/codeo:triage`): `tests/review.test.sh` case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails with exit 127 (want 15) on this container, on the base commit `6d7dad7` as well as on this branch, so it predates the change; its `rm` shim looks like the cause and needs its own look.

## Outcome

### Round 1 — 2026-12-17

Graded base: 6d7dad7a456ec3264dcbac334114c1dcd267d034

**Sync and scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 451`: nothing printed, exit 0. `overlap.sh --outside 451`: nothing printed, exit 0 (the branch changes nothing outside its footprint). `scope.sh origin/main HEAD`: `suite.shell=true` (it lists `.codeo/451/*` and `changelog.d/451.md` as unclassified paths, which fall to the one suite). No environment is configured, so there is no `deploy=` line and no environment block.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suites.** `bash tests/run.sh` (whole `shell` suite, run once here): 28m52s; one file failed, `review.test.sh`, with one case: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, then `1 case(s) failed`. Every other file passed. That same file run alone on a detached worktree of the base commit `6d7dad7` fails with the identical line, so the failure predates this change (finding F4). `bash tools/shellcheck.sh`: exit 0. The reviewer also ran the four files this change touches (`agy-cache-verdict`, `agy-usage`, `clock`, `agy-fixtures`), each `all cases passed`, and ran the new tests against the old `usage.sh` and `clock.sh`, where they fail as they should (exit 5 and a bare `jq` error; a wrong line or exit 0 for a non-ISO `--since`).

**Reproduction by hand** (scratch repository, one transcript, one record line `ts` `2026-01-01T03:30:00+01:00`): `usage.sh qc` and `usage.sh qc --agy-only` exit 0 and print the Claude group and the agy group; `clock.sh snap qc` exits 0; `usage.sh qc --since yesterday`, with and without a record, prints `usage.sh: --since is not an ISO-8601 time: yesterday`, exit 1; `--since 2026-01-01` likewise; `clock.sh snap qc --since yesterday` prints `clock.sh: --since is not an ISO-8601 time: yesterday`, exit 1; `usage.sh qc --since 2026-01-01T02:00:00+01:00` exits 0 with the same line as the `Z` form.

#### Acceptance criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | An offset `ts` record: `usage.sh <step>` and `clock.sh snap` exit 0 and still print the non-agy usage | met | `tests/agy-usage.test.sh` `usage_offset_ts_reads_like_z` (usage.sh, and `--agy-only`); `clock.sh snap` by the hand reproduction above, exit 0, and by the reviewer's reading that `lib/clock.jq` never parses an agy row's `first` (no test of its own: F3) |
| 2 | A non-ISO `--since` fails with one clear message naming the value, or is accepted; never a bare `jq` error; a test covers each case | met | `usage_since_not_iso_is_refused` (three values, with and without a record: exit 1, empty stdout, exact stderr) and `usage_since_offset_means_the_instant`; `clock_snap_since_that_is_not_a_time_names_it` for `clock.sh snap`. The message prefix is `usage.sh:`, not `codeo:`, as the engineer chose at plan Q1 |
| 3 | `cached-sample.json` has no `/home/` path and no conversation id, and the tests that read it still pass | met | `tests/agy-fixtures.test.sh` checks (no `/home/`, no `conversation_id`, keys exactly `duration_seconds num_turns usage`); the file holds one line with those three keys; `agy-fixtures` and `agy-usage` pass |
| 4 | `docs/handoff.md` says agy rows are included in the cost line | met | `docs/handoff.md:543`: "One `agy <model>` group per agy model that ran in the invocation follows the Claude groups" |
| 5 | The `lib/agy-runs.sh` comment claims no more than one `printf` guarantees | met | `lib/agy-runs.sh:37`: "best effort for a short line, not a strict POSIX or NFS atomicity guarantee"; no `do not interleave` and no pipe-buffer claim |
| 6 | The Copilot thread on `cache.sh` is answered in the change | met | `cache.sh` no longer writes `yes`; `tests/agy-cache-verdict.test.sh` `copilot` (1000/400/50/1050) gives `unverified`, and `cached_first_zero_second` stays `unverified`; the committed `cache-result.txt` (`no`, 18253 cached above 14842 input) agrees with the new rule |

#### Documentation

`docs/handoff.md`, `docs/clock.md` and `tests/fixtures/agy/README.md` describe what the scripts do after the change, in the present tense, with no issue number and no "now" or "no longer" (checked by grep over the added lines); `changelog.d/451.md` is the only file with issue numbers, as the contributing rules ask. No diagram changed and no page needs a render. The plan's documentation tasks (Task 4's README, Task 5's two pages and fragment) are all in the diff, and no changed behaviour is left without a page.

#### Review

An independent review on `opus` (no engine cue was given, so it is Claude's alone and unlabelled): no Critical or Important finding, three Minor (F1-F3 below). It judged all six criteria met. It declined to judge, with reasons: the same-second `--since` compare, which now counts a fractional entry in the second of `since` as `clock.sh` already does (named in the plan's Global Constraints); the single warning that hides why an agy record could not be read; the unvalidated `since` taken from the transcript; and the stub `agy` in `agy-cache-verdict.test.sh` also counting `--version`. Those are accepted as recorded in `implement.md`'s notes.

#### Findings

- F1 — non-blocking, `/codeo:implement`'s: `docs/handoff.md:544-545` and the `scripts/usage.sh` header say the zone is `Z` or `±HH:MM` and "anything else stops the script", but `lib/epoch.jq` also accepts `±HHMM` and a fraction (`2026-01-01T03:00:00+0100` is read as the right instant). The behaviour is right; the wording is slightly narrow.
- F2 — non-blocking, `/codeo:implement`'s: `docs/clock.md:265`: the new sentence sits between "needs `--since`" and "Without it, it stops …", so "it" now reads as the offset; moving the new sentence after "Without it …" reads cleanly.
- F3 — non-blocking, `/codeo:implement`'s: no test runs `clock.sh snap` with an offset `ts` in the agy record; it passes today because `lib/clock.jq` never parses an agy row's `first`, and nothing would catch a later change that does.
- F4 — non-blocking, neither skill's (pre-existing): `tests/review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails with exit 127 here, on the base commit as well; recorded under `## Notes` for `/codeo:triage`. No `/codeo:issue` was filed for this pass.

The full suite is not green, but the one failure is the same on the unchanged base commit and in a file this change does not touch, so it is not this change's to fix and does not block it.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-17 — qc round 1: clear, 4 non-blocking findings · cost: codeo 1.3.0 · 34m · opus-5-5 313k in + 2.5M cached / 14k out · sonnet-5-5 38k in + 1.3M cached / 6k out · time: model 31m00s · tools 3m29s · network 0m01s · engineer 0m00s · idle 0m00s · wall 34m30s · on linux-x86_64
