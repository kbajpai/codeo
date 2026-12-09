# Close the authorization and audit gaps left by the multi-engineer work — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** close every finding #194 and #199 left open, remove the legacy fallbacks that were kept "until after v1.1.0", and record a decision for each deferred child finding, so that no engineer's workflow, lease, container or volume can be acted on through a record that names no owner.

**Architecture:** five parts, built in order, in one branch and one pull request. (A) the hosted-session lease gate, the pool login message. (B) three `doctor` fixes. (C) launcher, sandbox and CLI fixes in the managed container templates. (D) the legacy removals; they follow C because they rewrite the same functions. (E) the remaining decisions: take races, queue timing, hook notices, role-guard trust boundaries, an unverified-downloads page. Every task is test-first and ends with its own proof command; a task that edits a managed template ends with the stamp and the refresh, because the tests read the rendered copies.

**Tech Stack:** bash (3.2-compatible in the launcher, serve, pool and home-launch scripts; 4.3 in the `codeo` CLI), `jq`, the repository's own test runner `bash tests/run.sh`, `shellcheck`.

**Spec:** none; the issue (`.codeo/290/issue.md`), the answers to Q1-Q8 and the decisions under `## Notes` in `.codeo/290/plan.md` are the design.

## Decisions

| Question | Decision | Rejected |
|---|---|---|
| Q1 shape | one plan, one PR, parts A-E in order | splitting B and the doc-only parts out; opening the PR in two steps |
| Q2 legacy | remove the five rows the issue names and the two live-ref rows; an unlabelled container or volume is refused; `codeo list` shows it as an `unowned` row | keeping the live-ref rows; "report only" |
| Q3 VS Code | its containers stay unlabelled, so every `codeo rm`/`shell` refuses them; the README says to remove one with `docker` | labelling with `${localEnv:USER}` (it is the OS-user fallback); `CODEO_GITHUB_LOGIN` (unauthenticated); a `codeo.kind=vscode` special case |
| Q4 hosted leases | `take`, `release`, `steal` with an *unverified* login pass only through the `release-all`/`wait` gate (`own_issue_or_die`: a recorded override); a verified login is unchanged | refusing hosted sessions outright; gating `take`/`steal` only |
| Q5 pool login | `owner_raw` says `gh` could not answer and names `gh auth login --insecure-storage` | the recorded `serve.conf` login on the pool path |
| Q6 C9 | closed here with a recorded reason; one docs page says what is fetched and not verified; the pinning is promised work | pinning digests, fingerprints and installer versions now |
| Q7 children | fix #196 F22, F33, F35, F38; accept and document F25; document F31, F37; #197 F2 closed (no compare-and-swap in the API); the rest per the ledger below | a local marker for F25 |
| Q8 overlap | proceed and coordinate with #308 on `tests/sandbox.test.sh`, `tests/codeo-command.test.sh`, `tests/host-launch.test.sh`, `tests/serve.test.sh` | sequencing after #308 |

