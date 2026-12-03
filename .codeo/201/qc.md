# Issue #201 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/201 |
| Branch | `feat/201-add-server-side-backstop-issue` |
| Plan | `docs/plans/2026-12-03-server-side-backstop-201.md` |
| Updated | 2026-12-03 |

## Where this stands

Round 4 is written: clear on the tree merged with main (#281), forward to `/codeo:close`. The build and the whole suite pass; F6-F13 are non-blocking and recorded for follow-up.

## Questions

### Q1 — #273 (`feat/273-build-dev-container-image-local`, kbajpai, at qc, PR open) also edits `glob:templates/containers.manifest`, `glob:docs/setting-up.md` and `glob:docs/container-templates.md`; proceed and coordinate, sequence after #273, or re-scope?

`overlap.sh 201` printed:

```
273	docs/container-templates.md
273	docs/setting-up.md
273	glob:docs/container-templates.md
273	glob:docs/setting-up.md
273	glob:templates/containers.manifest
273	templates/containers.manifest
```

#273's own footprint already records `sequenced: beside #201 — templates/containers.manifest (Q4), docs/setting-up.md and docs/container-templates.md, different sentences (Q7)`. #273 has a clear QC verdict and waits on `/codeo:close`, so it will probably merge first.

**Why it matters:** this branch re-stamps the `plugins.sh` line of `templates/containers.manifest` and edits other paragraphs of the same two pages. #273 re-stamps the `codeo` and `codeo-container.sh` lines. Whichever merges second gets a conflict in the manifest. You resolve it by re-running `bash scripts/containers.sh --stamp`, not by hand. QC cannot go past step 2 until this is settled.

**Options:**
- *Proceed and coordinate* (recommended): different manifest lines and different paragraphs. #273 has already agreed to sit beside #201. If #273 merges first, `/codeo:close` or the next sync merges it here and re-stamps.
- *Sequence after #273*: wait for #273 to merge, then run QC on the merged tree.
- *Re-scope*: drop this branch's edits to the two pages and the manifest. That is not a real option, because `plugins.sh` is a managed template and its stamp must move.

**Answer:**
Proceed and coordinate: #273 merged first (engineer, 2026-12-03: "I just merged #273"); this branch merged it at round 1 and `containers.sh --check` stays green.

### Q2 — #271 (`feat/271-detect-when-dev-container-s`, kbajpai, at qc) also edits `glob:docs/skills.md`, `glob:tests/containers.test.sh` and `glob:tests/readme.test.sh`; proceed and coordinate, sequence after #271, or re-scope?

`overlap.sh 201` printed:

```
271	glob:docs/skills.md
271	glob:tests/containers.test.sh
271	glob:tests/readme.test.sh
```

These are the glob forms of paths plan.md Q16 already settled as *proceed and coordinate*. #271's footprint records `beside #201 — docs/skills.md, line 320, both rewrite the doctor check list; the second to merge combines both and recounts (Q9)` and the same for the two test files.

**Why it matters:** both branches add a `doctor` row. The check list in `docs/skills.md`, the row counts in `tests/readme.test.sh` and the manifest count in `tests/containers.test.sh` conflict for whichever merges second. That branch combines both lists and recounts: nineteen here plus #271's row makes twenty.

**Options:**
- *Proceed and coordinate* (recommended): the same answer as plan.md Q16, and #271 already agreed to it.
- *Sequence after #271*: wait for #271 to merge, then grade the merged tree.
- *Re-scope*: not real, because the counts must move with the new row.

**Answer:**
Proceed and coordinate (engineer, 2026-12-03): the same answer as plan.md Q16. Whichever merges second combines the doctor check lists and recounts.

### Q3 — #272 (`feat/272-check-tools-project-declares-present`, kbajpai, at implement) also edits `scripts/doctor.sh`, `tests/doctor.test.sh`, `tests/devcontainer.test.sh`, `tests/readme.test.sh`, `lib/env.sh`, `lib/config-keys.tsv`, `templates/containers.manifest`, `docs/configuration.md`, `docs/container-templates.md` and `docs/troubleshooting.md` (and their glob forms); proceed and coordinate, sequence after #272, or re-scope?

`overlap.sh 201` printed those ten paths and their `glob:` forms for #272. Nothing in this issue's dossiers raised #272 before.

```
272	glob:docs/configuration.md
272	glob:docs/container-templates.md
272	glob:docs/troubleshooting.md
272	glob:lib/config-keys.tsv
272	glob:lib/env.sh
272	glob:scripts/doctor.sh
272	glob:templates/containers.manifest
272	glob:tests/devcontainer.test.sh
272	glob:tests/doctor.test.sh
```

**Why it matters:**
- #272's footprint records `beside #201 — doctor.sh, lib/config-keys.tsv, lib/env.sh, the manifest, both test files and three docs, new lines and blocks; the second to merge rebases and re-runs containers.sh --stamp (Q4, Q7)`.
- This branch's change to `lib/env.sh` is one schema-comment line. Its `doctor.sh` changes are blocks in the ruleset and plugin rows, and it re-stamps the `plugins.sh` line of the manifest.
- If #272 adds a `doctor` row, the counts here (nineteen) move for whichever branch merges second.

**Options:**
- *Proceed and coordinate* (recommended): new blocks and lines on both sides, and #272 already agreed to sit beside #201. The second to merge combines both, re-runs `containers.sh --stamp` and recounts.
- *Sequence after #272*: wait for #272, which is still at implement.
- *Re-scope*: not real, because the overlapping files carry this issue's own rows.

**Answer:**
Proceed and coordinate (engineer, 2026-12-03): new blocks on both sides. Whichever merges second re-runs `containers.sh --stamp` and recounts.

## Notes

- 2026-12-03 — step 2: `sync-main.sh --abort-on-conflict` printed `sync-main: merged origin/main (1 commit(s))` and `also changed on main: docs/container-templates.md`, `docs/setting-up.md`, `templates/containers.manifest`. These are files to re-check against this branch once Q1 is answered.
- 2026-12-03 — round 3, step 2: `sync-main.sh --abort-on-conflict` printed `sync-main: merged origin/main (1 commit(s))` and `also changed on main:` `docs/container-templates.md`, `docs/setting-up.md`, `docs/updating.md`, `templates/containers.manifest`. Re-check these against this branch once Q2 and Q3 are answered. `git merge-base HEAD origin/main` is 0d9a668f919dd079c7f3620aada28e933012029a.
- 2026-12-03 — qc round 3 later work, no issue number (the role check refuses `/codeo:issue` in this container; file it in the checkout it allows): remove the head-run `qc-verdict` job from `.github/workflows/ci.yml` once `.github/workflows/qc-verdict.yml` is on `main`, and give the workflow an `edited` trigger; consider making the default branch's `plugin.sha` binding on a checkout's pin; fix the `skipped:` row list in `docs/setting-up.md` and the comment at `scripts/doctor.sh:321`.
- 2026-12-03 — qc round 4 later work, no issue number (the role check refuses `/codeo:issue` in this container; file it in the checkout it allows): fix the doc and message findings F6-F9 and F13 (`labelTypes` claim, `ruleset-tags` in the skipped lists, the 27-line count, the `plugin-pin` message, the `plugin.sha` lookup refusal), decide F10 (`ruleset-tags` in consumer projects) and F11-F12 (non-Actions required checks; bypass actors and `exempt`), and name `tools` in `docs/skills.md` and `skills/doctor/SKILL.md`.

## Outcome

### Round 1 — 2026-12-03

Graded base: 1b72fd4b084c99f6b4b18f7c7474e10499c22386
Behind: merged 1 commit(s) from origin/main before grading

**Commands run and output.**
- `bash /workspaces/.claude/plugins/cache/codeo/codeo/1.0.14/scripts/sync-main.sh --abort-on-conflict`: exit 0, `merged origin/main (1 commit(s))`; `also changed on main: docs/container-templates.md, docs/setting-up.md, templates/containers.manifest` (#273's merge). `bash scripts/containers.sh --check` after it: exit 0, every row `ok`, so the merged manifest needs no re-stamp.
- `overlap.sh 201`: no output, exit 0 (Q1 is settled by #273's merge). `overlap.sh --outside 201` printed `tests/containers.test.sh`, `tests/env.test.sh`, `tests/example.test.sh`, `tests/init.test.sh`, `tests/plugin-allow.tsv`, `tests/readme.test.sh`, exit 0: the six test paths implement.md names (F8).
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossier, `.github/**`, `changelog.d/201.md`, `examples/csharp-angular/scripts/host-run.sh`, `templates/containers.manifest`, `tools/rulesets.sh`).
- Build: the shell suite's `build` is `true`: exit 0.
- `bash tests/run.sh`: `all cases passed`, exit 0.
- Independent review (opus, criteria and diff only): "Ready to merge: no"; its Important findings are F1, F2 and F3 to F6 below, each checked against the code by this pass.
- Real git, `git ls-remote . refs/tags/v1.0.3` on an annotated tag: one line, the tag object (`d2deb3a…`); with `refs/tags/v1.0.3^{}` as a second pattern it also prints the peeled commit (`f91d5d3…`).

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Force-push and deletion of an issue branch by a non-owner is rejected by GitHub | met — by configuration; the server rejects only once Task 9 applies it | `.github/rulesets/issue-branches.json` (`deletion`, `non_fast_forward` on `feat/**`, `fix/**`, `docs/**`, `issue/**`, admin bypass only); `rulesets_check_fails_when_a_rule_differs` |
| 2 | A PR that edits a gating script or `.codeo/config.json` needs the CODEOWNERS review | met — see F6 | `.github/CODEOWNERS`, `default-branch.json` (`require_code_owner_review: true`); `rulesets_check_fails_when_codeowners_lacks_a_path` |
| 3 | `plugins.sh` refuses a repo or ref not on the allow-list | met — see F2 | `plugins_refuses_a_repo_the_branch_added_to_its_own_allow_list`, `plugins_refuses_a_ref_that_is_not_a_tag_or_a_sha`, `tests/plugin-allow.tsv` |
| 4 | `doctor` fails on each missing rule and passes on the full set | met for the rows the plan defines — see F4 | `tests/doctor.test.sh` ruleset and plugin-allow cases |
| 5 | The release checklist lists all rulesets | met | `docs/release-checklist.md` step 4 lists the four rulesets |

**Documentation.** `docs/release-checklist.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/skills.md` describe the new rows and files. Two statements are untrue today: F1, and `plugins.sh`'s header (F7).

**Findings.**
- **F1 — blocking, `/codeo:implement`'s.** `docs/handoff.md:588` and `changelog.d/201.md:5` say "a pull request cannot change the check that grades it". `.github/workflows/ci.yml` still runs a head-run `qc-verdict` job (lines 28-40, same name, same Actions app) on the PR's own head, so a PR does still control one of two required checks of that name. The plan keeps the job until the new workflow is on `main`, so the code follows the plan; the two sentences must say so (the job stays until a follow-up removes it) instead of claiming the end state.
- **F2 — blocking, `/codeo:implement`'s.** `.devcontainer/scripts/plugins.sh` `refusal()` calls `git ls-remote https://github.com/$1 refs/tags/$2`. Real git prints only the tag object for an annotated tag, not the peeled commit (output above), while `codeo_pin_sha` in `lib/codename.sh` writes the peeled commit into `plugin.sha`. A pin to an annotated tag with `plugin.sha` is therefore refused every time. The test `plugins_accepts_the_allowed_pin_and_a_matching_sha` passes only because its stub returns the peeled line for a one-pattern query, which real git does not. A 40-hex `plugin.ref` with `plugin.sha` looks up `refs/tags/<sha>`, finds nothing and is refused, while `doctor`'s `plugin-allow` passes it. codeo's own tags are lightweight today, so this is latent. Cause: the query omits `refs/tags/$2^{}`, and the stub does not filter by pattern. Fix direction: ask for both patterns as `codeo_pin_sha` does; make the stub honour the patterns it is given; decide the 40-hex plus `plugin.sha` case in one place and mirror it in `doctor`.
- **F3 — non-blocking, `/codeo:implement`'s.** `doctor`'s `plugin-allow` reads `origin/HEAD` without fetching, and has no `ls-remote --symref` fallback; `plugins.sh` fetches and has the fallback. So the two can disagree when `origin/HEAD` is unset or stale, and the comment "cannot drift" holds only for the rows in `tests/plugin-allow.tsv`.
- **F4 — non-blocking, `/codeo:plan`'s.** No `doctor` row checks the `release tags` ruleset (`tools/rulesets.sh check` does), nor that `.github/CODEOWNERS` exists, and `ruleset-bypass` reports ok when it cannot verify as a non-admin. The plan chose these rows; the checklist runs both `check` and `doctor`.
- **F5 — non-blocking, `/codeo:implement`'s.** `docs/troubleshooting.md` and `docs/configuration.md` tell a downstream project to require one approval and code-owner review, and never say a single-collaborator project also needs an admin `pull_request`-mode bypass, or it locks its owner out.
- **F6 — non-blocking, `/codeo:implement`'s.** `.github/CODEOWNERS` and `tools/rulesets.sh`'s `required_paths` lack `/lib/version.sh` and `/scripts/inflight.sh` (run by `overlap.sh` inside the gate), `/hooks/`, `/.claude/settings.json`, `/.claude-plugin/` and `/install.sh`.
- **F7 — non-blocking.** `plugins.sh` header says a refusal "leaves codeo uninstalled"; it leaves an installed codeo in place. `doctor` fails `"plugin.sha": ""` where `plugins.sh` treats it as unset. `ruleset-bypass` ignores the `exempt` mode. `ruleset-branches` ignores `ref_name.exclude`. `rulesets.sh check` matches context names with jq `contains`. `skills/close/SKILL.md` step 14 says the deletion refusal is expected, though the owner (admin, `always` bypass) normally succeeds. The qc-verdict workflow's trigger omits `edited`. Whether the new workflow satisfies the required check is unproven until a live PR.
- **F8 — non-blocking, `/codeo:plan`'s.** The six test paths above are outside `plan.md`'s footprint (implement.md states them). A first-round plan: not blocking by rule; amend `files:` in the next plan round.

No issue was filed this pass.

**Verdict: back to `/codeo:implement`.** Fix F1 and F2; F3 to F7 are cheap and may ride along.


### Round 2 — 2026-12-03

Graded base: 1b72fd4b084c99f6b4b18f7c7474e10499c22386

**Commands run and output.**
- `sync-main.sh --abort-on-conflict`: exit 0, `the branch already contains origin/main` (no `Behind:` line). `overlap.sh 201`: no output, exit 0.
- `scope.sh origin/main HEAD`: `suite.shell=true`. `overlap.sh --outside 201`: the same six test paths as round 1 (`tests/containers.test.sh`, `tests/env.test.sh`, `tests/example.test.sh`, `tests/init.test.sh`, `tests/plugin-allow.tsv`, `tests/readme.test.sh`), exit 0.
- Build: the shell suite's `build` is `true`, exit 0. `bash scripts/containers.sh --check`: exit 0. `bash tests/run.sh`: `all cases passed`, exit 0, at HEAD 421fbef.
- Independent review (opus, criteria and diff only, range 1b72fd4..421fbef): "Ready to merge: no". Each Important item was checked against the code by this pass; the three that settle the verdict are shown below.
- `grep -c` of the three new plugins.sh tests in `tests/devcontainer.test.sh`: each is defined once and named nowhere else, so none is in `cases=(…)` (line 3134).
- `scripts/branch-name.sh:32-36`: `type=chore` is the default when no label maps; the config's `labelTypes` replaces the label map whole.
- `docs/plans/2026-12-03-server-side-backstop-201.md:65` and `plan.md:41` fix the ruleset's prefixes as `feat/**`, `fix/**`, `docs/**` and `issue/**`, "the prefixes `branch-name.sh` derives".

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Force-push and deletion of an issue branch by a non-owner is rejected by GitHub | not met — an issue with no mapped label is cut as `chore/<N>-…`, and `chore/**` is in no ruleset (F1) | `.github/rulesets/issue-branches.json`, `scripts/branch-name.sh:32` |
| 2 | A PR that edits a gating script or `.codeo/config.json` needs the CODEOWNERS review | met | `.github/CODEOWNERS` now includes the gate's whole chain; `default-branch.json` `require_code_owner_review: true`; `rulesets_check_fails_when_codeowners_lacks_a_path` |
| 3 | `plugins.sh` refuses a repo or ref not on the allow-list | met — the repo against the default branch's list, the ref by form and `plugin.sha`; see F4 | `tests/plugin-allow.tsv` (both suites), `plugins_refuses_a_repo_the_branch_added_to_its_own_allow_list`, `plugins_refuses_a_ref_that_is_not_a_tag_or_a_sha` |
| 4 | `doctor` fails on each missing rule and passes on the full set | met for the rows the plan defines; `ruleset-branches` shares F1's four prefixes (F6) | `tests/doctor.test.sh` ruleset and plugin-allow cases |
| 5 | The release checklist lists all rulesets | met | `docs/release-checklist.md` step 4 |

**Documentation.** The qc-verdict wording (round 1's F1) is now true, and the new refusal reasons and the commit-pin rule are on their pages. Two statements are untrue or incomplete: the pin-move advice (F3), and `docs/configuration.md:7`, whose list of what `doctor` checks omits `plugin-allow` (F9).

**Findings.**
- F1 (blocking in round 1) — fixed by e4438c5: the qc-verdict docs claim.
- F2 (blocking in round 1) — fixed by 7c7853c: annotated-tag pins with `plugin.sha`. The reviewer confirmed against real git that the peeled line appears only when asked for, and that the stub now behaves the same.
- **F1 — blocking, `/codeo:plan`'s.** `chore/**` branches are unprotected. `branch-name.sh` names any issue without a mapped label `chore/<N>-…`, and a project's `labelTypes` can produce other prefixes. Such a branch can be force-pushed and deleted by anyone with push access, and `ruleset-branches` still passes because it hard-codes the four prefixes. The code does what the plan says; the plan took `issue/**` (which `branch-name.sh` never produces) and missed `chore/**`. Needs: the prefix set decided in the plan (include `chore/**`, and say what a project with other `labelTypes` does), then the ruleset file, `doctor`'s `ruleset-branches`, `tools/rulesets.sh`, `docs/handoff.md`, `skills/close/SKILL.md` and the release checklist follow.
- **F2 — blocking, `/codeo:implement`'s.** Three new tests are never run: `plugins_pins_an_annotated_tag_by_its_commit`, `plugins_says_so_when_the_tag_cannot_be_looked_up` and `plugins_refuses_a_commit_ref_that_is_not_plugin_sha` (`tests/devcontainer.test.sh:515, 528, 534`) are not in `cases=(…)`. The suite therefore says "all cases passed" without exercising the tag-object refusal, the lookup-failure message or the hex/sha mismatch in `plugins.sh`. Cause: the functions were written but not listed.
- **F3 — blocking, `/codeo:plan`'s.** `/codeo:setup --containers` now writes `plugin.sha` beside `plugin.ref`, but the documented ways to move a pin (`docs/updating.md` "Moving a project's pin", `doctor`'s `plugin-pin` message at `scripts/doctor.sh:82`) say to change `plugin.ref` only. A stale `plugin.sha` then makes `plugins.sh` refuse ("the tag … does not resolve to plugin.sha") while `doctor`'s `plugin-allow` stays `ok`, since it checks only the format. `docs/updating.md` is not among the plan's documentation tasks. Needs: the plan to name that page and decide whether `doctor` or the message must say `plugin.sha` moves with `plugin.ref`.
- **F4 — non-blocking, `/codeo:plan`'s.** The allow-list restricts the repository only. The ref comes from the checkout's own config, so a branch can pin any 40-hex commit of an allowed repository (including an unmerged pull request's head, which GitHub serves by SHA), and a tag is protected only by the `release tags` ruleset. The plan accepted commit refs; if the engineer wants refs allow-listed too, that is a plan decision.
- **F5 — non-blocking, `/codeo:implement`'s.** For a 40-hex `plugin.ref`, `plugins.sh` skips the existence check and removes the installed codeo before `marketplace add`, so a failed add leaves no codeo. It contradicts the comment above it ("only replaced once the pin is known to exist"). Whether `marketplace add owner/repo@<40-hex>` accepts a commit at all is unverified.
- **F6 — non-blocking, `/codeo:plan`'s.** `doctor` has no row for the `release tags` ruleset, does not check the issue-branch ruleset's bypass actors (an `always` bypass for another role passes), and `ruleset-review` passes with no CODEOWNERS file. Carried from round 1's F4.
- **F7 — non-blocking.** `ruleset-bypass` ignores `exempt` and wildcard includes; `ruleset-branches` ignores `ref_name.exclude`; neither paginates past 30 rulesets; `tools/rulesets.sh check` matches by jq `contains` (substring); `plugins.sh` and `doctor` still differ on `"plugin.sha": ""`, on a non-string repo or ref, and in reading a possibly stale `origin/<base>` (round 1's F3 and F7).
- **F8 — non-blocking, `/codeo:plan`'s.** `doctor`'s `ruleset` row requires every `ci.requiredChecks` entry to come from GitHub Actions, so a project whose required checks come from another provider can no longer pass, while `docs/configuration.md` describes the key generally.
- **F9 — non-blocking, `/codeo:implement`'s.** `docs/handoff.md` and `docs/release-checklist.md:7-11` say only a code-owner path's merge is a bypass; with `required_approving_review_count: 1` and a single owner, every owner merge is. `docs/configuration.md:7` omits `plugin-allow` from the checks `doctor` runs.
- **F10 — non-blocking.** `ci.yml`'s head-run `qc-verdict` job stays with no issue tracking its removal; the workflow's trigger omits `edited` and it fetches `refs/pull/N/head` rather than the event's SHA; it is unproven on a live pull request; `scripts/codeo-init.sh` writes a pin without `plugin.sha`.
- **F11 — non-blocking this round, blocking once a second plan round exists, `/codeo:plan`'s.** The six test paths above are outside `plan.md`'s footprint; the next plan round must add them to `files:`.

No issue was filed this pass.

**Verdict: back to `/codeo:plan`.** The plan fixed the ruleset's prefixes without `chore/**` (F1) and left out the pin-move page (F3); the next plan round also amends the footprint (F11) and decides F4 and F6, and `/codeo:implement` then fixes F2 and the rest.

### Round 3 — 2026-12-03

Graded base: 0d9a668f919dd079c7f3620aada28e933012029a

Behind: merged 1 commit(s) from origin/main before grading

**Commands run and output.**
- `sync-main.sh --abort-on-conflict`: exit 0, `sync-main: merged origin/main (1 commit(s))`. `also changed on main:` `docs/container-templates.md`, `docs/setting-up.md`, `docs/updating.md`, `templates/containers.manifest`. Each was re-checked: `bash scripts/containers.sh --check` exits 0 on the merged tree, and the pages' changes sit in other paragraphs from this branch's.
- `overlap.sh 201`: raised Q2 (#271) and Q3 (#272); both answered *proceed and coordinate*, after which it prints only #272's `glob:` lines, exit 0. `overlap.sh --outside 201`: no output, exit 0 (the round-2 footprint amendment holds).
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossier files, `.github/**`, `changelog.d/201.md`, `examples/csharp-angular/scripts/host-run.sh`, `templates/containers.manifest`, `tools/release.sh`, `tools/rulesets.sh`).
- Build: the shell suite's `build` is `true`, exit 0. `bash tests/run.sh` at HEAD 9ea3112: `all cases passed`, `suite-exit=0`.
- `overlay.sh qc invariants-extra` and `qc wiki-rules`: exit 3 (none); no invariants file is configured.
- Independent review (opus, criteria and diff only, range 0d9a668..9ea3112): "Ready to merge: With fixes", no Critical item, two Important. Each was checked against the code; the verdict below explains why neither blocks.
- Ruleset JSON read directly: `issue-branches.json` includes `feat/**`, `fix/**`, `docs/**`, `chore/**`, `issue/**` with `deletion` and `non_fast_forward`, admin bypass `always`; `default-branch.json` has 1 approval and `require_code_owner_review: true`, admin bypass `pull_request`; `main-checks.json` has a 0-approval pull-request rule and no bypass actor; `release-tags.json` has `creation`, `update`, `deletion` on `refs/tags/v*`.

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Force-push to and deletion of an issue branch by a non-owner is rejected by GitHub | met — by configuration; the server rejects only once Task 9 applies it | `.github/rulesets/issue-branches.json`; `rulesets_issue_branches_file_covers_every_prefix_codeo_cuts` |
| 2 | A PR that edits a gating script or `.codeo/config.json` needs the CODEOWNERS review | met — by configuration, same condition | `.github/CODEOWNERS`, `default-branch.json` (`require_code_owner_review: true`); `rulesets_check_fails_when_codeowners_lacks_a_path` |
| 3 | `plugins.sh` refuses a repo or ref not on the allow-list | met — a repo not in the default branch's allow-list, and a ref that is not a `vN.N.N` tag | `.devcontainer/scripts/plugins.sh:67-72`; the rows of `tests/plugin-allow.tsv` in both suites |
| 4 | `doctor` fails on each missing rule and passes on the full set | met | `scripts/doctor.sh` rows `ruleset`, `-base`, `-review`, `-bypass`, `-branches`, `-tags`; `tests/doctor.test.sh` (a failing case per row, nineteen rows on the healthy set) |
| 5 | The release checklist lists all rulesets | met | `docs/release-checklist.md:35-65` lists all four with this repo's five globs |

**Round 2's findings, recapped.** F1 (blocking in round 2) — fixed by 3cc6a6f and 59a1c96 (`chore/**`; `doctor` derives the prefixes from `labelTypes`). F3 (blocking in round 2) — fixed by 1d2998e and 7dd27b3 (`plugin.sha` is checked against the tag and removed by `release prepare`; docs say it moves with the ref). F2 — fixed by 2f83d70 (the three tests are listed and a case fails any unlisted one). F5 — fixed by ace0fe8 (tag-only refs; the existence check runs for every pin). F6, F9 and F11 — fixed by f97a2e1, 70788d0 and the plan's round-2 footprint amendment.

**Documentation.** The pages the diff changes say what the code does: `docs/updating.md:214` (pin moves with `plugin.sha`), `docs/configuration.md:30-32` (`plugin.ref` tag only; `plugin.sha` checked against the tag), `docs/release-checklist.md` (four rulesets, five globs, `prepare` removes `plugin.sha`), `docs/handoff.md` and `docs/release-checklist.md:7-11` (every owner merge is a recorded bypass), `docs/skills.md:320` and `skills/doctor/SKILL.md` (nineteen rows). One page is incomplete — F3 below.

**Findings.**
- **F1 — non-blocking, `/codeo:plan`'s, already decided.** `.github/workflows/ci.yml`'s head-run `qc-verdict` job still reports a check named `qc-verdict`, so while it exists a pull request that edits `scripts/qc-verdict.sh` can satisfy the required check through that run, and the base-run workflow's guarantee is not complete. The plan and `changelog.d/201.md` say so openly and defer the removal until the new workflow is on `main`, since removing it first would leave the required check with no reporter. What stands between the two is the code-owner review on `/scripts/qc-verdict.sh`. It needs its own change after this merges; the lines promising it are under `## Notes`, with no issue number because the role check refuses `/codeo:issue` in this container.
- **F2 — non-blocking, `/codeo:plan`'s, already decided (plan.md Q12 and Q13).** `plugin.sha` is optional and read from the checkout's config, so a branch can pick an older `vN.N.N` tag of an allowed repo and omit `plugin.sha`. The allow-list constrains the repo, not the tag, and the pin is the project's own, changed only by a code-owned `.codeo/config.json`. The docs say `plugin.sha` guards a tag that moved, and none claims it guards against a branch. A later plan could make the default branch's `plugin.sha` binding.
- **F3 — non-blocking, `/codeo:implement`'s.** `docs/setting-up.md:11` lists the rows that report `skipped: …` as `ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass` and `ruleset-branches`; `scripts/doctor.sh:293` also skips `ruleset-tags`.
- **F4 — non-blocking, `/codeo:implement`'s.** The comment at `scripts/doctor.sh:321` says "A check pinned to another integration id can be satisfied by anyone's status"; the code fails any id that is not Actions', so the comment misstates the rule.
- **F5 — non-blocking, `/codeo:plan`'s.** `doctor` reads `origin/HEAD` without the `ls-remote` fallback `plugins.sh` has, so a repository whose `origin/HEAD` is unset fails `plugin-allow` until `git remote set-head` is run (`docs/troubleshooting.md` names the fix); a project whose required checks come from another CI app fails `ruleset` permanently; the ruleset matching ignores `exclude`, `exempt` and wildcard includes, and `tools/rulesets.sh check` compares by substring. These are the precision items round 2 parked, none worse than recorded.

No issue was filed this pass.

**Verdict: clear — forward to `/codeo:close`.**


### Round 4 — 2026-12-03

(after implement.md round 4, the send-back from close.md round 2: conflicts with main)

Graded base: 86cb1646272271097adc47c54f679fcee87915cc

**Commands run and output.**
- `sync-main.sh --abort-on-conflict`: exit 0, `sync-main: the branch already contains origin/main` (implement round 4 merged it in a0bbd15).
- `overlap.sh 201`: nothing printed, exit 0. `overlap.sh --outside 201`: nothing printed, exit 0.
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossier files, `.github/**`, `changelog.d/201.md`, `examples/csharp-angular/scripts/host-run.sh`, `templates/containers.manifest`, `tools/release.sh`, `tools/rulesets.sh`), exit 0. No environment is configured, so no `deploy=` line.
- Build: the shell suite's `build` is `true`, exit 0. `bash tests/run.sh` at HEAD ab1dd8a: `all cases passed`, `exit=0`.
- `overlay.sh qc invariants-extra` and `qc wiki-rules`: exit 3 (none); no invariants file is configured.
- Independent review (opus, criteria and diff only, range 86cb164..ab1dd8a): no Critical, two Important, eight Minor. It ran `readme`, `rulesets`, `doctor`, `devcontainer` and `close-skill` tests, all exit 0. On the merge it says: "`doctor.sh` emits ... suites, tools, deps, overlays, superpowers, containers"; `tests/readme.test.sh` lists 22 checks and says twenty-two; troubleshooting has a bold entry for every check.

**The merge with #281 (#272).** The four conflicted files were read: `docs/configuration.md:7` names `plugin-allow`, `ruleset-tags` and `tools`; `docs/troubleshooting.md:89` says 22 entries and the doctor group holds 22 bold leads; `scripts/doctor.sh:10` lists `tools` after `suites`, as the code runs it; `tests/readme.test.sh` `known_keys` and `doctor_checks` carry `tools` and the wording is twenty-two. `docs/skills.md:320` and `skills/doctor/SKILL.md` do not name `tools`; neither did `main`, so that gap is #281's, not this diff's.

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Force-push to and deletion of an issue branch by a non-owner is rejected by GitHub | met — by configuration; the server rejects only once Task 9 applies it | `.github/rulesets/issue-branches.json` (`feat/**`, `fix/**`, `docs/**`, `chore/**`, `issue/**`; `deletion`, `non_fast_forward`); `tests/rulesets.test.sh` |
| 2 | A PR that edits a gating script or `.codeo/config.json` needs the CODEOWNERS review | met — by configuration, same condition | `.github/CODEOWNERS`, `default-branch.json` (`require_code_owner_review`); `doctor` `ruleset-review` |
| 3 | `plugins.sh` refuses a repo or ref not on the allow-list | met | `.devcontainer/scripts/plugins.sh` `refusal()`; `tests/devcontainer.test.sh` plugins cases and `tests/plugin-allow.tsv` |
| 4 | `doctor` fails on each missing rule and passes on the full set | met | `scripts/doctor.sh` rows `ruleset`, `-base`, `-review`, `-bypass`, `-branches`, `-tags`; `tests/doctor.test.sh`, passing in this run |
| 5 | The release checklist lists all rulesets | met | `docs/release-checklist.md:35-65` lists all four |

**Documentation.** The merged pages say what the merged code does (above). The reviewer's doc findings are below.

**Findings.** Round 3's F1-F5 stand as recorded there (non-blocking). New or newly evidenced this round:
- **F6 — non-blocking, `/codeo:implement`'s.** `docs/configuration.md:7` says doctor does not check `labelTypes`; `ruleset-branches` (`scripts/doctor.sh:453`) derives its prefixes from it.
- **F7 — non-blocking, `/codeo:implement`'s.** `docs/troubleshooting.md:91` omits `ruleset-tags` from the rows that report `skipped: …`, as `docs/setting-up.md:11` does (round 3 F3).
- **F8 — non-blocking, `/codeo:implement`'s.** `docs/setting-up.md`'s summary says "The 27-line output of a codeo-init.sh run"; the block holds 28 lines.
- **F9 — non-blocking, `/codeo:implement`'s.** The `plugin-pin` "behind" message (`scripts/doctor.sh:259`) can be read as setting `plugin.sha` to the tag; `docs/updating.md:214` gives the right instruction (the commit).
- **F10 — non-blocking, `/codeo:plan`'s.** `ruleset-tags` fails in every project, and `docs/troubleshooting.md:181` justifies it by the release pin, which in a consumer project points at codeo's tags, not the project's. The plan required the row everywhere (round 2); whether consumer projects need it is a plan question.
- **F11 — non-blocking, `/codeo:plan`'s.** The `ruleset` row fails a required check not provided by GitHub Actions (integration id 15368), and neither `docs/troubleshooting.md` nor `docs/configuration.md` describes that message (parked in round 3 as the non-Actions `ci.requiredChecks` false failure).
- **F12 — non-blocking, `/codeo:plan`'s.** `ruleset-branches`/`ruleset-tags` do not inspect bypass actors or `exclude`, and `ruleset-bypass` flags only `always`, not `exempt` (parked in round 3).
- **F13 — non-blocking, `/codeo:implement`'s.** `docs/configuration.md:32` says `plugins.sh` refuses only when the tag points elsewhere; it also refuses when the tag cannot be looked up, where `doctor` says `ok` with "cannot verify".

None of these stops the merge: the acceptance criteria are met, the suite passes, and the merge with #281 is consistent in code, tests and docs. They are recorded for follow-up. No issue was filed this pass: the role check refuses `/codeo:issue` in this checkout (Notes).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-03 — qc round 1 stopped at step 2: Q1 raised (overlap with #273) · cost: codeo 1.0.14 · 1m · opus-5-5 107k in + 531k cached / 3k out
- 2026-12-03 — qc round 1: back to implement (F1, F2 blocking) · cost: codeo 1.0.14 · 10m · opus-5-5 109k in + 1.1M cached / 21k out · sonnet-5-5 125k in + 1.5M cached / 9k out
- 2026-12-03 — qc round 2: back to plan (F1 chore prefixes, F3 pin-move docs; F2 unregistered tests for implement) · cost: codeo 1.0.14 · 16m · opus-5-5 339k in + 4.8M cached / 34k out · sonnet-5-5 27k in + 615k cached / 7k out
- 2026-12-03 — qc round 3 stopped at step 2: Q2 (#271) and Q3 (#272) raised · cost: codeo 1.0.14 · 1m · opus-5-5 132k in + 781k cached / 4k out
- 2026-12-03 — qc round 3: clear, forward to close (F1-F5 non-blocking) · cost: codeo 1.0.14 · 25m · opus-5-5 287k in + 6.4M cached / 35k out · sonnet-5-5 156k in + 1.1M cached / 6k out
- 2026-12-03 — qc round 4: clear on the merged tree, forward to close (F6-F13 non-blocking) · cost: codeo 1.0.14 · 7m · opus-5-5 281k in + 4.4M cached / 24k out
