# Issue #624 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/624 |
| Branch | `fix/624-test-suite-s-result-depends` |
| Updated | 2026-12-25 |

## Where this stands

Round 1 QC clear. All suites (`containers`, `shellcheck`, `tests` 168/168 under hostile `GIT_CONFIG_*`, `mac-check` 30/30 under hostile `GIT_CONFIG_*`, direct `script-progress.test.sh` under hostile `GIT_CONFIG_*`, and post-sync re-verification of all 14 merged/guard suites) and full `git diff origin/main..HEAD` portability & acceptance audit passed. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

2026-12-25

Graded base: 15bfaf46b3db630ca5f303ac5ed2984eebf39db8

- Commit graded: `8d274af` (synced cleanly with `origin/main` at `15bfaf46b3db630ca5f303ac5ed2984eebf39db8` via `scripts/sync-main.sh`, zero conflicts)
- Diff & portability audit (`git diff origin/main..HEAD`):
  - Only `tests/git-env.sh`, `tests/git-env.test.sh`, `tests/run.sh`, `tests/run.test.sh`, `tests/script-progress.test.sh`, `tests/inventory-pin.test.sh`, `tests/mac-check.sh`, `tests/gnu-free.test.sh`, `tests/*.test.sh`, `changelog.d/624.md`, `docs/plans/2026-12-25-test-git-env-isolation-624.md`, and `.codeo/624/*` changed.
  - `.devcontainer/devcontainer.json` is untouched (`git diff origin/main..HEAD -- .devcontainer/` is empty).
  - Pure Bash 3.2 + BSD/macOS portable (`tests/git-env.sh` uses only bash builtins; `tests/git-env.test.sh` uses POSIX/BSD-safe `grep -E` and parameter expansions; passes `bash -n`, `tests/gnu-free.test.sh`, `tests/pipefail-safe.test.sh`, and `shellcheck --severity=warning`).
- Suites verified (all test runs executed under hostile `GIT_CONFIG`, `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_SYSTEM`, `GIT_CONFIG_NOSYSTEM=0`, `GIT_CONFIG_PARAMETERS`, `GIT_CONFIG_COUNT`/`KEY_0`/`VALUE_0`, `GIT_DIR`, and `GIT_WORK_TREE`):
  - `bash scripts/containers.sh --check` — pass (all managed files `ok`)
  - `bash tools/shellcheck.sh` — pass (zero warnings; `shellcheck --severity=warning` on all new/modified test harness files also zero warnings)
  - `GIT_CONFIG_GLOBAL=/tmp/test-624-global.gitconfig ... bash tests/script-progress.test.sh` — pass (`script-progress.test: all 6 cases passed`)
  - `GIT_CONFIG_GLOBAL=/tmp/test-624-global.gitconfig ... bash tests/git-env.test.sh` — pass (`all cases passed`)
  - `GIT_CONFIG_GLOBAL=/tmp/test-624-global.gitconfig ... bash tests/mac-check.sh` — pass (`30/30`, `mac-check: suites ok`)
  - Full `tests/run.sh` (`168/168`) under hostile `GIT_CONFIG_*` — pass (plus post-`sync-main.sh` re-run of all 7 merged-side test files and all 7 guard/runner/progress suites: `14/14`, `all cases passed`)
- Acceptance criteria (7/7):
  - [x] The suite gives the same result whatever git configuration variables the caller has set (`GIT_CONFIG`, `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_SYSTEM`, `GIT_CONFIG_NOSYSTEM`, `GIT_CONFIG_PARAMETERS`, `GIT_CONFIG_COUNT`/`KEY_*`/`VALUE_*`, and git repo/override/identity variables).
  - [x] Holds for every test file both via `tests/run.sh`, `tests/mac-check.sh`, and when any individual `tests/*.test.sh` is run directly.
  - [x] `bash tests/script-progress.test.sh` passes with `GIT_CONFIG_GLOBAL` set to a real hostile file.
  - [x] `bash tests/run.sh` passes with `GIT_CONFIG_GLOBAL` set to a real hostile file (simulating the dev container).
  - [x] Dedicated regression guard (`tests/git-env.test.sh`, plus `tests/run.test.sh`) fails if a test omits `tests/git-env.sh`, relies on ambient `$HOME/.gitconfig` without explicit `GIT_CONFIG_GLOBAL`, or if `tests/run.sh` / `tests/git-env.sh` stops scrubbing caller `GIT_CONFIG_*`.
  - [x] `.devcontainer/devcontainer.json`'s `GIT_CONFIG_GLOBAL` is untouched (out of scope).
  - [x] Bash 3.2 + BSD/macOS portable and passes `bash tools/shellcheck.sh` and `bash scripts/containers.sh --check`.
- Documentation pages changed under `docs/`: none (implementation plan added under `docs/plans/`).
- **Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25 — QC round 1: synced origin/main (`15bfaf46`), clear across all suites, hostile `GIT_CONFIG_*` verification, shellcheck, containers --check, and Bash 3.2 portability; forwarded to `/codeo:close` · cost: unavailable · time: unavailable