Further calls (the plan's, from `plan.md` Notes): credentials are redacted from labels and messages only, not from the clone's `origin`, the `docker build` remote, `serve.conf` or process arguments; `doctor` judges only the gate project's Status options; `lock.sh verify` keeps its "legacy lock: no recorded user" note, since the lock's own `user:` line is always written now and the note is not in the legacy table.

```mermaid
flowchart TD
  V["lease take / release / steal"] --> W{login verified?}
  W -- yes --> G["as today"]
  W -- "no (hosted web session)" --> O{"init.md records an override for this login?"}
  O -- yes --> G
  O -- no --> R["refused: #N is not yours to change"]
```

```mermaid
flowchart TD
  C["codeo rm / shell / issue / go for issue N"] --> L{"container named for my login?"}
  L -- yes --> M{"codeo.owner label = my login?"}
  M -- yes --> OK[act]
  M -- "other login" --> F["refused (--override records why)"]
  M -- "empty" --> U["refused: unowned, nothing touched"]
  L -- no --> N{"codeo-N exists?"}
  N -- no --> NEW[create]
  N -- yes --> M
```

## Global Constraints

- **Templates.** `codeo`, `codeo.1`, `codeo-container.sh`, `codeo-serve.sh` and `codeo-pool.sh` are edited in `templates/containers/.devcontainer/`, `codeo-sandbox.sh` in `templates/containers/.sbx/`, never in the rendered copies. After editing, in this order: `bash tools/man-embed.sh` (only when `codeo.1` changed), `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`. The tests read the rendered copies, so a run before `--force` tests the old code. The init overlays under `templates/containers/.codeo/overlays/` and `.codeo/overlays/` are edited by hand in both places and are not stamped.
- **Shared helpers.** `owner_raw`, `owner_slug`, `owner_is_mine`, `legacy_name` and the other helpers `tests/owner.test.sh`'s `helper_parity` compares are edited in every copy (launcher, `codeo`, sandbox, serve, pool) in one task, and `helper_parity`'s lists change with them.
- **bash 3.2 and BSD tools** in `codeo-container.sh`, `codeo-serve.sh`, `codeo-pool.sh` and `home-launch.sh`: no array literals, `mapfile`, `${v,,}`, `readlink -f`, `sed -i`, `stat -c`, `date -d`, `grep -P`; `tests/serve-portable.test.sh` scans for these. Plain bash everywhere, no Python.
- **Tests** run under `set -euo pipefail`; no statement ends in `grep -q` or `--quiet` after a pipe (`tests/pipefail-safe.test.sh`). A case is a function listed in its file's `cases=(` array when the file has one, else an inline `case_desc` block; follow the file. One test file is run with `bash tests/run.sh <part of the file name>` (`serve` also matches `serve-portable`). The `shell` suite has no single-test `filter`, so each task's proof is its file's run, and Task 33 runs the whole suite.
- **Changelog.** `changelog.d/290.md` (Task 32) is the only changelog edit, never `CHANGELOG.md`: `Safe to bump mid-workflow: no — …` (the removals change what an old container, lease, draft or signal is read as) and a `Shared state:` line (the lease file gains a `take:` field, Task 26).
- **Documentation.** Pages state what the system does, with no issue numbers and no "now", "no longer", "yet" or "still". A flow is Mermaid. The pages that move have their own tasks (4, 8, 17, 25, 30, 31); the plan changes no wiki page (no `wiki` module).
- **Skills.** Task 2 edits `skills/{implement,plan,qc,close}/SKILL.md`, each an exclusive `skill:<name>` resource, taken at the plan hand-off; `tests/cleanup-skill.test.sh` (Tasks 16 and 24) falls under `skill:cleanup`.
- **Invariants:** none configured. **Environment:** none configured, so no task carries a lease marker and none runs on the engineer's host. The macOS keychain behaviour (Task 3) cannot be run here; its tests stub `gh`.
- **Out of scope**, as the issue says: making `CODEO_OWNER` an authentication mechanism; owners of two logins with the same 24-character slug sharing credential volumes; sandboxes carrying an owner.

## Review Focus

1. A `CODEO_REPO_URL` whose userinfo is a bare token (`https://TOKEN@github.com/o/n.git`) or carries a second `@`: no label or message may contain it (Task 11).
2. An engineer whose login differs in case from the label on their own container (`Alice` vs `alice`): still theirs after the OS-user fallback goes (Task 23).
3. A hosted session whose `CODEO_GITHUB_LOGIN` is set but whose `init.md` records an override for *another* login: refused (Task 1).
4. A lease taken by codeo 1.0.14 (`by:` an email, no `checkout:`): released by nobody through `release`, still stealable by age, and the refusal names `lease steal` (Task 19).
5. A CODEOWNERS file where a later ownerless line un-owns a path an earlier `*` owned (Task 7).

---

## Findings ledger

Every requirement of the issue, with its task or its recorded reason (acceptance criteria 1 and 5).

| Finding | Task / decision |
|---|---|
| #194: hosted `lease release`/`take`/`steal` | 1, 2 |
| #194 G1: pool `rm`/`shell`/`done` message on a locked keychain | 3 |
| #194: doctor `board` row | 5 |
| #194: `ruleset-claims` `exclude`, wildcards | fixed by #293 (`lib/refmatch.jq`); `required_signatures`: 6 |
| #194: `codeowners_covers` | 7 |
| #194: legacy fallbacks (OS-user label, no-owner pass, unlabelled container or volume, lease email, draft without a dot) | 18, 19, 20, 22, 23, 24 |
| the two live-ref rows (two-segment `ref delete`, one-segment `codeo-live` branch) | 21 |
| #196 F22, F33 | 26 |
| #196 F25 | accepted: one login running two takes in one checkout, a holder's re-take being by design; documented (Task 31) |
| #196 F27 | fixed by #196 round 6 (`b524412`) |
| #196 F28 | closed by Task 21 (the old-layout branch sweep is removed) |
| #196 F31, F37 | documented (Task 31) |
| #196 F35, F38 | 27 |
| #198 F2-F6 | fixed in #198 round 2 (`e5ef14d` and neighbours); the numbers in #194's list name round 1's findings, the round-2 leftovers F8-F13 were fixed by #240 |
| #197 F2 | closed: GitHub's comment API has no compare-and-swap; `codeo-track.sh` re-reads after every write and says so in `.devcontainer/README.md` and `docs/home-checkout.md` |
| `board.sh set` without `--from` | 12; `close`'s Done is deliberately unconditional (#197 plan), `issue`'s Backlog move is on a new card |
| #199 F4 | 17 (documented) |
| #199 F8/F24 | 13 |
| #199 F9/F21 | 10, 11 |
| #199 F10 | 14 (image gate); the legacy-volume half is moot after Task 23 |
| #199 F11/F22 | 23 |
| #199 F12, F13, F3, F20 | fixed in #199 rounds 2-3 (`cleanup.md` and the README) |
| #199 F17 | Q3: no code; documented in Task 25 |
| #199 F23 | 9 |
| #199 F25/F30 | 14 |
| #199 F27 | 15 |
| #199 F28, F29, F31, F32 | 16 |
| #199 F33 | 17 |
| #199 F34 | 12 |
| #199 C9 | closed with its reason; 30 documents the current trust; the pinning is promised work under `plan.md` Notes |
| #199 C10 | 28 |
| #199 C14 | 29 (notice), 31 (docs) |

## File Structure

| File | Change |
|---|---|
| `scripts/intake.sh` | `me_row`, `lease_who` sets `who_type`, hosted gate on `take`/`release`/`steal`; email fallback removed; draft without a dot refused; `take:` nonce, re-check before "took"; queue refusal text and freed-time clamp |
| `scripts/lock.sh` | `check_owner` refuses a record with no owner and no assignee |
| `scripts/github.sh`, `scripts/cleanup.sh`, `scripts/live.sh` | the two live-ref fallbacks and the old-layout sweep removed |
| `scripts/doctor.sh` | `board` row, `ruleset-claims`, `codeowners_covers` |
| `hooks/home-guard.sh`, `hooks/subagent-model.sh` | a notice on an abnormal fail-open |
| `skills/{implement,plan,qc,close}/SKILL.md` | one sentence: a hosted session's override is recorded at step 0 |
| `templates/containers/.devcontainer/{codeo,codeo-container.sh,codeo-serve.sh,codeo-pool.sh,codeo.1}`, `templates/containers/.sbx/codeo-sandbox.sh`, `templates/containers/.codeo/overlays/cleanup.md`, `templates/containers.manifest` and the rendered copies under `.devcontainer/`, `.sbx/`, `.codeo/overlays/` | Parts A, C, D |
| `.devcontainer/README.md`, `.sbx/README.md` | documentation |
| `docs/{handoff,troubleshooting,home-checkout,installing,dossier,skills,release-checklist}.md` | documentation |
| `tests/{intake-lease,intake,lock-verify,identity,github,cleanup,cleanup-skill,live,doctor,home-guard,subagent-model,owner,codeo-command,codeo-pool,cmd-mode,sandbox,host-launch,serve,close-removal,script-help,codeo-help,env-docs,implement-skill,plan-skill,qc-skill,close-skill}.test.sh`, `tests/env-allow.tsv` | cases |
| `changelog.d/290.md` | new |

---

## Part A — identity and lease gates

### Task 1: A hosted unverified login cannot `take`, `release` or `steal` without a recorded override (#194)

**Files:** Modify `scripts/intake.sh` (`me`, `lease_who`, the `take | release | wait | steal` dispatch, the `steal` branch that swallows `verify`); Test `tests/intake-lease.test.sh`.

**Interfaces:** Produces: `me_row` prints `<login>\t<type>` after the existing login-shape check, and `me` is `me_row | cut -f1`; `lease_who` sets `who_login`, `who_checkout` and `who_type` (`User` or `unverified`). For `take`, `release` and `steal`, when `who_type` is `unverified`, `own_issue_or_die "$issue"` runs before the verb; a verified login takes no new step. `steal` keeps its `owner=1` probe for the age and queue rules, and no longer treats a failed `verify` as success.

- [ ] **Step 1: Write the failing tests** with the file's existing hosted setup (`LOCK_VERIFY_HOSTED=1`, the `for verb in release-all wait` loop is the model): for each of `take`, `release`, `steal`: `hosted_<verb>_without_override_refuses` (exit 1, output contains `is not yours to change`, no lease file written, removed or stolen) and `hosted_<verb>_after_override_passes` (the same setup with the stub's recorded override for `alice`; the verb succeeds). Add `hosted_<verb>_with_another_logins_override_refuses` for `take` only (the init.md override names `bob`).
- [ ] **Step 2: Run** `bash tests/run.sh intake-lease`. Expected: FAIL, the three `without_override` cases (the verbs succeed today).
- [ ] **Step 3: Implement** as in Interfaces. The dispatch's `lease_who` call stays the only identity step for verified logins.
- [ ] **Step 4: Run** `bash tests/run.sh intake-lease`. Expected: `all cases passed`, exit 0.
- [ ] **Step 5: Commit** `fix: a hosted lease take, release or steal needs a verified login or a recorded override (#290)`.

### Task 2: The skills tell a hosted session where its override is recorded (#194)

**Files:** Modify `skills/implement/SKILL.md` (the `lease take`/`steal` steps), `skills/plan/SKILL.md` (step 10.3), `skills/qc/SKILL.md`, `skills/close/SKILL.md` (the `lease release`/`take` steps); Test `tests/implement-skill.test.sh`, `tests/plan-skill.test.sh`, `tests/qc-skill.test.sh`, `tests/close-skill.test.sh`.

