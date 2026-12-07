# Fix the open doctor, ruleset and documentation findings of #201 and #272 — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `doctor` and `tools/rulesets.sh check` judge rulesets by the same rules (`exclude`, `exempt`, wildcard includes, `refs/tags/*`, pagination, exact names); `doctor` reads the default branch's config as `plugins.sh` does; the standalone `qc-verdict` workflow is fixed so it can replace the head-run job; and every documentation and message item of #293 reads correctly against the code (#293).

**Architecture:** One jq library, `lib/refmatch.jq`, answers "does this ruleset apply to this ref?" (include matches, exclude does not; `~ALL`, `~DEFAULT_BRANCH`, `*`, `**`, `?`). `doctor`'s four ruleset rows and `tools/rulesets.sh check` both use it, so they cannot disagree. `tools/rulesets.sh` also stops comparing by substring. The workflow gets its own diagnosis first, because its startup failure has no reason in the API. Documentation tasks come last and describe what the code then does.

```mermaid
flowchart LR
    R[ruleset from gh api] --> A{include matches ref?}
    A -- no --> N[does not apply]
    A -- yes --> B{exclude matches ref?}
    B -- yes --> N
    B -- no --> Y[applies: judge its rules and bypass actors]
```

**Tech Stack:** bash, jq, GitHub Actions YAML, Markdown; tests are `bash tests/run.sh [pattern]`.

**Spec:** none; the issue (`.codeo/293/issue.md`) and the answers to Q1-Q6 in `.codeo/293/plan.md` are the design.

## Decisions (from `.codeo/293/plan.md`)

| Q | Decision |
|---|---|
| Q1 | Two pull requests. This one fixes `qc-verdict.yml` and keeps `ci.yml`'s head-run job; removing the job is a follow-up issue, filed at the hand-off, done once a live pull request shows the workflow reporting `qc-verdict` as success. The first acceptance criterion is met when that follow-up merges, and Task 9 says so in the docs. |
| Q2 | The default branch's `plugin.sha` is not binding on a checkout's pin; the docs say so. `scripts/codeo-init.sh` writes `plugin.sha` beside the `plugin.ref` it writes. |
| Q3 | `ruleset-tags` is judged only when `plugin.repo` names this repository (`repo.owner/repo.name`, compared without regard to case); elsewhere it is `ok` with `not checked`. |
| Q4 | `qc-verdict` must come from GitHub Actions (integration id 15368); every other required check must be pinned to some integration id, and only an absent id fails. |
| Q5 | `doctor` asks origin for the default branch when `origin/HEAD` is unset, and reads the local `origin/<branch>`; it never fetches. |
| Q6 | One pull request. |

Rejected: a config key for the expected integration id (Q4 C); fetching in `doctor` (Q5 B); binding `plugin.sha` (Q2 B, C); removing `ruleset-tags` outside this repository (Q3 C).

## Global Constraints

