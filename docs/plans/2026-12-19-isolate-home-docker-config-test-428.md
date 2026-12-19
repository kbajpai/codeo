# Pin the isolation of the credential-free Docker config case Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A committed test proves that `t_install_macos_writes_a_credential_free_docker_config` gives the same result on a machine whose `HOME` and `CODEO_HOST_ROOT` hold Docker CLI plugin directories, so dropping the case's own isolation fails the suite in CI instead of only on a Mac with Docker Desktop.

**Architecture:** The isolation #428 asks for already exists: PR #460 (`f9532ee`) made the case run `serve install` under `HOME="$scratch/nohome" CODEO_HOST_ROOT="$scratch/noroot"` and it still asserts exactly `{"auths":{"codeo.invalid":{}}}`. What is missing is the proof the first acceptance criterion names. One new case in `tests/serve.test.sh` exports a polluted `HOME` and `CODEO_HOST_ROOT` (fake directories created under the scratch directory) and calls the existing case in that environment. A control inside the new case runs a plain `inst install` in the same environment and requires the plugin directories to appear in the config, so the pollution is shown to be real and the guard cannot pass for the wrong reason. The second criterion (the case fails when a credential is written) is shown once during implementation and recorded in `implement.md`; nothing for it is committed (Q2 answer a).

**Tech Stack:** bash 3.2-compatible test code (`tests/serve.test.sh`, run by `tests/run.sh`).

**Spec:** issue #428 and `.codeo/428/plan.md` (Q1-Q2 answered). No reference doc: the change is one test case.

## Global Constraints

- **Test code only (Q1 a).** `.devcontainer/codeo-serve.sh` is read, never changed, apart from the one temporary edit in Task 2, which is reverted before the commit. The existing case and its asserted bytes stay exactly as they are.
- **Bash 3.2 for test code that runs on a Mac.** `tests/serve.test.sh` is re-run by `tests/serve-portable.test.sh` and the `macos` CI job: no `mapfile`, `declare -A`, `${var,,}`.
- **The suite has no single-test filter** (`shell`: `bash tests/run.sh`). The narrow proof for a task is the file's own runner, `bash tests/serve.test.sh`, which runs every case in it (about 80 s); Task 3 ends with the whole suite.
- **Documentation: nothing moves (checked).** No endpoint, flow, status, configuration key, screen or deployment step changes, so no page under `docs/` changes and `/codeo:qc` should read this as deliberate. No `changelog.d/428.md`: the change has no user-visible effect, and #460's identical-kind change added none.
- **No invariants document, shared environment or `wiki` module is configured**, so there are no invariant checks, no `Needs lease:` tasks and no wiki pages. The lock's `host` is `container`: every task runs in this session's shell, none carries `Runs on:`.
- **Footprint check.** In flight: #342, #362 (both `plan`, files under `lib/`, `scripts/`, `tests/agy-*`, `tests/fixtures/agy/**`, `docs/review-engine.md`, `changelog.d/`) and #392 (`init`, no footprint). None touches `tests/serve.test.sh`; no `exclusive` resource applies (`tests/serve.test.sh` matches neither `skills/**` nor `tests/*-skill.test.sh`).

## Review Focus

- **Only some plugin directories exist.** A `HOME` with `~/.docker/cli-plugins` but no `CODEO_HOST_ROOT` directories, and the reverse, still leave the case unaffected: Task 1's pollution holds all three of the machine's candidate locations used by the neighbouring cases (`$HOME/.docker/cli-plugins`, `$CODEO_HOST_ROOT/Applications/Docker.app/...`, `$CODEO_HOST_ROOT/opt/homebrew/lib/docker/cli-plugins`), so one run covers every source of the leak.
- **A `HOME` with a space in it.** `t_install_macos_leaves_out_an_unrecordable_plugin_dir` already pins how an unrecordable directory is handled; the guard uses a path without spaces and does not repeat that.
- **The guard passing vacuously.** If the polluted directories were not seen by `serve install`, the guard would pass while proving nothing. Task 1's control assertion (a plain `inst install` in the polluted environment lists the directories) pins this.

---

## File Structure

- Modify: `tests/serve.test.sh` — one new case function placed directly after `t_install_macos_writes_a_credential_free_docker_config` (line 625-636), and its name listed in the final `cases=( … )` array directly after that case's name (line 2671).

No other file changes.

### Task 1: The guard case

**Files:**
- Modify: `tests/serve.test.sh`

**Interfaces:**
- Consumes: `inst_reset`, `inst <subcommand>` (sets `rc`, `out`, `err`), `fail <message>`, `$scratch`, `$SERVE_CTL`, `$failures` and the existing `t_install_macos_writes_a_credential_free_docker_config` (all in `tests/serve.test.sh`).
- Produces: `t_the_credential_free_config_case_ignores_the_machines_plugin_dirs()`, no arguments, no return value; records failures through `fail`.

