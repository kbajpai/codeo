# Fail once, with one line, when `tests/serve-live.sh` has no `gh` login or no `sshd` — Implementation Plan (#335)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `bash tests/serve-live.sh` prints one `FAIL precondition:` line naming the fix, then the summary, and exits 1 — before `ok preconditions` and before any check — when `gh` has no usable login or `sshd` is not installed; and it names the containers' owner the way the service does, by that login.

**Architecture:** The script's precondition step (`need`, then a run of one-line checks) gains three lines, placed so each missing prerequisite is the first thing that fails: `gh` installed, `gh api user -q .login` printing a login, and the host key file the service reads (`CODEO_SSHD_KEY`, default `/etc/ssh/ssh_host_ed25519_key.pub`) readable. The login the second line reads becomes the owner (Q1), replacing the script's own `CODEO_OWNER` / `serve.conf` / `id -un` lookup, which the service and the launcher do not use. The checks mirror `.devcontainer/codeo-serve.sh:130` and `:751-752`, so the script and the service cannot disagree about what is missing.

```mermaid
flowchart TD
    A[print platform] --> B{uname Linux or Darwin}
    B -->|no| X[FAIL precondition + summary, exit 1]
    B -->|yes| C{gh on PATH}
    C -->|no| X
    C -->|yes| D{gh api user prints a login}
    D -->|no| X
    D -->|yes| E[owner = login slug]
    E --> F{docker, docker info, ssh-keygen}
    F -->|missing| X
    F -->|ok| G{host key file readable}
    G -->|no| X
    G -->|yes| H{home image, clone scripts}
    H -->|missing| X
    H -->|ok| I[ok preconditions, then the checks]
```

**Tech Stack:** Bash 3.2-portable shell; the repository's shell suite (`tests/host-launch.test.sh` with its `hl_setup` stub `docker`, `gh` and `id`, and `tests/fixtures/system-mirror.sh`).

**Spec:** none — a bug fix; the reasoning is in this Architecture paragraph and in `.codeo/335/plan.md` (Q1, Q2).

**Decisions (from the dossier).** Q1: fix the owner mismatch here, so the owner is the `gh` login. Q2: the stubbed suite cases are the proof; no task runs on the engineer's host. Rejected: checking that `sshd` runs or is reachable (the issue asks only for "not installed"; the ping check reports the rest); installing `gh` or `sshd` for the engineer (out of scope in the issue).

## Global Constraints

- **Invariants:** none configured (`.invariants` is unset), so there is no invariants check to make.
- **Documentation:** no page under `docs/` or `.devcontainer/README.md` moves. They say the script "has run on a Linux host, on a Mac and in a WSL2 distribution" and name no precondition; the script's own header is the document of its prerequisites and Task 3 updates it. A `changelog.d/335.md` entry records the change.
- **Order:** every task is proved by the `shell` suite in this checkout; no task needs the shared environment (none is configured), and none runs on the engineer's host.
- **Shape of the failure:** one `FAIL precondition: <what is missing>; <the fix>` line through the existing `need`, which calls `summary` and exits 1. No second FAIL line, no `ok preconditions`, no `serve install`. The first output line stays `platform: …`.
- **Portability:** the script runs under macOS `/bin/bash` 3.2 and BSD tools: no `${var,,}`, no associative arrays, no `mapfile`.
- **Mirror of the service:** the login comes from `gh api user -q .login` with `</dev/null` and stderr discarded; a login with whitespace or control characters is "no usable login" (as `owner_raw` in `.devcontainer/codeo-serve.sh:126-134`). The host key path is `${CODEO_SSHD_KEY:-/etc/ssh/ssh_host_ed25519_key.pub}`, readable and a regular file (`:751-752`).

## Review Focus

- A `gh` that is installed but answers an error (expired token): one FAIL, not `cannot tell who you are` three times later. Task 1 pins it.
- `CODEO_SSHD_KEY` set to a path that does not exist: the same FAIL, naming that path. Task 1 pins it.
- Both missing at once: only the first (`gh`) is reported, once, since `need` stops. Task 1 pins it.
- The Unix user differs from the GitHub login on a host with no install yet: the image looked for is `codeo-dev:codeo-<login slug>-home`. Task 2 pins it.
- `CODEO_OWNER` set in the environment: ignored, as the service ignores it. Task 2 pins it.

---

## File Structure

- Modify `tests/serve-live.sh` — header (`# Needs:` and the `<owner>` paragraph), `owner_raw` / `init_names`, and the precondition step.
- Modify `tests/host-launch.test.sh` — new cases listed in the `cases=( … )` array, and a helper `sl_setup` / `sl_run` that runs the live script under stubs.
- Create `changelog.d/335.md` — the entry.
- Create `docs/plans/2026-12-12-serve-live-preconditions-335.md` — this plan (written at approval).

