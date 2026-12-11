# Issue #340 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/340 |
| Branch | `chore/340-release-v1-1-1-main` |
| Owner | kbajpai |
| Updated | 2026-12-11 |

## Where this stands

Planned and approved. All five questions answered, no overlap with any other workflow, the `skill:doctor` lease taken. Next: review and commit `docs/plans/2026-12-11-release-v1-1-1-340.md`, then `/codeo:implement`.

## Questions

### Q1 — One pull request or two for the documentation fixes?

**Why it matters:** `release.sh publish` tags only the tip of `origin/main`, and the release pull request must carry no dossier. Documentation fixes therefore either merge first, on this branch's own pull request (with the dossier, graded by `/codeo:qc`), or ride inside the release PR next to `prepare`'s output. It decides how many tasks sit before the release and what `/codeo:close` opens.
**Options:**
- (a) *docs first*: this branch's PR carries the documentation and changelog-fragment fixes and merges; then `release/v1.1.1` is cut from that `main`. Same shape as #286. Recommended.
- (b) *docs in the release PR*: one PR, but larger, and the fixes are not graded.
- (c) *no documentation fixes*: release as is; the README/`docs/` acceptance criterion is then checked only (nothing found wrong enough to fix). Not recommended: the audit found real staleness.

**Answer:**
(a) docs first: this branch's PR carries the documentation and fragment fixes and merges; then `release/v1.1.1` is cut from that `main`. (Engineer: "Go with your picks", 2026-12-11.)

### Q2 — Which audit findings are fixed in this change?

**Why it matters:** it sets the number of documentation tasks. Every item was verified against the code by opening both lines. Proposed scope: group A (a false or stale statement) and group B (an omission on a page a new engineer starts from); group C goes to a promise under `## Notes` for `/codeo:triage`.

