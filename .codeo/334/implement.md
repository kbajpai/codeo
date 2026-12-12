# Issue #334 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/334 |
| Branch | `fix/334-tests-serve-live-sh-readme` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Round 1 done: all three tasks of `docs/plans/2026-12-12-serve-live-pool-wording-334.md` are built, reviewed and committed; the build passes. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-12 — no overlap with another workflow (`overlap.sh` printed nothing); the branch already contained `origin/main`.
- 2026-12-12 — minors the task reviews left unfixed, for `/codeo:qc` to weigh: `case_` not `local` and `c` reused as an exit code in the Task 1 cases; `second_wording` is a global in `tests/serve-live.sh`; SC1090 shellcheck warnings on two `source "$f"` lines in `tests/host-launch.test.sh`; README line 404 says "asks every host" where line 475 says the check covers hosts that answer.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-12-serve-live-pool-wording-334.md` |
| Commits | `af80bde` Task 1, `e9570e4` Task 2, `fcd2ab0` Task 3 |
| Build | `true` (the `shell` suite's build): exit 0 |

**Built.** Task 1: `tests/fixtures/serve-live-answers.sh` with `ping_setup` and `second_start_ok`, and two suite cases that replay the issue's quoted lines and the wrong-wording cases. Task 2: `tests/serve-live.sh` sources it; without `--pool` the ping check passes `serve: ok` or `local: serve: ok`, and the second-start check requires the wording of that setup (`serve: failed:` or `home-launch: refused: #<N> is already on <name> (<container> running|stopped)`); the header names both wordings. Task 3: `.devcontainer/README.md` (the *What is refused* paragraph and the *Rotation* bullet) gives one answer per setup, and `changelog.d/334.md`.

**Documentation.** `.devcontainer/README.md` only, as planned. No unplanned page.

**Deviations.** None from the plan. One ruling on its vague test (Task 2): the case asserts the old literal `grep -q '^serve: ok'` is gone from the script. Not run: `tests/serve-live.sh` itself, which needs a live container and a pool host; the suite replays its two judgements instead (Q4). The final whole-branch review found no Critical or Important finding.

## Log

- 2026-12-12 — implemented: 3 of 3 tasks, build exit 0 · cost: codeo 1.1.1 · 42m · sonnet-5-5 317k in + 6.7M cached / 36k out · time: model 41m39s · tools 0m11s · network 0m00s · engineer 0m00s · idle 0m00s · wall 41m50s · on linux-x86_64