### Task 1: The `gh` and `sshd` preconditions fail once

**Files:**
- Modify: `tests/host-launch.test.sh`
- Modify: `tests/serve-live.sh`

**Interfaces:**
- Consumes: `hl_setup <name>` (a scratch `$hl_dir` with stub `docker`, `gh`, `id`, `tr`, `sed` in `$hl_dir/bin`; `gh` prints `$STUB_LOGIN` and exits 1 when it is empty), `$mirror` (system programs without `docker`), `$bash_abs`, `$scratch`, `fail`.
- Produces: `sl_run <STUB_LOGIN> <CODEO_SSHD_KEY>` in `tests/host-launch.test.sh` — runs `bash tests/serve-live.sh` under `env -i` with `PATH="$hl_dir/bin:$mirror"`, `HOME="$hl_dir"`, `CODEO_BIN="$hl_dir/bin/codeo"` (a stub that exits 1 and prints nothing, so the platform line comes from `uname`), the given `STUB_LOGIN` and `CODEO_SSHD_KEY`; sets `sl_out` (stdout), `sl_rc`. Cases `t_serve_live_fails_once_without_a_gh_login`, `t_serve_live_fails_once_without_gh`, `t_serve_live_fails_once_without_sshd`, and `t_serve_live_reports_gh_first`. In `tests/serve-live.sh`, the three precondition lines of Task 1's step 3.

- [ ] **Step 1: Write the failing cases.** In `tests/host-launch.test.sh`, after `t_serve_live_documents_pool_and_platform`, add `sl_run` and the four cases, and list them in `cases=( … )` after it. Each case calls `hl_setup <its own name>`, writes a stub `codeo` (`#!/bin/bash` / `exit 1`) to `$hl_dir/bin/codeo` and `chmod +x`, plants a key file `$hl_dir/hostkey` (`touch`) where it is needed, then `sl_run`. Assertions, as code in the case bodies:
  - `…_without_a_gh_login`: `sl_run '' "$hl_dir/hostkey"` → `[[ $sl_rc == 1 ]]`; `[[ "$(grep -c '^FAIL ' <<<"$sl_out")" == 1 ]]`; `grep -q '^FAIL precondition: gh has no usable login' <<<"$sl_out"`; `grep -q 'gh auth login' <<<"$sl_out"`; no line `ok preconditions`; no line `serve install`; `head -n 1` of `$sl_out` starts `platform:`; the last line starts `summary: 0 ok, 1 FAIL`.
  - `…_without_gh`: remove `gh` from the stub dir (`rm "$hl_dir/bin/gh"`; the mirror has none) → exactly one FAIL, `FAIL precondition: gh is not installed`.
  - `…_without_sshd`: `sl_run tester "$hl_dir/no-such-key"` → exactly one FAIL, matching `FAIL precondition: the host key .*no-such-key is not readable` and naming the fix (`install sshd`), no `ok preconditions`.
  - `…_reports_gh_first`: `sl_run '' "$hl_dir/no-such-key"` → exactly one FAIL line, and it is the `gh` one.
- [ ] **Step 2: Run them to see them fail.** Proof of red: `bash tests/host-launch.test.sh`. Expected: `FAIL t_serve_live_fails_once_without_a_gh_login: …` and the `_without_gh` and `_without_sshd` and `_reports_gh_first` failures (today the script prints `ok preconditions` or fails later), and no other failure.
- [ ] **Step 3: Implement the three precondition lines in `tests/serve-live.sh`,** in the step `# 1. preconditions`, directly after the `uname` case and before `init_names`, using `need`: (a) `command -v gh >/dev/null 2>&1 || need "gh is not installed; install it from https://cli.github.com and run 'gh auth login'"`; (b) read the login into a new global `login` with `login=$(gh api user -q .login 2>/dev/null </dev/null) || login=""`, strip `\r`, and `need "gh has no usable login (gh api user printed none); run 'gh auth login' (on a Mac reached over ssh: gh auth login --insecure-storage)"` when it is empty or holds whitespace or control characters; (c) after the `ssh-keygen` line and before the image line, `hostkey=${CODEO_SSHD_KEY:-/etc/ssh/ssh_host_ed25519_key.pub}` and `[[ -r "$hostkey" && -f "$hostkey" ]] || need "the host key $hostkey is not readable; install sshd (openssh-server) and start it once so it makes the key"`. Declare `login=""` with the other globals near the top.
- [ ] **Step 4: Run the cases to see them pass.** Proof: `bash tests/host-launch.test.sh`. Expected: `all cases passed`.
- [ ] **Step 5: Proof of the whole suite.** `bash tests/run.sh`. Expected: exit 0.
- [ ] **Step 6: Commit** `tests/serve-live.sh` and `tests/host-launch.test.sh`: `fix: fail once when gh has no login or sshd is not installed (#335)`.

