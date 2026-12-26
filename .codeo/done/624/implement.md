# Issue #624 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/624 |
| Branch | `fix/624-test-suite-s-result-depends` |
| Updated | 2026-12-25 |

## Where this stands

Implementation complete and pushed. Ready for `/codeo:qc` (full diff audit + acceptance criteria verification).

## Questions

None.

## Outcome

Implemented `docs/plans/2026-12-25-test-git-env-isolation-624.md`:

- `tests/git-env.sh`: added Bash 3.2-portable helper defining and calling `codeo_isolate_git_env()`, which unsets every caller `GIT_CONFIG`, `GIT_CONFIG_*`, repo/override (`GIT_DIR`, `GIT_WORK_TREE`, `GIT_COMMON_DIR`, `GIT_INDEX_FILE`, `GIT_OBJECT_DIRECTORY`, `GIT_ALTERNATE_OBJECT_DIRECTORIES`, `GIT_NAMESPACE`, `GIT_PREFIX`, `GIT_SUPER_PREFIX`, `GIT_TEMPLATE_DIR`, `GIT_CEILING_DIRECTORIES`, `GIT_DEFAULT_HASH`, `GIT_DEFAULT_REF_FORMAT`, `GIT_EXTERNAL_DIFF`, `GIT_DIFF_OPTS`, `GIT_ATTR_SOURCE`, `GIT_SSH`, `GIT_SSH_COMMAND`), and identity (`GIT_AUTHOR_*`, `GIT_COMMITTER_*`) variable, then exports `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`.
- `tests/run.sh`: applied the same git environment scrub and `GIT_CONFIG_GLOBAL=/dev/null` / `GIT_CONFIG_NOSYSTEM=1` exports inline before dispatching any test file (kept self-contained for `tests/run.test.sh`).
- `tests/*.test.sh` (all 168 test files): sourced `tests/git-env.sh` immediately after the top-level `set` line so direct invocation (`bash tests/<file>.test.sh`) is as isolated as `tests/run.sh` and `tests/mac-check.sh`. Updated `tests/inventory-pin.test.sh` to copy `tests/git-env.sh` alongside `tests/inventory.test.sh` into its scratch repo.
- `tests/script-progress.test.sh`: passed `GIT_CONFIG_GLOBAL="$d/home/.gitconfig"` explicitly in `t_wiki_progress` (TTY clone/publish, TTY verify-failure, and non-TTY stage) so its local `insteadOf` rewrite works regardless of caller `GIT_CONFIG_GLOBAL`.
- `tests/git-env.test.sh`: added regression guard test verifying helper scrubbing (with hostile negative controls), ambient `$HOME/.gitconfig` rejection unless opted in, `tests/run.sh` scrubbing, structural enforcement that every `tests/*.test.sh` sources `tests/git-env.sh` right after `set` (with mutation self-tests), and `tests/mac-check.sh` / `tests/gnu-free.test.sh` coverage. Wired `^git-env.test` into `tests/mac-check.sh` and `git-env` into `tests/gnu-free.test.sh`.
- `tests/run.test.sh`: added runner git-env isolation assertions.
- `changelog.d/624.md`: added one-line changelog fragment.
- `.devcontainer/devcontainer.json`: untouched (out of scope).
- Verified under hostile `GIT_CONFIG`, `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_SYSTEM`, `GIT_CONFIG_NOSYSTEM=0`, `GIT_CONFIG_PARAMETERS`, `GIT_CONFIG_COUNT`/`KEY_0`/`VALUE_0`, `GIT_DIR`, and `GIT_WORK_TREE`:
  - `tests/script-progress.test.sh` — `all 6 cases passed`
  - `tests/git-env.test.sh` — `all cases passed`
  - `tests/run.test.sh`, `tests/gnu-free.test.sh`, `tests/pipefail-safe.test.sh`, `tests/ci-workflow.test.sh` — all passed
  - `tests/mac-check.sh` — `30/30` (`mac-check: suites ok`)
  - Full `tests/run.sh` (`168/168`) — all passing (confirmed `inventory-pin`, `agy-boundary`, `wiki`, and `gate` individually with `LANG=en_US.UTF-8` and default `SIGHUP`)
  - `bash tools/shellcheck.sh` — clean; `shellcheck --severity=warning` on all new/modified test harness files — clean
  - `bash scripts/containers.sh --check` — all managed files `ok`

## Log

- 2026-12-25 — implemented: docs/plans/2026-12-25-test-git-env-isolation-624.md (all 168 tests under hostile GIT_CONFIG_*, mac-check 30/30, shellcheck, and containers --check green) · cost: unavailable · time: unavailable
