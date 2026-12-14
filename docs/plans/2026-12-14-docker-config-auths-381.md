# Keep the macOS service's Docker config off the keychain, and verify it in `serve check` — Implementation Plan (round 2)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Under the service's `DOCKER_CONFIG` on macOS, a public pull or build never calls a credential helper, `codeo serve check` says so (and fails on an older config), the live probe tests it on a real Mac, and QC round 1's documentation and test gaps are closed (#381).

**Architecture:** `write_docker_config` always writes a placeholder `auths` entry beside the optional `cliPluginsExtraDirs`, because the Docker CLI falls back to `docker-credential-osxkeychain` for a config with no `credsStore`, no `credHelpers` and no `auths`. `check` gains one macOS line that reads the recorded Docker config for `"auths"`. `tests/serve-live.sh` exports the `DOCKER_HOST` that `serve.conf` records. Documentation and the footprint follow.

**Tech Stack:** bash 3.2 and BSD tools, the `shell` suite (`bash tests/run.sh [pattern]`), `scripts/containers.sh --stamp`, Markdown.

**Spec:** `docs/plans/2026-12-13-docker-cli-plugins-serve-check-381.md` (round 1) is the spec for everything this plan does not change; `.codeo/381/qc.md` round 1 (F1-F9) and Q12-Q14 in `.codeo/381/plan.md` are the reason for this round. Evidence on the engineer's Mac: a pull under `{}` called a credential helper and failed; the same pull under `{"auths":{"codeo.invalid":{}}}` succeeded and called none.

## Global Constraints

Round 1's Global Constraints hold unless changed here (managed-file workflow, bash 3.2/BSD, the service's environment, read-only `check`, the order with #367, no invariants, environment or wiki).

- **`config.json` bytes change.** It still has no `credsStore`. It is written on macOS only, by `write_conf`, and always holds `auths`: `{"auths":{"codeo.invalid":{}}}` plus a newline when no candidate directory exists, else `{"auths":{"codeo.invalid":{}},"cliPluginsExtraDirs":["<d1>","<d2>"]}` plus a newline. Candidate directories and their order are round 1's.
- **New `check` line, macOS only, for controllers and workers, after `docker buildx:` and before `gh token:`, independent of whether `docker info` answered:** `docker config: has auths, so Docker does not ask the keychain` on success. On failure, any of `docker config: serve.conf records no docker_config; <fix>`, `docker config: <dir>/config.json is missing; <fix>`, or `docker config: <dir>/config.json has no "auths", so Docker may ask the keychain under sshd; <fix>`, each setting `ok=1`. `<dir>` is `serve.conf`'s `docker_config=` value; `<fix>` is round 1's. The test is `grep -q '"auths"'` of that file; `check` never writes it.
- **Live probe.** `tests/serve-live.sh` reads `docker_host=` from `serve.conf` in the serve home and exports it as `DOCKER_HOST` (unset when absent) for its `docker buildx version` and `docker build`; it expects the new config bytes; it prints a failing precondition when `<serve home>/codeo-serve.sh` differs from the clone's `.devcontainer/codeo-serve.sh` and the run goes through the installed `codeo` (the launcher runs the downloaded copy, so the run would test the wrong code), naming the `cp` that fixes it.
- **Footprint.** `tests/env-allow.tsv` and this round's plan file join the footprint's `files:`.
- **Documentation moved:** `.devcontainer/README.md` (*The keychain over SSH on macOS*, step 7 and the *Per platform → macOS* bullet), `docs/troubleshooting.md` (the serve-check entry), `docs/setting-up.md` (step 3), `changelog.d/381.md`.
- **Not in this round:** F7 (the `gh` token heuristic stays as Q1 accepted it).

## Review Focus

- A Mac installed before this change (config `{}`): `check` fails with the `docker config:` line naming `codeo serve install`, and does not rewrite the file (Task 2).
- A config with plugin directories and `auths`: `check` passes, and `install` run twice leaves the same bytes (Tasks 1-2).
- A Mac whose engine is reached through a Docker context: the live probe uses the recorded `DOCKER_HOST`, not the default socket (Task 3).
- A host where a real `docker` sits in a system directory: the two tests of the "not found" branch say they were skipped instead of passing silently (Task 3).

---

### Task 1: `write_docker_config` writes `auths`

