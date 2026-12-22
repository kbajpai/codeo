# `codeo go` keychain refusal, round 2: the fixture, the fallback and the polish Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `codeo go` stops on a locked macOS login keychain with an accurate message in every path where the host's Docker would read it, the test suite no longer depends on the caller's `DOCKER_CONFIG`, and the refusal reads like every other `go` step failure.

**Architecture:** Round 1 (`docs/plans/2026-12-22-keychain-only-when-needed-555.md`, built and committed, tasks 1-5) added `go_keychain_gate` before `init`. `/codeo:qc` round 1 found one blocking defect in the plan (F1) and recorded non-blocking ones. This round: (1) a fixture-only variable replaces the pass-through of `DOCKER_CONFIG` into the stubbed host (F1); (2) `go_start_container` re-checks the keychain before it falls back to `codeo issue` on this machine, which closes the gap between `home-launch.sh ping` and `start` (F2, Q9); (3) the refusal goes through `go_fail`, so the `home` step settles as failed and the line reads `codeo: go: home: …`, and the `ping` runs under a `checking keychain...` line (F4, F7, Q10); (4) the docs, help and man page drop the `gh` hint (F5), say that `done --sandbox` goes through `sbx` (F6), and describe the fallback check. No other behaviour changes.

**Tech Stack:** bash 3.2-safe shell (`templates/containers/.devcontainer/codeo` and its render), the shell test suite run by `bash tests/run.sh`, Markdown, roff (`codeo.1`).

**Spec:** issue #555, `.codeo/555/qc.md` round 1 (F1-F8), `.codeo/555/plan.md` (Q9-Q11 answered). Round 1's plan stays as written and is not edited.

## Global Constraints

