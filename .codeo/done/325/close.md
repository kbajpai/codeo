# Issue #325 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/325 |
| Branch | `feat/325-decide-prove-real-read-only` |
| Owner | kbajpai |
| Updated | 2026-12-10 |

## Where this stands

Pull request #343 is open and waiting for review. Next step: review and merge it, then run `/codeo:close` again.

## Questions

None.

## Notes

- 2026-12-10 — dossier archived and pushed before the pull request opened.
- 2026-12-10 — leftovers for `/codeo:triage`, from `qc.md` round 3 and this workflow; to be filed as issues later:
  - Fix `dk_run` in `tests/fixtures/agy/boundary-canary.sh` so a host `timeout` exit of 124 around `docker run` is recorded as failed, not `denied`, before the container result is next re-recorded (F26).
  - Correct `tests/fixtures/agy/README.md`: the cli result records all 16 mechanism probes as `n/a`, and the `agy usage` sign-in check also runs for the cli candidate (F27).
  - Add the two missing script commits to the findings note's Provenance for the cli recording, add a note on the second-user result's scan roots, and change "For both" to "For all three" (F28, F29, F30).
  - Re-record the user, cli and container results with the current canary script, on the Mac for the container (the later script changes were checked by diff reading only).
  - Fix the `home-launch` test, which fails in the full suite because of stray `sleep 5` processes, also on `main` (F13).

## Outcome

### Round 1 — pull request opened

2026-12-10

#343 https://github.com/kbajpai/codeo/pull/343

Opened on `qc.md` round 3, ``**Verdict: clear — forward to `/codeo:close`.**`` No override. Card moved to In review.

## Log

- 2026-12-10 — archived the dossier, opened #343, board: In review on #325 · cost: codeo 1.1.0 · 1m · sonnet-5-5 35k in + 937k cached / 3k out
- 2026-12-10 — recorded leftovers for triage under Notes · cost: codeo 1.1.0 · 5m · sonnet-5-5 37k in + 1.5M cached / 6k out