### Task 2: The owner is the `gh` login

**Files:**
- Modify: `tests/serve-live.sh`
- Modify: `tests/host-launch.test.sh`

**Interfaces:**
- Consumes: Task 1's global `login` and `sl_run`; `owner_slug` in `tests/serve-live.sh` (unchanged).
- Produces: `init_names` in `tests/serve-live.sh` sets `owner`, `serve_volume` and `image` from `$login`; `owner_raw` is removed. Case `t_serve_live_owner_is_the_gh_login`.

- [ ] **Step 1: Write the failing case.** `t_serve_live_owner_is_the_gh_login`: `hl_setup`; the stub `docker` is replaced by one that exits 1 for `image inspect` and 0 for everything else, `info` included (write it over `$hl_dir/bin/docker`); `id` answers `unixuser`; `sl_run Octo-Cat "$hl_dir/hostkey"` with `CODEO_OWNER=someone-else` passed too (add an optional third argument to `sl_run` carrying extra `VAR=value` words for `env`). Assertions: the one FAIL line mentions `codeo-dev:codeo-octo-cat-home`, not `unixuser` and not `someone-else`.
- [ ] **Step 2: Run it to see it fail.** `bash tests/host-launch.test.sh`. Expected: `FAIL t_serve_live_owner_is_the_gh_login`, the FAIL line naming `codeo-someone-else-home`.
- [ ] **Step 3: Implement.** In `tests/serve-live.sh`, delete `owner_raw`, and change `init_names` to `owner=$(owner_slug "$login") || return 1` plus the two assignments it already makes; keep `owner_slug`. Keep the `init_names || need "cannot tell who the containers belong to: the GitHub login $login has no letters or digits"` line, with that text. Update the comment above `owner_slug` / `init_names` to say they keep in step with `owner_raw` and `init_names` in `.devcontainer/codeo-serve.sh`, which read the `gh` login only. Remove `CODEO_OWNER` from the header's environment notes where it appears (it is only in the `<owner>` paragraph).
- [ ] **Step 4: Run to see it pass.** `bash tests/host-launch.test.sh` → `all cases passed`; then `bash tests/run.sh` → exit 0.
- [ ] **Step 5: Commit**: `fix: name the live script's containers by the gh login, as the service does (#335)`.

### Task 3: Header and changelog

**Files:**
- Modify: `tests/serve-live.sh` (comment header, lines 7-11 and 62)
- Create: `changelog.d/335.md`
- Modify: `tests/host-launch.test.sh`

**Interfaces:**
- Consumes: Tasks 1-2.
- Produces: the header text the test case `t_serve_live_header_names_gh_and_sshd` pins; the changelog entry.

- [ ] **Step 1: Write the failing case.** `t_serve_live_header_names_gh_and_sshd` in `tests/host-launch.test.sh`: `bash tests/serve-live.sh --help` output must contain `gh signed in` and `host key`, and must not contain `CODEO_OWNER`; `changelog.d/335.md` must exist and contain `#335`.
- [ ] **Step 2: Run it to see it fail.** `bash tests/host-launch.test.sh`. Expected: `FAIL t_serve_live_header_names_gh_and_sshd`.
- [ ] **Step 3: Implement.** In the `# Needs:` paragraph add `gh signed in (gh api user prints your login)` and say that the host key `/etc/ssh/ssh_host_ed25519_key.pub` (`CODEO_SSHD_KEY`) must exist, i.e. `sshd` is installed; rewrite the `<owner>` paragraph to say the owner is the GitHub login that `gh api user` prints, slugged the way the service slugs it (the rules kept: lowercased, runs of anything but a-z and 0-9 one `-`, trimmed, at most 24 characters); in the exit status line add that the preconditions `gh` login and `sshd` are among those that fail once. Create `changelog.d/335.md` in the format of `changelog.d/351.md`: first line `Safe to bump mid-workflow: yes`, then a blank line and one bullet: `` - `tests/serve-live.sh` prints one `FAIL precondition:` line and stops when `gh` has no usable login or `sshd` is not installed, and names the containers' owner by the `gh` login, as the service does (#335). ``
- [ ] **Step 4: Run to see it pass.** `bash tests/host-launch.test.sh` → `all cases passed`; `bash tests/run.sh` → exit 0; `bash -n tests/serve-live.sh` → exit 0.
- [ ] **Step 5: Commit**: `docs: say what tests/serve-live.sh needs and how it names the owner (#335)`.

## Self-review

- **Spec coverage:** criterion 1 (invalid `gh` token) — Task 1, `…_without_a_gh_login`; criterion 2 (no `sshd`) — Task 1, `…_without_sshd`; Q1 — Task 2; header and changelog — Task 3.
- **Proportion:** three tasks for a three-line fix with one adjacent correction; the cases are the bulk, as they should be.
