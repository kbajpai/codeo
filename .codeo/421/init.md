# Issue #421 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/421 |
| Branch | `feat/421-speed-up-split-tests-doctor` |
| Owner | kbajpai |
| Updated | 2026-12-17 |

## Where this stands

Branch `feat/421-speed-up-split-tests-doctor` cut off `main` at `6d7dad7a456ec3264dcbac334114c1dcd267d034`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-17 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/421 — Speed up or split tests/doctor.test.sh and tests/intake-lease.test.sh |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/421-speed-up-split-tests-doctor` off `main` at `6d7dad7` |
| Board | Ready → In progress |

**Problem.** After #409, `tests/doctor.test.sh` (209s in `tests/weights.tsv`) and `tests/intake-lease.test.sh` (180s, plus 124s for `tests/gnu-free-intake-lease.test.sh`, which inherits its cost) are the slowest files left, and the shards carrying them set the wall-clock floor of every PR check. Profile both, then speed up and/or split them with the techniques #409 proved (template repo/fixture copies, shared setup helpers, clean splits with case-completeness guards), keeping every case and per-case isolation. The per-file target (e.g. <= 90s or >= 2x) is settled in `/codeo:plan`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Every existing case in `tests/doctor.test.sh` and `tests/intake-lease.test.sh` is preserved with no dropped assertions and full per-case isolation.
- [ ] Both `tests/doctor.test.sh` and `tests/intake-lease.test.sh` (and `tests/gnu-free-intake-lease.test.sh`) meet the speedup / per-file wall-clock target agreed in `/codeo:plan`, with before/after timings recorded.
- [ ] `tests/weights.tsv` reflects the new measured timings (and any new split files), and `tests/gnu-free.test.sh` / `tests/pipefail-safe.test.sh` / `tests/sleep-ledger.test.sh` pass with no coverage regression.
- [ ] `bash tests/run.sh` passes locally and in CI.

**Out of scope.** Changing production behaviour of `scripts/doctor.sh` (#410, #417) or `scripts/intake.sh`; changing CI shard count or `tests/run.sh` scheduling logic (#408).

**Open at intake.** The exact per-file wall-clock target is left to `/codeo:plan`. Weights in `tests/weights.tsv` are measured with 8 files at once on 8 cores. If either file is split or extracts a `tests/fixtures/*-lib.sh`, `tests/pipefail-safe.test.sh`, `tests/gnu-free-intake-lease.test.sh` (and `tests/gnu-free.test.sh` wrappers) and a case-completeness guard must cover every case, and `CONTRIBUTING.md` is updated.

## Log

- 2026-12-17 — initialized: branch feat/421-speed-up-split-tests-doctor off main at 6d7dad7a456ec3264dcbac334114c1dcd267d034 · cost: codeo 1.3.0 · 0m · sonnet-5-5 22k in + 195k cached / 3k out · time: model 0m15s · tools 0m00s · network 0m08s · engineer 0m00s · idle 0m00s · wall 0m23s · on linux-x86_64