*Group A, wrong or stale:*
1. `docs/skills.md:305` says `/codeo:cleanup` reads "every login's, and the older one-segment layout" of live branches; `scripts/cleanup.sh:201` skips one-segment branches (the page's own line 297 and `troubleshooting.md:159-160` say so).
2. `docs/skills.md:377` and `skills/doctor/SKILL.md:13` say "twenty checks plus five" conditional rows; `scripts/doctor.sh:812-827` prints a sixth, `wiki`, when `wiki.publish` is true (`setting-up.md:82` already says six).
3. `docs/home-checkout.md:116` says "eight guarded skills"; `.devcontainer/scripts/role.sh:42,86` guards `wiki` too, so nine, and the same page's lines 5 and 30 already say so.
4. The home-skill list omits `/codeo:wiki`: `.devcontainer/README.md:14,569,579,629`, `docs/setting-up.md:88,118`, `docs/container-templates.md:225`, `docs/troubleshooting.md:16`.
5. `docs/uninstalling.md:56-57`, `docs/setting-up.md:98`, `docs/container-templates.md:31`: the serve volume is `<codename>-serve-<owner>`, but a non-default `CODEO_HOME` appends `-<8 hex>` (`codeo-serve.sh:516-534`; `updating.md:213` says so).
6. `docs/release-checklist.md:117-121`: `prepare`'s refusal list omits the single-key check on `plugin.json` `version` and `config.json` `plugin.ref` (`tools/release.sh:122-145`).

*Group B, omissions on start-here pages:*
7. `docs/first-workflow.md`: the time and token tables above the closing block (#244); `agy map` at `/codeo:init` and `agy tests` at `/codeo:implement` (#326); the wiki offer at `/codeo:close` step 13a (#322); the agy cue at issue and plan (#312).
8. `README.md`: the `init` and `implement` rows mention agy only at `qc`; `docs/wiki.md` is absent from the "More:" list.
9. `docs/setting-up.md:103`: WSL1 is refused and `install`/`authorize` print a Docker Desktop warning (`codeo-serve.sh:775,701-704`); `:107`: `CODEO_POOL_TIMEOUT` (default 20) beside `CODEO_POOL_STATE`.
10. `docs/troubleshooting.md:29-30`: a pool host that `serve add` rejects because it records another login (`codeo-serve.sh:838`); entry for `spec tests refused — <path>: <why>` and exit 14/15 causes of `review.sh` for map, tests and wiki.
11. `docs/dossier.md:388-391` and `docs/handoff.md:730-735`: the `agy map not run`, `agy tests not run`, `agy spec tests landed` Notes lines, and that `init`, `implement` and `wiki` also call `review.sh`.
12. `docs/home-checkout.md:114` and `docs/container-templates.md:67`: a `--containers` project gets no `wiki` role-guard overlay seed; say that `/codeo:wiki` then runs wherever invoked.
13. `.devcontainer/README.md:230` and `docs/updating.md:221`: the 10 s connect / 60 s total limit applies to every download of `update`, `home`, `issue` and `open`, not only `update`.

*Group C, low value (proposed: promised, not done):* 7's remainder for `docs/setting-up.md:179` / `docs/quickstart.md:172` agy paragraphs (init, implement, wiki), `docs/extension-points.md` wording on `issue/start-section` (it is data, not followed), `docs/clock.md` detail.

Touching `skills/doctor/SKILL.md` (item 2) takes the exclusive `skill:doctor` lease and widens the footprint beyond `docs/`; the sentence is a copy of `docs/skills.md:377`.

**Options:** A + B, and `skills/doctor/SKILL.md` too · A + B, `docs/` and `README.md` only (leave the skill text, promise it) · A only · other.
**My recommendation:** A + B including `skills/doctor/SKILL.md`: a user-facing count that is wrong in two places is one defect, and the lease costs nothing with no other workflow in flight.

**Answer:**
Group A and B including `skills/doctor/SKILL.md`; group C is promised under `## Notes` of `implement.md`. (Engineer: "Go with your picks", 2026-12-11.)

### Q3 — How should the changelog's `Safe to bump mid-workflow:` line read?

**Why it matters:** the criterion needs it to name the `containers.sh --force` step. Assembly joins every fragment's wording, so the line is `no — <reasons>; yes, with a step: … 3→5 …; yes, with a step: … 5→7 …; yes, with a step: … codeo and codeo.1 …`. It is true, but three copies of the same instruction read as noise, and the lead `no` hides the step. Rewording means editing `changelog.d/293.md`, `312.md` and `314.md` so the three are one identical clause (assembly drops an exact repeat).
**Options:**
- (a) one identical clause in the three fragments: `yes, with a step: run `containers.sh --force` to refresh the managed container files, since their template revisions moved and `/codeo:doctor` reports the older copy in its `containers` check`. Recommended.
- (b) leave as assembled.

**Answer:**
(a) one identical clause in `293.md`, `312.md` and `314.md`. (Engineer: "Go with your picks", 2026-12-11.)

### Q4 — What should `Config schema:` and `Shared state:` say?

**Why it matters:** `docs/release-checklist.md` says to read both against the release's real changes; `publish` refuses a section not opening with `Config schema:`. Today `Config schema:` mentions only `review.agy.mapRepos`, though `review.*` (six keys) and `wiki.publish` were added; it must be one text in every fragment that names one (assembly refuses a disagreement), so the fix is `326.md` alone. `Shared state:` names only the lease `take:` line, but v1.1.1 also adds forms that a script reads back: the ` · time: … · wall … · on <machine>` part of a dossier Log line (`clock.sh`), the `## Context map` section in `init.md`, and the `agy map|tests not run` Notes lines (`dossier.md` documents them). A project mid-workflow carries dossiers written to them.
**Options:**
- (a) `Config schema: 1 (adds the optional `review` keys, among them `review.agy.mapRepos`, and `wiki.publish`; a config without them is unchanged)`, and add a `Shared state:` line to `244.md` and `326.md` naming those forms. Recommended.
- (b) fix `Config schema:` only.
- (c) leave both.

**Answer:**
(a) the widened `Config schema:` line in `326.md`, and a `Shared state:` line in `244.md` and `326.md`. (Engineer: "Go with your picks", 2026-12-11.)

### Q5 — Anything to hold the release for, or to prove beyond the suite?

**Why it matters:** the issue says release from `main` as it stands now and not to wait on #294, #322, #325, #326 (all merged since). `publish` runs the whole suite in a clean clone on the engineer's host; #338 (a flaky `home-launch` test in the dev container) may fail it, and the issue says to report that on #338, not to fix it. I will not change any of that unless you say so.
**Options:** go as the issue says · also fix #338 here (the issue lists it out of scope; I would not) · hold for something else, say what.

**Answer:**
Go as the issue says; #338 is not touched, and a failure at `publish` is reported on #338. (Engineer: "Go with your picks", 2026-12-11.)

## Notes

## Outcome

- **Plan:** `docs/plans/2026-12-11-release-v1-1-1-340.md` (left unstaged for the engineer's review).
- **Shape:** an executable plan under `docs/plans/`, in two parts; no standing reference doc.
- **Decisions:** two pull requests, documentation first, then `release/v1.1.1` cut from the merged `main` (Q1 a); all audit groups A and B fixed, including `skills/doctor/SKILL.md`, with group C promised for `/codeo:triage` (Q2); one identical `containers.sh --force` clause in the three fragments (Q3 a); the `Config schema:` line widened to the `review` keys and `wiki.publish`, and `Shared state:` lines for the time part and context-map forms (Q4 a); release as the issue says, #338 untouched (Q5).
- **Rejected:** documentation inside the release PR, a release with no documentation fixes, leaving the changelog lines as assembled, fixing #338 here.
- **Documentation pages changed:** `docs/skills.md`, `docs/home-checkout.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/troubleshooting.md`, `docs/uninstalling.md`, `docs/release-checklist.md`, `docs/first-workflow.md`, `docs/dossier.md`, `docs/handoff.md`, `docs/updating.md`, `.devcontainer/README.md`, `README.md`, `skills/doctor/SKILL.md`. No wiki module.
- **Intake questions resolved here:** none open at intake.
- **Evidence:** `release.sh prepare v1.1.1` on a scratch clone exited 0 and the full suite on it ended `all cases passed`.

### Footprint

```
files:      docs/skills.md, docs/home-checkout.md, docs/setting-up.md, docs/container-templates.md, docs/troubleshooting.md, docs/uninstalling.md, docs/release-checklist.md, docs/first-workflow.md, docs/dossier.md, docs/handoff.md, docs/updating.md, .devcontainer/README.md, README.md, skills/doctor/SKILL.md, changelog.d/244.md, changelog.d/293.md, changelog.d/312.md, changelog.d/314.md, changelog.d/326.md, docs/plans/2026-12-11-release-v1-1-1-340.md
wiki:       none
exclusive:  skill:doctor
sequenced:  none
```

## Log

- 2026-12-11 — Q1-Q5 raised · cost: codeo 1.1.0 · 7m · fable-5-2 99k in + 1.5M cached / 11k out · sonnet-5-5 567k in + 16M cached / 62k out
- 2026-12-11 — planned: docs/plans/2026-12-11-release-v1-1-1-340.md · cost: codeo 1.1.0 · 14m · fable-5-2 99k in + 1.5M cached / 11k out · sonnet-5-5 600k in + 18.4M cached / 87k out
