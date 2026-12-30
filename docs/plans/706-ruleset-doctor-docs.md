# Plan: Correct outdated branch-ruleset and doctor documentation (#706)

> **REQUIRED SUB-SKILL:** Use `superpowers:executing-plans` (or `superpowers:subagent-driven-development`) to execute this plan task-by-task.

## Goal

Update `CONTRIBUTING.md`, `docs/setting-up.md`, `docs/skills.md`, and `docs/troubleshooting.md` so all descriptions of branch rulesets, `/codeo:doctor`'s ruleset rows under `local` and solo repositories, and `/codeo:docs`'s wiki step match current behavior.

## Architecture

Pure documentation edits across four Markdown pages in present tense with no code, ruleset, or wiki changes.

## Tech Stack

- Markdown documentation verified by `tests/links.test.sh`, `tests/skills-doc.test.sh`, `tests/run.sh`, and `scripts/containers.sh --check`.

## Global Constraints

- Do not alter any ruleset JSON or `scripts/doctor.sh`.
- Write in present tense describing current behavior (no issue numbers or "now" / "no longer").
- Keep all internal anchor links valid (`tests/links.test.sh`).

## File Structure

- `CONTRIBUTING.md` — correct which `/codeo:doctor` ruleset rows run under `local` (confirming the review requirement and admin `pull_request` bypass from `.github/rulesets/default-branch.json` remain accurate)
- `docs/setting-up.md` — mention and link the solo-repository `ruleset-review` exception under `local` where `ruleset-review` failing is described
- `docs/skills.md` — add `ruleset-review` to the list of `/codeo:doctor` rows that can be ⚠️, and state what happens to `/codeo:docs wiki` when a pushed docs branch is abandoned
- `docs/troubleshooting.md` — qualify `gate.requireApproval: false` under **ruleset-review.** to note it only clears the row when one collaborator has push access
- `changelog.d/706.md` — single-bullet changelog fragment

## Tasks

- [ ] **Task 1: Update `CONTRIBUTING.md`**
  - In **The local merge queue here**, confirm `default branch` describes 1 approving review, code-owner review, and admin `pull_request` bypass (matching `.github/rulesets/default-branch.json`), and replace the outdated claim that `/codeo:doctor` reads rulesets only for `ruleset-claims` under `local` with the accurate statement that all seven ruleset rows (`ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags`, `ruleset-claims`) run under `local`.
  - Proof of done: `bash tests/links.test.sh` passes and text matches `.github/rulesets/default-branch.json` and `scripts/doctor.sh`.

- [ ] **Task 2: Update `docs/setting-up.md`**
  - Where `ruleset-review` is described as showing ❌ until the base branch requires a reviewed pull request (lines 81 and 213), mention the solo-repository exception under the local gate and link to [`ruleset-review`](troubleshooting.md#checks-from-codeodoctor).
  - Proof of done: `bash tests/links.test.sh` passes.

- [ ] **Task 3: Update `docs/skills.md` and `docs/troubleshooting.md`, and add `changelog.d/706.md`**
  - In `docs/skills.md` (`## doctor`), include `ruleset-review` in "The rows that can be ⚠️ are ...".
  - In `docs/skills.md` (`## docs`), state what happens to the wiki step when a pushed docs branch is abandoned instead of merged.
  - In `docs/troubleshooting.md` (`**ruleset-review.**`), state that setting `gate.requireApproval` to `false` clears the row only when exactly one collaborator has push access.
  - Add `changelog.d/706.md`.
  - Proof of done: `bash tests/links.test.sh`, `bash tests/skills-doc.test.sh`, `bash tests/release.test.sh`, and `bash scripts/containers.sh --check` pass.
