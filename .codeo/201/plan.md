# Issue #201 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/201 |
| Branch | `feat/201-add-server-side-backstop-issue` |
| Owner | kbajpai |
| Updated | 2026-12-03 |

## Where this stands

Round 1, done. The plan is written (docs/plans/2026-12-03-server-side-backstop-201.md, unstaged) and the skill:close lease is held. Next is /codeo:implement.

## Questions

### Q1 — While you are the only collaborator, how is the CODEOWNERS review enforced?

**Why it matters:** GitHub does not let an author approve their own pull request, so a required
code-owner review blocks every one of your merges unless something lets you past it. Today the
default-branch ruleset has review count 0 and an admin bypass of `always` (finding D6), and
`main-checks` (the required checks) has no bypass at all.
*Enforce now* sets `required_approving_review_count: 1` and `require_code_owner_review: true` on
the default-branch ruleset and changes its admin bypass from `always` to `pull_request`: you still
have to open a pull request, `tests` and `qc-verdict` still bind you (they live in `main-checks`),
and merging your own pull request is an explicit "bypass rules" tick that GitHub records.
`doctor` then asserts count 1, code-owner review on, and no `always` bypass.
*Wait* ships the `CODEOWNERS` file and the `doctor` check but leaves the count at 0 until a second
collaborator exists; `doctor` would need a config key to know which count to expect, and
acceptance criterion 2 is then not true on the day this merges.
**Options:** enforce now with a `pull_request`-mode admin bypass (my recommendation: it meets the
criterion as written and closes D6 at the same time) · wait for a second collaborator, count
stays 0 behind a config key · you name another.

**Answer:**
Enforce now: one approving review and code-owner review required on the default branch, admin bypass changed from `always` to `pull_request`. (Engineer, 2026-12-03: "Go with your picks & proceed", the recommended option; recorded by the skill.)

### Q2 — On issue branches, who may still delete and force-push?