- **One source, rendered.** The code and the man page are edited under `templates/containers/.devcontainer/` only. `.devcontainer/codeo`, `.devcontainer/codeo.1` and `templates/containers.manifest` are produced by `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`; Task 5 runs them once, after every template edit. Tests run the rendered `.devcontainer/codeo`, so a task that changes the template renders it before its proof (`bash scripts/containers.sh --force` alone is enough then; the stamp is Task 5's).
- **bash 3.2.** No `mapfile`, associative arrays or `${var,,}` in the template.
- **Wording of the refusal.** Its sentence is unchanged: `the login keychain is locked, and <who> reads it; unlock it, then run this again: security -v unlock-keychain ~/Library/Keychains/login.keychain-db`, with `<who>` one of `claude on this host`, `sbx`, `docker on this host`. Only its prefix changes: `codeo: go: home: ` from the gate, `codeo: go: container: ` from the fallback check (which ends `; the branch is pushed: retry with codeo issue <N> <branch>`).
- **The gate before `init` stays.** It is the early, cheap stop; the fallback check only covers a start that passed the gate and then runs here after all (Q9).
- **Hermetic suite (F1).** `tests/run.sh` states the suite stays hermetic whatever the caller's environment holds. After Task 1, no variable the caller exports other than the ones `cm_run` names reaches the stubbed host, and `DOCKER_CONFIG` is not one of them.
- **Page style.** Present tense, no issue number, no "now", "no longer" or history in `docs/` and `.devcontainer/README.md`.
- **Documentation moved:** `.devcontainer/README.md` (the `go`/`done` section and flowchart, *The keychain over SSH on macOS*), `docs/troubleshooting.md` (the keychain entry), `docs/setting-up.md` (the `go`/`done` paragraph, only if it contradicts the above), the `go` and `done` help in the template, `codeo.1`, and `changelog.d/555.md`. Task 4 names each.
- **Not in this round.** F8 (`tests/mac-check.sh` gives the host command no bash 3.2 coverage) is filed separately with `/codeo:issue`; nothing here edits `tests/mac-check.sh`. The deferred round-1 minors are unchanged.
- **Coordination.** #556 changes the progress output in the same function and the same manifest lines (Q11, proceed and coordinate): whichever merges second takes the other's manifest and re-runs `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`.
- **Suite:** one suite, `shell` (`bash tests/run.sh`, no single-test filter; a file is selected by passing its name pattern). No invariants document, shared environment or `wiki` module is configured, so no task carries a lease marker. The lock's `host` is `container`: every task runs in this session's shell.

## File Structure

- Modify: `tests/fixtures/codeo-command-lib.sh` — `cm_run` (line 200) passes `CM_DOCKER_CONFIG` as `DOCKER_CONFIG`, not the caller's.
- Modify: `tests/codeo-command-go-done-serve.test.sh` — the two cases that set `DOCKER_CONFIG`, `expect_keychain_refusal`, and the new cases.
- Modify: `templates/containers/.devcontainer/codeo` — `keychain_refuse`, `go_keychain_gate`, `go_start_container`, the go and done help.
- Modify: `templates/containers/.devcontainer/codeo.1` — the `go` and `done` entries.
- Modify (rendered, by Task 5): `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers.manifest`.
- Modify: `.devcontainer/README.md`, `docs/troubleshooting.md`, `changelog.d/555.md`; `docs/setting-up.md` only if its `go`/`done` paragraph contradicts Task 4.
- Create: this plan, `docs/plans/2026-12-22-keychain-only-when-needed-555-round-2.md`.

```mermaid
flowchart TD
    A[go: home step] --> B{keychain locked?}
    B -- no --> Z[go on]
    B -- yes --> C{clone mode or sandbox?}
    C -- yes --> R1[refuse: go: home: claude / sbx]
    C -- no --> D["checking keychain... : home-launch.sh ping"]
    D -- "a service answers" --> E[init, verify]
    D -- "exit 3 or 127" --> F{Docker config reaches keychain?}
    F -- yes --> R1b[refuse: go: home: docker on this host]
    F -- no --> E
    E --> G[container step: home-launch.sh start]
    G -- "started on a host" --> Z2[done]
    G -- "exit 3 or 127: starts here" --> H{"locked and Docker config reaches keychain? (new)"}
    H -- yes --> R2["refuse: go: container: docker on this host; branch is pushed, retry with codeo issue"]
    H -- no --> I[codeo issue on this machine]
```

### Task 1: A fixture-only `DOCKER_CONFIG` (F1)

**Files:** Modify `tests/fixtures/codeo-command-lib.sh` (line 200), `tests/codeo-command-go-done-serve.test.sh` (`t_go_keychain_locked_container_honours_docker_config_env`, and the new case).

- [ ] **Step 1: Write the failing case.** In `tests/codeo-command-go-done-serve.test.sh`, add `t_go_keychain_locked_container_ignores_the_callers_docker_config`: `go_container_setup "$current"`, `go_locked`, `echo 3 >"$cm_dir/ping_rc"`, `go_docker_config '{"credsStore":"desktop"}'`, then `mkdir -p "$cm_dir/dc"` and `echo '{"credsStore":"pass"}' >"$cm_dir/dc/config.json"`, then `DOCKER_CONFIG="$cm_dir/dc" done_run go 5` and `expect_keychain_refusal "docker on this host"` (the HOME config reaches the keychain; the caller's value must not be read).
- [ ] **Step 2: Run it and see it fail.** `bash tests/run.sh codeo-command-go-done-serve` — expected: this case fails (the caller's `DOCKER_CONFIG` reaches the stubbed host and the run goes on).
- [ ] **Step 3: Change the fixture.** Line 200 of `tests/fixtures/codeo-command-lib.sh`: replace `${DOCKER_CONFIG:+DOCKER_CONFIG="$DOCKER_CONFIG"}` with `${CM_DOCKER_CONFIG:+DOCKER_CONFIG="$CM_DOCKER_CONFIG"}`. In `t_go_keychain_locked_container_honours_docker_config_env`, change both `DOCKER_CONFIG="$cm_dir/dc" done_run go 5` to `CM_DOCKER_CONFIG="$cm_dir/dc" done_run go 5`.
- [ ] **Step 4: Prove it.** `bash tests/run.sh codeo-command-go-done-serve` passes, and `DOCKER_CONFIG=/nonexistent-dc bash tests/run.sh codeo-command-go-done-serve` passes with the same result (before this task it printed 9 `FAIL` lines). `grep -rn 'DOCKER_CONFIG' tests/fixtures/codeo-command-lib.sh` shows only the `CM_DOCKER_CONFIG` form.
- [ ] **Step 5: Commit** the two test files: `test: keep the caller's DOCKER_CONFIG out of the codeo-command fixture`.

**Proof of done:** `DOCKER_CONFIG=/nonexistent-dc bash tests/run.sh codeo-command-go-done-serve` exits 0 and prints no `FAIL` line; `bash tests/run.sh codeo-command-go-done-serve` exits 0.

### Task 2: The gate refuses through `go_fail`, and `ping` shows a line (F4, F7)

**Files:** Modify `templates/containers/.devcontainer/codeo` (`keychain_refuse` ~line 4257, `go_keychain_gate` ~line 4296), `tests/codeo-command-go-done-serve.test.sh` (`expect_keychain_refusal`, line 696).

- [ ] **Step 1: Change the expectations first.** `expect_keychain_refusal` now builds `want="codeo: go: home: the login keychain is locked, and $1 reads it; unlock it, then run this again: security -v unlock-keychain ~/Library/Keychains/login.keychain-db"`, and asserts that the **last line** of `$cm_err` equals `$want` (`[[ "${cm_err##*$'\n'}" == "$want" ]]`), since the progress line `[1/7] home` settles as failed before it. Add two assertions: `$cm_err` contains `[1/7] home  failed` (the `prog_step_fail` line in a non-tty run), and the status is 1 with empty stdout as before.
  Add `t_go_keychain_locked_ping_shows_a_line`: a local-start setup (`go_container_setup`, `go_locked`, `echo 3 >"$cm_dir/ping_rc"`, `go_docker_config '{"auths":{"codeo.invalid":{}}}'`, `echo 3 >"$cm_dir/hl_rc"`) run as `CODEO_PROGRESS=1 done_run go 5`; assert `$cm_err` contains `checking keychain...`. Add the converse in `t_go_keychain_unlocked_makes_no_extra_call` (or a new case): with the keychain unlocked `$cm_err` does not contain `checking keychain...`.
- [ ] **Step 2: Run and see it fail.** `bash tests/run.sh codeo-command-go-done-serve` — expected: the refusal cases fail on the new prefix, and the line case fails.
- [ ] **Step 3: Change the template.** `keychain_refuse <who>` becomes `go_fail home "the login keychain is locked, and $1 reads it; unlock it, then run this again: security -v unlock-keychain ~/Library/Keychains/login.keychain-db"`; add a one-line helper `keychain_line <who>` that prints that sentence, so Task 3 shares it, and have `keychain_refuse` call `go_fail home "$(keychain_line "$1")"`. In `go_keychain_gate`, around `go_starts_here` only: `prog_transient_start "checking keychain..."`, run `go_starts_here` saving its status, `prog_transient_clear`, then decide (so the line is erased before a refusal prints).
- [ ] **Step 4: Render and prove.** `bash scripts/containers.sh --force`, then `bash tests/run.sh codeo-command-go-done-serve` passes. `bash tools/shellcheck.sh` exits 0.
- [ ] **Step 5: Commit** (`fix: settle the home step when the keychain refuses, and show the ping`).

**Proof of done:** `bash tests/run.sh codeo-command-go-done-serve` exits 0 with the new cases listed as run; `bash tools/shellcheck.sh` exits 0.

### Task 3: The fallback check in `go_start_container` (F2, Q9)

**Files:** Modify `templates/containers/.devcontainer/codeo` (`go_start_container`, ~line 4406), `tests/codeo-command-go-done-serve.test.sh`.

- [ ] **Step 1: Write the failing cases** (stubs: `ping_rc` is the status `home-launch.sh ping` gives, `hl_rc` the status of `start`):
  - `t_go_keychain_locked_fallback_after_a_ping_refuses_naming_docker`: `go_container_setup`, `go_locked`, `echo 0 >"$cm_dir/ping_rc"` (a pool host answered), `echo 3 >"$cm_dir/hl_rc"` (none usable), `go_docker_config '{"credsStore":"desktop"}'`, `done_run go 5`. Expect status 1, the last stderr line to start `codeo: go: container: the login keychain is locked, and docker on this host reads it; unlock it, then run this again: security -v unlock-keychain ~/Library/Keychains/login.keychain-db; the branch is pushed: retry with codeo issue 5 feat/5-x`, a call to `home-launch.sh start`, and **no** `codeo-container.sh issue` call.
  - The same with `hl_rc` 127 (the script vanishes between the calls).
  - `t_go_keychain_locked_fallback_with_a_credential_free_config_goes_on`: as above with `go_docker_config '{"credsStore":"pass"}'`: exit 0, `codeo-container.sh issue 5 feat/5-x` called.
  - `t_go_keychain_unlocked_fallback_makes_no_extra_security_call`: unlocked keychain, `hl_rc` 3: `security` is called once in the whole run (the gate's).
- [ ] **Step 2: Run and see them fail.** `bash tests/run.sh codeo-command-go-done-serve` — expected: the first two fail because `codeo-container.sh issue` is called.
- [ ] **Step 3: Change the template.** In `go_start_container`, just before the local `codeo issue` run (the `errf=$(mktemp)` after the `if [[ "$kind" == container ]]` block), add: `[[ "$kind" != container ]] || ! keychain_locked || ! docker_reaches_keychain || go_fail container "$(keychain_line "docker on this host"); the branch is pushed: retry with codeo ${issue_args[*]}"`. (`issue_args` is `issue <N> <branch>` plus flags, so the retry hint is the one the other container failures print.) Update the function's header comment.
- [ ] **Step 4: Render and prove.** `bash scripts/containers.sh --force`, then `bash tests/run.sh codeo-command-go-done-serve` and `bash tests/run.sh codeo-command` pass; `bash tools/shellcheck.sh` exits 0.
- [ ] **Step 5: Commit** (`fix: refuse a locked keychain on go's fallback to a local start`).

**Proof of done:** `bash tests/run.sh codeo-command-go-done-serve` and `bash tests/run.sh codeo-command` exit 0.

### Task 4: Help, man page, docs and changelog (F5, F6, F4, F2)

**Files:** Modify `templates/containers/.devcontainer/codeo` (go help ~lines 1043-1047 and the done help ~line 1108), `templates/containers/.devcontainer/codeo.1` (~lines 102 and 116), `.devcontainer/README.md`, `docs/troubleshooting.md`, `changelog.d/555.md`, `docs/setting-up.md` only if needed. No test; the proof is Task 5's render and suite (`tests/review-docs.test.sh` reads these pages).

- [ ] **Step 1: The help and `codeo.1`.** The go help says the line starts `codeo: go: home:`, that a start which falls back to this machine is checked again at the `container` step, and the done help says `codeo done` needs no keychain check, and that removing a sandbox (`done --sandbox`) runs `sbx`, which may need the keychain itself. Same text in `codeo.1`. (F6)
- [ ] **Step 2: `.devcontainer/README.md`.** In the flowchart add the fallback re-check node after `home-launch.sh start` exits 3 or 127 (the Mermaid above is the shape). In *The keychain over SSH on macOS*: the refusal is `codeo: go: home: …` (replace the parenthetical about the line's form); add one sentence: when the start falls back to this machine after the check passed, `go` checks again at the `container` step and stops there with the same sentence and `the branch is pushed: retry with codeo issue <N> <branch>`; add: `done --sandbox` removes a sandbox through `sbx`, which may read the keychain itself; the `ping` runs under `checking keychain...`. (F2, F4, F6, F7)
- [ ] **Step 3: `docs/troubleshooting.md`.** In the keychain entry (its Fix begins `Unlock the keychain with`), delete `, or run \`gh auth login --insecure-storage\` for \`gh\`'s token` (F5); the Symptom shows `codeo: go: home:` or `codeo: go: container:`; add the `done --sandbox` sentence. The `(49 entries)` count stays 49 (no entry is added). The `gh auth login --insecure-storage` text in the other entries (lines 42 and 108) stays: it is right there.
- [ ] **Step 4: `changelog.d/555.md`.** Extend its one bullet: `go` checks again before it starts a container on this machine after a service start fell through; the refusal is a `go` step failure. Keep `Config schema`, `Shared state` and `Safe to bump mid-workflow` lines as they are.
- [ ] **Step 5: Check `docs/setting-up.md` line 209** reads true after Task 3; edit only if it states the check happens once.
- [ ] **Step 6: Commit** (`docs: describe the fallback keychain check and the go step form`).

**Proof of done:** `grep -n 'insecure-storage' docs/troubleshooting.md` no longer shows the keychain entry; `bash tests/run.sh review-docs` exits 0 (run again in Task 5 after the render).

### Task 5: Render, stamp and the whole suite

**Files:** Modify `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers.manifest` (generated).

- [ ] **Step 1:** `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`.
- [ ] **Step 2: Prove.** `bash scripts/containers.sh --check` exits 0 (19 ok); `bash tools/man-embed.sh --check` exits 0; `bash tools/shellcheck.sh` exits 0; `bash tests/mac-check.sh` exits 0; `bash tests/run.sh` prints `all cases passed`; and `DOCKER_CONFIG=/nonexistent-dc bash tests/run.sh codeo-command-go-done-serve` exits 0.
- [ ] **Step 3: Commit** the generated files (`chore: re-stamp codeo and codeo.1`).

**Proof of done:** the five commands in Step 2 exit 0 and `bash tests/run.sh` prints `all cases passed`.

## Review Focus

- **`go_fail` inside the gate.** `go_fail` reads `go_step_tag`, which is `[1/7] home` at that point and is cleared when it fires; `expect_keychain_refusal` now sees a progress line before the refusal.
- **The fallback check runs for every local start, not only after a pool miss.** After a ping of exit 3 the gate already checked; the second `security` and `jq` run cost milliseconds and only on a locked Mac.
- **#556.** Same function, same manifest lines (Q11).
