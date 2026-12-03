# Issue #201 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/201 |
| Branch | `feat/201-add-server-side-backstop-issue` |
| Owner | kbajpai |
| Updated | 2026-12-03 |

## Where this stands

Round 2 (send-back from qc.md round 2) is planned: Tasks 10-16 are in the plan file, unstaged for your review; `skill:doctor` is leased to #201. Commit the plan file, then run `/codeo:implement`.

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

### Q11 — Which branch prefixes does the issue-branch ruleset protect, and how does `doctor` know them?

QC round 2's F1: `scripts/branch-name.sh` cuts an issue with no mapped label as `chore/<N>-…`, and a project's `labelTypes` can produce other prefixes. The plan named `feat/**`, `fix/**`, `docs/**` and `issue/**`, so `chore/**` branches are unprotected and `doctor` still passes. `branch-name.sh` never produces `issue/**`; the issue text asked for it.

**Why it matters:** acceptance criterion 1 is "not met" until every prefix codeo cuts is covered. The lease and live-signal branches (`codeo/…`, `codeo-live/…`) and `release/…` must stay deletable, so a catch-all `refs/heads/**` is not an option.
**Options:**
- *Derive the set* (my recommendation): `doctor`'s `ruleset-branches` requires `chore/**` plus one `<type>/**` per value of `labelTypes` (default `feat`, `fix`, `docs`), read from the config, so a project with its own types is checked against its own prefixes. This repository's `issue-branches.json` lists `feat/**`, `fix/**`, `docs/**`, `chore/**` and keeps `issue/**`.
- *Fixed five*: add `chore/**` to the hard-coded list in the ruleset file and in `doctor`. Simpler, but a project with other `labelTypes` still passes `doctor` unprotected.

**Answer:**
Derive the set: `doctor` requires `chore/**` plus one prefix per `labelTypes` value; this repository's ruleset file gains `chore/**` and keeps `issue/**`. (Engineer, 2026-12-03, chose the recommended option in the session's question dialog; recorded by the skill.)

### Q12 — Should a 40-character commit stay a valid `plugin.ref`?

QC round 2's F4 and F5: the allow-list restricts the repository only. `plugin.ref` comes from the checkout's own config, so a branch can pin any commit GitHub serves from an allowed repository, including an unmerged pull request's head. For a commit pin `plugins.sh` also removes the installed codeo before it knows the new one installs, and nothing has verified that `claude plugin marketplace add owner/repo@<40-hex>` accepts a commit at all. Q5's answer allowed a tag or a commit.

**Why it matters:** criterion 3 says "refuses a repo or ref not on the allow-list". A tag is created only by an admin (the `release tags` ruleset); a commit is not constrained by anything.
**Options:**
- *Tags only* (my recommendation): `plugin.ref` must be `vN.N.N`; `plugins.sh` and `doctor` refuse a 40-hex ref. `plugin.sha` stays as the check that the tag has not moved. This removes F4, F5 and the unverified install path. Cost: nobody can pin an unreleased commit, which `setup` never writes anyway.
- *Keep commits, constrained*: a 40-hex ref must be an ancestor of the allowed repository's default branch. `plugins.sh` cannot check that for a foreign repository without cloning it, so this is expensive.
- *Keep as is*: record F4 as an accepted risk and only fix F5's ordering.