**Why it matters:** a ruleset cannot say "the branch's owner": it knows roles, not who started a
branch. So "rejected for a non-owner" can only mean "rejected for everyone but a bypass actor".
A ruleset on `feat/**`, `fix/**`, `docs/**` and `issue/**` (the prefixes `branch-name.sh` derives,
plus the issue's `issue/*`) with `deletion` and `non_fast_forward` and an admin bypass does that.
The cost: `/codeo:close` step 14 deletes the merged branch with `git push origin --delete`, and
for a teammate with write but not admin that push is now refused. Close already reports a failed
deletion and keeps the lock, so the plan would change it to expect the refusal, release the lock,
and leave the branch for `/codeo:cleanup`, which prints the delete command for an admin.
`codeo-claim/*` and `codeo-live/*` stay outside the ruleset: codeo force-pushes and deletes those
itself.
**Options:** block deletion and force-push for everyone, admin bypass, close and cleanup adjusted
as above (my recommendation) · block force-push only and leave deletion open, which does not meet
acceptance criterion 1 · block both with no bypass at all, so merged branches are never deleted.

**Answer:**
Block deletion and force-push on `feat/**`, `fix/**`, `docs/**` and `issue/**` for everyone but admins. `/codeo:close` is adjusted to expect a refused deletion and print the command for an admin; `/codeo:cleanup` is not changed (it does not print issue-branch deletions). (Engineer, 2026-12-03: "Go with your picks & proceed", the recommended option; recorded by the skill.)

### Q3 — Which gating checks must run the base branch's copy, and how?

**Why it matters:** `ci.yml` runs on `pull_request`, so the workflow file and every script it
calls come from the pull request's own head. The repository belongs to a user account, so the
organisation-only "required workflows" rule is not available; the only way to run the base
branch's copy is a `pull_request_target` workflow.
For `qc-verdict` that is clean: the job checks out the base branch, fetches the head as git data
and runs the base's `scripts/qc-verdict.sh <base> <head>`. It never executes anything from the
pull request. The check keeps its name and its integration id.
For `tests` it is not: the suite has to execute the pull request's code and its new tests, and
executing a pull request's code under `pull_request_target` is the pattern GitHub warns against.
I would leave `tests` on `pull_request` and rely on the code-owner review of `tests/**` and
`.github/**` (Q1) to stop a pull request weakening it. That leaves `tests/run.sh` and `ci.yml`
running from the head, which is a gap against the requirement as worded.
**Options:** `qc-verdict` from the base via `pull_request_target`, `tests` stays on the head behind
CODEOWNERS (my recommendation) · both from the base: the base's `tests/run.sh` drives the head's
tree in a job with no token and no secrets, accepting the risk · neither moves, CODEOWNERS alone.

**Answer:**
`qc-verdict` runs the base branch's script from a `pull_request_target` workflow; `tests` stays on the head, behind the CODEOWNERS review of `tests/**` and `.github/**`. (Engineer, 2026-12-03: "Go with your picks & proceed", the recommended option; recorded by the skill.)

### Q4 — Where does the plugin allow-list live?

**Why it matters:** `plugins.sh` reads `plugin.repo` and `plugin.ref` from the checked-out branch
and installs them on every container start. An allow-list kept in that same file on that same
branch stops a typo, not a hostile branch: whoever changes the pin changes the list beside it.
*From the base branch* has `plugins.sh` read a new `plugin.allow` list (default: `kbajpai/codeo`
alone) from `origin`'s default-branch copy of `.codeo/config.json`, and refuse when the checkout's
`plugin.repo` is not on it or its `plugin.ref` is neither `vX.Y.Z` nor a 40-character SHA. A
branch then cannot add a repository to the list until a reviewed pull request has merged it. It
adds one config key (`lib/config-keys.tsv`, `lib/env.sh`, `docs/configuration.md`) and a `doctor`
row.
*In the checkout* reads the same key from the working tree: simpler, no fetch, and protected only
by the code-owner review at merge time, after the container has already installed from it.
*Hard-coded* puts the list in `plugins.sh` itself; a fork then edits a managed template file and
`doctor`'s `containers` check fails it as locally edited.
**Options:** `plugin.allow` read from the base branch on `origin` (my recommendation) · the same
key read from the checkout · hard-coded in `plugins.sh`.

**Answer:**
`plugin.allow`, read from the default branch on `origin`; when the base config has none, the allow-list is the base config's own `plugin.repo`. (Engineer, 2026-12-03: "Go with your picks & proceed", the recommended option; recorded by the skill.)

### Q5 — What does "a pinned SHA" mean for a release tag, given this repository pins itself?

**Why it matters:** `tools/release.sh prepare` writes `plugin.ref: vX.Y.Z` into the release commit
before that tag exists, and a commit cannot contain its own SHA. So this repository can never
carry the SHA of the release it pins in the same commit, while a project that only consumes codeo
can.
*Optional `plugin.sha`*: when the key is present, `plugins.sh` resolves the tag with
`git ls-remote` and refuses unless it is that commit, which catches a moved tag; when absent it
installs by tag as today and `doctor` says `ok … no plugin.sha, the tag is trusted`. Consumer
projects get the protection, `/codeo:setup` writes it for them, and codeo's own config leaves it
out. `release.sh` is not touched.
*Required `plugin.sha`*: every project must carry it, so codeo's own would name the previous
release or be filled in by a second pull request after every `publish`; `release.sh`'s agreement
checks and the checklist change.
*Tag only*: no SHA at all; the allow-list plus the `v*` tag ruleset is the whole defence, and the
requirement's "pinned SHA" is not met.
**Options:** optional `plugin.sha`, verified when present (my recommendation) · required, with a
follow-up pull request after each release · tag only.

**Answer:**
Optional `plugin.sha`, verified when present; codeo's own config leaves it out. (Engineer, 2026-12-03: "Go with your picks & proceed", the recommended option; recorded by the skill.)

### Q6 — Does `doctor` demand the full rule set from every project that uses codeo?

**Why it matters:** `doctor` ships to adopters. Today a new project sees one expected failure,
`ruleset`, until its base branch requires the two checks. Asserting the pull-request rule,
force-push and deletion rules, review count, code-owner review, integration id, bypass actors and
the issue-branch ruleset for everyone turns that into several failures in every existing project
on the day they update, and `docs/setting-up.md`, `docs/troubleshooting.md` and
`docs/container-templates.md` (which names `fail ruleset` as the one expected failure) all change
to say so.
Either way I would keep `ruleset` as the row for the required checks and add one row per group
(`ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`), so each missing rule is
its own named failure. Bypass actors are only visible to a user who can administer the
repository; for anyone else that row reads `ok … cannot verify`, like `plugin-pin` does.
**Options:** always assert the full set, in every project (my recommendation: a backstop that is
optional is not one, and the fix is one script, see Notes) · assert it only when a new config key
(`ci.rules: "full"`) asks for it, default off, on in this repository · full by default with a
per-rule opt-out list in the config.

**Answer:**
Always assert the full set, in every project, as separate `doctor` rows. (Engineer, 2026-12-03: "Go with your picks & proceed", the recommended option; recorded by the skill.)

### Q7 — What is D12, and does it belong in this plan?

**Why it matters:** the last Key Requirement, "assignee and override policy is recorded in a
structured field, not free text (D12)", has no acceptance criterion, and the audit report it cites
is not in the repository or in #194, so I do not know which field in which place it means. My two
readings: the `override:` line `lock.sh verify --override` appends under `## Notes` of `init.md`
becomes a fixed, parsed form; or the repository's policy (who may be assigned, who may override)
moves into `.codeo/config.json`. Neither is a server-side rule, and either would add `lock.sh`,
the dossier checker and their tests to a plan that otherwise stays in GitHub settings, CI,
`plugins.sh` and `doctor`.
**Options:** out of this plan, filed as its own issue through `/codeo:issue` once you say what D12
asked for (my recommendation) · in this plan: tell me which field and where · drop it.

**Answer:**
Out of this plan. Recorded under `## Notes` as later work, to be filed with `/codeo:issue` once D12 is described. (Engineer, 2026-12-03: "Go with your picks & proceed", the recommended option; recorded by the skill.)

### Q8 — How is acceptance criterion 1 proved, with one collaborator?

**Why it matters:** "force-push to and deletion of an issue branch by a non-owner is rejected by
GitHub" can only be observed by an account that is not an admin, and the repository has none. The
plan's last task is either a live test you run, or a reading of the configuration.
*Configuration* proves it by `doctor`'s `ruleset-branches` row passing against the live repository
and the ruleset's JSON showing `deletion`, `non_fast_forward` and only the admin bypass; `/codeo:qc`
grades the criterion on that evidence.
*Live* adds a task for you: with a second account that has write access, push a throwaway
`feat/0-ruleset-probe` branch, then try to force-push and delete it, and paste what GitHub
refused.
**Options:** configuration evidence (my recommendation, with the live test left as a line in the
release checklist for when a second collaborator joins) · a live test with a second account now ·
both.

**Answer:**
Configuration evidence; the live test with a second account is a line in the release checklist. (Engineer, 2026-12-03: "Go with your picks & proceed", the recommended option; recorded by the skill.)

### Q9 — #262 (`feat/262-add-codeo-update-dry-run`, kbajpai, at plan) also edits `glob:templates/containers.manifest`, `glob:docs/setting-up.md` and `glob:docs/container-templates.md`; how do the two plans coexist?

**Why it matters:** this plan changes `plugins.sh`, a managed template, so its line in `templates/containers.manifest` is re-stamped and three docs pages change; #262 changes the `codeo` template and its man page, so it re-stamps other lines of the same manifest and edits other paragraphs of the same pages. A merge conflict in the manifest is resolved by re-running `bash scripts/containers.sh --stamp`, not by hand.
**Options:** proceed and coordinate (my recommendation: different lines and paragraphs; whichever merges second re-stamps) · sequence after #262 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03: "Go with your picks & proceed", the recommended option; recorded by the skill.)

### Q10 — #263 (`feat/263-ship-bash-zsh-completions-codeo`, kbajpai, at qc) also edits `glob:templates/containers.manifest`, `glob:docs/setting-up.md` and `glob:docs/container-templates.md`; how do the two plans coexist?

**Why it matters:** the same overlap as Q9, with a plan that is further along and will probably merge first; this plan then rebases and re-runs `bash scripts/containers.sh --stamp`.
**Options:** proceed and coordinate (my recommendation) · sequence after #263 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03: "Go with your picks & proceed", the recommended option; recorded by the skill.)

## Notes

Calls I have made and will write into the plan unless an answer above changes them:

- One plan and one pull request for the rulesets, `CODEOWNERS`, the `qc-verdict` workflow,
  `plugins.sh`, `doctor` and the checklist. They share `doctor` and its tests, so splitting them
  would make three branches edit the same two files.
- The rulesets become JSON files in the repository plus one script (`tools/rulesets.sh`, with
  `check` and `apply`), and `docs/release-checklist.md` lists every ruleset by pointing at them,
  `main-checks` included (D14). Applying them is your action, never an agent's, as `publish` is:
  the plan marks that task `Runs on: the engineer's host` with the one command
  `bash tools/rulesets.sh apply`. It runs after this pull request merges, because the code-owner
  rule needs `CODEOWNERS` on `main` first.
- `CODEOWNERS` goes at `.github/CODEOWNERS` and covers the six paths the issue lists, plus
  `scripts/overlap.sh`, `lib/env.sh` (both are run by `qc-verdict.sh`) and `.github/CODEOWNERS`
  itself, all owned by `@kbajpai`.
- D13 (merge methods unrestricted, merged branches not auto-deleted) is named in the issue's
  motivation and in no requirement. I leave both as they are: `publish` needs a squash or a merge
  commit and already says so, and auto-delete would fight the deletion rule of Q2.
- `plugins.sh` is a managed container template, so a change to it also moves
  `templates/containers.manifest`, which #262 and #263 both edit. That overlap is raised as its
  own question once the footprint is drafted.

- 2026-12-03 — later work, not in this plan and not yet an issue: the assignee and override policy as a structured field (D12), once the engineer says what D12 asked for (Q7).
- 2026-12-03 — later work, not in this plan and not yet an issue: remove the head-run `qc-verdict` job from `ci.yml` once the base-run workflow is on `main` (the new workflow cannot report on the pull request that adds it, so both run until then; see Q3).
- 2026-12-03 — my calls on top of Q2 and Q4: `/codeo:cleanup` does not print issue-branch deletions, so only `/codeo:close` changes; with no `plugin.allow` on the base branch the allow-list is the base config's own `plugin.repo`, which keeps forks working and still refuses a branch that changes the repository.


## Outcome

**Plan:** `docs/plans/2026-12-03-server-side-backstop-201.md` (unstaged, awaiting the engineer's review). Shape: a plan under `docs/plans/` only; no reference doc, the rules are documented in the release checklist, `docs/handoff.md` and `docs/troubleshooting.md`. Nine tasks in one pull request; the last (applying the rulesets) is the engineer's own, after the merge.

**Decisions** (Q1-Q10, all answered "go with your picks"):
- Review is enforced now: default-branch ruleset requires one approving review and code-owner review, admin bypass changes from `always` to `pull_request`; `main-checks` never carries a review rule (it has no bypass).
- Issue branches (`feat/`, `fix/`, `docs/`, `issue/`) get a ruleset blocking deletion and force-push for all but admins; `/codeo:close` expects the refusal and prints the admin's delete command. `/codeo:cleanup` is unchanged.
- `qc-verdict` runs the base branch's script from a `pull_request_target` workflow; `tests` stays on the head behind CODEOWNERS.
- `plugins.sh` reads `plugin.allow` from origin's default branch (default: the base config's own `plugin.repo`), accepts only `vX.Y.Z` or a 40-hex ref, and verifies an optional `plugin.sha`.
- `doctor` asserts the full set in every project, as `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches` and `plugin-allow` rows, plus the integration id inside `ruleset`.
- Rulesets are JSON files applied by `tools/rulesets.sh`; acceptance criterion 1 is graded on configuration evidence.
- Overlaps with #262 and #263 on the manifest and two docs pages: proceed and coordinate.

**Rejected:** waiting for a second collaborator; deletion left open; `tests` from the base via `pull_request_target`; an allow-list in the checkout or hard-coded; a required `plugin.sha`; an opt-in `doctor` ruleset check.

**Documentation moved:** `docs/configuration.md`, `docs/release-checklist.md`, `docs/handoff.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/skills.md`, `docs/skills-inventory.md`. No wiki.

**Intake question resolved:** the single-owner review rule (Q1). D12 stays open and is not in this plan (Notes).


### Footprint

```
files:      .github/CODEOWNERS, .github/rulesets/**, .github/workflows/qc-verdict.yml, tools/rulesets.sh, scripts/doctor.sh, scripts/setup.sh, lib/codename.sh, lib/config-keys.tsv, lib/env.sh, .devcontainer/scripts/plugins.sh, templates/containers.manifest, skills/close/SKILL.md, skills/doctor/SKILL.md, tests/rulesets.test.sh, tests/doctor.test.sh, tests/devcontainer.test.sh, tests/setup.test.sh, tests/close-skill.test.sh, docs/configuration.md, docs/release-checklist.md, docs/handoff.md, docs/troubleshooting.md, docs/setting-up.md, docs/container-templates.md, docs/skills.md, docs/skills-inventory.md, tests/fixtures/skills-inventory.rules.sha256, examples/csharp-angular/scripts/host-run.sh, changelog.d/201.md, docs/plans/2026-12-03-server-side-backstop-201.md
wiki:       none
exclusive:  skill:close
sequenced:  beside #262 — templates/containers.manifest, docs/setting-up.md and docs/container-templates.md, different lines (Q9); beside #263 — the same three paths (Q10)
```

## Log

- 2026-12-03 — Q1-Q8 raised · cost: codeo 1.0.14 · 2m · fable-5-2 108k in + 668k cached / 11k out
- 2026-12-03 — planned: docs/plans/2026-12-03-server-side-backstop-201.md · cost: codeo 1.0.14 · 13m · fable-5-2 119k in + 937k cached / 17k out · sonnet-5-5 163k in + 2.1M cached / 35k out · skill:close lease taken; engineering skills not needed
