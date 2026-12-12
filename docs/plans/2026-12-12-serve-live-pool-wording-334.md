# Make `tests/serve-live.sh` and the README agree on the ping and second-start answers — Implementation Plan (#334)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `bash tests/serve-live.sh --issue <N> --branch <branch>` reports no FAIL for the ping and second-start checks on a host with a pool *and* on a host without one, and `.devcontainer/README.md` gives one answer for a second start of an issue that already has a container, per setup, with no two sentences disagreeing.

**Architecture:** The service answers differently by setup, and both answers are correct. Without a pool, `home-launch.sh` relays the service's answers: `serve: ok`, and a second start fails with `serve: failed: … already exists` (exit 1). With a pool (`pool.conf` in the serve volume, written when the pool has a host besides this machine), the client prefixes every ping line with the host's name and refuses a second start itself, before any start is sent: `home-launch: refused: #<N> is already on <name> (<container> <state>)` (exit 1). The script learns the setup from the ping answer it already has (`serve: ok` → single, `local: serve: ok` → pool) and holds the second-start check to that setup's wording. The two judgements are pure functions in a small sourced file, so the suite can run them on the lines the issue quotes without a container.

```mermaid
flowchart TD
    A[ping through the home container] --> B{answer}
    B -->|"serve: ok"| S[setup = single]
    B -->|"local: serve: ok"| P[setup = pool]
    B -->|anything else| F1[FAIL ping]
    S --> C[start, then second start]
    P --> C
    C --> D{setup}
    D -->|single| E1["exit 1 and 'serve: failed:'"]
    D -->|pool| E2["exit 1 and 'home-launch: refused: #N is already on name (codeo-owner-N running|stopped)'"]
    E1 --> G[container not rebuilt]
    E2 --> G
```

**Tech Stack:** Bash 3.2-portable shell; the repository's shell suite (`tests/host-launch.test.sh`).

**Spec:** none — a bug fix; the reasoning is in the Architecture paragraph and in `.codeo/334/plan.md` (Q1-Q4).

**Decisions (from the dossier).** Q1: the README gives one answer per setup, each sentence naming its setup and pointing at the other. Q2: the script is strict by setup. Q3: the "start lands on another host" false FAIL is not fixed here (filed separately). Q4: the stubbed suite cases are the proof; no task runs on the engineer's host. Rejected: one wording for both setups (needs a behaviour change, out of scope); accepting either wording on any host (would pass a pool host whose pre-check missed the container).

## Global Constraints

- **Invariants:** none configured (`.invariants` is unset), so there is no invariants check to make.
- **Documentation:** `.devcontainer/README.md` is the one page that moves (Task 3): *What is refused* (line 404) and *Rotation* (line 475). The protocol table (`ping` → `serve: ok`, line 394) is the service's own answer and stays. A `changelog.d/334.md` entry follows the existing convention.
- **Out of scope:** what the service or the client answers. `home-launch.sh`, `codeo-serve.sh` and `codeo-pool.sh` are not touched; the `--pool` branch of the script (its ping check and rotation checks) is not touched.
- **Order:** every task is proved by the `shell` suite in this checkout; no shared environment is configured and no task runs on the engineer's host.
- **Portability:** the script runs under macOS `/bin/bash` 3.2: no `${var,,}`, no associative arrays, no `mapfile`; regexes are held in variables.

## Review Focus

- A host with no pool: bare `serve: ok` and `serve: failed:` still pass. Task 1 pins it.
- A host with a pool: `local: serve: ok` and `home-launch: refused: #<N> is already on <name> (<container> running|stopped)` pass. Task 1 pins it.
- Strictness: a pool host answering a second start with `serve: failed:`, a single host answering with `refused`, a refusal naming another issue number, and exit 0 are all FAIL. Task 1 pins them.
- The README: each of the two sentences names its setup and the other one; neither says "is not a refusal" without the setup. Task 3 pins it.

---