**Answer:**
Tags only: `plugin.ref` must be `vN.N.N`; `plugins.sh` and `doctor` refuse a 40-hex ref. (Engineer, 2026-12-03, chose the recommended option in the session's question dialog; recorded by the skill.)

### Q13 — When a pin moves, who keeps `plugin.sha` in step with `plugin.ref`?

QC round 2's F3: `/codeo:setup --containers` writes `plugin.sha`, but `docs/updating.md` ("Moving a project's pin") and `doctor`'s `plugin-pin` message tell the engineer to change `plugin.ref` only. A stale `plugin.sha` then makes `plugins.sh` refuse the install while `doctor`'s `plugin-allow` stays `ok`, because it checks the sha's form only. `tools/release.sh prepare` also moves `plugin.ref` in this repository at every release.

**Why it matters:** the first release after this merges would leave this repository's own containers refusing codeo, with `doctor` green.
**Options:**
- *Docs and doctor both* (my recommendation): `docs/updating.md` and the `plugin-pin` message say `plugin.sha` moves with `plugin.ref` (or is removed); `doctor`'s `plugin-allow` resolves the tag with the same lookup `plugins.sh` uses and fails `plugin.sha does not match the tag`, reporting `ok … cannot verify` when the lookup fails; `tools/release.sh prepare` removes `plugin.sha` when it moves `plugin.ref`, since the new tag does not exist yet, and the release checklist says to run `/codeo:setup --containers` (or set it by hand) after `publish`.
- *Docs only*: fix the two texts; `doctor` stays format-only, and the release flow is a checklist line.
- *Stop writing it*: `setup` no longer writes `plugin.sha`; it becomes opt-in. Smallest change, weakest pin.

**Answer:**
Docs and doctor both. (Engineer, 2026-12-03, chose the recommended option in the session's question dialog; recorded by the skill.)

### Q14 — Does `doctor` grow rows for the rest of the rule set?

QC round 2's F6: `doctor` has no row for the `release tags` ruleset, `ruleset-review` passes when no CODEOWNERS file exists (code-owner review then requires nothing), and `ruleset-branches` does not look at who bypasses the issue-branch ruleset. `tools/rulesets.sh check` covers all three, for this repository only.

**Why it matters:** criterion 4 is "`doctor` fails on each missing rule". Q6's answer was that every project gets the full check.
**Options:**
- *Two additions* (my recommendation): a `ruleset-tags` row (an active tag ruleset on `refs/tags/v*` restricting creation, update and deletion), and `ruleset-review` fails when the base branch has no CODEOWNERS file in `.github/`, the root or `docs/`. The issue-branch bypass check is left out: any non-`always` actor list is a project's own choice.
- *All three*: also fail `ruleset-branches` when an actor other than the admin role bypasses the issue-branch ruleset `always`.
- *None*: leave it to `tools/rulesets.sh check` and say so in the docs.

**Answer:**
Two additions: a `ruleset-tags` row, and `ruleset-review` fails when the base branch has no CODEOWNERS file. (Engineer, 2026-12-03, chose the recommended option in the session's question dialog; recorded by the skill.)

### Q15 — #262 (`feat/262-add-codeo-update-dry-run`, kbajpai, at qc) also edits `docs/updating.md` (`glob:docs/updating.md`); how do the two plans coexist?

`overlap.sh 201` printed `262	docs/updating.md` and `262	glob:docs/updating.md` once round 2 added the page to this footprint.

**Why it matters:** Task 12 rewrites the "Moving a project's pin" paragraph of `docs/updating.md` to say `plugin.sha` moves with `plugin.ref`. #262 documents `codeo update --dry-run` on the same page, in its "Updating the codeo host command" section.
**Options:** proceed and coordinate (my recommendation: different sections; whichever merges second merges the other in) · sequence after #262 · re-scope (leave the page out, which leaves QC's F3 half fixed).

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03, recommended option chosen in the session's question dialog; recorded by the skill.)

### Q16 — #271 (`feat/271-detect-when-dev-container-s`, kbajpai, at implement) also edits `scripts/doctor.sh`, `tests/doctor.test.sh`, `tests/devcontainer.test.sh`, `tests/containers.test.sh`, `tests/readme.test.sh`, `templates/containers.manifest`, `docs/container-templates.md` and `docs/troubleshooting.md`; how do the two plans coexist?

`overlap.sh 201` printed, for #271: `docs/container-templates.md`, `docs/troubleshooting.md`, `glob:docs/container-templates.md`, `glob:docs/troubleshooting.md`, `glob:scripts/doctor.sh`, `glob:templates/containers.manifest`, `glob:tests/devcontainer.test.sh`, `glob:tests/doctor.test.sh`, `scripts/doctor.sh`, `templates/containers.manifest`, `tests/containers.test.sh`, `tests/devcontainer.test.sh`, `tests/doctor.test.sh` and `tests/readme.test.sh`.

**Why it matters:** both branches add a row to `doctor`, so both change the row count that `tests/doctor.test.sh`, `tests/readme.test.sh` and `docs/skills.md` pin (this one to nineteen), and both re-stamp `templates/containers.manifest`. Whichever merges second must merge the other in, add the counts together and re-run `bash scripts/containers.sh --stamp`. That is real rework, not only a textual merge.
**Options:** proceed and coordinate (my recommendation: #201 is nearer its pull request; #271 then merges `main` and adjusts its count) · sequence after #271 (this plan waits and takes #271's count as its base) · re-scope (drop the `ruleset-tags` row, against Q14's answer).

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03, recommended option chosen in the session's question dialog; recorded by the skill.)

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



- 2026-12-03 — later work, not in this plan and not yet an issue: `doctor` and `tools/rulesets.sh check` precision from QC round 2 (F7): `exempt` and wildcard bypass includes, `ref_name.exclude`, pagination past 30 rulesets, jq `contains` matching by substring, `plugin.sha: ""` and non-string values read differently by `doctor` and `plugins.sh`, `doctor` reading a possibly stale `origin/<base>`.
- 2026-12-03 — later work, not in this plan and not yet an issue: `ci.requiredChecks` entries from a provider other than GitHub Actions can no longer pass `doctor`'s `ruleset` row (F8); `scripts/codeo-init.sh` writes a pin without `plugin.sha`; the `qc-verdict` workflow's trigger omits `edited` (F10).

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



### Round 2 — 2026-12-03

(send-back from qc.md round 2)

**Plan.** `docs/plans/2026-12-03-server-side-backstop-201.md`, amended in place: a "Round 2" block after Task 9 holds the decisions, the added constraints and file structure, Tasks 10-16 and the round's review focus (unstaged, awaiting the engineer's review; Tasks 1-9 are unchanged). Shape: the same single plan.

**Decisions** (Q11-Q16):
- Q11: the issue-branch ruleset covers `chore/**` as well, and `doctor`'s `ruleset-branches` derives its prefixes (`chore` plus each `labelTypes` value, default `feat`, `fix`, `docs`) from the config.
- Q12: `plugin.ref` is a `vN.N.N` tag only; `plugins.sh` and `doctor` refuse a 40-hex ref (replaces Q5's "tag or commit"), which removes QC's F4 and F5.
- Q13: `plugin.sha` moves with `plugin.ref`: `doctor` resolves the tag and fails a mismatch, `tools/release.sh prepare` removes `plugin.sha`, and `docs/updating.md` and the `plugin-pin` message say so.
- Q14: `doctor` gains a `ruleset-tags` row (nineteen checks) and `ruleset-review` fails when the base branch has no CODEOWNERS file.
- Q15, Q16: proceed and coordinate with #262 (`docs/updating.md`) and #271 (`doctor` and its tests: the second to merge adds the row counts together and re-stamps the manifest).
- Without a question: the three unlisted tests are listed and a case fails any unlisted `plugins_*` test (F2); the bypass wording and `docs/configuration.md:7` are corrected (F9); the six test paths and `tools/release.sh` join the footprint (F11).

**Rejected:** a fixed list of five prefixes; `refs/heads/**` (lease, live-signal and release branches must stay deletable); constraining a commit pin to the default branch; keeping commits as an accepted risk; documentation-only handling of `plugin.sha`; no longer writing `plugin.sha`; a bypass-actor check on the issue-branch ruleset.

**Documentation moved:** `docs/updating.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/handoff.md`, `docs/release-checklist.md`, `docs/setting-up.md`, `docs/container-templates.md`, `skills/doctor/SKILL.md`, `skills/close/SKILL.md`, `changelog.d/201.md`.

**Not in this plan:** QC's F7 (`exempt` and wildcard handling, pagination, substring matching, the `plugin.sha: ""` and non-string differences, `doctor` reading a stale `origin/<base>`), F8 (`ci.requiredChecks` from non-Actions providers) and F10 (the `ci.yml` duplicate, the workflow's `edited` trigger, `codeo-init.sh` writing no `plugin.sha`) are recorded under `## Notes`.

### Footprint

```
files:      .github/CODEOWNERS, .github/rulesets/**, .github/workflows/qc-verdict.yml, tools/rulesets.sh, tools/release.sh, scripts/doctor.sh, scripts/setup.sh, lib/codename.sh, lib/config-keys.tsv, lib/env.sh, .devcontainer/scripts/plugins.sh, templates/containers.manifest, skills/close/SKILL.md, skills/doctor/SKILL.md, tests/rulesets.test.sh, tests/doctor.test.sh, tests/devcontainer.test.sh, tests/setup.test.sh, tests/close-skill.test.sh, tests/containers.test.sh, tests/env.test.sh, tests/example.test.sh, tests/init.test.sh, tests/readme.test.sh, tests/release.test.sh, tests/plugin-allow.tsv, docs/configuration.md, docs/release-checklist.md, docs/handoff.md, docs/troubleshooting.md, docs/setting-up.md, docs/container-templates.md, docs/skills.md, docs/updating.md, docs/skills-inventory.md, tests/fixtures/skills-inventory.rules.sha256, examples/csharp-angular/scripts/host-run.sh, changelog.d/201.md, docs/plans/2026-12-03-server-side-backstop-201.md
wiki:       none
exclusive:  skill:close, skill:doctor
sequenced:  beside #262 — templates/containers.manifest, docs/setting-up.md and docs/container-templates.md, different lines (Q9); beside #263 — the same three paths (Q10); beside #262 — docs/updating.md, different sections (Q15); beside #271 — scripts/doctor.sh, the doctor and devcontainer tests, the manifest and two docs pages, row counts merged by whichever lands second (Q16)
```

## Log

- 2026-12-03 — Q1-Q8 raised · cost: codeo 1.0.14 · 2m · fable-5-2 108k in + 668k cached / 11k out
- 2026-12-03 — planned: docs/plans/2026-12-03-server-side-backstop-201.md · cost: codeo 1.0.14 · 13m · fable-5-2 119k in + 937k cached / 17k out · sonnet-5-5 163k in + 2.1M cached / 35k out · skill:close lease taken; engineering skills not needed
- 2026-12-03 — plan round 2: Q11-Q14 raised (send-back from qc.md round 2) · cost: codeo 1.0.14 · 1m · fable-5-2 216k in + 499k cached / 5k out
- 2026-12-03 — plan round 2: Q11-Q14 answered, amendment drafted, Q15-Q16 raised (overlaps with #262 and #271) · cost: codeo 1.0.14 · 3m · fable-5-2 31k in + 1.5M cached / 15k out
- 2026-12-03 — planned round 2: docs/plans/2026-12-03-server-side-backstop-201.md (Tasks 10-16) · lease skill:doctor taken · cost: codeo 1.0.14 · 6m · fable-5-2 33k in + 1.8M cached / 16k out · sonnet-5-5 256k in + 849k cached / 5k out
