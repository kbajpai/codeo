# `/codeo:meta`: the project's serve home, and the wording fixes — Implementation Plan, round 2 (#416)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A container started on a pool controller records `pool_role=controller` whatever the project's codename, `/codeo:meta` on a host checkout finds that project's `serve.conf` the same way, and the text that describes `/codeo:meta` is true.

**Architecture:** `codeo-host.sh` is a managed template: `scripts/containers.sh` renders `@CODENAME@` into each project's copy. Round 1 hardcoded `codeo` in `fact_pool`, so a project named otherwise recorded `pool_role=none`. The template now says `@CODENAME@`; this repository's own rendered copy keeps `codeo`. `scripts/meta.sh`, which runs the plugin's own unrendered copy on a host checkout, reads the project's codename through `scripts/config.sh` and passes `CODEO_SERVE_HOME` to it. The other items are wording and one message in `meta.sh`.

**Tech Stack:** Bash (`codeo-host.sh` stays bash 3.2 portable), the `shell` suite (`bash tests/run.sh`), ShellCheck through `tools/shellcheck.sh`.

**Spec:** none — issue #416 and `.codeo/416/qc.md` round 2 (findings F1, F3, F5, F6, F12, F13, F18) are the specification; round 1 of this plan is `docs/plans/2026-12-15-improve-codeo-meta-416.md`. The standing page is `docs/skills.md` (the `meta` section).

**Decisions** (settled with the engineer when this round was drafted).

| Choice | Decision | Rejected, and why |
|---|---|---|
| Serve home on a host checkout | `meta.sh` reads `.codename` with `config.sh` and passes `CODEO_SERVE_HOME=$HOME/<codename>` to the plugin's `codeo-host.sh`, unless `CODEO_SERVE_HOME` or `CODEO_HOME` is already set | Running the checkout's own copy (executes a script from whatever checkout it is run in, and an older copy lacks `--source host`); fixing the template only (the host table keeps reading `~/codeo`) |
| Polish scope | Wording and messages (F5, F6, F12, F13, F18) and the `README.md` row (F3) | The behaviour items F7-F10 (stay in `qc.md` for `/codeo:triage`); none of the polish |
| Overlap with #402 on `README.md` (Q6) | Proceed and coordinate: #402 adds an install paragraph, this round edits one skills-table row | Sequencing after #402; leaving the row untrue |

## Global Constraints

- No network call and no public IP address; `/codeo:meta` stays read-only and never rewrites `~/.codeo-host`; no `eval` or `source` of a record or of `serve.conf`; every Markdown cell goes through `codeo_md_cell`.
- `codeo-host.sh` stays bash 3.2 portable. `.devcontainer/codeo-host.sh` is the rendering of `templates/containers/.devcontainer/codeo-host.sh` for codename `codeo`; `templates/containers.manifest` carries the template's stamp and hash (re-stamp with `bash scripts/containers.sh --stamp`, then `--force`; check with `--check`).
- `tests/containers.test.sh`'s leakscan forbids the literal `~/codeo` in managed scripts: the template says `~/@CODENAME@`.
- Every `CODEO_*` variable `meta.sh` or `codeo-host.sh` reads is documented in the script's help and in a documentation file (`tests/script-help.test.sh`, `tests/env-docs.test.sh`). This round adds none.
- Documentation describes the system as it is: present tense, no issue numbers, no "now" or "no longer" wording; every phrase `tests/meta-skill.test.sh` pins is kept.
- The tasks are in the suite's order: every task is proved in this checkout; none needs the shared environment (none is configured). The `skill:meta` lease is held.
- **Documentation moved:** `docs/skills.md` (`meta`), `docs/setting-up.md`, `.devcontainer/README.md`, `README.md`. No wiki module.

## Review Focus

1. A project whose codename is not `codeo`, with `serve.conf` under `~/<codename>` and only `HOME` set — Tasks 1 and 2.
2. `meta.sh` on a host checkout with a config but no `codename`, an invalid one, or a set `CODEO_SERVE_HOME` / `CODEO_HOME` — Task 2.
3. `mktemp` failing: the output must not blame the host script — Task 2.
4. A sandbox that was never marked: the host-checkout line keeps a pointer to the sandbox recovery — Task 2.

## File Structure

