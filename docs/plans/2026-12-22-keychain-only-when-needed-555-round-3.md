# `codeo go` keychain refusal, round 3: the container-step line, three stale passages and the footprint Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The refusal `codeo go` prints at the `container` step tells the engineer the one thing that works (unlock, then retry with `codeo issue`), three passages that say something untrue are corrected, and the footprint covers every file the branch changes.

**Architecture:** Rounds 1 and 2 (`docs/plans/2026-12-22-keychain-only-when-needed-555.md`, `…-555-round-2.md`) are built and unchanged. `/codeo:qc` round 2 found one blocking defect (F1: `docs/home-checkout.md`, corrected on the engineer's word after round 2's implement step, is outside round 2's footprint) and the engineer took four non-blocking findings (Q12): F2 (the container-step line says "run this again", which would mean `codeo go`, and a second `go` stops at the `branch` step), F4 (the README overstates how a `done` failure stops), F5 (a stale `cmd_go` comment) and F6 (a stale troubleshooting line). F3 (the fallback can name docker where `codeo issue` would refuse on a pool host first) and F7 (changelog clause order) are left.

**Tech Stack:** bash 3.2-safe shell (the template and its render), the shell test suite run by `bash tests/run.sh`, Markdown, roff.

**Spec:** issue #555, `.codeo/555/qc.md` round 2 (F1-F8), `.codeo/555/plan.md` (Q12 answered).

## Global Constraints

- **One source, rendered.** Code and man page are edited under `templates/containers/.devcontainer/` only; Task 3 runs `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force` once, after every template edit. Tasks 1 and 2 render with `bash scripts/containers.sh --force` before running tests (tests run the rendered `.devcontainer/codeo`).
- **The `home` step's line is unchanged.** `keychain_line` and the gate's refusal (`codeo: go: home: the login keychain is locked, and <who> reads it; unlock it, then run this again: security -v unlock-keychain ~/Library/Keychains/login.keychain-db`) stay as they are; only the `container` step's line changes.
- **The new `container` line (F2), exactly:** `codeo: go: container: the login keychain is locked, and docker on this host reads it; unlock it with security -v unlock-keychain ~/Library/Keychains/login.keychain-db; the branch is pushed: then retry with codeo <issue_args>`, where `<issue_args>` is `issue <N> <branch>` plus any `--sandbox`/`--container`/`--yes` flag, as `${issue_args[*]}` gives it for the other container failures. It has no "run this again".
- **Page style.** Present tense, no issue number, no "now", "no longer" or history in `docs/` and `.devcontainer/README.md`.
- **Not in this round.** F3 and F7 (Q12), F8 of round 1 (filed with `/codeo:issue`), the deferred round-1 and round-2 minors. `docs/home-checkout.md` needs no edit: its sentence was corrected after round 2's implement step and is right; round 3 only adds it to the footprint.
- **bash 3.2.** Nothing bash-4-only in the template.
- **Suite:** one suite, `shell` (`bash tests/run.sh`, no single-test filter; pass a file-name pattern). No invariants document, shared environment or `wiki` module; no task carries a lease marker. The lock's `host` is `container`: every task runs in this session's shell.
- **Coordination.** #556 changes the same function and manifest lines (Q11, proceed and coordinate); whichever merges second re-runs the three render commands.

## File Structure

- Modify: `templates/containers/.devcontainer/codeo` — the fallback `go_fail` in `go_start_container` (~line 4451) and the `cmd_go` header comment (~line 4477); the go help text (~line 1049) where it quotes the line.
- Modify: `templates/containers/.devcontainer/codeo.1` — the matching `go` entry, if it quotes the line.
- Modify (rendered, Task 3): `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers.manifest`.
- Modify: `tests/codeo-command-go-done-serve.test.sh` — the two cases that assert the `container` line (~lines 795 and 836).
- Modify: `.devcontainer/README.md` (the `codeo go`/`done` paragraphs: the container-step line and the `done` sentence), `docs/troubleshooting.md` (line 77 and the keychain entry's container line).
- Already changed, no edit here: `docs/home-checkout.md`.

### Task 1: The container-step line (F2)

**Files:** Modify `tests/codeo-command-go-done-serve.test.sh` (~lines 795, 836), `templates/containers/.devcontainer/codeo` (~line 4451).

- [ ] **Step 1: Change the expectations first.** In the two cases whose last stderr line starts `codeo: go: container: the login keychain is locked, and docker on this host reads it; unlock it, then run this again: …`, replace the want with the exact line above (for the cases' `issue 5 feat/5-x`: `…unlock it with security -v unlock-keychain ~/Library/Keychains/login.keychain-db; the branch is pushed: then retry with codeo issue 5 feat/5-x`). Add to one of them `[[ "$cm_err" != *"run this again"* ]] || fail "…"` for the container line only (the `home` step's line keeps it).
- [ ] **Step 2: Run and see them fail.** `bash tests/run.sh codeo-command-go-done-serve` — expected: the two cases fail on the old wording.
- [ ] **Step 3: Change the template.** Replace the fallback `go_fail container "$(keychain_line "docker on this host"); the branch is pushed: retry with codeo ${issue_args[*]}"` with a `go_fail container` whose text is the sentence above, built inline (do not change `keychain_line`, which the gate uses). Update the comment above it if it names the old form.
- [ ] **Step 4: Render and prove.** `bash scripts/containers.sh --force`, then `bash tests/run.sh codeo-command-go-done-serve` and `bash tests/run.sh codeo-command` pass; `bash tools/shellcheck.sh` exits 0.
- [ ] **Step 5: Commit** (`fix: word the container-step keychain refusal as an unlock-then-issue retry`).

**Proof of done:** `bash tests/run.sh codeo-command-go-done-serve` and `bash tests/run.sh codeo-command` exit 0; `bash tools/shellcheck.sh` exits 0.

### Task 2: The stale passages and the docs that quote the line (F2, F4, F5, F6)

**Files:** Modify `templates/containers/.devcontainer/codeo` (header comment ~line 4477; help text ~line 1049), `templates/containers/.devcontainer/codeo.1`, `.devcontainer/README.md`, `docs/troubleshooting.md`. No test; the proof is Task 3's render and suite.

- [ ] **Step 1: F5.** The `cmd_go` header comment's "in steps (keychain, home, branch, board, leases, init, verify, container)" becomes "in steps (home, branch, board, leases, init, verify, container)".
- [ ] **Step 2: F2 in the docs.** Every place that quotes the `container`-step form (`grep -n 'go: container: .*docker on this host\|retry with codeo issue <N> <branch>' templates/containers/.devcontainer/codeo templates/containers/.devcontainer/codeo.1 .devcontainer/README.md docs/troubleshooting.md`) says the new form: the line ends `…unlock it with security -v unlock-keychain …; the branch is pushed: then retry with codeo issue <N> <branch>`, and the pages say that after the unlock the retry is `codeo issue <N> <branch>`, not `codeo go`, because the branch is already pushed.
- [ ] **Step 3: F6.** `docs/troubleshooting.md` line 77: "On macOS the refusal comes before the keychain check." becomes "On macOS the refusal comes before the home is picked."
- [ ] **Step 4: F4.** `.devcontainer/README.md`, the `codeo done <N>` paragraph: replace "and a failure stops it at `prove` with that tool's line, before anything is removed" with what `cmd_done` does. Read `cmd_done` first (`templates/containers/.devcontainer/codeo`, from the line `cmd_done() {`): the `git fetch` in the home, then `cleanup.sh prove`, then `codeo rm`, then the record. The sentence says that a failed fetch or a failed proof stops `done` before anything is removed, and names which line it prints (a fetch failure prints `done: could not fetch in <clone>; nothing removed`; a failed proof names the first check that failed and removes nothing), and that the record that follows the removal only warns when it fails. Keep present tense; do not add claims the code does not make.
- [ ] **Step 5: Commit** (`docs: correct the container-step line, the done failure sentence and two stale passages`).

**Proof of done:** `grep -n 'run this again' .devcontainer/README.md docs/troubleshooting.md` shows only the `home`-step forms; `grep -n 'before the keychain check' docs/troubleshooting.md` prints nothing; `bash tests/run.sh review-docs` exits 0 (run again in Task 3 after the render).

### Task 3: Render, stamp and the whole suite

**Files:** Modify `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers.manifest` (generated), and whatever else `git status` shows the render changed.

- [ ] **Step 1:** `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`.
- [ ] **Step 2: Prove.** `bash scripts/containers.sh --check` exits 0 with 19 `ok`; `bash tools/man-embed.sh --check` exits 0; `bash tools/shellcheck.sh` exits 0; `bash tests/mac-check.sh` exits 0; `bash tests/run.sh` prints `all cases passed`; `DOCKER_CONFIG=/nonexistent-dc bash tests/run.sh codeo-command-go-done-serve` exits 0. Keep the real tails.
- [ ] **Step 3: Commit** the generated files (`chore: re-stamp codeo and codeo.1`).

**Proof of done:** the six commands in Step 2 exit 0 and `bash tests/run.sh` prints `all cases passed`.

## Review Focus

- **Only the container-step line changes.** The gate's `home` line, `keychain_line` and every `home` test stay as they are.
- **The `done` sentence is read against `cmd_done`, not against the old text.**
- **The footprint** gains `docs/home-checkout.md`; `overlap.sh --outside 555` prints nothing after it.
