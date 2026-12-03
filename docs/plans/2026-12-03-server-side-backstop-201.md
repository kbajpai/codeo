# Server-side backstop (#201) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Back the client-side guards with GitHub-side rules (issue-branch rules, CODEOWNERS, a base-branch `qc-verdict`, a pinned and allow-listed plugin install) and make `codeo doctor` and the release checklist assert them.

**Architecture:** The rulesets become reviewable JSON files under `.github/rulesets/`, applied and compared with the live repository by one script, `tools/rulesets.sh`. `doctor` reads the effective rules and the ruleset list and reports one named row per rule group. `plugins.sh` reads its allow-list from the default branch on `origin`, never from the checkout it is installing for. The pull request that adds these cannot apply the rulesets: the engineer does that after the merge (Task 9).

**Tech Stack:** bash, `jq`, `gh api`, GitHub rulesets and Actions. Tests are `tests/*.test.sh`, run by `bash tests/run.sh [pattern]`.

**Spec:** `.codeo/201/plan.md` Q1-Q10 (the decisions) and issue #201. No separate reference doc: the rules are documented in `docs/release-checklist.md`, `docs/handoff.md` and `docs/troubleshooting.md` by Task 7.

## Global Constraints

- No invariants document is configured (`invariants` is unset), so there is nothing to check against.
- **Order.** No task needs the shared environment (none is configured). Every task but the last is proved in this checkout by `bash tests/run.sh <pattern>`, a subset of the `shell` suite's own `test` command; Task 8 runs the whole suite. Task 9 is the engineer's action after the merge.
- **What each task's proof is.** The `shell` suite has no `filter`, so a task's proof names the test file stem as the `run.sh` pattern (it runs every `tests/*<pattern>*.test.sh`) and the result it must give: `all passed`-style exit 0. A documentation task is proved by `bash tests/run.sh links` (every relative link resolves) plus the page-specific test it names.
- **The shared lease.** The footprint's `exclusive: skill:close` is taken by `/codeo:plan` at its hand-off, because Task 6 edits `skills/close/SKILL.md` and `tests/close-skill.test.sh`.
- **Overlaps.** #262 and #263 also edit `templates/containers.manifest`, `docs/setting-up.md` and `docs/container-templates.md`, on other lines. Whichever merges second rebases and re-runs `bash scripts/containers.sh --stamp` (Q9, Q10).
- **The main-checks ruleset never carries a review rule.** It has no bypass actor, so a review requirement there would lock the owner out of every merge. Only the default-branch ruleset requires review, and its admin bypass is `pull_request` mode (Q1).
- **The allow-list is never read from the checkout it protects.** `plugins.sh` reads `origin`'s default-branch copy of `.codeo/config.json`; the default branch is `origin/HEAD`, never the checkout config's `baseBranch`, which a branch controls. An unreadable base copy refuses (fail closed). No environment variable overrides this, because a branch's `devcontainer.json` sets the container's environment.
- **Gating scripts run from the base.** `qc-verdict` runs in a `pull_request_target` workflow that checks out the base branch and fetches the pull request's head as data only; nothing from the head executes there. `tests` stays on `pull_request`, behind the code-owner review of `tests/**` and `.github/**` (Q3).
- **Template stamps.** `plugins.sh` is a managed template: its `# codeo-template:` revision is bumped with `bash scripts/containers.sh --stamp`, which rewrites the manifest line.
- **Documentation moves** (Task 7): `docs/configuration.md`, `docs/release-checklist.md`, `docs/handoff.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/skills.md`, `docs/skills-inventory.md`. No wiki.
- **Out of scope:** D12 (assignee and override policy as a structured field), D13 (merge methods, branch auto-delete), removing the head-run `qc-verdict` job from `ci.yml` (follow-up once the new workflow is on `main`), and a live non-owner test (a line in the release checklist for when a second collaborator exists).

## Review Focus

- A pull request that edits `.codeo/config.json` to add its own `plugin.repo` to `plugin.allow`: `plugins.sh` must still refuse, because the list comes from `origin`'s base copy (Task 4).
- The base copy is unreadable (no network, no `origin/HEAD`, no `.codeo/config.json` on the base): `plugins.sh` refuses; `doctor`'s `plugin-allow` row fails when a pin exists (Tasks 4, 5).
- `plugin.ref` that is neither `vX.Y.Z` nor 40 hex characters, or an annotated tag whose peeled commit differs from `plugin.sha`: refused (Task 4).
- A non-admin runs `doctor`: GitHub omits `bypass_actors`, and `ruleset-bypass` must say `cannot verify`, not pass or fail (Task 3).
- A fresh repository with no rulesets: every new row fails with the rule it lacks, and none crashes on an empty list (Task 3).

---

## File Structure

| Path | Responsibility |
|---|---|
| `.github/CODEOWNERS` (new) | the paths whose change needs the owner's review |
| `.github/rulesets/*.json` (new) | the four rulesets, as `gh api` bodies |
| `.github/workflows/qc-verdict.yml` (new) | `qc-verdict` from the base branch's script |
| `tools/rulesets.sh` (new) | `check` compares the files with the live repository; `apply` creates or updates by name |
| `scripts/doctor.sh` | the new `ruleset-*` rows, the integration-id check, `plugin-allow` |
| `.devcontainer/scripts/plugins.sh` | allow-list, ref form and `plugin.sha` check before `codeo` is installed |
| `lib/codename.sh`, `scripts/setup.sh` | `/codeo:setup --containers` also writes `plugin.sha` when it writes `plugin.ref` |
| `lib/config-keys.tsv`, `lib/env.sh` | the keys `plugin.allow`, `plugin.allow.[]`, `plugin.sha` |
| `skills/close/SKILL.md`, `skills/doctor/SKILL.md`, `docs/skills-inventory.md`, `tests/fixtures/skills-inventory.rules.sha256` | close expects a refused branch deletion; doctor's skill text lists the new rows |
| `examples/csharp-angular/scripts/host-run.sh` | accepts the new `ruleset-*` failures a fresh repository shows |
| `changelog.d/201.md` | the release note |

