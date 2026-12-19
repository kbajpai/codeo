# Issue #342 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/342 |
| Branch | `feat/342-run-agy-throwaway-second-os` |
| Updated | 2026-12-19 |

## Where this stands

All six tasks of `docs/plans/2026-12-19-agy-throwaway-second-user-342.md` are done, each reviewed by a fresh reviewer, plus one whole-branch review and one fix wave. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-19 — the engineer approved, through two direct questions, recording the `built` canary (twelve short prompts to Google, no repository content) and one regeneration of it after a defect in the canary's own join; no further runs are approved.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-19-agy-throwaway-second-user-342.md` (6 tasks) |
| Base | `origin/main` merged at the start of the round (`e087389`: 12 files changed on main, none of them this plan's) |
| Build | the `shell` suite's `build` is `true`: exit 0. (The full suite also ran: its only failure is `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed`, exit 127, which fails identically on the pre-change commit `2d92658`, so it is not from this change.) |
| Shared environment | none configured: no lease, no deploy |

**Built.** `lib/agy-boundary.sh` and `scripts/agy-boundary.sh` (`session`, `exec`, `reap`): a user `codeo-agy-<8 hex>` created with `sudo -n` per run, eleven ordered checks (platform, sudo, tools, sign-in token, profile b already active, user created, checkout write refused, home write refused, checkout not writable by others, sudo as the second user refused, checkout read, scratch writable), a flock-held state file so a SIGKILLed run is found and reaped by the next run, teardown on every handled ending. `scripts/review.sh run|manifest --boundary a|b`, passed by no skill, with the copy-only fallback line naming the failed check. Tests: `tests/agy-boundary.test.sh` (shims), `tests/agy-boundary-real.test.sh` (a real throwaway user), `tests/review-boundary.test.sh`. Canary candidate `built` and its recorded result `tests/fixtures/agy/boundary-built-result.txt` (agy 1.6.1: every mechanism probe as expected in both profiles; two agy probes inconclusive with empty responses, the mechanism probes deciding).

**Documentation changed.** `docs/review-engine.md` (banner, Contents, new section "The boundary", scratch-directory paragraph, Limits, Deferred work, sign-in bullet), `docs/troubleshooting.md` (the fallback entry and sign-in file names), `tests/fixtures/agy/README.md`, `changelog.d/342.md`.

**Deviations from the plan, and why.**
- Teardown order is kill, hand back scratch, sweep, restore mode, `userdel`: the hand-back moved before the sweep, because scratch lives under `/tmp` by default and sweeping first deleted agy's output (found by the real-user test). The engineer's detail (kill and sweep before `userdel`) still holds.
- The library copies every `antigravity-oauth-token*` file (agy 1.6.1 keeps `antigravity-oauth-token-unified`); the plan named only the 1.5.x file. Found when recording the canary.
- The passwd comment is `codeo-agy-boundary uid=<invoking uid>` and the orphan sweep is scoped to the invoking user (a global sweep could kill another user's live run).
- Two checks the plan did not list were added after the final review: `scratch writable` and a uid-collision scan under `checkout write refused`; the scratch directory is opened up only after the last check that can fail, and modes are restored on every failure return.
- The canary guard tolerates `inconclusive` and `n/a` on `probe-*-agy-*` lines only (the plan's wording required every line to match; the #325 recordings already carry inconclusive agy lines).
- `tests/review.test.sh` and `tests/review-pr.test.sh` changed only in the expected `usage()` string.
- The criterion-1 rewording on #342 is the engineer's to make (plan decision Q1); the issue text was not touched.

**Not done / limits.** Nothing ran against a hosted web session, macOS or `--network none`; the network is not restricted; the canary was recorded before the final fix wave, whose new checks the canary (which drives its own user) does not exercise, and the result file was not re-recorded. No agy review ran with `--boundary` end to end against a real signed-in agy beyond the canary.

## Log

- 2026-12-19 — implemented: docs/plans/2026-12-19-agy-throwaway-second-user-342.md, 6 tasks, 5 task fix rounds, 1 final fix wave · cost: codeo 1.4.0 · 112m · sonnet-5-5 1.6M in + 39.3M cached / 320k out · time: model 89m58s · tools 12m53s · network 0m05s · engineer 9m16s · idle 0m00s · wall 112m12s · on linux-x86_64