- Modify `templates/containers/.devcontainer/codeo-host.sh` — Task 1; render into `.devcontainer/codeo-host.sh`; re-stamp `templates/containers.manifest`.
- Modify `scripts/meta.sh` — Task 2.
- Modify `tests/host.test.sh`, `tests/containers.test.sh` — Task 1; `tests/meta.test.sh` — Task 2; `tests/meta-skill.test.sh` — Task 3.
- Modify `README.md`, `docs/skills.md`, `docs/setting-up.md`, `.devcontainer/README.md`, `changelog.d/416.md` — Task 3.

---

### Task 1: `@CODENAME@` in the managed template

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-host.sh`, `.devcontainer/codeo-host.sh`, `templates/containers.manifest`
- Test: `tests/host.test.sh`, `tests/containers.test.sh`

**Interfaces:**
- Produces: `fact_pool` reads `serve.conf` under `${CODEO_SERVE_HOME:-${CODEO_HOME:-${HOME:-}/@CODENAME@}}` in the template; the rendered copy for codename `codeo` reads `${HOME:-}/codeo`.

- [ ] **Step 1: Write the failing tests.**
  - `tests/host.test.sh`: `t_pool_controller_from_the_default_home` — `serve.conf` with `name=local` under `$HOME/codeo` (scratch `HOME`, no `CODEO_SERVE_HOME` or `CODEO_HOME`), `capture --source host` prints `pool_role=controller` and `pool_name=local`; register it. Change `t_file_is_executable_and_matches_template` to compare the script with the template rendered for `codeo` (`sed 's|@CODENAME@|codeo|g'` of the template equals the script).
  - `tests/containers.test.sh`: in the existing leakscan case (project codename `shop`), assert the rendered `.devcontainer/codeo-host.sh` contains `/shop}` and does not contain `/codeo}`.
- [ ] **Step 2: Run them; the codename case fails.** Run: `bash tests/containers.test.sh`. Expected: FAIL naming `/shop}` (the template says `codeo`); the host test passes only because `codeo` is the default.
- [ ] **Step 3: Implement.** In the template's `fact_pool` write `${HOME:-}/@CODENAME@`; the comment above it and any help line that names the default home say `~/@CODENAME@` (as `codeo-container.sh` does). Render the template into `.devcontainer/codeo-host.sh` with `sed 's|@CODENAME@|codeo|g'`, then `bash scripts/containers.sh --stamp` and `--force`; the `codeo-template:` stamp goes up by one and the manifest line follows.
- [ ] **Step 4: Proof.** Run: `bash tests/host.test.sh && bash tests/containers.test.sh && bash tests/devcontainer.test.sh && bash scripts/containers.sh --check && bash tools/shellcheck.sh`. Expected: each test file `all cases passed`, `--check` exit 0, no ShellCheck output.
- [ ] **Step 5: Commit** `tests/host.test.sh tests/containers.test.sh templates/containers/.devcontainer/codeo-host.sh .devcontainer/codeo-host.sh templates/containers.manifest` (`fix(codeo-host): read the pool role from the project's own serve home`).

### Task 2: `meta.sh` passes the project's serve home, and its messages

**Files:**
- Modify: `scripts/meta.sh` (`render_host_checkout`, the help text)
- Test: `tests/meta.test.sh`

**Interfaces:**
- Consumes: `bash "$plugin_root/scripts/config.sh" get .codename` (prints the codename, exit 1 with nothing when absent).
- Produces: on a host checkout with neither `CODEO_SERVE_HOME` nor `CODEO_HOME` set and a codename matching `^[a-z][a-z0-9-]*$`, the capture runs with `CODEO_SERVE_HOME="${HOME:-}/<codename>"` in its environment only.

- [ ] **Step 1: Write the failing tests** in `tests/meta.test.sh`; make the stub `CODEO_HOST` log its `CODEO_SERVE_HOME` as well as its arguments.
  - `host_checkout_passes_the_project_serve_home`: a scratch repository whose `.codeo/config.json` has codename `shop`; the stub logs `CODEO_SERVE_HOME=<scratch HOME>/shop`.
  - `host_checkout_keeps_a_given_serve_home`: with `CODEO_SERVE_HOME` set, then with `CODEO_HOME` set, the stub sees the given value (for `CODEO_HOME`, `CODEO_SERVE_HOME` unset).
  - `host_checkout_without_a_codename_passes_nothing`: no config, and a config without `codename`, and one with an invalid value (`../x`): the stub sees `CODEO_SERVE_HOME` unset or the caller's.
  - `host_checkout_names_the_sandbox_pointer`: the `No host record: … host checkout` line also says a sandbox whose start script has not run looks the same and names `codeo issue <N> --sandbox`.
  - Extend `host_checkout_with_an_unwritable_tmpdir`: the unavailable line reads `Host facts unavailable: no temporary file could be created.`; a missing script keeps `was not found, did not run or printed nothing`.
  - `help_text_matches_the_marks_and_the_unreadable_record`: `--help` says the mark appears only on a real value, and that an unreadable record prints one line and no live table.