## Tasks

### Task 1: CODEOWNERS, the four ruleset files, and `tools/rulesets.sh`

**Files:**
- Create: `.github/CODEOWNERS`, `.github/rulesets/default-branch.json`, `.github/rulesets/main-checks.json`, `.github/rulesets/issue-branches.json`, `.github/rulesets/release-tags.json`, `tools/rulesets.sh`, `tests/rulesets.test.sh`

**Interfaces:**
- Produces: `bash tools/rulesets.sh check|apply [--repo <owner/name>]`. `check` is read-only: exit 0 when every file's ruleset exists live with the file's `name`, `target`, `enforcement`, `conditions` and `rules` contained in the live value and `bypass_actors` equal to it, and `.github/CODEOWNERS` lists the six required paths; exit 1 with one `rulesets: <name>: <what differs>` line per difference. `apply` creates a missing ruleset with `POST repos/<r>/rulesets` and updates an existing one by id with `PUT`; exit 0, or 1 naming the failing ruleset. Both read `gh` from `PATH`; the repo defaults to `.repo.owner/.repo.name` of the config.
- Ruleset contents (the decisions):
  - `default-branch.json`, name `default branch: PR only, no force-push, no delete`, `~DEFAULT_BRANCH`: `pull_request` with `required_approving_review_count: 1` and `require_code_owner_review: true`, `non_fast_forward`, `deletion`; bypass actor `{actor_id: 5, actor_type: RepositoryRole, bypass_mode: pull_request}`.
  - `main-checks.json`, name `main-checks`, `~DEFAULT_BRANCH`: `deletion`, `non_fast_forward`, `required_status_checks` for `tests` and `qc-verdict`, both with `integration_id: 15368`, and `pull_request` with count 0 and no code-owner review (Global Constraints); `bypass_actors: []`.
  - `issue-branches.json`, name `issue branches: no force-push, no delete`, includes `refs/heads/feat/**`, `fix/**`, `docs/**`, `issue/**`; rules `deletion`, `non_fast_forward`; admin bypass `always`.
  - `release-tags.json`: the existing `release tags: owner only` ruleset, unchanged.
- CODEOWNERS owner `@kbajpai` for: `/.codeo/config.json`, `/.codeo/overlays/`, `/.github/`, `/scripts/qc-verdict.sh`, `/scripts/overlap.sh`, `/lib/env.sh`, `/tests/`, `/.devcontainer/`, `/templates/containers/`, `/tools/`.

- [ ] **Step 1: Write `tests/rulesets.test.sh`** with a stub `gh` (as `tests/doctor.test.sh` does: a `$work/bin/gh` that logs its arguments and answers from files). Cases: `rulesets_check_passes_when_live_matches`, `rulesets_check_names_a_missing_ruleset`, `rulesets_check_fails_when_the_bypass_differs` (live has an `always` bypass on the default-branch ruleset), `rulesets_check_fails_when_codeowners_lacks_a_path` (one case per required path), `rulesets_apply_posts_a_missing_ruleset_and_puts_an_existing_one`, `rulesets_files_keep_main_checks_free_of_a_review_rule` (reads the JSON: `main-checks.json` has `required_approving_review_count == 0`, `require_code_owner_review == false`, `bypass_actors == []`), `rulesets_files_are_valid_gh_bodies` (every file parses with `jq` and has `name`, `target`, `enforcement`, `rules`).
- [ ] **Step 2: Run** `bash tests/run.sh rulesets`. Expected: FAIL, `tools/rulesets.sh` and the files do not exist.
- [ ] **Step 3: Create the four JSON files and `.github/CODEOWNERS`** as the Interfaces block fixes them.
- [ ] **Step 4: Implement `tools/rulesets.sh`**, `--help` text first (the header comment style of `tools/release.sh`), exit 2 on a usage error. `check` compares with `jq` `contains` for `conditions` and `rules`, and `==` for `bypass_actors`.
- [ ] **Step 5: Proof.** Run `bash tests/run.sh rulesets`. Expected: exit 0, no `FAIL` line.
- [ ] **Step 6: Commit** `.github/CODEOWNERS .github/rulesets tools/rulesets.sh tests/rulesets.test.sh` as `feat: add CODEOWNERS and the ruleset files with a check and apply script (#201)`.

### Task 2: `qc-verdict` from the base branch

**Files:**
- Create: `.github/workflows/qc-verdict.yml`
- Modify: `tests/rulesets.test.sh`

**Interfaces:**
- Produces: a workflow named `qc-verdict` with one job `qc-verdict`, triggered by `pull_request_target` (types `opened`, `synchronize`, `reopened`), `permissions: contents: read`. It checks out the default (base) ref with `persist-credentials: false` and `fetch-depth: 0`, fetches `refs/pull/<number>/head` as data, and runs `bash scripts/qc-verdict.sh "origin/$BASE_REF" "$HEAD_SHA"` with both values passed through `env:`, never interpolated into the script text. `ci.yml` is not edited: the head-run job keeps reporting until the follow-up (Notes of the dossier), because the new workflow cannot report on the pull request that adds it.

