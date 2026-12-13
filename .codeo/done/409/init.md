# Issue #409 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/409 |
| Branch | `feat/409-speed-up-split-slowest-monolithic` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

Branch `feat/409-speed-up-split-slowest-monolithic` cut off `main` at `56f0b673af3f541a1d3e60d1024fdaaf9c140e5f`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-13 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/409 — Speed up and split the slowest monolithic test files (codeo-command, release, wiki) |
| State | open · labels `enhancement`, `priority: high` |
| Branch | `feat/409-speed-up-split-slowest-monolithic` off `main` at `56f0b67` |
| Board | Ready → In progress |

**Problem.** Even with CI sharding (#408), three monolithic test files set a single-file wall-time floor: `tests/codeo-command.test.sh` takes 376s (6,043 lines; `cm_setup` runs 270 times and each call rebuilds the same 32 `sys/` symlinks, about 17,280 redundant forks), `tests/release.test.sh` takes 303s (`new_release_repo` builds a repository 43 times, and `release_tests_survive_a_release` runs the whole file a second time inside itself), and `tests/wiki.test.sh` takes 138s (`new_repo` runs `git init`, commit, push and `jq` 130 times). The aim is to cut these with a shared `sys/` mirror, template repositories copied with `cp -a`, and a split of the codeo-command file, with no loss of coverage or isolation. `tests/doctor.test.sh` (219s) and `tests/intake-lease.test.sh` (187s) are optional follow-ups.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `tests/codeo-command*.test.sh` no longer rebuilds the 32-tool `sys/` mirror per test case, and no single `codeo-command` test file takes more than 90 seconds locally (down from 376s).
- [ ] `tests/wiki.test.sh` uses a copied template repository in `new_repo` and cuts its runtime significantly (target: at least 2x faster, down from 138s) with all existing cases passing.
- [ ] `tests/release.test.sh` cuts its runtime significantly (target: at least 2x faster, down from 303s) while still verifying release preparation, publishing, `SHA256SUMS`, and release-PR test survival.
- [ ] Every existing test case across `codeo-command`, `wiki`, and `release` is preserved (no assertions silently dropped), and every case remains isolated from sibling cases.
- [ ] `bash tests/run.sh` passes cleanly locally and in CI, with no regressions in `gnu-free.test.sh`, `pipefail-safe.test.sh`, or `sleep-ledger.test.sh`.

**Out of scope.** CI workflow sharding, `tests/run.sh` scheduling and `tests/gnu-free.test.sh` restructuring (#408); changing production code under `.devcontainer/`, `scripts/` or `tools/` (test-suite performance only).

**Open at intake.** None. The issue leaves to `/codeo:plan` how `tests/codeo-command.test.sh` is split (for example by core commands, `update`, and `go`/`done`) and how `release_tests_survive_a_release` is cut down.

## Log

- 2026-12-13 — initialized: branch feat/409-speed-up-split-slowest-monolithic off main at 56f0b673af3f541a1d3e60d1024fdaaf9c140e5f · codeo 1.1.1 · 0m · sonnet-5-5 22k in + 504k cached / 3k out ·  · time: model 0m14s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m20s · on linux-x86_64
