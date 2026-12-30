# Plan: Complete the doctor warning rows and two related statements (#735)

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:executing-plans` (or `superpowers:subagent-driven-development`) to execute this plan task-by-task.

## Goal

`docs/skills.md`, `docs/troubleshooting.md` and `CONTRIBUTING.md` state which `/codeo:doctor` rows can be ⚠️ and what the test SSH guard covers, as `scripts/doctor.sh` and the test harness behave.

## Architecture

Three Markdown edits and one changelog fragment. `scripts/doctor.sh` is the source of truth and is read, not changed.

## Tech Stack

Markdown, checked by `bash tests/run.sh`.

**Spec:** [issue #735](https://github.com/kbajpai/codeo/issues/735) — acceptance criteria.

## Global Constraints

- Do not change `scripts/doctor.sh`, `tests/run.sh`, `tests/git-env.sh` or any other code.
- Write in the present tense, describing current behavior: no issue numbers, no "now" or "no longer" in the pages.
- The `## doctor` row inventory and check counts in `docs/skills.md` stay as they are; they are separate work.
- No wiki page changes, and no diagram changes.
- No shared environment: every task is proved in this checkout.

## Review Focus

- A row name in the list that is spelled differently from the script's: a reader searching for the row finds nothing.
- A reason that claims ⚠️ for a case the script reports as ❌ (rulesets unavailable is ⚠️ only under the local gate).
- A `team-*` row read as printing on every run: all but `team-config` print only with `doctor.sh --team`, which the troubleshooting page says.
- A broken `troubleshooting.md#checks-from-codeodoctor` link (`tests/links.test.sh`).
- The SSH sentence read as "no test can reach a real host": it must say a direct `ssh` call is not covered.

## File Structure

- `docs/skills.md` — the ⚠️ list and the `git-identity` sentence under `## doctor`
- `docs/troubleshooting.md` — the **plugin-allow.** entry
- `CONTRIBUTING.md` — the SSH-guard sentence under `## Tests`
- `changelog.d/735.md` — changelog fragment (new file)
- `docs/plans/735-doctor-warning-rows.md` — this plan

## Tasks

### Task 1: The ⚠️ list in `docs/skills.md`

**Files:** Modify `docs/skills.md`, section `## doctor`, the long paragraph that starts "The script runs twenty-one checks".

- [ ] **Step 1: Run the coverage check and see it fail**

```bash
s=$(grep -o 'The rows that can be ⚠️ are.*It runs every check' docs/skills.md); for r in $(grep -o 'report unverified [a-z0-9-]*' scripts/doctor.sh | awk '{print $3}' | sort -u); do grep -qF "\`$r\`" <<<"$s" || echo "missing $r"; done
```

Expected: eleven `missing …` lines (`commit-signing`, `git-identity`, `ruleset`, `ruleset-base`, `ruleset-branches`, `ruleset-tags`, `secret-scanning`, `team-config`, `team-members`, `team-org-2fa`, `team-token-scopes`).

- [ ] **Step 2: Replace the `git-identity` sentence's ending**

After "because every commit codeo makes needs both." add:

> With both set, the row is ⚠️ when `user.email` does not match a verified GitHub email or cannot be checked against GitHub.

- [ ] **Step 3: Edit the sentence that starts "The rows that can be ⚠️ are"**

Keep the entries for `plugin-pin`, `plugin-allow`, `gh-scopes`, `actions-policy`, `superpowers`, `agy`, `wiki` and `gate` as they are.

Insert between the `gh-scopes` entry and the `ruleset-review` entry:

