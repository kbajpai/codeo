# Issue #293 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/293 |
| Branch | `fix/293-fix-open-doctor-ruleset-documentation` |
| Updated | 2026-12-07 |

## Where this stands

Round 2 stopped at step 2: merging `origin/main` conflicts on `templates/containers.manifest` (#292 merged as `ecbe9ce`, bumping the same `devcontainer-start.sh` revision this branch bumps). The merge was aborted; back to `/codeo:implement` to resolve it. No build, suite or review ran in this round.

## Questions

### Q1 — #289 changes `templates/containers.manifest` and `docs/updating.md`, which this branch also changes. How should the two merge?

**Why it matters:** `overlap.sh 293` printed `289\tdocs/updating.md`, `289\tglob:templates/containers.manifest` and `289\ttemplates/containers.manifest`. #289 is on `fix/289-harden-codeo-update-refuse-any`, assigned to kbajpai, at step `plan (working)`. Its own plan already sequences it beside #293 for the manifest (its Q7). This branch changes the manifest row of `.devcontainer/scripts/devcontainer-start.sh` (stamp 3 to 4) and one sentence of `docs/updating.md` (`plugin.sha` set to the commit the tag points at). #289 changes other manifest rows and other passages of `docs/updating.md`. Whichever merges second re-runs `bash scripts/containers.sh --stamp` and keeps both page edits.

**Options:** proceed and coordinate (my pick: different rows and passages; the second to merge re-stamps) · sequence after #289 · re-scope.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): proceed and coordinate.

### Q2 — #292 changes the start script, the manifest, two test files and three pages that this branch also changes. How should the two merge?

**Why it matters:** `overlap.sh 293` printed, for #292: `.devcontainer/scripts/devcontainer-start.sh`, `docs/container-templates.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, `docs/updating.md`, `templates/containers.manifest`, `tests/devcontainer.test.sh` and `tests/doctor.test.sh` (each also as a `glob:` line). #292 is on `fix/292-fix-open-findings-local-build`, assigned to kbajpai, at step `qc (working)`, so it will probably merge first. Its plan already says it sits beside #293 on different passages and that the second to merge rebases and re-runs `containers.sh --stamp` (its Q4). Both branches move the start script's `codeo-template` revision, so the second to merge has a certain conflict on that line and the manifest row, and must take the next revision number.

**Options:** proceed and coordinate (my pick: #292 merges first; this branch then merges main, takes the next stamp and re-runs QC on the merged tree) · sequence after #292 · re-scope.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): proceed and coordinate.

## Notes

- 2026-12-07 — `bash scripts/sync-main.sh --abort-on-conflict`: `sync-main: merged origin/main (1 commit(s))`; `also changed on main: docs/setting-up.md`, `also changed on main: templates/containers.manifest` (both to re-check against this branch). Merge base after the sync: 423f6ba6c3942284e9006cfc59501e3a89adb4a5. `bash scripts/containers.sh --check` exits 0 on the merged tree.

## Outcome

### Round 1 — 2026-12-07

Graded base: 423f6ba6c3942284e9006cfc59501e3a89adb4a5
Behind: merged 1 commit(s) from origin/main before grading (#299's `423f6ba`; also changed on main: `docs/setting-up.md`, `templates/containers.manifest`, re-checked: `containers.sh --check` exits 0 and the sample blocks this branch edits are unaffected).

**Commands run.**
- `bash scripts/sync-main.sh --abort-on-conflict` (twice): `sync-main: merged origin/main (1 commit(s))`, then `sync-main: the branch already contains origin/main`.
- `bash scripts/overlap.sh 293`: overlaps with #289 (`docs/updating.md`, `templates/containers.manifest`) and #292 (start script, manifest, two test files, three pages); Q1 and Q2, answered "proceed and coordinate".
- `bash scripts/scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the `.codeo/293/*` dossiers, `changelog.d/293.md`, `templates/containers.manifest`, `tools/rulesets.sh`).
- Build: the `shell` suite has no `build`; nothing to run.
- Suite: `bash tests/run.sh` ended `all cases passed`.
- `bash scripts/containers.sh --check`: exit 0.
- `bash scripts/overlap.sh --outside 293`: `docs/skills.md`, `docs/updating.md`, files the plan's footprint omitted (F9).

**Acceptance criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| A pull request that edits `scripts/qc-verdict.sh` cannot satisfy the required check through its own run | not met | `.github/workflows/ci.yml:29-40` keeps the head-run `qc-verdict` job and `.github/workflows/qc-verdict.yml` is unchanged; deferred by the engineer's answer to plan Q1 (option A) and implement Q1 (F1) |
| `tools/rulesets.sh check` and `doctor` agree on a ruleset using `exclude`, a wildcard include, and `refs/tags/*` | not met as proven | both call `rs_applies` (`lib/refmatch.jq`), and the exclude and `refs/tags/*` cases agree, but `rulesets_check_and_doctor_share_one_matcher` in `tests/rulesets.test.sh` never runs `doctor.sh` (F2) |
| Every documentation and message item reads correctly against the code | not met | F3-F8 and F11 below: statements in a message, three pages and the changelog that the code does not support |
| The suite passes | met | `bash tests/run.sh`: `all cases passed` |

**Documentation check.** Every behaviour the diff changes has its page, and the doctor check order, the 20 + 4 count and the `plugin-pin` message match the code. Sentences the diff added carry no issue number and none of "now", "no longer", "yet", "still"; the grep hits (`docs/configuration.md` intro, `docs/setting-up.md:6` and `:8`, `docs/troubleshooting.md` config entry) are old words inside lines the diff edited. No diagram changed; the plan's Mermaid flowchart lives in the plan file only.

**Independent review** (opus): ready to merge: **No**, because of F1 and the findings below. Its Critical, F1, is non-blocking by the engineer's decision; the rest are classified here.

**Findings.**
- **F1 — non-blocking, neither skill's (engineer-decided).** Acceptance criterion 1 is unmet: the head-run `qc-verdict` job is still in `ci.yml` and `qc-verdict.yml` is unchanged. Plan Q1 chose two pull requests and implement Q1 chose to merge without Task 8. `/codeo:close` names the gap in the pull request, the issue text should say the criterion is met by the follow-up, and the follow-up issue (the workflow's startup failure, the `edited` trigger and event-SHA fetch, then removing the `ci.yml` job) is filed with `/codeo:issue` in the home checkout, since this container's role check refuses it.
- **F2 — blocking, `/codeo:implement`'s.** Criterion 2 is proven only against a direct `rs_applies` call: `rulesets_check_and_doctor_share_one_matcher` (`tests/rulesets.test.sh`) never runs `doctor.sh`. Add a test that runs `doctor.sh` and `tools/rulesets.sh check` on one fixture ruleset using `exclude`, a wildcard include and `refs/tags/*`, and asserts both outcomes. The probes also differ (`scripts/doctor.sh:524` probes `refs/heads/<type>/probe`, one segment; `tools/rulesets.sh` `probes` probes a `**` include as `x/y`, two): a live include of `refs/heads/feat/*` is `ok` in doctor and `conditions differ` in `check`. Make the probes consistent, or say on the pages why they differ.
- **F3 — blocking, `/codeo:implement`'s.** `ruleset-bypass` fails `exempt` as well as `always` (`scripts/doctor.sh:500`) but its ok line says `no actor bypasses $base always` (`scripts/doctor.sh:509`), repeated at `docs/setting-up.md:67`; the `ci.requiredChecks` row in `docs/configuration.md:94` also says the check confirms no admin bypass `always`. Say "always or exempt" (and update any test that pins the ok text).
- **F4 — blocking, `/codeo:implement`'s.** `lib/refmatch.jq` recognises `~ALL`, `~DEFAULT_BRANCH`, `*`, `**` and `?`, and every other character is literal, but the pages state that as how rulesets behave. GitHub's pattern also has `[...]` classes and `**/` matching zero directories, so `ruleset-claims` and `ruleset-bypass` can say `ok` for such a ruleset. Either support them in `lib/refmatch.jq` with cases in `tests/refmatch.test.sh`, or say on `docs/troubleshooting.md` (the bypass, branches and claims entries) and `docs/skills.md` that doctor recognises only this subset and a ruleset using `[...]` or `**/` is not seen.
- **F5 — blocking, `/codeo:implement`'s.** `scripts/doctor.sh:109` calls `timeout 20 git ls-remote --symref` without checking `timeout` exists; stock macOS has none, so the fallback yields nothing and `plugin-allow` reports `cannot read origin/HEAD:.codeo/config.json`, which contradicts the page. Use the `command -v timeout` guard that `scripts/live.sh:116` uses.
- **F6 — blocking, `/codeo:implement`'s.** `changelog.d/293.md` bullet 1 says the matcher reads every page of the repository's rulesets, but `tools/rulesets.sh:56` calls `gh api "repos/$repo/rulesets"` without `--paginate`: with more than 30 rulesets `check` says "not found live". Add `--paginate` (with a test) or reword the bullet.
- **F7 — blocking, `/codeo:implement`'s.** `docs/troubleshooting.md` (**ruleset-tags**), `docs/setting-up.md:80` and `:192` say the row is `ok … not checked` whenever `plugin.repo` is unset or another repository, but the unreadable-rulesets and `gh is not installed` paths (`scripts/doctor.sh:493`) still fail it first. Short-circuit the row before those paths, or say so on the pages.
- **F8 — blocking, `/codeo:implement`'s.** `scripts/codeo-init.sh` prints `init: note: could not resolve plugin.sha …` before the `config: plugin pin` line, but `docs/setting-up.md:135` lists the wizard's `init: note:` lines and says they print after the `containers` line; the new note is not listed and does not follow that rule. Correct the paragraph.
- **F9 — non-blocking, `/codeo:plan`'s.** `docs/skills.md` and `docs/updating.md` changed outside the plan's footprint; they are needed and correct. Round 1, so the engineer is told and the gap stays unblocking.
- **F10 — non-blocking.** `ruleset-claims` probes only `refs/heads/codeo-live/1/a/b`; codeo also writes `codeo-live/<issue>/<machine>`, which a `codeo-live/*/*` ruleset would block unseen. Left for `/codeo:triage`.
- **F11 — blocking, `/codeo:implement`'s.** `docs/skills.md:320` says the ruleset rows decide which refs a ruleset applies to the same way, but `ruleset`, `ruleset-base` and `ruleset-review` read GitHub's effective rules, not `lib/refmatch.jq`; name the four rows that use the matcher.
- **F12 — non-blocking.** `tools/rulesets.sh` compares the CODEOWNERS owner case-sensitively (GitHub logins are not) and takes the owner from `.codeo/config.json` even when `--repo` names another repository. Left for `/codeo:triage`.

The reviewer's items 1-5 are F1-F5, its 6-8 are F6-F8, its 9 is F12, its 10 is F10 and its 11 is F11; F9 is the footprint gap this pass found itself.

No issue was filed in this pass (the role check refuses `/codeo:issue` here).

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-07

**Commands run.**
- `bash scripts/sync-main.sh --abort-on-conflict`: `sync-main: conflict: templates/containers.manifest` (exit 2; the merge was aborted and the tree is as before). `origin/main` gained `ecbe9ce` (#292, via #313), which moves the manifest rows of `.devcontainer/codeo` (49), `codeo-container.sh` (18), `codeo.1` (25), `image-check.sh` (2) and `.devcontainer/scripts/devcontainer-start.sh` to revision 4, the revision this branch also gives that script.
- `bash scripts/overlap.sh 293` (run before reading the sync's exit): a new workflow, #312 (step `init`, kbajpai), lists `exclusive: … skill:doctor` and nine of this branch's files. Not raised as a question here because the pass stopped; `/codeo:implement`'s own overlap check raises it.

**Acceptance criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| A pull request that edits `scripts/qc-verdict.sh` cannot satisfy the required check through its own run | not yet checkable — pass stopped at step 2 | sync conflict |
| `tools/rulesets.sh check` and `doctor` agree on a ruleset using `exclude`, a wildcard include, and `refs/tags/*` | not yet checkable — pass stopped at step 2 | sync conflict |
| Every documentation and message item reads correctly against the code | not yet checkable — pass stopped at step 2 | sync conflict |
| The suite passes | not yet checkable — pass stopped at step 2 | sync conflict |

**Findings.**
- F13 — blocking, `/codeo:implement`'s. `templates/containers.manifest` conflicts with `origin/main`. Merge `origin/main`, give `.devcontainer/scripts/devcontainer-start.sh` the next free revision (5, since main's is 4 for #292's change), keep both changes to the script, re-stamp with `bash scripts/containers.sh --stamp`, check with `--check`, and update `changelog.d/293.md`'s safe-to-bump line if it names the revision. This is the coordination plan Q2 answered.
- F1 (non-blocking), F9, F10 and F12 from round 1 stand as recorded there. F2-F8 and F11 (blocking in round 1) are not re-graded here because the pass stopped before the build.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-07 — round 1 stopped at step 2: Q1-Q2 raised (overlaps with #289 and #292) · cost: codeo 1.1.0 · 1m · opus-5-5 143k in + 675k cached / 3k out
- 2026-12-07 — round 1: Q1-Q2 answered, full pass run, back to /codeo:implement (F2-F8, F11 blocking) · cost: codeo 1.1.0 · 19m · opus-5-5 294k in + 4M cached / 30k out · sonnet-5-5 41k in + 1.5M cached / 10k out
- 2026-12-07 — round 2 stopped at step 2: sync conflict on templates/containers.manifest, back to /codeo:implement · cost: codeo 1.1.0 · 1m · opus-5-5 221k in + 503k cached / 3k out