- **No invariants document is configured**, so there is no invariant check to make.
- **Already correct, reported and not edited:** the "29-line output" summary at `docs/setting-up.md:138` (the block holds 29 lines, counted), and `docs/skills.md:320`, which already says twenty checks plus four that print only in some places, `tools` among them. The issue's "27-line" and "count and name `tools`" items for those two spots are stale. `skills/doctor/SKILL.md` has no such text and gets it in Task 10.
- **Order:** every task the suite can prove comes first; no shared environment is configured, so no task carries a lease marker, and the lock's host is `container`, so no task runs on the engineer's host.
- **Test registration:** a test function is listed in its file's `cases=(…)` or it never runs; `tests/devcontainer.test.sh` has a case that fails an unlisted one. Statements under `set -euo pipefail` never end in `grep -q` after a pipe (`tests/pipefail-safe.test.sh`).
- **Doctor stub:** `tests/doctor.test.sh`'s `gh` stub routes `api --paginate` to the labels fixture. Task 2 gives the rulesets listing its own route before it adds `--paginate` to that call.
- **The `healthy` config in `tests/doctor.test.sh` has no `plugin` key.** After Task 3 the `ruleset-tags` cases need `plugin.repo` equal to `acme/widgets` to be judged.
- **Template stamp:** `.devcontainer/scripts/devcontainer-start.sh` is a managed container script; after Task 7 changes it, `bash scripts/containers.sh --stamp` raises its revision and rewrites `templates/containers.manifest`, and `bash scripts/containers.sh --check` must exit 0. `plugins.sh` is not touched: it already treats an empty `plugin.sha` as unset.
- **Pages state what the system does:** no issue numbers and no "now", "no longer", "yet" or "still" in a sentence written into a page.
- **Changelog:** the fragment `changelog.d/293.md`, never `CHANGELOG.md`, with `Safe to bump mid-workflow:` set by the rule in `CONTRIBUTING.md` (the template stamp of `devcontainer-start.sh` moves).
- **Skill path:** `skills/doctor/SKILL.md` is the exclusive resource `skill:doctor` (taken at the hand-off, released at close). Task 10 may change its description only if `bash tests/run.sh inventory` and `skills` still pass; the body sentence is the required edit.
- **Documentation moved:** `docs/troubleshooting.md` (entries `ruleset`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags`, `ruleset-claims`, `plugin-pin`, `plugin-allow`, `config`, `tools`), `docs/configuration.md` (the intro paragraph, `ci.requiredChecks`, `plugin.sha`, `tools`), `docs/setting-up.md` (the `skipped:` list), `docs/container-templates.md` (the `tools` paragraph), `skills/doctor/SKILL.md`. No wiki module is configured.
- **Proof of done, every task:** the task's named pattern run, then `bash tests/run.sh` exits 0 and ends with `all cases passed` (the `shell` suite has no single-test filter, so its whole `test` command is the proof). A documentation task is proved by the same run, which pins counts, links and names.

## Review Focus

- A ruleset that `doctor` once passed and now fails (or the reverse) because of the matcher: Task 2's table of cases is the contract.
- The jq `include` path: `doctor.sh` runs from the plugin root, `tools/rulesets.sh` from the repository; both pass `-L` explicitly.
- Task 8's probe branch is deleted afterwards and runs no code from a pull request.

## File Structure

| Path | Change |
|---|---|
| `lib/refmatch.jq` | new: `ref_match`, `rs_applies` |
| `tests/refmatch.test.sh` | new: the matcher's table of cases |
| `scripts/doctor.sh` | matcher in four rows; pagination; `exempt`; tags only for this repo; integration-id rule; base-config fallback; empty `plugin.sha`; `plugin-pin` message; comments; one `jq` for `tools`, quoted entry |
| `tools/rulesets.sh` | semantic `conditions` and `rules`; CODEOWNERS owner |
| `scripts/codeo-init.sh` | writes `plugin.sha` |
| `.devcontainer/scripts/devcontainer-start.sh`, `templates/containers.manifest` | a newline entry is one entry; stamp |
| `.github/workflows/qc-verdict.yml` | startup fix, `edited`, fetch the event's SHA |
| `tests/doctor.test.sh`, `tests/rulesets.test.sh`, `tests/devcontainer.test.sh`, `tests/init.test.sh`, `tests/plugin-allow.tsv`, `tests/readme.test.sh` | cases for each change |
| `docs/troubleshooting.md`, `docs/configuration.md`, `docs/setting-up.md`, `docs/container-templates.md`, `skills/doctor/SKILL.md`, `changelog.d/293.md` | documentation |

## Tasks

### Task 1: The shared ref matcher

**Files:** create `lib/refmatch.jq`, `tests/refmatch.test.sh`.

- [ ] **Step 1 — failing test first.** `tests/refmatch.test.sh` (model it on a small existing test such as `tests/mdcell.test.sh`) runs a table of `pattern<TAB>ref<TAB>base<TAB>match|no` rows through `jq -L lib 'include "refmatch"; …'`: `~ALL` matches any ref; `~DEFAULT_BRANCH` matches `refs/heads/<base>` only; `refs/heads/feat/**` matches `refs/heads/feat/1-x` and `refs/heads/feat/a/b`, not `refs/heads/fix/1`; `refs/heads/*` matches `refs/heads/main`, not `refs/heads/feat/1`; `refs/tags/*` matches `refs/tags/v1.2.3`; `refs/tags/v*` matches `refs/tags/v1.2.3`, not `refs/tags/x1`; `refs/heads/ma?n` matches `refs/heads/main`; regex characters in a pattern are literal (`refs/heads/a.b` does not match `refs/heads/axb`). A second group runs `rs_applies`: include matches and exclude does not → true; include and exclude both match → false; empty include → false. Run `bash tests/run.sh refmatch`. Expected: fails, `lib/refmatch.jq` is missing.
- [ ] **Step 2 — implement.** `def ref_match($pat; $base)` and `def rs_applies($rs; $ref; $base)` (`$rs` is a ruleset object, `$ref` a full ref name). A glob becomes an anchored regex: every regex character escaped, `**` → `.*`, `*` → `[^/]*`, `?` → `[^/]`. Support exactly these and say so in the file's header comment.
- [ ] **Step 3 — proof.** `bash tests/run.sh refmatch` passes; then `bash tests/run.sh` ends with `all cases passed`.

### Task 2: `doctor`'s ruleset rows use the matcher, honour `exempt`, and read every page

**Files:** modify `scripts/doctor.sh`, `tests/doctor.test.sh`.

- [ ] **Step 1 — failing tests first** (list each in `cases=(…)`): `doctor_ruleset_honours_exclude` (a ruleset whose `include` is `~ALL` and `exclude` is `refs/heads/feat/**` does not satisfy `ruleset-branches` for `feat/**`, and a `deletion`+`non_fast_forward` ruleset with `include: refs/heads/**` and `exclude: refs/heads/codeo-claim/**` passes `ruleset-claims` for that prefix); `doctor_ruleset_accepts_wildcard_includes` (`refs/heads/f*/**` covers `feat/**` and `fix/**`); `doctor_ruleset_tags_accepts_refs_tags_star` (include `refs/tags/*` satisfies `ruleset-tags`); `doctor_ruleset_bypass_flags_exempt` (`bypass_mode: exempt` fails with `… bypass exempt: …`, naming the mode); `doctor_ruleset_bypass_ignores_an_excluded_base` (a ruleset that excludes the base branch is not counted); `doctor_ruleset_reads_every_page` (the stub returns the rulesets list as two arrays, `[…]` then `[…]`, the target ruleset only in the second); `doctor_ruleset_tags_ignores_a_ruleset_that_is_not_active` (the tag ruleset has `enforcement: evaluate` or `disabled`: `ruleset-tags` fails); `doctor_ruleset_review_fails_when_codeowners_cannot_be_read` (the stub answers HTTP 500 for `contents/.github/CODEOWNERS`: the line is `fail ruleset-review: could not read .github/CODEOWNERS of …`, not the no-file message). In the stub, add a route for `api --paginate repos/*/rulesets` before the labels route `"api --paginate")`. Run `bash tests/run.sh doctor`. Expected: the new cases fail.
- [ ] **Step 2 — implement.** In `scripts/doctor.sh`: pass the library to every `jq` of the ruleset block with `-L "$CODEO_PLUGIN_ROOT/lib"` and `include "refmatch";`; `on_base`, the `ruleset-branches` coverage test (probe `refs/heads/<type>/probe`), the `ruleset-tags` test (probe `refs/tags/v0.0.0`) and the `ruleset-claims` test (probes `refs/heads/codeo-claim/1` and `refs/heads/codeo-live/1/a/b`) become `rs_applies(…)`; `ruleset-bypass` flags `always` and `exempt` and says which; the list call becomes `gh api --paginate "repos/$repo/rulesets"` (`jq -r '.[].id'` already reads concatenated arrays). Update the header comment of the ruleset block.
- [ ] **Step 3 — proof.** `bash tests/run.sh doctor` passes; then `bash tests/run.sh` ends with `all cases passed`.

### Task 3: `ruleset-tags` is judged only where the pin names this repository

**Files:** modify `scripts/doctor.sh`, `tests/doctor.test.sh`.

- [ ] **Step 1 — failing tests first:** `doctor_ruleset_tags_is_not_checked_for_a_consumer_project` (`plugin.repo` is `kbajpai/codeo`, repo `acme/widgets`, no tag ruleset: `ok ruleset-tags: not checked, plugin.repo kbajpai/codeo is another repository`, exit 0 for that row); `doctor_ruleset_tags_is_not_checked_without_a_pin` (no `plugin` key: `ok ruleset-tags: not checked, no plugin.repo is set`); `doctor_ruleset_tags_compares_the_repository_without_case` (`plugin.repo` `ACME/Widgets`). Change the existing `ruleset-tags` cases to set `plugin.repo` to `acme/widgets`. The unreadable-rulesets path still fails the row (`could not read …`). Run `bash tests/run.sh doctor`; expect the new cases to fail.
- [ ] **Step 2 — implement** in the `ruleset-tags` block; keep the row (the order and count of rows do not change). Update the header comment and the `reports every new row` case if it asserts the text.
- [ ] **Step 3 — proof.** `bash tests/run.sh doctor` and `bash tests/run.sh readme` pass; then `bash tests/run.sh` ends with `all cases passed`.

### Task 4: The required-check rule and its comment

**Files:** modify `scripts/doctor.sh`, `tests/doctor.test.sh`.

- [ ] **Step 1 — failing tests first:** `doctor_ruleset_accepts_another_app_for_a_non_qc_check` (`ci.requiredChecks` is `["lint","qc-verdict"]`, `lint` pinned to integration id 1234, `qc-verdict` to 15368: the `ruleset` row is ok and says so); `doctor_ruleset_fails_a_check_with_no_integration_id` (message `lint has no integration id: pin it to the app that reports it`); `doctor_ruleset_fails_qc_verdict_from_another_app` (message `qc-verdict has integration id 1234, not 15368 (GitHub Actions)`). The existing `doctor_fails_ruleset_when_a_check_has_the_wrong_integration_id` keeps passing. Run `bash tests/run.sh doctor`; expect the new cases to fail.
- [ ] **Step 2 — implement** the rule and rewrite the comment above it to state it: "`qc-verdict` is reported by this plugin's workflow, so it must come from GitHub Actions; any other required check must name an integration, since a check with none can be satisfied by any status."
- [ ] **Step 3 — proof.** `bash tests/run.sh doctor` passes; then `bash tests/run.sh` ends with `all cases passed`.

### Task 5: The base config is read as `plugins.sh` reads it

**Files:** modify `scripts/doctor.sh`, `tests/doctor.test.sh`, `tests/plugin-allow.tsv`.

- [ ] **Step 1 — failing tests first:** `doctor_plugin_allow_asks_origin_when_origin_head_is_unset` (no `refs/remotes/origin/HEAD`; a `git` stub or a scratch remote answers `ls-remote --symref origin HEAD` with `ref: refs/heads/main\tHEAD`; the local `origin/main` exists: `plugin-allow` is ok) and `doctor_plugin_allow_fails_when_origin_cannot_say` (the lookup fails: `fail plugin-allow: cannot read origin/HEAD:.codeo/config.json`, as now). Add a `tests/plugin-allow.tsv` row whose config has `"plugin":{"repo":…,"ref":"v1.0.3","sha":""}`: verdict `ok` in both `tests/doctor.test.sh` and `tests/devcontainer.test.sh`. Run `bash tests/run.sh doctor` and `bash tests/run.sh devcontainer`; expect the doctor cases to fail.
- [ ] **Step 2 — implement.** The lookup mirrors `plugins.sh`'s `base_config` without its fetch (20-second `timeout`, `GIT_TERMINAL_PROMPT=0`, the `ref: refs/heads/<b>\tHEAD` line); `allow_has_sha` is true only for a non-null, non-empty `plugin.sha`. Comments in `doctor.sh` and `plugins.sh`'s header stay true ("never fetches" is stated only for `doctor`).
- [ ] **Step 3 — proof.** `bash tests/run.sh doctor`, `bash tests/run.sh devcontainer` and `bash tests/run.sh plugin` pass; then `bash tests/run.sh` ends with `all cases passed`.

### Task 6: `tools/rulesets.sh check` compares meaning, not substrings, and checks the owner

**Files:** modify `tools/rulesets.sh`, `tests/rulesets.test.sh`.

- [ ] **Step 1 — failing tests first:** `rulesets_check_does_not_match_a_context_by_substring` (live has `tests-extra` where the file has `tests`: a difference is printed); `rulesets_check_accepts_a_live_condition_that_covers_the_file` (file include `refs/tags/v*`, live include `refs/tags/*`: no difference; live include narrower than the file's probe: a difference); `rulesets_check_fails_when_an_exclude_removes_the_file_ref` (live `exclude` matches a probe of the file's include); `rulesets_check_and_doctor_share_one_matcher` (the same three conditions as Task 2 — an `exclude`, a wildcard include and `refs/tags/*` — judged by `tools/rulesets.sh check` against the `live_matches` fixture and by `lib/refmatch.jq` directly give the same answer); `rulesets_check_fails_when_codeowners_names_another_owner` (a required path owned by `@someone-else`). Run `bash tests/run.sh rulesets`; expect the new cases to fail.
- [ ] **Step 2 — implement.** `conditions`: for each include pattern of the file, take its probe (`**` → `x/y`, `*` → `x`, `?` → `x`); the live ruleset must apply to every probe (`rs_applies`), and the live ruleset's `exclude` must not remove one. `rules`: for each file rule, a live rule of the same `type` exists whose `parameters` cover the file's (objects: every file key present and covered; arrays: every file element covered by some live element; scalars: equal). `bypass_actors`, `target`, `enforcement` stay equal comparisons. CODEOWNERS: the line for each required path must list `@<repo.owner>` (from the config) among its owners. Pass `-L "$root/lib"`.
- [ ] **Step 3 — proof.** `bash tests/run.sh rulesets` passes; then `bash tests/run.sh` ends with `all cases passed`.

### Task 7: The `tools` findings of #272, and `codeo-init.sh` writes `plugin.sha`

**Files:** modify `.devcontainer/scripts/devcontainer-start.sh`, `templates/containers.manifest`, `scripts/doctor.sh`, `scripts/codeo-init.sh`, `tests/devcontainer.test.sh`, `tests/doctor.test.sh`, `tests/init.test.sh`.

- [ ] **Step 1 — failing tests first:** `start_reads_a_tool_with_a_newline_as_one_entry` (`"sh\nnosuchtool"` yields no TODO naming `nosuchtool`); `doctor_tools_names_an_empty_entry` (an entry `""` gives `not a command name: ""`); `doctor_tools_quotes_an_entry_with_whitespace`; `init_pins_plugin_sha_beside_the_ref` (with the stubbed `git ls-remote` of the other init tests, `.plugin.sha` is the tag's commit; with a failing lookup `plugin.ref` is written alone and one `codeo: could not resolve plugin.sha` line is printed, as `setup.sh` does). Run `bash tests/run.sh devcontainer`, `doctor` and `init`; expect the new cases to fail.
- [ ] **Step 2 — implement.** `devcontainer-start.sh`: select entries in jq (`strings | select(length > 0 and (test("[\\s/]") | not))`), so one entry is one line; keep the shell test as a guard. `doctor.sh`: the `tools` block runs one `jq` that yields the count and the first bad entry (as `tojson`, so every entry is quoted), not two. `codeo-init.sh`: pass the sha to `codeo_pin_fill` exactly as `scripts/setup.sh:73-80` does. Then `bash scripts/containers.sh --stamp`; `bash scripts/containers.sh --check` exits 0.
- [ ] **Step 3 — proof.** `bash tests/run.sh devcontainer`, `doctor`, `init` and `manifest` pass; then `bash tests/run.sh` ends with `all cases passed`.

### Task 8: The `qc-verdict` workflow starts, triggers on `edited`, and fetches the event's SHA

**Files:** modify `.github/workflows/qc-verdict.yml`, `tests/rulesets.test.sh` (its `qc_workflow_*` cases).

The cause of the startup failure is unknown: all 26 runs since the workflow merged are `startup_failure` with no job and no log, and `pull_request_target` runs the base branch's copy, so a change made here cannot be tried by a pull request.

- [ ] **Step 1 — find the cause with a probe.** On a branch named `scratch/293-qc-probe` (outside every ruleset; deleted at the end) commit a copy of the workflow with `on: push: branches: [scratch/293-qc-probe]` in place of `pull_request_target`, and push it. A `push` run uses the branch's own file, so a file error shows at once: `gh run list --repo kbajpai/codeo --branch scratch/293-qc-probe --workflow qc-verdict.yml --json conclusion,databaseId`. If it is `startup_failure`, bisect by removing one thing at a time (the `permissions` block, the `env:` on each step, the folded `run: >` with the `$(printf … | base64 -w0)`, the checkout inputs) and record the line that decides it. If the push run starts, the file is valid and the cause is on the repository side (for example the `pull_request_target` trigger itself): **stop, record the finding in `implement.md`, and send it back to the engineer** instead of guessing. Delete the branch (`git push origin --delete scratch/293-qc-probe`).
- [ ] **Step 2 — failing tests first** (list each): `qc_workflow_triggers_on_edited` (the `types` list holds `opened`, `synchronize`, `reopened`, `edited`); `qc_workflow_fetches_the_event_sha` (the fetch step names `HEAD_SHA` from the event, not `refs/pull/`); a case that pins the cause found in Step 1 (for instance the construct that was removed) so it cannot return. Run `bash tests/run.sh rulesets`; expect the new cases to fail.
- [ ] **Step 3 — implement.** Fix the cause; add `edited`; fetch `"$HEAD_SHA"` with the same token handling as now (the token still arrives through `env`, the head is never checked out, nothing from it executes). Keep the job and check name `qc-verdict`. Re-run the probe once more with the final file as a `push` workflow to see it start, then delete the branch.
- [ ] **Step 4 — proof.** `bash tests/run.sh rulesets` passes; then `bash tests/run.sh` ends with `all cases passed`.

### Task 9: Documentation — the ruleset and pin rows

**Files:** modify `docs/troubleshooting.md`, `docs/configuration.md`, `docs/setting-up.md`.

- [ ] **Step 1 — pages.**
  - `docs/setting-up.md` (the `/codeo:setup` paragraph) and `docs/troubleshooting.md` (entry **config**): the rows that report `skipped: …` are `ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags` and `ruleset-claims`.
  - `docs/troubleshooting.md` **ruleset**: the integration-id rule of Task 4, with the two new messages. **ruleset-bypass**: `exempt` is flagged like `always`; a ruleset counts when its include matches the base and its exclude does not; every page of rulesets is read. **ruleset-branches**, **ruleset-claims**: the same matching sentence (`*`, `**`, `?`, `exclude`, `~ALL`, `~DEFAULT_BRANCH`), the claims entry's "names `~ALL`, `refs/heads/**` …" list replaced by it. **ruleset-tags**: judged only when `plugin.repo` names this repository, otherwise `ok … not checked`; the reason (the pin names that repository's tags) stays. **ruleset-review**: a CODEOWNERS read that fails with anything but 404 names the cause. **plugin-pin**: the behind message as Task 9 Step 2 words it. **plugin-allow**: the base is `origin/HEAD`, else origin's answer, never fetched (`git fetch` when it is stale); an empty `plugin.sha` is unset; a branch may pin an older tag of an allowed repository, since `plugin.sha` guards a moved tag and the allow-list the repository.
  - `docs/configuration.md`: the intro paragraph says `doctor` checks `labelTypes` (through `ruleset-branches`) and is rewritten so it has no doubled "and"; `ci.requiredChecks` states the Task 4 rule; `plugin.sha` says `plugins.sh` also refuses when the tag cannot be looked up while `doctor` says `ok` with `cannot verify`, that an empty value is unset, that `/codeo:setup --containers` and `codeo-init.sh` write it, and that it is not binding on a branch's pin.
  - `docs/handoff.md` and `.github/workflows/ci.yml`'s comment already say the head-run job stays until the workflow replaces it; they are read and left as they are unless a sentence is untrue.
- [ ] **Step 2 — the `plugin-pin` message** in `scripts/doctor.sh` (and its test): `… the pin is behind, so move it forward instead of downgrading: set plugin.ref to v$running; when plugin.sha is set, set it to the commit v$running points at (not to the tag), or remove it; set ref under extraKnownMarketplaces.codeo.source in .claude/settings.json to v$running; commit (see docs/updating.md, Moving a project's pin)`.
- [ ] **Step 3 — proof.** `bash tests/run.sh doctor`, `readme` and `links` pass; then `bash tests/run.sh` ends with `all cases passed`.

### Task 10: Documentation — `tools`, the doctor skill, the changelog

**Files:** modify `docs/container-templates.md`, `docs/troubleshooting.md`, `docs/configuration.md`, `skills/doctor/SKILL.md`; create `changelog.d/293.md`; modify `tests/devcontainer.test.sh`, `tests/readme.test.sh` if a list or order is pinned.

- [ ] **Step 1 — pages.** `docs/container-templates.md` (the `tools` paragraph): only a name in `tools` that the container lacks is reported (a TODO at start, a failed `tools` check); a package in the Dockerfile that `tools` does not list triggers nothing. `docs/troubleshooting.md`: the `tools` entry moves to sit between **suites** and **deps** (the order `doctor` runs them), and says an entry is shown as quoted JSON and that a name with an embedded newline is one entry; if `tests/readme.test.sh` pins the old position, it changes first. `skills/doctor/SKILL.md`: one body sentence after the run instruction — the table has twenty checks that always print and four that print only in some places: `priority-labels`, `containers`, `tools` and `image`. If the description line must change, `bash tests/run.sh inventory` and `skills` decide.
- [ ] **Step 2 — parked minors.** Remove the two whitespace nits in `tests/devcontainer.test.sh` (`grep -nP '[ \t]+$' tests/devcontainer.test.sh`, and `git diff --check`); no change in behaviour.
- [ ] **Step 3 — changelog.** `changelog.d/293.md` (form of `changelog.d/297.md`): the bullets for the matcher, the integration-id rule, `ruleset-tags`, the base-config fallback, the `tools` fixes, the pin message, the workflow fix, and `plugin.sha` from `codeo-init.sh`; `Safe to bump mid-workflow:` per `CONTRIBUTING.md`.
- [ ] **Step 4 — proof.** `bash tests/run.sh skills`, `inventory`, `readme`, `changelog` and `devcontainer` pass; `bash scripts/containers.sh --check` exits 0; then `bash tests/run.sh` ends with `all cases passed`.

## After this plan

- The follow-up issue (filed through `/codeo:issue` at the hand-off): remove the head-run `qc-verdict` job from `ci.yml` once a live pull request shows the standalone workflow reporting `qc-verdict` as success; check it on that pull request.
- Applying the rulesets (`bash tools/rulesets.sh apply`, then `check` and `doctor`) is the post-merge host step the issue puts out of scope; `check` today reports `default branch: rules differ`, `bypass_actors differ` and `issue branches: not found live`.