> `ruleset` (no integration id pinned on `codeo/gate`, `strict_required_status_checks_policy` disabled, or rulesets unavailable on the repository's GitHub plan under the local gate), `ruleset-base`, `ruleset-branches` and `ruleset-tags` (rulesets unavailable on the plan under the local gate),

Replace the `ruleset-review` and `ruleset-bypass` entries with:

> `ruleset-review` (solo exception under the local gate with code-owner review on, pull-request review hardening parameters disabled, or rulesets unavailable on the plan under the local gate), `ruleset-bypass` (bypass actors are visible to repository admins only, or rulesets unavailable on the plan under the local gate),

Insert after the `ruleset-bypass` entry:

> `git-identity` (`user.email` does not match a verified GitHub email, or cannot be checked against GitHub), `commit-signing` (the base branch does not require signed commits, a signing ruleset also covers `codeo-claim/**` or `codeo-live/**`, or signing cannot be checked), `secret-scanning` (secret scanning or push protection is not enabled, or cannot be checked), `team-config` (the `users[]` fallback is used, or the local team config differs from the one on `origin`'s base branch), `team-org-2fa` (no `team.org`, or the organization's 2FA setting cannot be read), `team-members` (memberships or permissions cannot be verified), `team-token-scopes` (a non-owner token carries overly broad scopes, or its scopes cannot be inspected),

Replace the `image` and `host-service` entries with:

> `image` (no record, built another way, or not checked because the working-tree `image-check.sh` differs from the base branch's), `host-service` (silent, hung pool, no host service configured, no ssh, timed out after 40 s, no `timeout`/`gtimeout`, or not checked because the working-tree `home-launch.sh` differs from the base branch's),

Add this sentence straight after the list's closing sentence, before "It runs every check":

> The `commit-signing`, `secret-scanning` and `team-*` rows are described in [Checks from /codeo:doctor](troubleshooting.md#checks-from-codeodoctor).

- [ ] **Step 4: Run the coverage check again**

The command of step 1. Expected: no output.

- [ ] **Step 5: Run the page tests**

Run: `bash tests/run.sh links skills-doc` — expected: ends `all cases passed`.

- [ ] **Step 6: Commit** `docs/skills.md`.

### Task 2: plugin-allow entry, SSH-guard sentence, changelog

**Files:** Modify `docs/troubleshooting.md`, `CONTRIBUTING.md`; create `changelog.d/735.md`.

- [ ] **Step 1: `docs/troubleshooting.md`, **plugin-allow.** entry**

Insert before the sentence "With an unusable config the line is `skipped: config is unusable`; fix the config first.":

> `cannot verify, default branch lookup on origin timed out` and `cannot verify, origin did not answer default branch lookup` show ⚠️ in the table and print as `ok` in plain text: `origin/HEAD` is not set and `git ls-remote` against `origin` did not complete, so nothing about the pin is checked. Check the network and the credentials for `origin` and run `doctor` again, or run `git fetch origin` and `git remote set-head origin <base>` so no lookup is needed.

- [ ] **Step 2: `CONTRIBUTING.md`, `## Tests`**

In the paragraph after the `bash tests/run.sh` block, replace "so tests never contact real SSH hosts unless a test explicitly overrides `GIT_SSH_COMMAND`." with:

> so SSH that `git` starts never contacts a real host unless a test explicitly overrides `GIT_SSH_COMMAND`. The guard does not cover a direct `ssh` call.

- [ ] **Step 3: Create `changelog.d/735.md`**

```markdown
- Docs: the `/codeo:doctor` ⚠️ row list names every row that can be unverified, the **plugin-allow** troubleshooting entry covers a default-branch lookup that does not complete, and `CONTRIBUTING.md` says the test SSH guard covers SSH started by `git`.
```

- [ ] **Step 4: Check the text and the fragment**

Run: `grep -c 'origin did not answer default branch lookup' docs/troubleshooting.md; grep -c 'SSH that `git` starts' CONTRIBUTING.md; bash tools/changelog.sh cat | grep -c 'row list names every row'`
Expected: `1`, `1`, `1`.

- [ ] **Step 5: Run the whole suite**

Run: `bash tests/run.sh` — expected: ends `all cases passed`.

- [ ] **Step 6: Commit** the three files.