- [ ] **Step 1: Add the failing cases to `tests/rulesets.test.sh`** (they read the workflow as text): `qc_workflow_triggers_on_pull_request_target`, `qc_workflow_never_checks_out_the_head` (no `ref:` key under `actions/checkout`, no `head_ref`, no `head.ref`), `qc_workflow_passes_untrusted_values_through_env` (no `${{` inside any `run:` block), `qc_workflow_job_is_named_qc_verdict`.
- [ ] **Step 2: Run** `bash tests/run.sh rulesets`. Expected: FAIL, the workflow file is missing.
- [ ] **Step 3: Write the workflow** as the Interfaces block fixes it.
- [ ] **Step 4: Proof.** `bash tests/run.sh rulesets` exits 0. Then `bash scripts/qc-verdict.sh origin/main HEAD` exits 0 locally (the script the workflow runs, on this branch).
- [ ] **Step 5: Commit** as `feat: run qc-verdict from the base branch in a pull_request_target workflow (#201)`.

### Task 3: `doctor`'s ruleset rows

**Files:**
- Modify: `scripts/doctor.sh` (the ruleset block, lines ~250-280, and the header comment), `tests/doctor.test.sh`

**Interfaces:**
- Produces, in this order after `ruleset`: `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`. Messages:
  - `ruleset` additionally fails `<context> has integration id <id>, not 15368 (GitHub Actions)` (an absent id counts as a mismatch).
  - `ruleset-base`: the effective rules for the base branch must include `pull_request`, `non_fast_forward` and `deletion`; fail `<base> lacks: <rules>`.
  - `ruleset-review`: the highest `required_approving_review_count` across the effective `pull_request` rules must be at least 1 and one must set `require_code_owner_review`; fail `<base> requires <n> approving review(s), code-owner review <on|off>`.
  - `ruleset-bypass`: from `gh api repos/<r>/rulesets` and one `gh api repos/<r>/rulesets/<id>` per ruleset targeting the base branch (`~DEFAULT_BRANCH` or `refs/heads/<base>`): fail `<ruleset> lets <actor_type> <actor_id> bypass always: set bypass_mode to pull_request` for any `always`; when a ruleset has no `bypass_actors` key (a non-admin reads it), `ok ... cannot verify, bypass actors are visible to repository admins only`.
  - `ruleset-branches`: active branch rulesets whose `ref_name.include` covers `refs/heads/feat/**`, `fix/**`, `docs/**` and `issue/**`, each with `deletion` and `non_fast_forward`; fail `no active ruleset blocks deletion and force-push on: <prefixes>`.
  - Any unreadable `gh api` answer is a `fail <row>: could not read ...`, never a pass.
- The `tests/doctor.test.sh` `gh` stub gains `api repos/*/rulesets` and `api repos/*/rulesets/<id>` answers, and its `api repos/*` branch answers the full healthy rule set with `integration_id: 15368`. A healthy project now prints 17 `ok` lines (13 + 4; Task 5 adds the 18th).

- [ ] **Step 1: Write the failing cases:** `doctor_fails_ruleset_when_a_check_has_the_wrong_integration_id`, `doctor_fails_ruleset_base_without_non_fast_forward`, `doctor_fails_ruleset_review_at_zero_approvals`, `doctor_fails_ruleset_review_without_code_owner_review`, `doctor_fails_ruleset_bypass_on_an_always_actor`, `doctor_says_cannot_verify_when_bypass_actors_are_hidden`, `doctor_fails_ruleset_branches_when_a_prefix_is_missing`, `doctor_reports_every_new_row_on_a_repository_with_no_rulesets` (empty lists: four named fails, exit non-zero, no crash). Update the existing counts and the markdown order (`config,schema,plugin-pin,...,ruleset,ruleset-base,ruleset-review,ruleset-bypass,ruleset-branches,suites,...`).
- [ ] **Step 2: Run** `bash tests/run.sh doctor`. Expected: FAIL on the new cases and the changed counts.
- [ ] **Step 3: Implement the rows** in `scripts/doctor.sh`, sharing one read of the effective rules; the constant `actions_app_id=15368` is named once. Update the header comment's check list.
- [ ] **Step 4: Proof.** `bash tests/run.sh doctor` exits 0.
- [ ] **Step 5: Commit** as `feat: doctor asserts the whole ruleset, one row per rule group (#201)`.

### Task 4: `plugins.sh` allow-list, ref form and `plugin.sha`; the config keys

**Files:**
- Modify: `.devcontainer/scripts/plugins.sh`, `templates/containers.manifest` (through `--stamp`), `lib/config-keys.tsv`, `lib/env.sh`, `tests/devcontainer.test.sh`

