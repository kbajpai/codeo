# Test Suite Git Environment Isolation Implementation Plan (#624)

**Goal:** Guarantee that the entire test suite — whether invoked via `tests/run.sh`, `tests/mac-check.sh`, or any individual `bash tests/<name>.test.sh` — produces the exact same result regardless of the caller's git configuration environment variables (`GIT_CONFIG`, `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_SYSTEM`, `GIT_CONFIG_NOSYSTEM`, `GIT_CONFIG_PARAMETERS`, `GIT_CONFIG_COUNT`, `GIT_CONFIG_KEY_*`, `GIT_CONFIG_VALUE_*`, and git repo/author/hook override variables), and add a regression check that fails if any test again depends on the caller's `GIT_CONFIG_GLOBAL`.

**Architecture:**
1. **Shared helper (`tests/git-env.sh`):** Pure Bash 3.2 helper defining and running `codeo_isolate_git_env()`, which unsets every caller `GIT_CONFIG`, `GIT_CONFIG_*`, repo-override (`GIT_DIR`, `GIT_WORK_TREE`, `GIT_COMMON_DIR`, `GIT_INDEX_FILE`, `GIT_OBJECT_DIRECTORY`, `GIT_ALTERNATE_OBJECT_DIRECTORIES`, `GIT_NAMESPACE`, `GIT_PREFIX`, `GIT_SUPER_PREFIX`, `GIT_TEMPLATE_DIR`, `GIT_CEILING_DIRECTORIES`, `GIT_DEFAULT_HASH`, `GIT_DEFAULT_REF_FORMAT`, `GIT_EXTERNAL_DIFF`, `GIT_DIFF_OPTS`, `GIT_ATTR_SOURCE`, `GIT_SSH`, `GIT_SSH_COMMAND`), and identity (`GIT_AUTHOR_*`, `GIT_COMMITTER_*`) variable, then exports `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`.
2. **Runner isolation (`tests/run.sh`):** Self-contained inline equivalent in `tests/run.sh` (so `tests/run.test.sh` copying `run.sh` alone into a scratch dir continues to work) alongside its existing `CODEO_*` scrub and `XDG_CONFIG_HOME` isolation.
3. **Per-test direct isolation (`tests/*.test.sh`):** Every `tests/*.test.sh` sources `tests/git-env.sh` immediately after its top-level `set` statement, ensuring direct invocation (`bash tests/<file>.test.sh`) is equally hermetic.
4. **Fix `tests/script-progress.test.sh`:** In `t_wiki_progress`, pass `GIT_CONFIG_GLOBAL="$d/home/.gitconfig"` explicitly wherever git must read the test's local `insteadOf` rewrite, instead of relying on `GIT_CONFIG_GLOBAL` being unset.
5. **Regression guard (`tests/git-env.test.sh`, `tests/run.test.sh`, `tests/mac-check.sh`, `tests/gnu-free.test.sh`):**
   - `tests/git-env.test.sh` verifies dynamically (with positive and negative control assertions) that:
     - `tests/git-env.sh` scrubs hostile `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_SYSTEM`, `GIT_CONFIG_NOSYSTEM=0`, `GIT_CONFIG`, `GIT_CONFIG_PARAMETERS`, `GIT_CONFIG_COUNT`/`KEY_*`/`VALUE_*`, and `GIT_DIR`/`GIT_WORK_TREE`/`GIT_TEMPLATE_DIR`/`GIT_AUTHOR_*`.
     - Ambient `$HOME/.gitconfig` is ignored unless explicitly opted in via `GIT_CONFIG_GLOBAL`, so any future test repeating #624 fails immediately everywhere.
     - `tests/run.sh` scrubs all hostile git config vars before running any test file.
     - Every `tests/*.test.sh` file sources `tests/git-env.sh` at startup before running any other command (with a negative mutation self-test proving a missing/late source is caught).
     - `tests/mac-check.sh` runs `^git-env.test` and `tests/gnu-free.test.sh` scans `git-env`.
   - `tests/run.test.sh` adds runner isolation assertions for `GIT_CONFIG_*`.

