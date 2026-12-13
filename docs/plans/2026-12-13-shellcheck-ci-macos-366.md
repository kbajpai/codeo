# Shellcheck gate and macOS portability job Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every pull request and push to `main` runs shellcheck over all shipped shell scripts and fails on warnings, and a separate `macos` CI job runs the portability suites on macOS.

**Architecture:** One script, `tools/shellcheck.sh`, owns the scope (which files) and the flags, so CI, `bash tests/run.sh` and a developer all run the same gate. CI gets a `shellcheck` job (pinned 0.11.0, SHA-256 checked) that the existing required `tests` aggregator waits on, so no new required check name appears. A top-level `macos` job runs `tests/mac-check.sh` under Homebrew bash and is not part of the aggregator.

**Tech Stack:** bash, shellcheck 0.11.0, GitHub Actions (`ubuntu-latest`, `macos-latest`).

**Spec:** issue #366 and `.codeo/366/plan.md` (Q1-Q7 answered). No separate reference doc: the decisions are small and are recorded in `CONTRIBUTING.md` (Task 7).

## Global Constraints

- **Scope (Q1).** `scripts/`, `lib/`, `hooks/`, `tools/`, `install.sh`, `.devcontainer/`, `.sbx/`, `templates/containers/`: every tracked file there whose name ends `.sh` or whose first line is a bash or sh shebang (this takes in the extensionless `codeo` in `.devcontainer/` and in `templates/containers/.devcontainer/`). Not in scope: `tests/` (follow-up issue, below), `examples/`, `.claude/hooks/` (a dev-only helper), non-shell files such as `hooks/hooks.json` and `lib/clock.jq`.
- **Severity (Q3).** `shellcheck --severity=warning`: errors and warnings fail; `info` and `style` do not. `external-sources=true` goes in `.shellcheckrc`, so no `-x` flag and the result does not depend on the working directory.
- **SC1007 (Q2).** Disabled once in `.shellcheckrc`, with a comment giving the reason (`local a= b=` and `CDPATH= cd` are deliberate empty assignments). The one-time scan of all 108 hits found none that is a typo: each is `local`/plain `a= b= c=` lists or `CDPATH= cd`. Every other warning is fixed, or given an inline `# shellcheck disable=SCnnnn # <reason>` where the code is right and the tool is wrong.
- **Pin (Q5).** shellcheck 0.11.0. Linux x86_64 tarball SHA-256 `8c3be12b05d5c177a04c29e3c78ce89ac86f1595681cab149b65b97c4e227198` (read from the `v0.11.0` release asset `shellcheck-v0.11.0.linux.x86_64.tar.xz` on 2026-12-13). `tests/shellcheck.test.sh` runs the gate only when the installed shellcheck reports exactly the pinned version and otherwise prints a skip note and passes, so the shard jobs and the macOS job (older or newer shellcheck) cannot disagree with the pin.
- **Required checks (Q4, Q6).** No new required check name: `.github/rulesets/main-checks.json`, `ci.requiredChecks` and `docs/setting-up.md` are untouched. The `tests` aggregator gains `shellcheck` in `needs`. The `macos` job is not in the aggregator and has no `continue-on-error`.
- **Templates.** The five template scripts that carry findings are managed container files. Editing one requires, in this order, `bash tools/man-embed.sh` (the `codeo` template carries the man page), `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`; `tests/template-manifest.test.sh` and `tests/containers.test.sh` fail otherwise. Edit the template, never only the rendered `.devcontainer/` copy.
- **No behavior change.** A fix for a warning must not change what a script does. Delete an unused assignment only when the right-hand side has no side effect; a `read` field that is discarded becomes `_`.
- **Plain bash** (`CONTRIBUTING.md`): no python in any committed file. The new script runs under the bash 4.3+ the repository already requires.
- **Documentation.** One page moves: `CONTRIBUTING.md` (new `## Shellcheck and the macOS job` section, Task 7). No wiki pages (no `wiki` module), no other `docs/` page describes a CI job.
- **Order.** There is no shared environment (no `Needs lease:` task); every task is proved in this checkout.
- **Not provable here.** Nothing in this session can run macOS. The `macos` job's first real result is its run on this branch's pull request. If a listed suite fails there for a reason outside this issue, it leaves the list in `tests/mac-check.sh` and is filed through `/codeo:issue` (Q7); `/codeo:close` routes that back to `/codeo:implement`. A failure that is this change's own is fixed here.
- **Follow-up.** The shellcheck gate for `tests/` (178 warnings at 0.11.0) is a separate issue, to be filed with `/codeo:issue` from the home checkout (this checkout's role refuses `/codeo:issue`). It is recorded in `plan.md`'s `## Notes`.

## Review Focus

- A file with no `.sh` name and a bash shebang (`.devcontainer/codeo`) is in scope; a tracked `.json` or `.jq` file in a scope directory is not. (Task 1)
- A new shell file added under a scope directory is picked up with no list to edit. (Task 1)
- `shellcheck` absent or at another version: the test says it skipped, and passes; the CI job never skips. (Tasks 1, 4)
- A warning in a scope file makes `tools/shellcheck.sh` exit 1 and name the file and line. (Task 1)
- `/bin/bash` on a Linux runner is not 3.2: `mac-check.sh`'s syntax check must pass on any bash and still catch a bash-4-only construct under 3.2 on macOS. (Task 6)
- Each pattern in `mac-check.sh` selects at least one test file, so a rename cannot silently turn a suite into "ran nothing, ok". (Task 6)

```mermaid
flowchart LR
    PR[pull request / push to main] --> C[containers]
    PR --> S[shard 1-6]
    PR --> L[shellcheck: pinned 0.11.0<br/>bash tools/shellcheck.sh]
    PR --> M[macos: brew bash<br/>bash tests/mac-check.sh]
    C --> T[tests: required check]
    S --> T
    L --> T
    M -. visible, not required .-> X[ ]
```

## File Structure

| File | Change | Responsibility |
|---|---|---|
| `tools/shellcheck.sh` | create | scope, flags, pin; `--list`, `--pin`, `[file...]` |
| `.shellcheckrc` | create | `external-sources=true`, `disable=SC1007` with the reason |
| `tests/shellcheck.test.sh` | create | the scope and gate cases; skips off-pin |
| `tests/ci-workflow.test.sh` | modify | cases for the aggregator, `shellcheck` job and `macos` job |
| `.github/workflows/ci.yml` | modify | `shellcheck` and `macos` jobs; `tests` aggregator `needs` |
| `tests/mac-check.sh` | modify | `/bin/bash -n` check on host scripts, the full suite list |
| `scripts/doctor.sh`, `dossier-check.sh`, `inflight.sh`, `intake.sh`, `scope.sh`; `tools/changelog.sh`, `release.sh`; `lib/container-stamp.sh` | modify | fix the warnings |
| `templates/containers/.devcontainer/{codeo,codeo-host.sh,codeo-pool.sh,codeo-serve.sh,codeo-track.sh}`, `templates/containers.manifest`, and the five rendered `.devcontainer/` copies | modify | fix the warnings; restamp; re-render |
| `CONTRIBUTING.md`, `changelog.d/366.md` | modify, create | documentation |

---

### Task 1: The scope script, its config and its tests

**Files:**
- Create: `tools/shellcheck.sh`, `.shellcheckrc`, `tests/shellcheck.test.sh`

**Interfaces:**
- Produces: `bash tools/shellcheck.sh` (no arguments: run shellcheck over the scope; exit 0 clean, 1 findings, 2 usage error or shellcheck not installed); `bash tools/shellcheck.sh --list` (the scope, one repo-relative path per line, sorted, from the repository root whatever the working directory); `bash tools/shellcheck.sh --pin` (prints `0.11.0`); `bash tools/shellcheck.sh <file>...` (run the same gate over exactly those files, for the fix tasks and the tests).
- Produces: `tests/shellcheck.test.sh`, in the repository's case-function style (`cases=( ... )`, `FAIL <case>: <detail>`, ends `all cases passed`).

- [ ] **Step 1: Write the failing test file `tests/shellcheck.test.sh`** with these cases (follow `tests/ci-workflow.test.sh` for the header, `fail`, and the `cases` loop):
  - `scope_lists_each_kind_of_shipped_shell_file`: `--list` contains `scripts/lock.sh`, `lib/container-stamp.sh`, `hooks/home-guard.sh`, `tools/release.sh`, `install.sh`, `.devcontainer/codeo`, `.devcontainer/scripts/home-launch.sh`, `.sbx/codeo-sandbox.sh`, `templates/containers/.devcontainer/codeo-serve.sh`.
  - `scope_leaves_out_tests_examples_and_non_shell_files`: `--list` has no line starting `tests/`, `examples/` or `.claude/`, and none of `hooks/hooks.json`, `lib/clock.jq`, `lib/config-keys.tsv`.
  - `scope_holds_every_tracked_shell_file_under_the_roots`: derive the expected set independently with `git ls-files` over the eight roots (name ends `.sh`, or `head -n1` matches `^#!.*(bash|sh)`), and require `--list` to equal it.
  - `shellcheckrc_disables_exactly_sc1007_with_a_reason`: `.shellcheckrc` has one `disable=` line, `disable=SC1007`, and the line above it is a comment; it also has `external-sources=true`.
  - `pin_is_printed`: `--pin` prints `0.11.0`.
  - `a_warning_fails_the_gate_and_a_clean_file_passes` (skips off-pin): write two files into a `mktemp -d` scratch directory, one `#!/usr/bin/env bash` with an unused assignment `unused=1` (SC2034, a warning), one `#!/usr/bin/env bash` with `echo ok`; `bash tools/shellcheck.sh <scratch>/bad.sh` exits 1 and its output names `bad.sh`; the clean one exits 0.
  - The skip rule is one function, `at_pin`, true when `shellcheck --version` prints `version: 0.11.0`; when false the case prints `shellcheck test: skipped (shellcheck <version or "not installed"> is not the pinned 0.11.0)` and returns.
- [ ] **Step 2: Run it and see it fail.**
  Run: `bash tests/shellcheck.test.sh`
  Expected: FAIL lines for every case (`tools/shellcheck.sh` does not exist), exit 1.
- [ ] **Step 3: Implement `tools/shellcheck.sh`** with the interface above. The scope is built from `git ls-files -- <eight roots>`, keeping a path when its name ends `.sh` or its first line is a shebang naming bash or sh, and dropping nothing else. It runs `shellcheck --severity=warning --format=gcc` on the files from the repository root (so `.shellcheckrc` is found), prints shellcheck's output, and exits with its status; a missing `shellcheck` prints `shellcheck: not installed` on stderr and exits 2. A header comment states the usage and exit codes in the style of `tools/rulesets.sh`.
- [ ] **Step 4: Create `.shellcheckrc`:** a comment saying the empty multi-assignments `local a= b=` and `CDPATH= cd` are deliberate, then `disable=SC1007`, then `external-sources=true`.
- [ ] **Step 5: Run the test.**
  Run: `bash tests/shellcheck.test.sh`
  Expected: `all cases passed`. (The `a_warning_fails…` case runs here because the dev container has 0.11.0.)
- [ ] **Step 6: Commit** `tools/shellcheck.sh .shellcheckrc tests/shellcheck.test.sh`: `feat: add tools/shellcheck.sh and its scope tests (#366)`.

**Proof of done:** `bash tests/shellcheck.test.sh` prints `all cases passed`.

---

### Task 2: Fix the warnings in the non-template scripts

**Files:**
- Modify: `scripts/doctor.sh`, `scripts/dossier-check.sh`, `scripts/inflight.sh`, `scripts/intake.sh`, `scripts/scope.sh`, `tools/changelog.sh`, `tools/release.sh`, `lib/container-stamp.sh`

**Interfaces:** none. Behavior of every script is unchanged.

The findings (shellcheck 0.11.0, `--severity=warning`, after SC1007 is disabled), and the intended fix for each:

| Where | Code | Fix |
|---|---|---|
| `lib/container-stamp.sh:1` | SC2148 | add `# shellcheck shell=bash` as the first line (the file is sourced and has no shebang); `codeo_template_stamp` reads the stamp from the first three lines of the *templates*, not this file, so nothing else moves |
| `scripts/doctor.sh:575-577, 724-730, 753` | SC2178, SC2128 | a variable is an array in one place and a string in another; give the string its own name at each reuse |
| `scripts/dossier-check.sh:228` | SC1087 | `$step[[:space:]]` → `${step}[[:space:]]` |
| `scripts/dossier-check.sh:857` | SC2034 | `f` unused: drop it, or `_` if it is a discarded `read` field |
| `scripts/inflight.sh:142` | SC1010 | `then` is used as a variable name; rename it (`before`) at its assignment and every use |
| `scripts/intake.sh:639, 693, 723, 1392` | SC2100 | `fetch_mode=stale-ok` and the like are read as arithmetic; quote the value |
| `scripts/scope.sh:162` | SC2154 | `skip_res` referenced, never assigned in the file: find where it is set. If it is a real bug, fix it and add a case to the matching suite; if it is set by `eval` or a sourced file, give it an initial `skip_res=()` where it belongs |
| `tools/changelog.sh:69`, `tools/release.sh:391` | SC2034 | unused `safe`, `keep`: delete, or inline-disable with the reason if a later `eval`/`source` reads it |

- [ ] **Step 1: Prove the failure.**
  Run: `bash tools/shellcheck.sh scripts/doctor.sh scripts/dossier-check.sh scripts/inflight.sh scripts/intake.sh scripts/scope.sh tools/changelog.sh tools/release.sh lib/container-stamp.sh`
  Expected: exit 1, listing the findings in the table (18 lines).
- [ ] **Step 2: Fix each row as above.** One commit per script keeps a regression easy to find.
- [ ] **Step 3: Prove the gate is clean on these files.**
  Run: the same command. Expected: exit 0, no output.
- [ ] **Step 4: Prove nothing moved.**
  Run: `bash tests/run.sh doctor && bash tests/run.sh dossier-check && bash tests/run.sh inflight && bash tests/run.sh intake && bash tests/run.sh scope && bash tests/run.sh changelog && bash tests/run.sh release && bash tests/run.sh container-stamp`
  Expected: every run ends `all cases passed`.
- [ ] **Step 5: Commit** the eight files: `fix: clear the shellcheck warnings in scripts, tools and lib (#366)`.

**Proof of done:** the Step 3 command exits 0, and the Step 4 command exits 0.

---

### Task 3: Fix the warnings in the container templates and re-render

**Files:**
- Modify: `templates/containers/.devcontainer/codeo`, `codeo-host.sh`, `codeo-pool.sh`, `codeo-serve.sh`, `codeo-track.sh`; then (generated) `templates/containers.manifest` and the five `.devcontainer/` copies

**Interfaces:** none. The user-visible commands do not change.

| Where (line numbers are the same in template and copy) | Code | Fix |
|---|---|---|
| `codeo:103, 910, 1899` | SC2088 | a `~` inside quotes that is meant literally (it is printed in a message or compared as text): keep it and add `# shellcheck disable=SC2088 # <the reason: the text is shown or matched, not expanded>` on the line above; if the value is meant to be expanded, use `$HOME` |
| `codeo:1002` | SC2190 | `found+=("$b")` on a name that is also declared associative; use the name that matches its use |
| `codeo:1279` | SC1090 | `source` of a computed path: add `# shellcheck source=/dev/null` |
| `codeo:2990` | SC1010 | the word `done` passed as an argument to `need_not_worker`: quote it |
| `codeo-host.sh:332`, `codeo-pool.sh:401, 465`, `codeo-serve.sh:447`, `codeo-track.sh:444, 515` | SC2034 | unused `e1`, `eu`, `u2`, `mine`, `eff_status`, `rm`: a discarded `read` field becomes `_`; a dead assignment is deleted |
| `codeo-serve.sh:260` | SC2155 | `local x=$(…)` masks the exit status: declare, then assign (two places on the line) |

- [ ] **Step 1: Prove the failure.**
  Run: `bash tools/shellcheck.sh templates/containers/.devcontainer/codeo templates/containers/.devcontainer/codeo-host.sh templates/containers/.devcontainer/codeo-pool.sh templates/containers/.devcontainer/codeo-serve.sh templates/containers/.devcontainer/codeo-track.sh`
  Expected: exit 1, 14 findings.
- [ ] **Step 2: Fix each row in the templates.**
- [ ] **Step 3: Restamp and re-render**, in the order the repository requires: `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`.
- [ ] **Step 4: Prove the gate on templates and copies.**
  Run: `bash tools/shellcheck.sh templates/containers/.devcontainer/codeo templates/containers/.devcontainer/codeo-host.sh templates/containers/.devcontainer/codeo-pool.sh templates/containers/.devcontainer/codeo-serve.sh templates/containers/.devcontainer/codeo-track.sh .devcontainer/codeo .devcontainer/codeo-host.sh .devcontainer/codeo-pool.sh .devcontainer/codeo-serve.sh .devcontainer/codeo-track.sh`
  Expected: exit 0, no output.
- [ ] **Step 5: Prove the copies match and the suites hold.**
  Run: `bash scripts/containers.sh --check && bash tests/run.sh template-manifest && bash tests/run.sh containers && bash tests/run.sh man-embed && bash tests/run.sh codeo-command && bash tests/run.sh serve && bash tests/run.sh host && bash tests/run.sh cmd-mode`
  Expected: `--check` exits 0 and every run ends `all cases passed`.
- [ ] **Step 6: Commit** the templates, the manifest and the rendered copies together: `fix: clear the shellcheck warnings in the container templates (#366)`.

**Proof of done:** Step 4's command exits 0 and Step 5's command exits 0.

---

### Task 4: Make a clean scope part of `bash tests/run.sh`

**Files:**
- Modify: `tests/shellcheck.test.sh`

**Interfaces:**
- Consumes: Task 1's `tools/shellcheck.sh` and `at_pin` skip rule; Tasks 2-3's fixes.

- [ ] **Step 1: Write the failing case** `shipped_scripts_are_shellcheck_clean` (skips off-pin): `bash tools/shellcheck.sh` exits 0; on failure the case prints the first 20 lines of its output.
- [ ] **Step 2: Run it.** `bash tests/shellcheck.test.sh` — expected `all cases passed` because Tasks 2-3 already cleared the scope. To prove the case can fail, temporarily add `unused=1` after the shebang of `lib/machine.sh`, run it, expect `FAIL shipped_scripts_are_shellcheck_clean` and exit 1, then revert with `git checkout lib/machine.sh`.
- [ ] **Step 3: Confirm the file runs in the suite.**
  Run: `bash tests/run.sh --list shellcheck`
  Expected: prints `shellcheck.test.sh`'s path.
- [ ] **Step 4: Commit:** `test: fail the suite on a shellcheck warning in a shipped script (#366)`.

**Proof of done:** `bash tests/run.sh shellcheck` ends `all cases passed`, and `bash tools/shellcheck.sh` exits 0 with no output.

---

### Task 5: The `shellcheck` CI job and the aggregator

**Files:**
- Modify: `.github/workflows/ci.yml`, `tests/ci-workflow.test.sh`

**Interfaces:**
- Consumes: `bash tools/shellcheck.sh`, `bash tools/shellcheck.sh --pin`.
- Produces: job id `shellcheck` in `ci.yml`; `tests` now has `needs: [containers, shard, shellcheck]`.

- [ ] **Step 1: Update `tests/ci-workflow.test.sh` first (failing).**
  - `tests_job_is_an_aggregator_that_always_runs` now expects `needs: [containers, shard, shellcheck]`.
  - `tests_job_requires_every_result_to_be_success` also expects `needs.shellcheck.result` and `"$SHELLCHECK" == success`.
  - New `shellcheck_job_runs_the_pinned_release_with_a_checksum`: the `shellcheck` job runs on `ubuntu-latest`; sets `SHELLCHECK_VERSION` equal to `bash tools/shellcheck.sh --pin`; has a `sha256sum -c` line and an `SHELLCHECK_SHA256` value of 64 hex digits; runs `bash tools/shellcheck.sh`; has no `continue-on-error`.
  - New `ruleset_requires_no_new_check`: `main-checks.json` requires exactly `tests` and `qc-verdict`.
- [ ] **Step 2: Run it and see it fail.**
  Run: `bash tests/ci-workflow.test.sh`
  Expected: FAIL for the two changed cases and the new `shellcheck_job_…` case.
- [ ] **Step 3: Edit `.github/workflows/ci.yml`.** Add the job `shellcheck` (a comment above it, like the other jobs): `actions/checkout@v7`; a step that downloads `shellcheck-v${SHELLCHECK_VERSION}.linux.x86_64.tar.xz` from the `koalaman/shellcheck` release with `curl -fsSL`, checks it with `echo "$SHELLCHECK_SHA256  <file>" | sha256sum -c -`, extracts it and appends its directory to `$GITHUB_PATH`, with `SHELLCHECK_VERSION: 0.11.0` and `SHELLCHECK_SHA256: 8c3be12b05d5c177a04c29e3c78ce89ac86f1595681cab149b65b97c4e227198` in the step's `env`; a step `run: bash tools/shellcheck.sh`. In `tests`: `needs: [containers, shard, shellcheck]`, a `SHELLCHECK: ${{ needs.shellcheck.result }}` env, the echo line and the test line extended with `&& "$SHELLCHECK" == success`; update the comment above `tests`.
- [ ] **Step 4: Run the tests.**
  Run: `bash tests/ci-workflow.test.sh`
  Expected: `all cases passed`.
- [ ] **Step 5: Check the workflow parses.**
  Run: `actionlint .github/workflows/ci.yml` where `actionlint` is installed.
  Expected: no output, exit 0. Where it is not installed (it is not in the dev container), the structural cases of Step 4 are the check and the first CI run on the pull request is the YAML proof.
- [ ] **Step 6: Commit:** `ci: run shellcheck 0.11.0 on every pull request and push, required through tests (#366)`.

**Proof of done:** `bash tests/ci-workflow.test.sh` ends `all cases passed`.

---

### Task 6: The `macos` job and `tests/mac-check.sh`

**Files:**
- Modify: `.github/workflows/ci.yml`, `tests/mac-check.sh`, `tests/ci-workflow.test.sh`

**Interfaces:**
- Produces: job id `macos`; `tests/mac-check.sh` runs, in order, `/bin/bash -n` on `.devcontainer/codeo-serve.sh`, `.devcontainer/codeo-pool.sh`, `.devcontainer/scripts/home-launch.sh`, `.devcontainer/codeo-container.sh` (the four scripts macOS runs under stock bash 3.2: the three `tests/serve-portable.test.sh` lists plus the one `tests/cmd-mode.test.sh` scans), then the suites by `tests/run.sh` pattern: `gnu-free inflight intake qc-verdict dossier-check release portable-time serve-portable cmd-mode host.test install.test`. It prints `mac-check: <pattern> ok` or `FAILED` per entry and exits 1 if any failed, as today.

- [ ] **Step 1: Write the failing cases in `tests/ci-workflow.test.sh`:**
  - `macos_job_is_outside_the_aggregator`: a job `macos` with `runs-on: macos-latest`, not named in `tests`'s `needs`, no `continue-on-error`, a `timeout-minutes`, a step that installs bash with `brew install bash` and appends `$(brew --prefix)/bin` to `$GITHUB_PATH`, a step that fails unless `bash` is 4.3 or later, and a step running `bash tests/mac-check.sh`.
  - `mac_check_patterns_each_select_a_test_file`: for each pattern in `tests/mac-check.sh`'s `for pattern in …` line, `bash tests/run.sh --list <pattern>` prints at least one path.
  - `mac_check_checks_host_scripts_with_bin_bash_first`: `tests/mac-check.sh` contains `/bin/bash -n` for each of the four scripts above, before the `for pattern` loop.
- [ ] **Step 2: Run and see it fail.**
  Run: `bash tests/ci-workflow.test.sh`
  Expected: FAIL for the three new cases.
- [ ] **Step 3: Edit `tests/mac-check.sh`:** add the `/bin/bash -n` loop (a failure sets `failed=1` and prints `mac-check: bash -n <file> FAILED`), print `/bin/bash --version | head -1` beside the toolchain lines, and extend the pattern list. Update the header comment: it no longer covers only #365.
- [ ] **Step 4: Edit `.github/workflows/ci.yml`:** add the job `macos` with a comment saying it is deliberately not part of `tests`: `runs-on: macos-latest`, `timeout-minutes: 30`, `actions/checkout@v7`, `brew install bash` plus `brew install flock` when `flock` is absent, `echo "$(brew --prefix)/bin" >> "$GITHUB_PATH"`, a version-check step (`bash -c '((BASH_VERSINFO[0] > 4 || (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] >= 3)))'`), then `bash tests/mac-check.sh`.
- [ ] **Step 5: Run the tests, and the new `mac-check.sh` here.**
  Run: `bash tests/ci-workflow.test.sh && bash tests/mac-check.sh`
  Expected: `all cases passed`, then `mac-check: <pattern> ok` for all eleven patterns and the four `bash -n` lines, exit 0. (This runs the same suites on Linux, which proves the list and the script, not macOS.)
- [ ] **Step 6: Commit:** `ci: add a macos portability job outside the required checks (#366)`.

**Proof of done:** `bash tests/ci-workflow.test.sh` ends `all cases passed` and `bash tests/mac-check.sh` exits 0.

---

### Task 7: Document it

**Files:**
- Modify: `CONTRIBUTING.md`
- Create: `changelog.d/366.md`

- [ ] **Step 1: In `CONTRIBUTING.md`, after `## Tests`, add `## Shellcheck and the macOS job`:** what the gate covers (the scope list above and what is out), `bash tools/shellcheck.sh [--list | --pin | <file>...]`, `--severity=warning`, the SC1007 disable and its reason, the pinned 0.11.0 and why the local test skips off-pin, how to add an inline disable (`# shellcheck disable=SCnnnn # reason`), that `shellcheck` is part of the required `tests` check, that the `macos` job runs `bash tests/mac-check.sh`, is visible but not required, and that a suite that fails there for an outside reason is removed from `mac-check.sh` and filed as its own issue.
- [ ] **Step 2: Write `changelog.d/366.md`:** header lines `Config schema: unchanged`, `Shared state: none`, `Safe to bump mid-workflow: yes`, a blank line, then one bullet: CI now runs shellcheck on every shipped script and a macOS portability job, and the scripts' shellcheck warnings are fixed; no change for users of codeo.
- [ ] **Step 3: Check.**
  Run: `bash tests/run.sh changelog && bash tests/run.sh links && bash tools/changelog.sh cat`
  Expected: both runs end `all cases passed`, and `cat` prints the new bullet.
- [ ] **Step 4: Commit:** `docs: describe the shellcheck gate and the macOS job (#366)`.

**Proof of done:** the Step 3 command exits 0.

---

### Task 8: The whole suite

**Files:** none.

- [ ] **Step 1: Run everything.**
  Run: `bash scripts/containers.sh --check && bash tools/shellcheck.sh && bash tests/run.sh`
  Expected: `--check` exits 0, `tools/shellcheck.sh` prints nothing and exits 0, `tests/run.sh` ends with every file passing and exit 0.

**Proof of done:** the Step 1 command exits 0.

---

## Self-review

- Acceptance criterion 1 (CI runs shellcheck and fails on warnings): Tasks 1, 5. Criterion 2 (scope clean): Tasks 2-4. Criterion 3 (`macos-latest` job passes on `main`): Task 6 builds it; the pass on `main` is proved by its run on the pull request and on `main` after the merge (Global Constraints, "Not provable here"). Criterion 4: Task 8.
- Requirement "keep `ci.requiredChecks` and `docs/` aligned if a new required check name is introduced": none is introduced (Q4); Task 5 pins that with `ruleset_requires_no_new_check`.
- Names used across tasks: `tools/shellcheck.sh` with `--list`, `--pin`, `<file>...`; job ids `shellcheck` and `macos`; `at_pin`; `tests/mac-check.sh`. Consistent.