**Interfaces:**
- Consumes: nothing from earlier tasks.
- Produces: config keys `plugin.allow` (array of `owner/name`) and `plugin.sha` (40 hex characters), registered in `lib/config-keys.tsv` and the key list in the header of `lib/env.sh`.
- `plugins.sh`, before it installs or replaces `codeo`: `base_config()` prints origin's default-branch `.codeo/config.json` (the default branch from `refs/remotes/origin/HEAD`, else `git ls-remote --symref origin HEAD`; `git fetch -q origin <base>` bounded by `timeout 20`; `git show origin/<base>:.codeo/config.json`). Refuses, on stderr as `plugins: refusing <repo>@<ref>: <reason>` and exit 1 with `ok=` (superpowers is still installed), when: the base copy cannot be read; `plugin.repo` is not in the base's `plugin.allow` (default, when the base has none: just the base's own `plugin.repo`); `plugin.ref` is neither `^v[0-9]+\.[0-9]+\.[0-9]+$` nor 40 hex; `plugin.sha` is set and neither `git ls-remote https://github.com/<repo> refs/tags/<ref>` nor its `^{}` line equals it. A 40-hex `plugin.ref` skips the existing `ls-remote` existence check, which cannot resolve a SHA.

- [ ] **Step 1: Write the failing cases** in `tests/devcontainer.test.sh`'s `pl_*` harness (extend its stub `git` for `symbolic-ref`, `fetch`, `show` and `ls-remote` answers): `plugins_refuses_a_repo_the_base_does_not_allow`, `plugins_refuses_a_repo_the_branch_added_to_its_own_allow_list` (the checkout config lists it, the base copy does not), `plugins_refuses_a_ref_that_is_not_a_tag_or_a_sha`, `plugins_refuses_when_the_base_config_is_unreadable`, `plugins_refuses_a_tag_that_moved_off_plugin_sha`, `plugins_accepts_the_allowed_pin_and_a_matching_sha`, `plugins_still_installs_superpowers_when_codeo_is_refused`. Add `config_keys_table_lists_plugin_allow_and_sha` to the cases that compare `lib/config-keys.tsv` with `lib/env.sh`'s header (find it with `grep -ln config-keys tests/*.sh`).
- [ ] **Step 2: Run** `bash tests/run.sh devcontainer`. Expected: FAIL on the new cases.
- [ ] **Step 3: Implement** the gate in `plugins.sh` and register the keys.
- [ ] **Step 4: Re-stamp:** `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --check` must exit 0.
- [ ] **Step 5: Proof.** `bash tests/run.sh devcontainer` and `bash tests/run.sh container` exit 0, and `bash tests/run.sh template-manifest` exits 0.
- [ ] **Step 6: Commit** as `feat: plugins.sh installs only from the base branch's allow-list at a tag or SHA, checked against plugin.sha (#201)`.

### Task 5: `doctor`'s `plugin-allow` row, and `setup` writes `plugin.sha`

**Files:**
- Modify: `scripts/doctor.sh`, `lib/codename.sh`, `scripts/setup.sh`, `tests/doctor.test.sh`, `tests/setup.test.sh`

**Interfaces:**
- Consumes: the keys from Task 4.
- Produces: row `plugin-allow`, placed after `plugin-pin`: `ok not pinned` with no `plugin` key; otherwise the same rule as `plugins.sh` against `git show origin/<default branch>:.codeo/config.json` (fail `plugin.repo <r> is not in the allow-list on origin/<base>`, `plugin.ref <x> is neither vX.Y.Z nor a 40-character SHA`, `plugin.sha is not 40 hex characters`, `cannot read origin/<base>:.codeo/config.json`); `ok <repo>@<ref>` otherwise, adding `, plugin.sha set` when present. `plugins.sh` cannot source plugin code (it runs before the plugin is installed), so the rule is written twice and one shared fixture table in the tests pins both. `codeo_pin_sha <repo> <tag>` in `lib/codename.sh` prints the tag's commit (peeled when annotated) using `codeo_pin_url`'s base; `scripts/setup.sh --containers` writes `plugin.sha` beside `plugin.ref` only when it writes `plugin.ref` itself.

- [ ] **Step 1: Write the failing cases:** `doctor_plugin_allow_is_ok_when_not_pinned`, `doctor_plugin_allow_fails_a_repo_off_the_base_allow_list`, `doctor_plugin_allow_fails_when_the_base_config_is_unreadable`, `doctor_plugin_allow_fails_a_malformed_plugin_sha`, `setup_writes_plugin_sha_with_the_ref_it_writes`, `setup_leaves_an_existing_plugin_ref_and_sha_alone`; update the healthy counts to 18 and the markdown order.
- [ ] **Step 2: Run** `bash tests/run.sh doctor` and `bash tests/run.sh setup`. Expected: FAIL on the new cases.
- [ ] **Step 3: Implement** the row, `codeo_pin_sha` and the setup change.
- [ ] **Step 4: Proof.** `bash tests/run.sh doctor`, `bash tests/run.sh setup` and `bash tests/run.sh config-keys` (if no file matches, `bash tests/run.sh doctor` again, which holds the `config-keys` row's cases) exit 0.
- [ ] **Step 5: Commit** as `feat: doctor checks the plugin pin against the base branch's allow-list; setup records plugin.sha (#201)`.

### Task 6: `/codeo:close` expects a refused branch deletion

**Files:**
- Modify: `skills/close/SKILL.md` (the `close-08` rule, around step 14, and step 16's "keeps the lock" sentence), `skills/doctor/SKILL.md`, `tests/close-skill.test.sh`, `docs/skills-inventory.md`, `tests/fixtures/skills-inventory.rules.sha256`

**Interfaces:**
- Behaviour: when `git push origin --delete <branch>` is rejected by a repository rule (stderr names `Repository rule violations`, `GH013` or a protected branch), close does not treat it as a failed deletion: it reports "origin's ruleset keeps <branch>; a repository admin deletes it with `git push origin --delete <branch>`", prints that exact command, records it in step 15's comment, and goes on to release the lock. Any other failure stays as today (reported, lock kept). `skills/doctor/SKILL.md` and `docs/skills.md`'s doctor paragraph list the new rows (`ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `plugin-allow`).

- [ ] **Step 1: Write the failing cases** in `tests/close-skill.test.sh`: `close_names_the_admin_delete_command_when_a_ruleset_refuses`, `close_releases_the_lock_after_a_ruleset_refusal`, `close_keeps_the_lock_after_any_other_deletion_failure`, `close_never_force_pushes`.
- [ ] **Step 2: Run** `bash tests/run.sh close-skill`. Expected: FAIL.
- [ ] **Step 3: Edit the two skill files** as the Interfaces block says; then `bash tests/inventory.test.sh --update` to re-pin the reworded rule, and review its diff.
- [ ] **Step 4: Proof.** `bash tests/run.sh close-skill`, `bash tests/run.sh inventory` and `bash tests/run.sh skills` exit 0.
- [ ] **Step 5: Commit** as `feat: close expects a ruleset to refuse an issue-branch deletion and names the admin command (#201)`.

### Task 7: Documentation, the example, and the changelog fragment

**Files:**
- Modify: `docs/configuration.md`, `docs/release-checklist.md`, `docs/handoff.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/skills.md`, `examples/csharp-angular/scripts/host-run.sh`
- Create: `changelog.d/201.md`

**What each page must say afterwards:**
- `docs/configuration.md`: rows for `plugin.allow` (default: the base config's own `plugin.repo`; read from `origin`'s default branch by `plugins.sh`) and `plugin.sha` (optional; the commit the tag must resolve to); and that `doctor` now checks the ruleset set and the allow-list.
- `docs/release-checklist.md`: step 4 becomes "apply the rulesets" with `bash tools/rulesets.sh apply`, listing all four by name and file (`default branch: PR only, no force-push, no delete`, `main-checks`, `issue branches: no force-push, no delete`, `release tags: owner only`), including `main-checks` (D14); the intro paragraph says the default branch's admin bypass is `pull_request` mode, `main-checks` has none, and the owner's own merge of a code-owner path is a recorded bypass; step 5 stays the tag ruleset by file; a closing line says `bash tools/rulesets.sh check` and `bash scripts/doctor.sh` must both pass after step 5, and that, once a second collaborator exists, a live force-push and delete of a throwaway `feat/` branch by that account must be refused (criterion 1's live proof).
- `docs/handoff.md`, `What GitHub enforces`: the **No bypass** bullet becomes the real set (admin bypass only through a pull request; the review and code-owner rule; the issue-branch ruleset; `qc-verdict` from the base branch) with one line each, and the closing sentence that the checks bind only as far as the ruleset does stays.
- `docs/troubleshooting.md`: one paragraph per new row (`ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `plugin-allow`), each saying what the failure means and the fix (`bash tools/rulesets.sh apply` for this repository, the equivalent settings elsewhere), and `plugins: refusing …` under the container section.
- `docs/setting-up.md`, `docs/container-templates.md`: a fresh repository's expected `doctor` failures are the `ruleset*` rows (name them), not only `ruleset`; the sample output block in `setting-up.md` shows the new rows.
- `docs/skills.md`: "thirteen checks" becomes eighteen and the list names the five new ones.
- `examples/csharp-angular/scripts/host-run.sh`: the accepted-failure pattern `^fail (ruleset|deps|superpowers)(:|$)` becomes `^fail (ruleset(-[a-z]+)?|deps|superpowers)(:|$)`, and the comment and note name the new rows.
- `changelog.d/201.md`: `Shared state: none`, `Safe to bump mid-workflow: yes`, `Config schema: unchanged`, then one line per user-visible change ending `(#201)`; copy the header form of `changelog.d/265.md`, and read `docs/release-checklist.md` step 6 for what the line must name (the new keys `plugin.allow` and `plugin.sha` and the stricter `plugins.sh`).

- [ ] **Step 1: Edit each page** as above; draw no new diagram (no flow changes beyond what `handoff.md` already shows).
- [ ] **Step 2: Proof.** `bash tests/run.sh links`, `bash tests/run.sh changelog`, `bash tests/run.sh skills-doc`, `bash tests/run.sh quickstart`, `bash tests/run.sh example` and `bash tests/run.sh readme` all exit 0.
- [ ] **Step 3: Commit** as `docs: document the ruleset set, the plugin allow-list and the new doctor rows (#201)`.

### Task 8: The whole suite

- [ ] **Step 1: Proof.** `bash scripts/containers.sh --check` exits 0, then `bash tests/run.sh` exits 0 with every test file passing. Fix what fails in the task that owns it; commit the fix there.
- [ ] **Step 2:** `git diff origin/main --stat` lists no path outside the footprint in `.codeo/201/plan.md`; add any that appears to the footprint before `/codeo:qc`.

### Task 9: Apply the rulesets (after the merge)

Runs on: the engineer's host

Not an agent's action, and not part of the pull request. It cannot run before the merge: the code-owner rule needs `.github/CODEOWNERS` on `main`.

- [ ] **Step 1:** `bash tools/rulesets.sh apply`. Expected: one `rulesets: applied <name>` line per file, exit 0.
- [ ] **Step 2: Proof.** `bash tools/rulesets.sh check` exits 0, then `bash scripts/doctor.sh` exits 0 with all of `ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches` and `plugin-allow` reading `ok`. `/codeo:qc` grades acceptance criterion 1 on this evidence (Q8).

## Round 2: decisions

| Finding | Decision | Rejected |
|---|---|---|
| F1 `chore/**` unprotected | `doctor` derives the prefixes: `chore` plus every value of `labelTypes` (default `feat`, `fix`, `docs`). This repository's ruleset file gains `refs/heads/chore/**` and keeps `issue/**`. (Q11) | A fixed list of five: a project with its own `labelTypes` would pass unprotected. `refs/heads/**`: lease, live-signal and release branches must stay deletable. |
| F4, F5 commit pins | `plugin.ref` is a `vN.N.N` tag only. A 40-hex ref is refused by `plugins.sh` and failed by `doctor`. (Q12, replaces Q5's "tag or commit") | Constraining a commit to the default branch: not checkable for a foreign repository without cloning it. Keeping commits: nothing constrains them. |
| F3 stale `plugin.sha` | `doctor` resolves the tag and fails a mismatch; the docs and the `plugin-pin` message say the sha moves with the ref; `tools/release.sh prepare` removes `plugin.sha` when it moves `plugin.ref`. (Q13) | Docs only: `doctor` would stay green on a container that refuses codeo. Not writing the sha: weakest pin. |
| F6 missing rows | A `ruleset-tags` row; `ruleset-review` also fails when the base branch has no CODEOWNERS file. (Q14) | Checking who bypasses the issue-branch ruleset: a project's own choice. |
| F2, F9 | Fixed without a decision (Tasks 10 and 15). | |
| F7, F8, F10 | Not in this plan. Recorded as later-work notes in `plan.md`. | |

## Round 2: global constraints (additions)

- `doctor` runs nineteen checks after this round (`ruleset-tags` is new); every count in docs and tests moves from eighteen to nineteen.
- `plugins.sh` is a managed template: after any edit run `bash scripts/containers.sh --stamp`, then `--check` must exit 0.
- The rule `plugins.sh` and `doctor` share stays pinned by `tests/plugin-allow.tsv`; every rule change in this round changes that table first.
- Documentation moved by this round: `docs/updating.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/handoff.md`, `docs/release-checklist.md`, `docs/setting-up.md`, `docs/container-templates.md`, `skills/doctor/SKILL.md`, `skills/close/SKILL.md`, `changelog.d/201.md`. Pages describe the system in the present tense, with no issue numbers.

## Round 2: file structure (additions to the plan's list)

- Modify: `tools/release.sh`, `tests/release.test.sh` (Task 12), `docs/updating.md` (Task 12).
- Already changed in round 1 and now named: `tests/containers.test.sh`, `tests/env.test.sh`, `tests/example.test.sh`, `tests/init.test.sh`, `tests/readme.test.sh`, `tests/plugin-allow.tsv`.

### Task 10: Run the three unlisted `plugins.sh` tests, and keep a test from going unlisted

**Files:** `tests/devcontainer.test.sh`

- [ ] **Step 1:** Add the case `every_plugins_test_is_listed`: it reads this file, collects every function named `plugins_*`, and fails naming each one that is not in `cases=(…)`. Run `bash tests/run.sh devcontainer`. Expected: FAIL naming `plugins_pins_an_annotated_tag_by_its_commit`, `plugins_says_so_when_the_tag_cannot_be_looked_up` and `plugins_refuses_a_commit_ref_that_is_not_plugin_sha`.
- [ ] **Step 2:** List the three in `cases=(…)` beside the other `plugins_*` cases.
- [ ] **Step 3:** Run `bash tests/run.sh devcontainer`. Expected: `all cases passed`.
- [ ] **Step 4:** Commit: `test: run the three unlisted plugins.sh cases and fail an unlisted one (#201)`.

### Task 11: `plugin.ref` is a release tag only

**Files:** `.devcontainer/scripts/plugins.sh`, `templates/containers.manifest`, `scripts/doctor.sh`, `tests/plugin-allow.tsv`, `tests/devcontainer.test.sh`, `tests/doctor.test.sh`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/container-templates.md`, `changelog.d/201.md`

**Interfaces — produces:**
- `plugins.sh` `refusal`: a ref that is not `^v[0-9]+\.[0-9]+\.[0-9]+$` gives `plugin.ref must be a vN.N.N tag`. The reason `plugin.sha does not match plugin.ref` no longer exists. The existence check before `marketplace remove` runs for every pin (the 40-hex exemption and its comment are removed).
- `doctor` `plugin-allow`: `fail plugin-allow: plugin.ref <ref> is not a vN.N.N tag`.

- [ ] **Step 1:** In `tests/plugin-allow.tsv`, change every row whose ref is 40 hex to the refused verdict (keep the rows; they are the regression). In `tests/devcontainer.test.sh` replace the `hexref` block of `plugins_accepts_the_allowed_pin_and_a_matching_sha` with a case `plugins_refuses_a_commit_ref` (stderr `plugins: refusing kbajpai/codeo@<sha>: plugin.ref must be a vN.N.N tag`, no `marketplace` call), and delete `plugins_refuses_a_commit_ref_that_is_not_plugin_sha` from the file and from `cases`. Run `bash tests/run.sh devcontainer` and `bash tests/run.sh doctor`. Expected: both FAIL on the hex rows.
- [ ] **Step 2:** Change `refusal()` in `plugins.sh` and the `plugin-allow` block in `doctor.sh` as the Interfaces say. Update the header comments of both.
- [ ] **Step 3:** `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --check`. Expected: exit 0.
- [ ] **Step 4:** Docs: `docs/configuration.md` (`plugin.ref`, `plugin.sha` rows: a tag only), `docs/troubleshooting.md` (the `plugin-allow` paragraph and the `plugins: refusing` reasons: the new ref reason, the removed sha/ref reason), `docs/skills.md:320`, `docs/container-templates.md` (the "tag or a 40-character commit" sentence), `changelog.d/201.md`.
- [ ] **Step 5:** Run `bash tests/run.sh devcontainer`, `bash tests/run.sh doctor`, `bash tests/run.sh readme`. Expected: `all cases passed` each.
- [ ] **Step 6:** Commit: `fix: plugin.ref is a release tag only in plugins.sh and doctor (#201)`.

### Task 12: `plugin.sha` moves with `plugin.ref`

**Files:** `scripts/doctor.sh`, `tests/doctor.test.sh`, `tools/release.sh`, `tests/release.test.sh`, `docs/updating.md`, `docs/release-checklist.md`, `docs/troubleshooting.md`, `docs/skills.md`

**Interfaces:**
- Consumes: `codeo_pin_sha <repo> <tag>` from `lib/codename.sh` (prints the commit a tag resolves to, peeled; exit 1 when it cannot; honours `CODEO_PLUGIN_URL` and `CODEO_PLUGIN_BASE`, which the tests use).
- Produces, in `doctor` `plugin-allow`, when `plugin.sha` is set and well formed: `fail plugin-allow: plugin.sha does not match the tag <ref> (it resolves to <sha>); set plugin.sha to it or remove plugin.sha`; when the tag cannot be resolved: `ok plugin-allow: <repo>@<ref>, cannot verify plugin.sha (the tag could not be looked up)`.
- Produces, in `doctor` `plugin-pin`: both pin-moving messages end `set plugin.ref, and plugin.sha when it is set, in .codeo/config.json`.
- Produces, in `tools/release.sh` `move_versions`: `plugin.sha` is deleted from `.codeo/config.json` when `plugin.ref` is rewritten.

- [ ] **Step 1:** Write the failing cases `doctor_plugin_allow_fails_a_sha_the_tag_does_not_resolve_to`, `doctor_plugin_allow_cannot_verify_the_sha_when_the_tag_cannot_be_looked_up` (in `tests/doctor.test.sh`, with a scratch repository carrying an annotated tag as `CODEO_PLUGIN_URL`) and `release_prepare_removes_plugin_sha` (in `tests/release.test.sh`: a config with `plugin.sha` loses it after `prepare`, and `plugin.ref` is the new tag). Run `bash tests/run.sh doctor` and `bash tests/run.sh release`. Expected: the three new cases FAIL.
- [ ] **Step 2:** Implement the three Interfaces.
- [ ] **Step 3:** Docs: `docs/updating.md` "Moving a project's pin" (the pin is `plugin.ref` in `.codeo/config.json` and `ref` in `.claude/settings.json`; `plugin.sha`, when set, is changed to the commit the new tag resolves to, `git ls-remote https://github.com/<repo> refs/tags/<tag>`, or removed); `docs/release-checklist.md` step 6's list of what `prepare` changes (it removes `plugin.sha`) and one sentence after step 7 (`plugin.sha` is optional; add it in a later pull request with the commit `publish` tagged); `docs/troubleshooting.md` and `docs/skills.md` `plugin-allow` text (it also checks the tag resolves to `plugin.sha`).
- [ ] **Step 4:** Run `bash tests/run.sh doctor`, `bash tests/run.sh release`, `bash tests/run.sh readme`. Expected: `all cases passed` each.
- [ ] **Step 5:** Commit: `fix: doctor checks plugin.sha against the tag and release prepare removes it (#201)`.

### Task 13: The issue-branch ruleset covers every prefix codeo cuts

**Files:** `.github/rulesets/issue-branches.json`, `scripts/doctor.sh`, `tests/doctor.test.sh`, `tests/rulesets.test.sh`, `docs/handoff.md`, `docs/troubleshooting.md`, `docs/release-checklist.md`, `docs/skills.md`, `skills/close/SKILL.md`, `tests/close-skill.test.sh`

**Interfaces — produces:**
- `issue-branches.json` `conditions.ref_name.include`: `refs/heads/feat/**`, `refs/heads/fix/**`, `refs/heads/docs/**`, `refs/heads/chore/**`, `refs/heads/issue/**`.
- `doctor` `ruleset-branches`: the required prefixes are `chore` plus each distinct value of the config's `labelTypes` (when the key is absent: `feat`, `fix`, `docs`), sorted. `ok ruleset-branches: chore/**, docs/**, feat/** and fix/** block deletion and force-push`; `fail ruleset-branches: no active ruleset blocks deletion and force-push on: <the missing globs>`.

- [ ] **Step 1:** Write the failing cases `doctor_fails_ruleset_branches_without_chore` (the four old prefixes present, `chore/**` absent) and `doctor_ruleset_branches_follows_label_types` (config `labelTypes: {"bug":"hotfix"}`; a ruleset on `hotfix/**` and `chore/**` passes, one without `hotfix/**` fails naming it); extend the `rulesets` file test to require `refs/heads/chore/**`. Run `bash tests/run.sh doctor` and `bash tests/run.sh rulesets`. Expected: the new cases FAIL.
- [ ] **Step 2:** Implement the two Interfaces; update the `GH_RULESETS` fixtures of the existing passing cases to include `chore/**`.
- [ ] **Step 3:** Docs: every place that lists the four prefixes says instead "the branch prefixes codeo cuts: `chore/**` and one per `labelTypes` value (`feat/**`, `fix/**` and `docs/**` by default)": `docs/handoff.md`, `docs/troubleshooting.md` (`ruleset-branches`), `docs/release-checklist.md` step 4's bullet (this repository's five globs), `docs/skills.md`, `skills/close/SKILL.md` step 14.
- [ ] **Step 4:** Run `bash tests/run.sh doctor`, `bash tests/run.sh rulesets`, `bash tests/run.sh close-skill`, `bash tests/run.sh readme`. Expected: `all cases passed` each.
- [ ] **Step 5:** Commit: `fix: protect chore and every labelTypes branch prefix (#201)`.

### Task 14: `doctor` checks the tag ruleset and the CODEOWNERS file

**Files:** `scripts/doctor.sh`, `tests/doctor.test.sh`, `tests/init.test.sh`, `tests/readme.test.sh`, `tests/example.test.sh`, `examples/csharp-angular/scripts/host-run.sh`, `skills/doctor/SKILL.md`, `docs/skills.md`, `docs/skills-inventory.md` and `tests/fixtures/skills-inventory.rules.sha256` (only if the inventory test asks), `docs/troubleshooting.md`, `docs/setting-up.md`, `changelog.d/201.md`

**Interfaces — produces:**
- A row `ruleset-tags`, printed after `ruleset-branches`, from the same ruleset list: `ok ruleset-tags: v* tags restrict creation, update and deletion` when an active ruleset with `target: tag` whose `ref_name.include` holds `refs/tags/v*` or `~ALL` has the rules `creation`, `update` and `deletion`; else `fail ruleset-tags: no active tag ruleset restricts creation, update and deletion of v* tags`. It is skipped and failed with the other ruleset rows (`skipped: …`, unreadable list).
- `ruleset-review` reads the base branch's CODEOWNERS through the same GitHub read the block uses (`contents/.github/CODEOWNERS`, then `CODEOWNERS`, then `docs/CODEOWNERS`, at `ref=<base>`). With one approval and code-owner review on but no file: `fail ruleset-review: <base> requires code-owner review but has no CODEOWNERS file`.
- `doctor` prints nineteen rows.

- [ ] **Step 1:** Write the failing cases `doctor_fails_ruleset_tags_without_a_tag_ruleset`, `doctor_fails_ruleset_tags_when_a_rule_is_missing` (no `update`), `doctor_fails_ruleset_review_without_a_codeowners_file`; change the row counts in `tests/doctor.test.sh` from 18 to 19 (and rename `…_prints_eighteen_lines…` to nineteen). Run `bash tests/run.sh doctor`. Expected: FAIL on the new cases and the counts.
- [ ] **Step 2:** Implement the Interfaces; add `ruleset-tags` to `ruleset_rows` and to the header's check list.
- [ ] **Step 3:** Follow the row through its readers: `tests/init.test.sh` and `tests/readme.test.sh` (check lists and counts), `examples/csharp-angular/scripts/host-run.sh` (its accepted-failure pattern for a fresh repository gains `ruleset-tags`) with `tests/example.test.sh`, `skills/doctor/SKILL.md`, `docs/skills.md` ("nineteen", the row described), `docs/troubleshooting.md` (a `ruleset-tags` entry; the `ruleset-review` entry names the missing-file message), `docs/setting-up.md` (the expected-failure list), `changelog.d/201.md` ("nineteen").
- [ ] **Step 4:** Run `bash tests/run.sh doctor`, `bash tests/run.sh init`, `bash tests/run.sh readme`, `bash tests/run.sh example`, `bash tests/run.sh doctor-skill`. Expected: `all cases passed` each.
- [ ] **Step 5:** Commit: `feat: doctor checks the tag ruleset and that CODEOWNERS exists (#201)`.

### Task 15: Two documentation corrections

**Files:** `docs/handoff.md`, `docs/release-checklist.md`, `docs/configuration.md`

- [ ] **Step 1:** `docs/handoff.md` (the code-owner bullet) and `docs/release-checklist.md` lines 7-11: with one collaborator, every merge by the owner is a recorded bypass of the review rule, not only a merge touching a code-owner path.
- [ ] **Step 2:** `docs/configuration.md:7`: the list of what `doctor` checks includes `plugin-allow` and `ruleset-tags`.
- [ ] **Step 3:** Run `bash tests/run.sh readme`. Expected: `all cases passed`.
- [ ] **Step 4:** Commit: `docs: every owner merge is a bypass while there is one collaborator (#201)`.

### Task 16: The whole suite

- [ ] **Step 1:** Run `bash scripts/containers.sh --check`. Expected: exit 0.
- [ ] **Step 2:** Run `bash tests/run.sh`. Expected: `all cases passed`, exit 0.

Task 9 (the engineer applies the rulesets after the merge) is unchanged and still last: `bash tools/rulesets.sh apply` now also creates the `chore/**` rule.

## Round 2: review focus

- A project with `labelTypes` values that are not plain words (a `/` or a glob character): `ruleset-branches` must quote them literally, never treat them as patterns.
- `doctor` offline: `plugin-allow` must stay `ok … cannot verify`, never fail, when the tag lookup fails.
- A lightweight tag and an annotated tag both resolve to the commit in `doctor`, as in `plugins.sh`.
- A repository with CODEOWNERS in the root or `docs/` passes `ruleset-review`.
- `release prepare` on a config with no `plugin.sha` leaves the file otherwise unchanged.

## Self-review

- **Spec coverage:** issue branches (Task 1, proved live in Task 9); CODEOWNERS and the review on its paths (Tasks 1, 9); base-branch gating (Task 2, partial by decision for `tests`); `plugins.sh` allow-list and pin (Tasks 4, 5); `doctor` asserting all of it (Tasks 3, 5); release checklist (Task 7). D12 is out by decision.
- **Interfaces:** the row names and `plugin.allow`/`plugin.sha` are the same in Tasks 3-7.
- **The known gap:** `tests` still runs from the head. CODEOWNERS on `tests/**` and `.github/**` is what stops a pull request weakening it.
