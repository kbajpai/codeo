# Issue #201 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/201 |
| Branch | `feat/201-add-server-side-backstop-issue` |
| Plan | `docs/plans/2026-12-03-server-side-backstop-201.md` |
| Updated | 2026-12-03 |

## Where this stands

Round 1 is written: back to `/codeo:implement` for F1 and F2 (docs overclaim the qc-verdict backstop; plugins.sh refuses annotated-tag pins with plugin.sha). Everything else passes.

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

## Notes

- 2026-12-03 — step 2: `sync-main.sh --abort-on-conflict` printed `sync-main: merged origin/main (1 commit(s))` and `also changed on main: docs/container-templates.md`, `docs/setting-up.md`, `templates/containers.manifest`. These are files to re-check against this branch once Q1 is answered.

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

## Log

- 2026-12-03 — qc round 1 stopped at step 2: Q1 raised (overlap with #273) · cost: codeo 1.0.14 · 1m · opus-5-5 107k in + 531k cached / 3k out
- 2026-12-03 — qc round 1: back to implement (F1, F2 blocking) · cost: codeo 1.0.14 · 10m · opus-5-5 109k in + 1.1M cached / 21k out · sonnet-5-5 125k in + 1.5M cached / 9k out