**Tech Stack:** Bash 3.2 + BSD/macOS portable shell, `tests/run.sh` harness.

**Spec:** Issue #624 (https://github.com/kbajpai/codeo/issues/624).

## Global Constraints

- Out of scope: Do NOT modify `.devcontainer/devcontainer.json`'s `GIT_CONFIG_GLOBAL`.
- Bash 3.2 + BSD/macOS portable across all changed/added files (no GNU-only `sed -i`, `date -d`, bare `sha256sum`, or Bash 4+ syntax).
- Must pass `bash tools/shellcheck.sh`, `bash scripts/containers.sh --check`, `bash tests/run.sh` (with `GIT_CONFIG_GLOBAL` set to a hostile real file), and `bash tests/script-progress.test.sh` (with `GIT_CONFIG_GLOBAL` set to a hostile real file).
- Must pass `tests/pipefail-safe.test.sh` and `tests/gnu-free.test.sh`.

---

### Task 1: Add `tests/git-env.sh` and TDD regression test `tests/git-env.test.sh`

**Files:** Create `tests/git-env.sh`, `tests/git-env.test.sh`; Modify `tests/mac-check.sh`, `tests/gnu-free.test.sh`.

- [ ] Write `tests/git-env.test.sh` first covering helper scrubbing (with hostile control), ambient `$HOME/.gitconfig` rejection, `tests/run.sh` scrubbing, and structural scan of every `tests/*.test.sh` (with mutation self-test).
- [ ] Run `bash tests/git-env.test.sh` — confirm RED before implementing `tests/git-env.sh`, `tests/run.sh`, and per-test sourcing.
- [ ] Implement `tests/git-env.sh`.

### Task 2: Isolate `tests/run.sh` and extend `tests/run.test.sh`

**Files:** Modify `tests/run.sh`, `tests/run.test.sh`.

- [ ] Scrub `GIT_CONFIG`, `GIT_CONFIG_*`, and git repo/override/identity variables in `tests/run.sh` alongside `CODEO_*`, and export `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`.
- [ ] Add regression cases to `tests/run.test.sh` proving hostile `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_SYSTEM`, `GIT_CONFIG_PARAMETERS`, `GIT_CONFIG_COUNT`/`KEY_*`/`VALUE_*`, and `GIT_DIR` never reach stub tests.
- [ ] Verify `bash tests/run.test.sh` passes under hostile git config variables.

### Task 3: Fix `tests/script-progress.test.sh` and wire `tests/git-env.sh` across all `tests/*.test.sh`

**Files:** Modify `tests/script-progress.test.sh`, `tests/*.test.sh`, `changelog.d/624.md`.

- [ ] Update `tests/script-progress.test.sh` to source `tests/git-env.sh` and explicitly pass `GIT_CONFIG_GLOBAL="$d/home/.gitconfig"` in `t_wiki_progress` (TTY clone/publish, TTY publish-failure, and non-TTY stage).
- [ ] Source `tests/git-env.sh` immediately after the initial `set` line in every `tests/*.test.sh`.
- [ ] Add `^git-env.test` to `tests/mac-check.sh` and `git-env` to `macos_tests` in `tests/gnu-free.test.sh`.
- [ ] Add `changelog.d/624.md`.

### Task 4: Full Verification

- [ ] Run `GIT_CONFIG_GLOBAL=/tmp/test-624-global.gitconfig bash tests/script-progress.test.sh` with a hostile real `.gitconfig`.
- [ ] Run `bash tests/git-env.test.sh`, `bash tests/run.test.sh`, `bash tests/gnu-free.test.sh`, `bash tests/pipefail-safe.test.sh`, `bash tests/ci-workflow.test.sh`.
- [ ] Run `bash tools/shellcheck.sh` and `shellcheck --severity=warning` on new/modified test files.
- [ ] Run `bash scripts/containers.sh --check`.
- [ ] Run `bash tests/run.sh` with hostile `GIT_CONFIG_GLOBAL` set to a real file.