- [ ] **Step 2: Run them; they fail.** Run: `bash tests/meta.test.sh`. Expected: FAIL naming each new case.
- [ ] **Step 3: Implement** in `render_host_checkout`: resolve the codename once (skip when `CODEO_SERVE_HOME` or `CODEO_HOME` is non-empty), run the capture as `CODEO_SERVE_HOME=… bash "$host_script" capture --source host` only when a valid codename was read, with `config.sh` stderr discarded; the `mktemp`-failed message and the sandbox sentence as in Step 1; the help text corrections. The `CODEO_SERVE_HOME` line in the help says the host checkout derives it from the codename when unset.
- [ ] **Step 4: Proof.** Run: `bash tests/meta.test.sh && bash tests/script-help.test.sh && bash tools/shellcheck.sh`. Expected: both test files `all cases passed`, no ShellCheck output.
- [ ] **Step 5: Commit** `scripts/meta.sh tests/meta.test.sh` (`fix(meta): find the project's serve home on a host checkout`).

### Task 3: documentation

**Files:**
- Modify: `README.md`, `docs/skills.md`, `docs/setting-up.md`, `.devcontainer/README.md`, `changelog.d/416.md`
- Test: `tests/meta-skill.test.sh`

- [ ] **Step 1: Write the failing pins** in `tests/meta-skill.test.sh`: the `/codeo:meta` row of `README.md` no longer says "reads one file"; `docs/skills.md`'s meta section says the markers decide which answer is printed, names the leading `No host record: … host checkout` line, and says the serve home comes from the project's codename; `docs/setting-up.md` and `.devcontainer/README.md` say `wifi=none` is recorded on a Linux host that is not WSL and that WSL records an `unknown:` value.
- [ ] **Step 2: Run it; it fails.** Run: `bash tests/meta-skill.test.sh`. Expected: FAIL naming the new pins.
- [ ] **Step 3: Write the text.**
  - `README.md` (the `/codeo:meta` row, one row only): shows the record of the host that created this container or sandbox, or the host's own facts on a host checkout, with live local facts; it stores nothing.
  - `docs/skills.md`, "Reads and writes", first bullet: the markers choose the answer instead of "its one-line answer"; repair the sentence that lists the sandbox and container hints so it ends cleanly; the host checkout starts with a `No host record: … host checkout` line; the serve home comes from the project's codename.
  - `docs/setting-up.md` (host record paragraph) and `.devcontainer/README.md` (record paragraph): the WSL exception for `wifi=none`.
  - `changelog.d/416.md`: one bullet for the pool role read from the project's own serve home (`(#416).`).
- [ ] **Step 4: Proof.** Run: `bash tests/meta-skill.test.sh && bash tests/links.test.sh && bash tests/readme.test.sh && bash tests/env-docs.test.sh`. Expected: each `all cases passed`.
- [ ] **Step 5: Commit** the five files and the test (`docs(meta): describe the project's serve home and the WSL exception`).

### Task 4: the gate

- [ ] **Step 1: Run the whole gate with nothing else running.** Run: `bash tools/shellcheck.sh && bash scripts/containers.sh --check && bash tests/run.sh`. Expected: no ShellCheck output, `--check` exit 0, every file passes. `doctor.test.sh` and `wiki-fingerprint.test.sh` have failed under load in `/codeo:qc` and pass alone: a failure there is re-run alone and reported, not fixed here.
- [ ] **Step 2: Spot-check.** In a scratch checkout with codename `shop` and `HOME` set to a scratch directory holding `shop/serve.conf` with `name=local`: `CODEO_DOCKERENV=/nonexistent CODEO_CONTAINERENV=/nonexistent CODEO_SANDBOX_MARK=/nonexistent bash scripts/meta.sh` shows Pool role `controller` under `This host, now`.
