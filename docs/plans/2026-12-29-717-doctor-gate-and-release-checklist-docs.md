# Correct Doctor `gate` Row and Release Checklist Default-Branch Review Settings (#717)

> **REQUIRED SUB-SKILL:** Use `superpowers:executing-plans` (or `superpowers:subagent-driven-development`) to execute this plan task-by-task.

**Goal:** Align `docs/skills.md` (doctor `gate` row description) with `scripts/doctor.sh`, and align `docs/release-checklist.md` (bootstrap command and default-branch ruleset description) with `.github/rulesets/default-branch.json`.

**Architecture:** Documentation-only updates in `docs/skills.md`, `docs/release-checklist.md`, and `changelog.d/717.md`; no code, ruleset, or doctor behavior changes.

**Tech Stack:** Markdown documentation, validated via `scripts/containers.sh --check`, `tests/links.test.sh`, and `tests/run.sh`.

## Global Constraints

- Do not change any ruleset JSON or what `scripts/doctor.sh` checks.
- Do not touch the pages listed in #706 (`CONTRIBUTING.md`, `docs/setting-up.md`, `docs/troubleshooting.md`).
- Write all documentation in present tense describing current behavior without referencing issue numbers.

## File Structure

- `docs/skills.md`
- `docs/release-checklist.md`
- `changelog.d/717.md`

## Tasks

- [ ] **Task 1: Update the doctor `gate` row description in `docs/skills.md`**
  - Replace the stale `shellcheck` / `tools/shellcheck.sh --pin` probe claim in `docs/skills.md` (`## doctor`) with what `scripts/doctor.sh` checks: `flock`, `setsid` (util-linux 2.24+ with `--wait`, Linux only), `git`, `gh`, `jq`; `openssl` when `gate.appId` is set; `docker` when any suite uses `runner: "container"` and `gate.linuxMode` is not `required`; `tar` when `gate.macMode` (with a `macos` suite, or no suites yet) or `gate.linuxMode` (with a non-`macos` suite, or no suites yet) is not `off`; declared `runner: "host"` `suites[].preflight` commands only when `--run-probes` is passed and `gate.linuxMode` is not `required` (otherwise `unverified` with `suite preflight skipped`); `timeout`/`gtimeout` warning; `gate.appId` + local `runner: "host"` warning (`unverified`); `gate.linuxHost` (`pool` or `ssh`) probe (`fail` under `required`, `unverified` falling back to local under `optional`); and `gate.macHost` `ssh` probe (`fail` under `required`, `unverified` under `advisory`). Update the ⚠️ `gate` summary list in the same paragraph accordingly.
  - **Proof of done:** `bash tests/links.test.sh` exits `0` and prints `all cases passed`.

- [ ] **Task 2: Update the bootstrap command and ruleset description in `docs/release-checklist.md` and add `changelog.d/717.md`**
  - Update `docs/release-checklist.md`:
    - Remove the `jq` override in step 4's bootstrap command that cleared `required_approving_review_count` and `require_code_owner_review` on `default-branch.json`, creating `default-branch.json` verbatim alongside `issue-branches` and `release-tags`.
    - Update the `default branch` bullet and preamble/step-4 prose so they state that `default-branch.json` requires 1 approving review and code-owner review in both `github` and `local` modes (with admin bypass in `pull_request` mode).
  - Add `changelog.d/717.md`.
  - **Proof of done:** `bash scripts/containers.sh --check` and `bash tests/links.test.sh` exit `0`.