- [ ] **Step 1: Write the case.** Name: `t_the_credential_free_config_case_ignores_the_machines_plugin_dirs`. It:
  1. creates, under `$scratch/realhome` and `$scratch/realroot` (removed first), the three directories `.docker/cli-plugins`, `Applications/Docker.app/Contents/Resources/cli-plugins` and `opt/homebrew/lib/docker/cli-plugins`, the first under the fake home and the other two under the fake host root;
  2. **control:** `inst_reset`, writes `Darwin` to `$SERVE_CTL/uname`, runs `HOME="$scratch/realhome" CODEO_HOST_ROOT="$scratch/realroot" inst install`, removes `$SERVE_CTL/uname`, and requires `rc == 0` and the config's `config.json` to contain the string `cliPluginsExtraDirs` (message: `the polluted environment lists no plugin directory, so this guard proves nothing: <config>`);
  3. **guard:** records `before=$failures`, then calls the existing case in the polluted environment, `HOME="$scratch/realhome" CODEO_HOST_ROOT="$scratch/realroot" t_install_macos_writes_a_credential_free_docker_config`. The existing case reports its own failures through `fail`; the new case adds nothing for them, but ends with `(( failures == before )) || fail "the credential-free config case changes under the machine's plugin directories"` so the guard's own name appears in the output.
  
  The case needs no cleanup beyond `rm -f "$SERVE_CTL/uname"`; `$scratch` is removed by the file's trap.
- [ ] **Step 2: List it.** Add `t_the_credential_free_config_case_ignores_the_machines_plugin_dirs` to `cases=( … )` directly after `t_install_macos_writes_a_credential_free_docker_config`.
- [ ] **Step 3: Show the guard can fail (the failing test first).** Temporarily delete `HOME="$scratch/nohome" CODEO_HOST_ROOT="$scratch/noroot"` from the existing case's `inst install` line (leave `inst install`). Run `bash tests/serve.test.sh`. Expected: at least `FAIL t_the_credential_free_config_case_ignores_the_machines_plugin_dirs: the credential-free config case changes under the machine's plugin directories` and a `FAIL t_install_macos_writes_a_credential_free_docker_config: config.json is: …cliPluginsExtraDirs…` line, exit 1. Restore the line exactly (`git diff` shows only the new case and its list entry).
- [ ] **Step 4: Run to verify it passes.**
- [ ] **Step 5: Commit** `tests/serve.test.sh` by name: `test: pin that the credential-free Docker config case ignores the machine's plugin directories (#428)`.

**Proof of done (Task 1):** `bash tests/serve.test.sh` prints `all cases passed` and exits 0 after Step 4; the Step 3 run printed the two `FAIL` lines above and exited 1. (`bash tests/serve.test.sh`, from the repository root, no environment set.)

### Task 2: One-off evidence that a credential makes the case fail

**Files:**
- Modify (temporarily, never committed): `.devcontainer/codeo-serve.sh`
- Record in: `.codeo/428/implement.md` (by `/codeo:implement`, as its dossier)

**Interfaces:**
- Consumes: Task 1's committed state; `write_docker_config` in `.devcontainer/codeo-serve.sh` (line 802-811), whose final line writes the config with `printf`.
- Produces: nothing in the tree. The evidence is a line in `implement.md`.

- [ ] **Step 1: Add a credential.** In `write_docker_config`, change the `else` printf from `{"auths":{"codeo.invalid":{}}}` to `{"auths":{"codeo.invalid":{"auth":"c2VjcmV0"}}}`.
- [ ] **Step 2: Run `bash tests/serve.test.sh`.** Expected: `FAIL t_install_macos_writes_a_credential_free_docker_config: config.json is: {"auths":{"codeo.invalid":{"auth":"c2VjcmV0"}}}` and exit 1.
- [ ] **Step 3: Revert** with `git checkout -- .devcontainer/codeo-serve.sh`; `git status --short` shows nothing under `.devcontainer/`.
- [ ] **Step 4: Record** the `FAIL` line and the exit status in `implement.md`'s `## Outcome`, under the heading line `Second acceptance criterion, shown once (Q2 a)`.

**Proof of done (Task 2):** `git diff --stat -- .devcontainer` prints nothing, and `implement.md` carries the recorded `FAIL t_install_macos_writes_a_credential_free_docker_config` line.

### Task 3: The whole suite

**Files:** none changed.

- [ ] **Step 1: Run `bash tests/run.sh`.** Expected: exits 0 with no `FAIL` line; this includes `tests/serve-portable.test.sh`, which re-runs `serve.test.sh` without `hostname` and `pgrep`, so the new case is shown to run there too.

**Proof of done (Task 3):** `bash tests/run.sh` exits 0.

---

## Self-review

- **Spec coverage.** Criterion 1 (passes on a machine with `~/.docker/cli-plugins`; a test creates the directory in a fake `HOME` and shows the case is unaffected): Task 1. Criterion 2 (still fails when a credential is written): Task 2, one-off by the answer to Q2. Key Requirements (own `HOME` and `CODEO_HOST_ROOT` under the scratch directory; same bytes): already true since #460, verified in Task 1's Step 4 and unchanged by this plan.
- **Names.** The case name and the existing case name are spelled the same in every task. `$failures` is the file's global counter.
- **Proportion.** One test function of about fifteen lines, one list line, one reverted experiment.
