# Issue #408 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/408 |
| Branch | `feat/408-shard-ci-test-runs-schedule` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

Branch `feat/408-shard-ci-test-runs-schedule` cut off `main` at `56f0b673af3f541a1d3e60d1024fdaaf9c140e5f`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-13 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/408 — Shard CI test runs, schedule largest-first in tests/run.sh, and fix gnu-free.test.sh bottleneck |
| State | open · labels `enhancement`, `priority: high` |
| Branch | `feat/408-shard-ci-test-runs-schedule` off `main` at `56f0b67` |
| Board | Ready → In progress |

**Problem.** CI's `tests` check takes 21-22 minutes on every pull request and push to `main`, and local `bash tests/run.sh` takes 11m 18s on 8 cores. Three structural bottlenecks: `tests/gnu-free.test.sh` takes 641s in one worker slot because it re-runs five heavy suites (`inflight`, `intake-lease`, `qc-verdict`, `dossier-check`, `release`, including release's nested self-run) sequentially under BSD stubs; `.github/workflows/ci.yml` runs all 117 test files on one runner; and `tests/run.sh` dispatches files alphabetically, so heavy files start last and leave cores idle. The target is about 22 minutes down to under 8 on `ubuntu-latest`, with the required check still named `tests`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Running all shards of `tests/run.sh --shard <k>/<N>` partitions `tests/*.test.sh` into disjoint subsets whose union is every matching test file (proven by unit tests in `tests/run.test.sh`).
- [ ] `tests/run.sh` dispatches files largest-first rather than alphabetically (both with and without `--shard`), and existing `tests/run.sh [pattern]` behaviour is unchanged.
- [ ] `tests/gnu-free.test.sh` still enforces the static GNU-form scan and BSD-stub execution of all 5 covered suites without taking >10 minutes in a single serial loop (or its BSD-stub coverage runs in parallel / once without redundant duplicate runs).
- [ ] `.github/workflows/ci.yml` runs the test suite across parallel shards and reports the single required check `tests` (passing only when all shards and `containers.sh --check` succeed, failing if any shard fails or is cancelled).
- [ ] CI wall-clock time on pull requests drops substantially (from ~22 minutes to under 8 minutes on `ubuntu-latest`).
- [ ] `bash tests/run.sh` passes cleanly locally and in CI.

**Out of scope.** Refactoring or splitting `tests/codeo-command.test.sh`, `tests/release.test.sh` and `tests/wiki.test.sh` internals (#409); adding `shellcheck` or `macos-latest` jobs to `.github/workflows/ci.yml` (#366; both touch the same file, so sequence them).

**Open at intake.** None. The issue leaves to `/codeo:plan` how `gnu-free.test.sh` stops its serial loop (parallelise inside it, or run the five suites once under `bsd_path` through `tests/run.sh`).

## Log

- 2026-12-13 — initialized: branch feat/408-shard-ci-test-runs-schedule off main at 56f0b673af3f541a1d3e60d1024fdaaf9c140e5f · codeo 1.1.1 · 0m · sonnet-5-5 27k in + 898k cached / 3k out ·  · time: model 0m17s · tools 0m05s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m22s · on linux-x86_64