Runs in this checkout.

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-serve.sh`, `.devcontainer/codeo-serve.sh` (rendered), `templates/containers.manifest`, `tests/serve.test.sh`

**Interfaces:**
- Produces: the byte format in Global Constraints. `docker_cli_plugin_dirs` is unchanged.

- [ ] **Step 1: Update the failing tests.** The five `t_install_macos_*`/`t_authorize_macos_*` cases that assert `{}` or `{"cliPluginsExtraDirs":[…]}` assert the new bytes instead (no directory: `{"auths":{"codeo.invalid":{}}}`). Run `bash tests/run.sh serve`: they fail. Fixtures that hand-write a stale `{}` config (the `ihome` ones around the check cases) stay `{}`: they stand for an old install.
- [ ] **Step 2: Implement** the format in `write_docker_config` (signature unchanged).
- [ ] **Step 3: Managed files.** `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`.
- [ ] **Step 4: Commit** `fix: the macOS Docker config always holds auths so Docker never asks the keychain (#381)`.

**Proof of done:** `bash tests/run.sh serve` exits 0, `bash scripts/containers.sh --check` exits 0.

### Task 2: `check` verifies the config (macOS)

Runs in this checkout.

**Files:**
- Modify: the template, rendered copy and manifest (as Task 1), `tests/serve.test.sh`

**Interfaces:**
- Consumes: `conf_value`, `valid_conf_setting`, `host_platform`, the `fix` string `cmd_check` passes to `check_docker`.
- Produces: `check_docker_config <fix>`: prints one line from Global Constraints, returns 1 on a failure line.

- [ ] **Step 1: Failing tests** (new cases in `cases=( … )`): `t_check_macos_docker_config_with_auths_passes`; `t_check_macos_docker_config_without_auths_fails_and_names_install` (config `{}`, the file unchanged afterwards); `t_check_macos_docker_config_missing_file_fails`; `t_check_macos_no_docker_config_recorded_fails`; `t_check_worker_on_macos_gets_the_docker_config_line` (worker fix text); `t_check_linux_prints_no_docker_config_line`. Existing macOS `check` fixtures that expect exit 0 gain an `auths` config. Run `bash tests/run.sh serve`: the new cases fail.
- [ ] **Step 2: Implement** `check_docker_config` and call it from `cmd_check` after `check_docker`, on macOS, `|| ok=1`, before `check_gh_token` and before a worker's early return.
- [ ] **Step 3: Managed files** as Task 1 Step 3.
- [ ] **Step 4: Commit** `feat: serve check fails on macOS when the Docker config has no auths (#381)`.

**Proof of done:** `bash tests/run.sh serve` exits 0, `bash scripts/containers.sh --check` exits 0, `bash tests/run.sh serve-portable` exits 0.

### Task 3: The live probe and the two silent tests

Runs in this checkout (the probe runs on the Mac in Task 5).

**Files:**
- Modify: `tests/serve-live.sh`, `tests/serve.test.sh`

- [ ] **Step 1: `tests/serve-live.sh`.** Per Global Constraints, Live probe; the config check expects `auths`; `serve check prints the docker and gh lines` also expects `docker config: has auths`; the header comment says so.
- [ ] **Step 2: `tests/serve.test.sh`.** `t_check_docker_does_not_use_the_terminals_path` and the second half of `t_check_worker_runs_the_docker_probe_with_its_own_fix` print a visible skip line (the file's existing skip convention, else one line on stderr naming the test and why) when they return because a real `docker` sits in `/usr/bin`, `/bin`, `/usr/sbin` or `/sbin`.
- [ ] **Step 3: Commit** `test: the live probe uses the recorded DOCKER_HOST and checks auths; silent tests say they skipped (#381)`.

**Proof of done:** `bash -n tests/serve-live.sh` exits 0, `bash tests/serve-live.sh --help` exits 0, `bash tests/run.sh serve` exits 0, `shellcheck -x tests/serve-live.sh` is clean.

### Task 4: Documentation and the changelog fragment

Runs in this checkout.

**Files:**
- Modify: `.devcontainer/README.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `changelog.d/381.md`

- [ ] **Step 1: README.** *The keychain over SSH on macOS*: the config holds a placeholder `auths` entry and no `credsStore` (so Docker does not fall back to the keychain helper), no longer called empty; the rewrite advice reads `codeo serve install` on a controller, and on a worker the `uninstall`, `remove` and `add` that `check` names. Step 7: the `docker:`, `docker buildx:`, `docker config:` and `gh token:` lines and that each failure is an exit 1. *Per platform → macOS*: the `docker config:` line.
- [ ] **Step 2: `docs/setting-up.md`** step 3: the exit-1 causes include the new lines. **`docs/troubleshooting.md`**: the serve-check entry gains the `docker config:` lines (symptom, cause, fix `codeo serve install`); the entry count stays 44.
- [ ] **Step 3: `changelog.d/381.md`:** `Shared state: docker-config/config.json on macOS holds auths and cliPluginsExtraDirs`; `Safe to bump mid-workflow: yes — run codeo serve install on every Mac pool host`.
- [ ] **Step 4: Commit** `docs: the macOS Docker config holds auths and serve check verifies it (#381)`.

**Proof of done:** `bash tests/run.sh review-docs`, `bash tests/run.sh changelog` and `bash tests/run.sh readme` each exit 0.

### Task 5: Run the live check on the Mac

Runs on: the engineer's host

On the Mac, in a checkout of this branch with Tasks 1-4 pushed. Copy this branch's script to `~/codeo/codeo-serve.sh` first (the live script's precondition names the exact `cp`), then:

- [ ] **Step 1: Run** `bash tests/serve-live.sh`. Expected: no `FAIL` line, exit 0.
- [ ] **Step 2: Record it.** The *Per platform → macOS* sentence on what `tests/serve-live.sh` has run gains the date and what the run covered; commit `docs: serve-live has run the macOS Docker config check on a real Mac (#381)`.

**Proof of done:** `bash tests/serve-live.sh` exits 0 on the Mac and prints no `FAIL` line.

---

**Whole-change proof, once Task 4 is done:** `bash tests/run.sh` exits 0 (a `wiki-fingerprint` timing failure that passes alone is the known flake), `bash scripts/containers.sh --check` exits 0 and `bash tools/man-embed.sh --check` exits 0.