- [ ] **Step 1: Write the failing tests**, one per skill file: the skill's text contains the sentence `In a hosted web session the lease verbs are refused until the override recorded at step 0 (lock.sh verify --override) is in init.md.` next to the first `lease` call, and the other lease sentences of that skill are unchanged.
- [ ] **Step 2: Run** `bash tests/run.sh implement-skill`, `plan-skill`, `qc-skill`, `close-skill`. Expected: FAIL in each.
- [ ] **Step 3: Add the sentence** to each skill, once, beside the first lease call.
- [ ] **Step 4: Run** the four commands, then `bash tests/run.sh inventory` (the rule pin is unchanged: the sentence is not a `- [<id>]` rule bullet). Expected: `all cases passed` for each.
- [ ] **Step 5: Commit** `docs: name where a hosted session records the override its lease verbs need (#290)`.

### Task 3: A failed `gh` login names the keychain fix, not a re-login (#194 G1)

**Files:** Modify `owner_raw` in `templates/containers/.devcontainer/codeo`, `codeo-container.sh`, `codeo-serve.sh`, `codeo-pool.sh` and `templates/containers/.sbx/codeo-sandbox.sh` (all five, byte-identical, `helper_parity`); Test `tests/codeo-command.test.sh`, `tests/owner.test.sh`.

**Interfaces:** Produces: the `die` text of `owner_raw` becomes `cannot tell who you are: gh could not answer. Sign in with gh auth login; on a macOS host reached over ssh the token must not sit in the locked login keychain (gh auth login --insecure-storage)`. The prefix `cannot tell who you are:` is unchanged, so tests that match it keep passing.

