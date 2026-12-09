# Issue #325 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/325 |
| Branch | `feat/325-decide-prove-real-read-only` |
| Updated | 2026-12-09 |

## Where this stands

Round 1, first part. Tasks 1-4 are done and reviewed, and Task 5 step 1 (the container mode of `tests/fixtures/agy/boundary-canary.sh`) is done and reviewed; the branch is pushed. **The engineer's step is next (Task 5 step 2, on the Mac):** from the repository root of this branch, run the one command `bash tests/fixtures/agy/boundary-canary.sh container`, then commit and push the file `tests/fixtures/agy/boundary-container-result.txt` it writes. It needs Docker Desktop running, a local `codeo-dev` image (the one `/codeo:meta` records) and the sign-in token file `~/.gemini/antigravity-cli/antigravity-oauth-token` on the Mac; it copies the token into a throwaway docker volume for the run and removes the volume and containers on every exit. A not-runnable result is also a result; commit it as it comes. Then re-run `/codeo:implement` to continue with Tasks 6-8 (findings note, `docs/review-engine.md`, the whole suite). Task 9 is the engineer's in the home checkout.

## Questions

None.

## Notes

- 2026-12-09 — the plan stops here by design: Task 5 step 2 needs the engineer's host (Q3). `## Outcome` is written when Tasks 6-8 are done.
- Recorded canary results so far (kept as they came): `boundary-user-result.txt`, `boundary-hook-result.txt`, `boundary-cli-result.txt`. Facts the findings note must carry: the second-user canary shows every kernel-level probe denied in both profiles with agy's own probes agreeing, and egress unrestricted; the hook is agy's own enforcement and fails open, and its shell-bypass probe was inconclusive in the kept run; `--sandbox` could not start here (user namespaces refused), 8 of 10 expected-denied probes came through, and of the `--settings` deny rules the exact-path read rule held and the `outside/**` glob write rule did not.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-09 — Tasks 1-5 (step 1) built and reviewed, branch pushed, waiting for the engineer's Mac run · cost: codeo 1.1.0 · 136m · sonnet-5-5 1.5M in + 37.4M cached / 306k out