## File Structure

- Create `tests/fixtures/serve-live-answers.sh` — `ping_setup` and `second_start_ok`, pure functions, sourced by the script and the suite.
- Modify `tests/serve-live.sh` — source the file; the no-`--pool` ping check (`:361-366`) and the second-start check (`:494-499`) use it; header (`:34-38`).
- Modify `tests/host-launch.test.sh` — new cases, listed in `cases=( … )`.
- Modify `.devcontainer/README.md` — lines 404 and 475.
- Create `changelog.d/334.md` — the entry.
- Create `docs/plans/2026-12-12-serve-live-pool-wording-334.md` — this plan (written at approval).

### Task 1: The two judgements, as functions the suite can run

**Files:**
- Create: `tests/fixtures/serve-live-answers.sh`
- Modify: `tests/host-launch.test.sh`

**Interfaces:**
- Produces: `ping_setup <rc> <out>` — prints `single` when `<rc>` is 0 and `<out>` holds a line exactly `serve: ok`; prints `pool` when `<rc>` is 0 and `<out>` holds a line exactly `local: serve: ok`; otherwise prints nothing and returns 1. `second_start_ok <setup> <rc> <out> <issue> <container>` — returns 0 when `<rc>` is 1 and, for `single`, `<out>` contains `serve: failed:`; for `pool`, `<out>` holds a line `home-launch: refused: #<issue> is already on <name> (<container> running)` or `… stopped)`, `<name>` being a pool name (`[a-z][a-z0-9-]*`); returns 1 otherwise, and for any other setup.
- Consumes: `fail`, `$repo` (the suite's).

- [ ] **Step 1: Write the failing cases** in `tests/host-launch.test.sh`, each sourcing `$repo/tests/fixtures/serve-live-answers.sh` in a subshell: `t_serve_live_ping_setup` (bare `serve: ok` → `single`; `local: serve: ok` → `pool`; `local: serve: ok` among other host lines → `pool`; `serve: ok` with rc 1, `local: did not answer`, and empty output → return 1 and print nothing) and `t_serve_live_second_start_is_judged_by_setup` (single + rc 1 + `serve: failed: codeo-tester-5 already exists …` → 0; pool + rc 1 + `home-launch: refused: #5 is already on local (codeo-tester-5 running)` → 0, and with `stopped` and a name `mac2` → 0; pool + `serve: failed: …` → 1; single + the refusal line → 1; the refusal naming `#6` → 1; rc 0 → 1; rc 2 → 1; setup `bogus` → 1). List both after `t_serve_live_header_names_gh_and_sshd` in `cases=( … )`.
- [ ] **Step 2: Run them to see them fail.** Proof of red: `bash tests/host-launch.test.sh`. Expected: `FAIL` for both cases (the sourced file does not exist).
- [ ] **Step 3: Implement** `tests/fixtures/serve-live-answers.sh` with the two functions (a `# shellcheck shell=bash` header, no `set` options, no top-level commands: it is sourced).
- [ ] **Step 4: Run the cases to see them pass.** Proof: `bash tests/host-launch.test.sh`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `tests/fixtures/serve-live-answers.sh` and `tests/host-launch.test.sh`: `test: judge the live script's ping and second-start answers by setup (#334)`.

### Task 2: The script uses them

**Files:**
- Modify: `tests/serve-live.sh`
- Modify: `tests/host-launch.test.sh`

**Interfaces:**
- Consumes: Task 1's functions.
- Produces: in `tests/serve-live.sh`, the no-`--pool` ping check sets `setup` and passes as `ping answers serve: ok` (single) or `ping answers local: serve: ok (this host has a pool)` (pool), else `FAIL ping answers serve: ok` with the existing detail; the second-start check passes as `second start is refused (<setup wording>)` and fails with the output; the header comment (`:34-38`) names both wordings.

- [ ] **Step 1: Write the failing case.** `t_serve_live_header_names_both_setups` in `tests/host-launch.test.sh`: `bash tests/serve-live.sh --help` output contains `local: serve: ok` and `home-launch: refused: #<N> is already on`; the script sources `tests/fixtures/serve-live-answers.sh` (`grep -qF 'serve-live-answers.sh' "$repo/tests/serve-live.sh"`); it no longer holds the old single-wording check (`! grep -qF 'grep -q '"'"'^serve: ok'"'"' "$repo/tests/serve-live.sh"` expressed as a fixed-string grep for the removed line). List it after Task 1's cases.
- [ ] **Step 2: Run it to see it fail.** Proof: `bash tests/host-launch.test.sh`. Expected: `FAIL t_serve_live_header_names_both_setups`.
- [ ] **Step 3: Implement.** Source the file after `root=` is set; replace the `elif … '^serve: ok'` branch with `setup=$(ping_setup "$rc" "$out")` and the two pass lines; replace the second-start `if` with `second_start_ok "${setup:-single}" "$rc" "$out" "$issue" "codeo-$owner-$issue"`; update the header's case list (`:34-38`) to say a ping answers `serve: ok` without a pool and `<name>: serve: ok` with one, and that a second start is refused as `serve: failed:` or `home-launch: refused: …` accordingly. Leave the `--pool` branch as it is.
- [ ] **Step 4: Run to see it pass.** `bash tests/host-launch.test.sh` → `all cases passed`; `bash -n tests/serve-live.sh` → exit 0.
- [ ] **Step 5: Commit**: `fix: accept the pool wording for the ping and second-start checks in tests/serve-live.sh (#334)`.

### Task 3: The README, one answer per setup

**Files:**
- Modify: `.devcontainer/README.md` (lines 404 and 475)
- Create: `changelog.d/334.md`
- Modify: `tests/host-launch.test.sh`

**Interfaces:**
- Consumes: nothing from the other tasks.
- Produces: case `t_readme_gives_one_answer_per_setup`.

- [ ] **Step 1: Write the failing case.** `t_readme_gives_one_answer_per_setup`: in `.devcontainer/README.md`, the paragraph holding `already exists` contains `without a pool` and `home-launch: refused: #<N> is already on`; the *Rotation* bullet holding `is already on <name>` contains `without a pool` and `serve: failed:`; `changelog.d/334.md` exists and cites `#334`.
- [ ] **Step 2: Run it to see it fail.** Proof: `bash tests/host-launch.test.sh`. Expected: `FAIL t_readme_gives_one_answer_per_setup`.
- [ ] **Step 3: Implement.** Line 404: the existing-container sentence says that on a home machine without a pool the service answers `serve: failed: <reason>` (exit 1) because `codeo-container.sh` stops with "already exists", and that with a pool the client refuses first with `home-launch: refused: #<N> is already on <name> (<container> <state>)` (see *Rotation*); both end "remove the old container with `codeo rm <N>`". Line 475: the bullet gains "Without a pool the service answers instead (`serve: failed: …`, see *What is refused*)." `changelog.d/334.md` in the #371 format (`Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes`, one bullet citing #334).
- [ ] **Step 4: Run to see it pass.** `bash tests/host-launch.test.sh` → `all cases passed`; documentation links resolve: `bash tests/links.test.sh` → exit 0; whole suite: `bash tests/run.sh` → exit 0.
- [ ] **Step 5: Commit**: `docs: give one answer per setup for a second start of an issue (#334)`.

## Self-review

- **Spec coverage:** criterion 1 (no FAIL for the two checks on a pool host) — Tasks 1-2, replaying the issue's quoted lines; criterion 2 (the README states one answer) — Task 3, per Q1; the out-of-scope line is respected (no service or client file changes).
- **Proportion:** a helper file for two small functions is more than the three-line fix needs, and is there so the suite can prove the checks without a container (Q4); the alternative, editing the two conditions in place, would leave the criterion proved only by a live run.