- [ ] **Step 1: Write the failing tests:** in `tests/codeo-command.test.sh` `rm_with_a_failing_gh_names_the_keychain_fix` (the `gh` stub exits 1; `codeo rm 7 --container` exits 1 and stderr contains `--insecure-storage` and `cannot tell who you are`); in `tests/owner.test.sh` the existing `no_login_refuses` asserts the new text.
- [ ] **Step 2: Run** `bash tests/run.sh codeo-command` and `bash tests/run.sh owner`. Expected: FAIL on the two assertions.
- [ ] **Step 3: Edit the five copies**, then `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force`.
- [ ] **Step 4: Run** `bash tests/run.sh owner`, `codeo-command`, `codeo-pool`, `serve`, `sandbox`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: a gh login that cannot be read names the macOS keychain fix (#290)`.

### Task 4: The documentation Part A moves

**Files:** Modify `docs/troubleshooting.md` (the entry "A lease verb refused as not yours", about lines 169-172; the "owner login" entry for the pool), `docs/handoff.md` (the unverified-login paragraph and the flowchart edge for the override).

- [ ] **Step 1: Edit** `docs/troubleshooting.md`: the entry says every lease verb that writes a lease (`take`, `release`, `steal`, `release-all`, `wait`) is refused for an unverified login until `init.md` records the override, and deletes "and the other lease verbs are not"; the pool entry says the refusal `cannot tell who you are` on a macOS host means `gh` could not read its token, and the fix is `gh auth login --insecure-storage` on that host. `docs/handoff.md`: the unverified-login passage lists the five verbs; its Mermaid override edge covers them.
- [ ] **Step 2: Prove** `bash tests/run.sh links` and `bash tests/run.sh skills-doc`. Expected: `all cases passed`.
- [ ] **Step 3: Commit** `docs: every lease verb needs a verified login or a recorded override (#290)`.

Task 2's skill edits and this task are separate commits because Task 2 is under the `skill:` leases.

## Part B — doctor

### Task 5: `doctor`'s board row judges the gate project only (#194)

**Files:** Modify `scripts/doctor.sh` (the `board` check, about lines 286-334); Test `tests/doctor.test.sh`.

**Interfaces:** Produces: with `board.gateProject` set, a synced project other than the gate project that has no `Status` field, or lacks an option, is listed in the `ok` text as `project <p> has no Status option <o>: board.sh set skips it` and does not fail the row; the gate project is judged as before. With no `gateProject`, every listed project is the gate (today's behaviour). An unreadable project still fails.

- [ ] **Step 1: Write the failing tests** `doctor_board_skips_a_non_gate_project_without_the_option` (gate 2 complete, project 5 lacking `In review`: row `ok`, text contains `board.sh set skips it`), `doctor_board_fails_when_the_gate_project_lacks_an_option` (gate lacking: fail), `doctor_board_without_a_gate_judges_every_project` (the existing `projects:[2,5]` case still fails for 5). List them in `cases=(`.
- [ ] **Step 2: Run** `bash tests/run.sh doctor`. Expected: FAIL on the first.
- [ ] **Step 3: Implement** by routing a non-gate project's `nostatus`/`lacking` into a `notes` array that is appended to the `ok` message.
- [ ] **Step 4: Run** `bash tests/run.sh doctor`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: doctor's board row fails only for the gate project's Status options (#290)`.

### Task 6: `ruleset-claims` reads `required_signatures` (#194)

**Files:** Modify `scripts/doctor.sh` (the `ruleset-claims` rule-type list, about line 566); Test `tests/doctor.test.sh`.

- [ ] **Step 1: Write the failing test** `doctor_ruleset_claims_fails_on_required_signatures` (an active branch ruleset with include `~ALL` and a `required_signatures` rule: `ruleset-claims` fails and names the ruleset; the same ruleset with only `pull_request` still passes, as `doctor_ruleset_claims_fails_when_a_rule_blocks_codeo_refs` has it).
- [ ] **Step 2: Run** `bash tests/run.sh doctor`. Expected: FAIL.
- [ ] **Step 3: Add** `required_signatures` to the blocking types; the message lists it. `exclude` and wildcard includes are already handled by `lib/refmatch.jq` (#293).
- [ ] **Step 4: Run** `bash tests/run.sh doctor`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: doctor's ruleset-claims sees a signature requirement on the claim and live refs (#290)`.

### Task 7: `codeowners_covers` follows CODEOWNERS precedence (#194)

**Files:** Modify `scripts/doctor.sh` (`codeowners_covers`, about lines 159-185); Test `tests/doctor.test.sh`.

**Interfaces:** Produces: `codeowners_covers <path> <text>` with `<path>` one of `/.github/` and `/.codeo/config.json` (the call sites do not change) tests the representative files `.github/CODEOWNERS` and `.codeo/config.json`. It walks every non-comment line, remembers the last line whose pattern matches the file (gitignore-style: a leading `/` anchors, a trailing `/` is a directory, `*` stays inside a segment, `**` crosses them, a pattern with no `/` matches at any depth), and succeeds when that last line has an owner (a field containing `@`). A last matching line with no owner means the path is un-owned. Patterns are matched with `case`/`[[ == ]]` under `set -f`, never glob-expanded against the working directory.

- [ ] **Step 1: Write the failing tests:** `doctor_codeowners_last_match_wins` (`* @team` then `/.github/` ownerless: lacks `/.github/`; `/.github/ @a` then `/.github/workflows/ @b`: covered; `* @team` then `docs/ @b`: covered), `doctor_codeowners_ownerless_line_removes_ownership` (an ownerless `/.codeo/` after `* @team`: lacks `/.codeo/config.json`), `doctor_codeowners_matches_patterns_not_literals` (`.github/* @a` covers; `/.git* @a` covers). The existing `doctor_ruleset_review_*` cases stay green.
- [ ] **Step 2: Run** `bash tests/run.sh doctor`. Expected: FAIL on the first two.
- [ ] **Step 3: Implement** as in Interfaces.
- [ ] **Step 4: Run** `bash tests/run.sh doctor`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: doctor reads CODEOWNERS the way GitHub does, last match wins (#290)`.

### Task 8: The documentation Part B moves

**Files:** Modify `docs/troubleshooting.md` (the `board`, `ruleset-claims` and `ruleset-review` entries), `docs/release-checklist.md` (the settings list), `docs/skills.md` (the doctor row text, not its count).

- [ ] **Step 1: Edit:** `board` says only the gate project must carry every Status option and another synced project without one is skipped by `board.sh set` and noted; `ruleset-claims` lists `required_signatures` among the blocking rules; `ruleset-review` says the CODEOWNERS check follows GitHub's rule that the last matching line decides, and an ownerless line removes ownership.
- [ ] **Step 2: Prove** `bash tests/run.sh links` and `bash tests/run.sh skills-doc`. Expected: `all cases passed`.
- [ ] **Step 3: Commit** `docs: describe the board, ruleset-claims and CODEOWNERS checks as they judge (#290)`.

## Part C — launcher, sandbox and CLI

### Task 9: `owner_slug` and its neighbours run `tr` under `LC_ALL=C` (#199 F23)

**Files:** Modify `owner_slug`, `owner_is_mine` and `repo_id` in `templates/containers/.devcontainer/codeo` and `codeo-container.sh`, `owner_slug` and `repo_norm` in `templates/containers/.sbx/codeo-sandbox.sh`; Test `tests/owner.test.sh`.

- [ ] **Step 1: Write the failing tests:** `owner_slug_is_ascii_whatever_the_locale` (in the launcher, `codeo` and sandbox copies, `owner_slug 'Ünal'` run with `LC_ALL=en_US.UTF-8` in the environment gives `nal`, and `owner_slug 'Al_ice'` gives `al-ice`) and `every_tr_in_the_owner_helpers_runs_under_lc_all_c` (for each of `owner_slug owner_is_mine repo_id repo_norm` in each copy, `fn_body` contains `LC_ALL=C` before each `tr`). Add both to `cases=(`.
- [ ] **Step 2: Run** `bash tests/run.sh owner`. Expected: FAIL on the second.
- [ ] **Step 3: Prefix** every `tr` in those functions with `LC_ALL=C` (`LC_ALL=C tr …`); `helper_parity` keeps `owner_slug` equal.
- [ ] **Step 4: Stamp, refresh and run:** `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, `bash tests/run.sh owner`, `bash tests/run.sh sandbox`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: the owner helpers fold case and slug under LC_ALL=C in all three copies (#290)`.

### Task 10: One redaction rule for `CODEO_REPO_URL`, shared by the label and the sandbox (#199 F9/F21)

**Files:** Modify `templates/containers/.devcontainer/codeo` and `codeo-container.sh` (`repo_id`, new `url_norm`, `redact_url`), `templates/containers/.sbx/codeo-sandbox.sh` (`repo_norm` stays; a parity case); Test `tests/owner.test.sh`.

**Interfaces:** Produces: `url_norm <url>` prints the url as the sandbox's `repo_norm` does today (lowercase, scheme and userinfo dropped, `www.` dropped, scp-style `host:path` turned into `host/path`, `.git` and trailing `/` dropped); `repo_id` is `url_norm "$repo_url"` with a leading `github.com/` removed, so the label of the default repository is still `owner/name`; `redact_url <url>` prints the url with the `userinfo@` of a `scheme://` url removed and an scp-style url unchanged. `url_norm` is byte-identical in the launcher and the CLI (`helper_parity`). `repo_id` loses its stray line break inside `printf '%s`.

- [ ] **Step 1: Write the failing tests:** `repo_id_gives_one_label_for_equivalent_spellings` (`https://github.com/O/N.git`, `https://user:TOKEN@github.com/o/n.git`, `https://TOKEN@github.com/o/n`, `ssh://git@github.com/o/n`, `https://www.github.com/o/n/`, `git@github.com:o/n.git` all give `o/n`, in both copies), `repo_id_of_another_host_keeps_the_host` (`https://git.example.com/o/n.git` gives `git.example.com/o/n`), `sandbox_repo_norm_agrees_with_repo_id` (for the same inputs, `repo_norm` equals `github.com/` plus `repo_id`), `redact_url_drops_userinfo` (`https://user:TOKEN@host/p` gives `https://host/p`; `git@github.com:o/n` unchanged).
- [ ] **Step 2: Run** `bash tests/run.sh owner`. Expected: FAIL on the first three.
- [ ] **Step 3: Implement** `url_norm`, `redact_url` and the new `repo_id` in both files; add `url_norm` to `helper_parity`.
- [ ] **Step 4: Stamp, refresh and run:** `--stamp`, `--force`, `bash tests/run.sh owner`, `bash tests/run.sh codeo-command`. Expected: `all cases passed` (the existing label assertions are unchanged because the default label is unchanged).
- [ ] **Step 5: Commit** `fix: one normal form for a repository url, with no credentials in it (#290)`.

### Task 11: No label or message carries the credentials of `CODEO_REPO_URL` (#199 F9/F21)

**Files:** Modify `templates/containers/.devcontainer/codeo` (the messages that print `$repo_url`: `could not clone`, `could not point the lookup clone at`, `could not fetch`, `could not list branches of`), `codeo-container.sh` (`could not clone branch … of $repo_url into …` and any `die` that prints it), `codeo-serve.sh` and `codeo-pool.sh` (any message printing it); Test `tests/owner.test.sh`, `tests/codeo-command.test.sh`.

**Interfaces:** Consumes: `redact_url` (Task 10), copied into `codeo-serve.sh` and `codeo-pool.sh` only if one of them prints the url.

- [ ] **Step 1: Write the failing tests:** `credentials_in_the_repo_url_never_reach_a_label_or_a_message` — run `codeo-container.sh issue 7 feat/7-x` with `CODEO_REPO_URL=https://alice:s3cr3t@github.com/o/n.git` and stubs that fail in turn at `git ls-remote`, `docker build` and the in-container clone, and assert that stdout, stderr and every recorded `--label` argument contain no `s3cr3t`; the same for `codeo` with a failing `git clone --bare` (`list`/`issue` lookup). Add the bare-token and second-`@` forms from Review Focus 1.
- [ ] **Step 2: Run** `bash tests/run.sh owner` and `bash tests/run.sh codeo-command`. Expected: FAIL (the messages print the url).
- [ ] **Step 3: Replace** each printed `$repo_url` with `$(redact_url "$repo_url")` (grep for `repo_url`/`CODEO_REPO_URL` next to `echo`, `printf`, `die`). The clone, `docker build` remote, `remote set-url` and `serve.conf` keep the real url; the README names that limit (Task 17).
- [ ] **Step 4: Stamp, refresh and run:** `--stamp`, `--force`, `bash tests/run.sh owner`, `codeo-command`, `serve`, `codeo-pool`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: credentials in CODEO_REPO_URL never reach a label or a message (#290)`.

### Task 12: `codeo go` moves a card only from Backlog, and fails with its own hint (#194, #199 F34)

**Files:** Modify `templates/containers/.devcontainer/codeo` (`cmd_go`: the `board.sh set "$n" ready` call and the `find_container` call after the container started); Test `tests/codeo-command.test.sh`.

- [ ] **Step 1: Write the failing tests:** `go_moves_the_card_only_from_backlog` (the `board.sh` stub records its arguments; the call is `set <N> ready --from backlog`; on the stub's exit 4 `go` goes on and prints a note, exit 0) and `go_names_the_retry_when_the_label_read_fails_after_the_start` (after a successful `issue`, `docker inspect` of the label fails: exit 1 and stderr is a `codeo: go: container:` line from `go_fail` containing the branch-is-pushed retry hint, not a bare `die`).
- [ ] **Step 2: Run** `bash tests/run.sh codeo-command`. Expected: FAIL.
- [ ] **Step 3: Implement:** `name=$(find_container "$n") || go_fail container "the container started, but its owner could not be read; the branch is pushed, run codeo go $n again"`; `board.sh set "$n" ready --from backlog` with exit 4 handled as a note. (`close`'s Done and `issue`'s Backlog moves stay unconditional, as recorded in the ledger.)
- [ ] **Step 4: Stamp, refresh and run:** `--stamp`, `--force`, `bash tests/run.sh codeo-command`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: codeo go guards its board move and names the retry (#290)`.

### Task 13: The sandbox checks the clone's origin before `sbx create` (#199 F8/F24)

**Files:** Modify `templates/containers/.sbx/codeo-sandbox.sh` (`ensure_host_clone`; `check_name` keeps the lock check and the origin check as a backstop for an existing sandbox); Test `tests/sandbox.test.sh`.

**Interfaces:** Consumes: `repo_norm`, and the expected repository `check_name` already derives (`CODEO_REPO_URL` when set, else `github.com/<slug>`), moved into a small function `repo_wanted` both use.

- [ ] **Step 1: Write the failing tests:** `an_existing_clone_of_another_repository_is_refused_before_anything_starts` (`./codeo-7` exists with another origin: exit 1, message names the normalised origin, the `sbx` stub records no `create` and the start script did not run), `an_unreadable_origin_is_refused_before_create`, `a_matching_origin_goes_on_to_create`, `the_origin_of_a_clone_made_from_CODEO_REPO_URL_matches` (credentials in the url are not printed).
- [ ] **Step 2: Run** `bash tests/run.sh sandbox`. Expected: FAIL on the first two.
- [ ] **Step 3: Implement** the comparison in the existing-directory branch of `ensure_host_clone`.
- [ ] **Step 4: Stamp, refresh and run:** `--stamp`, `--force`, `bash tests/run.sh sandbox`, `bash tests/run.sh host-launch`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: the sandbox refuses another repository's clone before it creates anything (#290)`.

### Task 14: `rm --force` gates every volume and image it removes (#199 F25/F30, F10)

**Files:** Modify `templates/containers/.devcontainer/codeo` (`cmd_rm`: the `other)` and the unreadable-mount branches, the `docker volume rm` and `docker rmi` lines); Test `tests/codeo-command.test.sh`.

**Interfaces:** Produces: every path of `cmd_rm` that reaches `docker volume rm "$name"` has called `volume_gate "$name"` first, and `docker rmi "@CODENAME@-dev:$name"` runs only after it; a refusal removes nothing and `--force` does not lift it.

- [ ] **Step 1: Write the failing tests:** `rm_force_gates_a_volume_the_container_does_not_mount` (`/workspaces` is another volume and volume `NAME` carries another owner's label: exit 1, no `volume rm`, no `rmi`), `rm_force_gates_when_the_mount_cannot_be_read` (same, `docker inspect` of the mounts fails), `rm_force_still_removes_its_own_volume_and_image` (labels are the caller's: both removed).
- [ ] **Step 2: Run** `bash tests/run.sh codeo-command`. Expected: FAIL on the first two.
- [ ] **Step 3: Implement** the gate before the two `--force: … removing the volume anyway` branches and before `rmi`.
- [ ] **Step 4: Stamp, refresh and run:** `--stamp`, `--force`, `bash tests/run.sh codeo-command`, `bash tests/run.sh owner`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: rm --force checks a volume and its image before removing them (#290)`.

### Task 15: A reused image must carry the caller's owner and repository (#199 F27)

**Files:** Modify `templates/containers/.devcontainer/codeo-container.sh` (the image build and reuse, about the `docker image inspect` line); Test `tests/owner.test.sh`.

**Interfaces:** Produces: `docker build` adds `--label codeo.owner=<login as the container label holds it>` and `--label codeo.repo=<repo_id>`; an existing image is reused only when its `codeo.owner` is the caller's (`owner_is_mine`) and its `codeo.repo` equals `repo_id`, otherwise (including an image with neither label) the image is rebuilt.

- [ ] **Step 1: Write the failing tests:** `an_image_with_matching_labels_is_reused` (no `docker build` call), `an_image_of_another_owner_is_rebuilt`, `an_image_of_another_repository_is_rebuilt`, `an_unlabelled_image_is_rebuilt`, `a_built_image_carries_both_labels`.
- [ ] **Step 2: Run** `bash tests/run.sh owner`. Expected: FAIL on the rebuild cases.
- [ ] **Step 3: Implement** the label check beside the existing `codeo.dockerfile.sha256` handling.
- [ ] **Step 4: Stamp, refresh and run:** `--stamp`, `--force`, `bash tests/run.sh owner`, `bash tests/run.sh image-check`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: an image is reused only for the owner and repository that built it (#290)`.

### Task 16: Messages, help and the cleanup fallback say what the code does (#199 F28, F29, F31, F32)

**Files:** Modify `templates/containers/.devcontainer/codeo-container.sh` (`check_volume` messages), `codeo` (per-command ENVIRONMENT for `home`, `issue`, `shell`, `list`, `rm`, `go`; the `list` description), `codeo.1` (the `list` paragraph), `templates/containers/.codeo/overlays/cleanup.md` and `.codeo/overlays/cleanup.md` (line 12); Test `tests/owner.test.sh`, `tests/script-help.test.sh`, `tests/close-removal.test.sh`, `tests/cleanup-skill.test.sh`, `tests/manpage.test.sh`.

- [ ] **Step 1: Write the failing tests:** `volume_refusal_names_removal_only_for_the_callers_own` (owner and repo match, branch differs: the message says the volume is yours and names `docker volume rm`; another owner: it says to ask them and names no removal), `cleanup_fallback_covers_a_bind_mount_or_no_mount` (in `tests/close-removal.test.sh`: both overlay files contain `if /workspaces is anything but the volume NAME (another volume, a bind mount, or none), do not run docker volume rm NAME`), the per-command help of `home issue shell list rm go` each lists `CODEO_OWNER` (`not read`) in ENVIRONMENT and `rm`'s `CODEO_REPO_URL` row says it also decides which repository's containers count (`tests/script-help.test.sh` or `tests/codeo-help.test.sh`, whichever holds the per-command checks), `list_says_whose_rows_it_shows` (`codeo list --help` and the man page say it lists the caller's containers and sandboxes).
- [ ] **Step 2: Run** `bash tests/run.sh owner`, `close-removal`, `script-help`, `manpage`. Expected: FAIL.
- [ ] **Step 3: Edit** the messages and texts. Run `bash tools/man-embed.sh` after `codeo.1`.
- [ ] **Step 4: Stamp, refresh and run:** `bash tools/man-embed.sh`, `--stamp`, `--force`, then `bash tests/run.sh owner`, `close-removal`, `script-help`, `manpage`, `man-embed`, `cleanup-skill`, `env-docs`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: the volume refusal, the help text and the cleanup fallback say what the code does (#290)`.

### Task 17: The documentation Part C moves

**Files:** Modify `.devcontainer/README.md` (the owners section), `.sbx/README.md` (the origin check), `docs/troubleshooting.md` (the origin refusal entry).

- [ ] **Step 1: Edit:** `.devcontainer/README.md` says (1) two repositories whose names give the same codename get the same container, volume and image names, so the second is refused by the repository label; (2) the repository url's credentials are never put in a label or a message, and are still in the clone's own `origin`, the `docker build` remote, `serve.conf` and the process list, because git needs them there; (3) every newly created container starts with empty `codeo-gh-<login>` and `codeo-git-<login>` volumes, so `gh auth login` and the git identity are set up in it once; (4) an image is reused only for the owner and repository that built it. `.sbx/README.md`: the repository is checked on the clone before the sandbox is created.
- [ ] **Step 2: Prove** `bash tests/run.sh links`, `bash tests/run.sh env-docs`. Expected: `all cases passed`.
- [ ] **Step 3: Commit** `docs: name the credential limits, the empty credential volumes and the image check (#290)`.

## Part D — the legacy removals

### Task 18: `lock.sh verify` refuses a record with no owner and no assignee (#194)

**Files:** Modify `scripts/lock.sh` (`check_owner`); Test `tests/lock-verify.test.sh`, `tests/identity.test.sh`, and any fixture that relied on the pass.

**Interfaces:** Produces: `check_owner` refuses with `codeo: #<N> has no recorded owner and no assignee — run /codeo:init #<N> to record one` when `codeo_owner_of_init` is empty and the issue has no assignees; a recorded owner or an assignee behaves as before. The "legacy lock: no recorded user" note is unchanged.

- [ ] **Step 1: Write the failing tests:** `no_owner_and_no_assignee_is_refused` (exit 1, the line above); change `legacy lock and dossier` (line ~478: an owner-less `init.md`, an assignee `alice`) to still pass (the assignee exists) and add the same with no assignee expecting the refusal; adjust `tests/identity.test.sh:31-43` and `lock-verify.test.sh:536` the same way.
- [ ] **Step 2: Run** `bash tests/run.sh lock-verify` and `identity`. Expected: FAIL on the new case.
- [ ] **Step 3: Implement**, then run `bash tests/run.sh` over every file that stubs `lock.sh` or writes an `init.md` without an owner (`grep -l 'init.md' tests/*.test.sh`), adding an owner row to each fixture that relied on the pass.
- [ ] **Step 4: Run** `bash tests/run.sh lock`, `lock-verify`, `identity`, `intake`, `init`, `claim`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: lock.sh verify refuses a workflow that names no owner and has no assignee (#290)`.

### Task 19: A lease whose `by:` is an email belongs to nobody (#194)

**Files:** Modify `scripts/intake.sh` (`same_holder`, `holder_live`, their header comments, `not_holder_line`); Test `tests/intake-lease.test.sh`.

**Interfaces:** Produces: `same_holder` compares `by:` with `who_login` only (the `git config user.email` branch is gone); `holder_live` treats a `by:` containing `@` as no live holder (the any-signal branch is gone); `not_holder_line` for a lease with no `checkout:` says the lease predates holder checkouts and can be taken over with `lease steal`.

- [ ] **Step 1: Write the failing tests:** change `old_lease_with_email_by_released_by_its_own_caller` to expect exit 1 and a line naming `lease steal`; add `old_lease_with_email_by_can_be_stolen_by_age` (a stale email-`by:` lease is stolen by another login, exit 0) and `old_lease_with_email_by_is_not_live` (`holder_live` returns false although a signal exists).
- [ ] **Step 2: Run** `bash tests/run.sh intake-lease`. Expected: FAIL.
- [ ] **Step 3: Implement** as in Interfaces.
- [ ] **Step 4: Run** `bash tests/run.sh intake-lease`, `intake`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: a lease that names an email as its holder is nobody's to release (#290)`.

### Task 20: A draft whose name carries no owner is refused (#194)

**Files:** Modify `scripts/intake.sh` (`guard_draft`, header lines 48-50); Test `tests/intake.test.sh`.

**Interfaces:** Produces: `guard_draft new-<slug>` with no `.` dies `intake: <d> names no owner: rename it to <d>.<your login> (git mv) and run it again`.

- [ ] **Step 1: Write the failing test:** change `drop_of_a_legacy_unowned_draft_is_allowed_and_says_so` into `a_draft_without_an_owner_is_refused` (`commit` and `--drop` exit 1 with the line above, nothing moved); `run_file_ignores_unowned_old_files` is unchanged (it concerns run files).
- [ ] **Step 2: Run** `bash tests/run.sh intake`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `bash tests/run.sh intake`, `issue-skill`, `triage-skill`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: an issue draft with no owner in its name is refused (#290)`.

### Task 21: The two live-ref fallbacks and the old-layout sweep go (#194, #196 F28)

**Files:** Modify `scripts/github.sh` (`ref`: the two-segment `delete` form and its header lines 20-22), `scripts/cleanup.sh` (`leftover_proof`: the one-segment `codeo-live/<N>/<machine>`, header line 13), `scripts/live.sh` (`sweep`'s single-segment branch that trusts the `user:` line); Test `tests/github.test.sh`, `tests/cleanup.test.sh`, `tests/live.test.sh`.

- [ ] **Step 1: Write the failing tests:** `ref_delete_legacy_two_segment_refuses` (replaces `ref_delete_legacy_two_segment_still_works`: exit 1, `only refs/codeo/live/<issue>/<login>/<machine>`), in `tests/cleanup.test.sh` a one-segment `codeo-live/12/m` branch is not in any printed delete command and the cases that used one-segment names (lines ~141-152, 190-198, 683-688) use `codeo-live/<N>/<login>/<machine>`, `sweep_leaves_an_old_layout_branch_alone` in `tests/live.test.sh` (a single-segment branch whose last commit says `user: alice` is not deleted by alice's sweep).
- [ ] **Step 2: Run** `bash tests/run.sh github`, `cleanup`, `live`. Expected: FAIL on the new cases.
- [ ] **Step 3: Implement:** drop the optional third group from the `ref` pattern and the `elif`; drop the one-segment alternative from `leftover_proof`; remove the `user:` single-segment case from `sweep`.
- [ ] **Step 4: Run** `bash tests/run.sh github`, `cleanup`, `live`, `live-signal`, `close-removal`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: nothing deletes or sweeps a live signal that names no login (#290)`.

### Task 22: Only the caller's login counts as the caller (#194)

**Files:** Modify `owner_is_mine` in `templates/containers/.devcontainer/codeo` and `codeo-container.sh`; Test `tests/owner.test.sh`, `tests/codeo-command.test.sh`.

**Interfaces:** Produces: `owner_is_mine <label>` succeeds iff the label equals the caller's GitHub login, case-insensitively; it no longer calls `os_user`. `helper_parity` keeps the two copies equal.

- [ ] **Step 1: Write the failing tests:** `a_label_naming_the_os_user_is_not_mine` (`owner_is_mine` of `id -un` when the login differs: fails; a container labelled with the OS user is refused by `rm` with the `belongs to` line), `owner_is_mine_ignores_case` (`Alice` vs `alice`: succeeds). The existing cases that relied on the OS-user label (grep `id -un` and `os user` in `tests/owner.test.sh` and `tests/codeo-command.test.sh`, about line 3970) change to expect the refusal.
- [ ] **Step 2: Run** `bash tests/run.sh owner` and `codeo-command`. Expected: FAIL.
- [ ] **Step 3: Implement** in the two templates, then `--stamp` and `--force`.
- [ ] **Step 4: Run** `bash tests/run.sh owner`, `codeo-command`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: a label naming the OS user is not the caller's (#290)`.

### Task 23: A container or volume with no owner label is refused, and `list` shows it as unowned (#194, #199 F10, F11, F22)

**Files:** Modify `templates/containers/.devcontainer/codeo-container.sh` (`owner_gate`, `resolve_name`, `check_volume`), `codeo` (`owner_gate`, `resolve_name`, `volume_gate`, `cmd_list`, `host_kinds`), `codeo-serve.sh` and `codeo-pool.sh` (the local `has` count); `os_user` and `os_name` are removed from every copy and from `helper_parity`'s lists (grep `os_user\|os_name`); Test `tests/owner.test.sh`, `tests/codeo-command.test.sh`, `tests/codeo-pool.test.sh`, `tests/cmd-mode.test.sh`, `tests/host-launch.test.sh`.

**Interfaces:** Produces: `owner_gate NAME` with an empty `codeo.owner` dies `NAME has no owner label (made before containers had an owner, or opened by VS Code); nothing was touched. If it is yours, inspect it with docker inspect NAME and remove it with docker rm NAME`, and neither `--force` nor `--override` lifts it; `resolve_name N` tries the login-form name, then the legacy `codeo-N`, and leaves the verdict to `owner_gate`; `check_volume` and `volume_gate` refuse an unlabelled volume even while its container is being rebuilt; `cmd_list` prints a row `#<N>  unowned  <state>  -` for a container named `codeo-<N>` that has no owner label (no `docker exec` into it), skips one labelled for another owner, and prints one row per issue for the caller's own; `host_kinds` counts a container only when it is the caller's.

- [ ] **Step 1: Write the failing tests:** in `tests/owner.test.sh` turn `unlabeled_container_is_treated_as_yours` into `unlabeled_container_is_refused` (`issue`, `rm`, `shell` all exit 1 with the line above, no start, restart, stop, exec or remove), `unlabeled_volume_is_refused_even_when_rebuilding` (replaces `unlabeled_volume_refused_unless_rebuilding_its_container`), `container_made_before_this_change_is_found` becomes `container_made_before_owners_is_refused_with_the_inspect_hint`; `legacy_is_found`, `labelled_legacy_of_another_owner_is_not_picked_up` and `failed_legacy_owner_read_is_not_adopted` change to the refusals above; in `tests/codeo-command.test.sh` `list_shows_an_unlabelled_container_as_unowned`, `list_skips_another_owners_legacy_named_container_without_exec`, `list_prints_one_row_for_an_issue_the_caller_owns`, `go_refuses_an_unowned_container`; in `tests/codeo-pool.test.sh` `t_local_has_counts_a_legacy_container_only_when_it_is_mine` loses its OS-user half. Review Focus 2: `owner_is_mine_ignores_case_on_a_real_container` (label `Alice`, login `alice`: acts).
- [ ] **Step 2: Run** `bash tests/run.sh owner`, `codeo-command`, `codeo-pool`, `cmd-mode`, `host-launch`. Expected: FAIL on the new and changed cases.
- [ ] **Step 3: Implement** as in Interfaces; update `tests/cmd-mode.test.sh`'s call lists for the changed reads.
- [ ] **Step 4: Stamp, refresh and run:** `--stamp`, `--force`, then the five commands above, `bash tests/run.sh sandbox`, `serve`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: a container or volume with no owner label is refused, and list shows it as unowned (#290)`.

### Task 24: The cleanup fallback refuses an unlabelled container (#194)

**Files:** Modify `templates/containers/.codeo/overlays/cleanup.md` and `.codeo/overlays/cleanup.md` (the removal-command fallback, line 12); Test `tests/close-removal.test.sh`, `tests/cleanup-skill.test.sh`.

- [ ] **Step 1: Write the failing test:** `fallback_refuses_a_container_with_no_owner_label` (both overlay files say that an empty `codeo.owner` stops the fallback and prints no removal command, before `docker rm -f`).
- [ ] **Step 2: Run** `bash tests/run.sh close-removal` and `cleanup-skill`. Expected: FAIL.
- [ ] **Step 3: Edit** both files by hand (not stamped).
- [ ] **Step 4: Run** the same two commands, `bash tests/run.sh containers`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: the cleanup fallback prints no removal for a container with no owner (#290)`.

### Task 25: The documentation Part D moves

**Files:** Modify `docs/handoff.md` (`## Legacy fallbacks`), `docs/dossier.md` (the drafts paragraph), `docs/troubleshooting.md`, `.devcontainer/README.md` (the legacy and VS Code paragraphs), `.sbx/README.md` (the `codeo-<N>` lookup), the man page text for `list` and the legacy note (`templates/containers/.devcontainer/codeo.1`).

- [ ] **Step 1: Edit:** `docs/handoff.md → Legacy fallbacks` becomes a table of what a record without each field is now read as: no owner and no assignee → refused; a lease whose holder is an email → nobody's, stealable by age; a draft with no owner in its name → refused, rename it; a container or volume with no owner label → refused, `list` shows it `unowned`; a label naming the OS user → another owner's; the two live-ref names → not deleted or swept, delete them by hand. `docs/dossier.md`: an old unowned `new-<slug>/` draft is refused until renamed. `.devcontainer/README.md`: a container opened through VS Code has no owner label, so `codeo rm` and `shell` refuse it; remove it with `docker rm` or from VS Code. `docs/troubleshooting.md`: one entry per new refusal, each naming its fix. The man page: the legacy sentence is replaced; run `bash tools/man-embed.sh`.
- [ ] **Step 2: Stamp and prove:** `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, then `bash tests/run.sh links`, `manpage`, `man-embed`, `env-docs`, `skills-doc`. Expected: `all cases passed`.
- [ ] **Step 3: Commit** `docs: say what a record with no owner is now refused as, and how to fix it (#290)`.

## Part E — the remaining decisions

### Task 26: A take whose push landed is reported as taken, and a lost lease is not (#196 F33, F22)

**Files:** Modify `scripts/intake.sh` (`lease take`: the lease file gains a `take: <nonce>` line; the retry's re-take branch; the line that prints `took`); Test `tests/intake-lease.test.sh`.

**Interfaces:** Produces: the lease file written by `publish` carries `take: <nonce>` (`$$-$RANDOM-<epoch seconds>`); a retry after a failed push that finds a lease whose `take:` equals this process's nonce treats the push as having landed: it runs the hooks and prints `took`, exit 0. Before printing `took`, `lease take` re-reads origin's tip and dies `lost the lease while its hooks ran` (running the abort path) when the holder is no longer the same login, checkout and issue. A file without `take:` reads as before. The hooks run only for the environment resource (`is_env`); the first two tests use the file's existing environment-resource setup, and the nonce rule applies to every resource.

- [ ] **Step 1: Write the failing tests:** `take_whose_push_reported_failure_but_landed_runs_the_hooks_once` (the git stub lets the push land and exits 1: exit 0, `took`, the hook ran once, the lease is held), `take_that_loses_the_lease_while_its_hooks_run_fails` (the hook stub replaces the lease at origin: exit 1, `lost the lease`, no `took`), `take_of_a_lease_without_a_take_field_is_unchanged`.
- [ ] **Step 2: Run** `bash tests/run.sh intake-lease`. Expected: FAIL on the first two.
- [ ] **Step 3: Implement** as in Interfaces; `field` reads by key, so older readers ignore the new line.
- [ ] **Step 4: Run** `bash tests/run.sh intake-lease`, `intake`, `inflight`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: a take reports what happened to its lease, whatever its push said (#290)`.

### Task 27: The queue refusal and the freed time say what holds (#196 F35, F38)

**Files:** Modify `scripts/intake.sh` (`queue_head`'s refusal text, `queue_rows`); Test `tests/intake-lease.test.sh`.

**Interfaces:** Produces: while a lease is held, the refusal says `keeps right of way while the lease is held` instead of a time that always moves; once released, the right of way runs from `min(freed, now)` plus the grace, so a release commit stamped in the future never delays a waiter past now plus the grace.

- [ ] **Step 1: Write the failing tests:** `steal_refusal_while_held_names_no_moving_time` (the output has no timestamp, contains `while the lease is held`), `a_release_stamped_in_the_future_gives_no_more_than_the_grace` (a release commit dated a day ahead: the waiter's `right of way until` is at most now plus the grace).
- [ ] **Step 2: Run** `bash tests/run.sh intake-lease`. Expected: FAIL; the existing `steal_respects_queue_after_grace` stays green.
- [ ] **Step 3: Implement:** clamp `freed` to `now` before it is applied; reword the refusal.
- [ ] **Step 4: Run** `bash tests/run.sh intake-lease`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: the queue's refusal and a future-dated release no longer mislead (#196 F35, F38, #290)`.

### Task 28: The role-guard overrides are documented as trust boundaries (#199 C10)

**Files:** Modify `docs/home-checkout.md` (a new `## Trust boundaries` section), `tests/env-allow.tsv` (delete the `CODEO_DOCKERENV` and `CODEO_CONTAINERENV` rows); Test `tests/env-docs.test.sh`.

- [ ] **Step 1: Write the failing check:** delete the two rows from `tests/env-allow.tsv` first; `bash tests/run.sh env-docs` then fails naming both variables as read but undocumented. Expected: FAIL.
- [ ] **Step 2: Edit** `docs/home-checkout.md`: `CLAUDE_CODE_REMOTE=true` makes every skill run whatever the folder or role; `CODEO_DOCKERENV` and `CODEO_CONTAINERENV` replace the file the role guard looks for to decide it is in a container (an existing file claims a container, a missing path on both claims a host); each is read from the environment of the process that runs the check, none is authentication, and a refusal the guard gives is lifted by setting one of them, so they belong to the engineer's own environment. Say what they are for (the hosted session, the tests).
- [ ] **Step 3: Run** `bash tests/run.sh env-docs`, `links`, `role`. Expected: `all cases passed`.
- [ ] **Step 4: Commit** `docs: name the role guard's three overrides as trust boundaries (#290)`.

### Task 29: The hooks that fail open say so (#199 C14)

**Files:** Modify `hooks/home-guard.sh`, `hooks/subagent-model.sh`; Test `tests/home-guard.test.sh`, `tests/subagent-model.test.sh`; docs in Task 31.

**Interfaces:** Produces: on an abnormal fail-open, a hook exits 0 and writes `{"systemMessage":"codeo: <hook>: not checking — <reason>"}` to stdout (the channel its deny already uses; read the file's existing output form first). `home-guard.sh` does so when `jq` is missing, when `role.sh` exists but errors, and when a command is over 16384 characters; not for an empty path or command, a path outside a repository, or a project with no `role.sh` (normal), nor for `CODEO_HOME_EDITS=allow`. `subagent-model.sh` does so when `.models.subagent` cannot be read from an existing `.codeo/config.json` and it falls back to `sonnet`.

- [ ] **Step 1: Write the failing tests:** `home_guard_says_it_is_not_checking_without_jq` (a PATH without `jq`: exit 0 and the message), `home_guard_says_so_when_role_sh_errors`, `home_guard_says_so_for_a_command_over_the_limit`, `home_guard_stays_silent_for_a_project_without_role_sh`, `subagent_model_says_so_when_the_config_cannot_be_read`.
- [ ] **Step 2: Run** `bash tests/run.sh home-guard` and `subagent-model`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `bash tests/run.sh home-guard`, `subagent-model`, `live-signal`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: the guards that fail open say they did (#290)`.

### Task 30: One page says what codeo downloads and does not verify (#199 C9, closed with a reason)

**Files:** Modify `docs/installing.md` (a new section `## What is downloaded and not verified`); the dossier's promised work is `plan.md`'s `## Notes` (written at the hand-off, not by this task).

- [ ] **Step 1: Edit:** the section lists, with where each comes from: the base image `ubuntu:26.04` (a mutable tag, no digest), the `gh` apt key (fetched without a fingerprint check), the Claude installer (`install.sh` at `latest`, piped into `bash`), the Antigravity installer (verifies its own SHA512; the script itself is not pinned), `codeo update` (checks `SHA256SUMS` from the same tag on the same host: integrity, not authenticity), and what is pinned (the sandbox image by digest, the plugin by tag). It says pinning is a separate piece of work because each pin needs a refresh step at every release.
- [ ] **Step 2: Prove** `bash tests/run.sh links` and `bash tests/run.sh skills-doc`. Expected: `all cases passed`.
- [ ] **Step 3: Commit** `docs: say what codeo downloads and does not verify (#290)`.

### Task 31: The documentation Part E moves

**Files:** Modify `docs/handoff.md` (the leases and signals pages), `docs/home-checkout.md` (the hooks paragraph).

- [ ] **Step 1: Edit:** `docs/handoff.md`: (1) two local checkouts of one issue on one machine share a label unless `CODEO_MACHINE` is set, so each sets it; (2) a second `lease take` in one checkout while a first runs its hooks is treated as the holder's re-take, by design; (3) a waiter that renews a lapsed wait keeps its place and gets a new start, which pushes back the waiters behind it; (4) the lease file's `take:` line. `docs/home-checkout.md`: the guards that fail open print a `not checking` notice; the live-signal and session-title hooks stay silent by design, since a signal and a title are not guards.
- [ ] **Step 2: Prove** `bash tests/run.sh links` and `bash tests/run.sh skills-doc`. Expected: `all cases passed`.
- [ ] **Step 3: Commit** `docs: record the lease races, the machine label and the hook notices (#290)`.

### Task 32: The changelog fragment

**Files:** Create `changelog.d/290.md`; Test `tests/changelog.test.sh`.

- [ ] **Step 1: Write** the fragment: headers `Safe to bump mid-workflow: no — a container or volume without an owner label, a lease taken by 1.0.14, a draft without an owner and a workflow with no owner are refused after the bump; finish or re-create them first` and `Shared state: the lease file gains a take: line; leases written before it are read as before`, a blank line, then one bullet per part ending `(#290)`.
- [ ] **Step 2: Prove** `bash tests/run.sh changelog`. Expected: `all cases passed`.
- [ ] **Step 3: Commit** `docs: the changelog fragment for the authorization and audit gaps (#290)`.

### Task 33: The templates agree, and the whole suite

- [ ] **Step 1: Run** `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check`. Expected: every file `ok`, exit 0 each.
- [ ] **Step 2: Run** `bash tests/run.sh`. Expected: ends `all cases passed`, exit 0.
- [ ] **Step 3: Run** `shellcheck` over the changed scripts (`git diff --name-only origin/main -- '*.sh' | xargs shellcheck -S warning`). Expected: no finding on a changed line.
- [ ] **Step 4: Run** `bash scripts/overlap.sh --outside 290`. Expected: prints nothing; a path it prints is added to the plan's footprint before the pull request.
