# Issue #326 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/326 |
| Branch | `feat/326-widen-agy-beyond-review-context` |
| Updated | 2026-12-09 |

## Where this stands

Planned: the plan is `docs/plans/2026-12-09-agy-context-map-spec-tests-326.md`, approved and left unstaged. Nothing is open. `/codeo:implement` waits for #322 to merge (Q7), then rebases this branch onto the base.

## Questions

### Q1 — Does agy ever write files itself, or does every new role hand its result back as text?

**Why it matters:** this decides whether the blind-spec-tests role waits for #325 or ships now, and it decides the size of `review.sh`'s change. If agy hands back text (a JSON answer holding the tests' relative paths and contents), codeo writes them into its own scratch directory, shows the diff, and copies them in after approval: agy stays in plan mode and the role does not depend on #325. If agy must write into a scratch area itself, that role is not built here and waits for #325's outcome, as the issue's intake note says.

**Options:** text hand-back for all three roles (recommended: nothing new to prove about writes, and the "scratch area" the issue wants is codeo's own) · agy writes to a scratch area, so the spec-test role is dropped from this plan and left for after #325 · no preference.

**Answer:**
Go with your picks (engineer, 2026-12-09, in the session). Text hand-back for all three roles (recommended option).

### Q2 — Which skill hosts each role, and what are the engineer's words that turn it on?

**Why it matters:** the cue words and the host skill decide which `SKILL.md` files change, which exclusive `skill:<name>` leases the footprint takes, and which pinned tests and inventory rules move. Today `init`, `implement` and `close` print "has no review point" and stop when given `agy`. Each of these needs that line replaced by one that says which single agy role it has, and `agy` alone must not turn on a role.

My proposal, a call you can change:

| Role | Host | Cue | Runs |
|---|---|---|---|
| Context map | `/codeo:init` | `agy map` | after the issue is read and the branch is cut, before the hand-off to `plan` |
| Blind spec tests | `/codeo:implement` | `agy tests` | before the first task, when the plan is approved and committed |
| Release notes | `/codeo:close` | `agy notes` | after the merge is proven |

Any other agy wording at those three skills still prints the "no review point" line (`agy`, `both`, …) and stops, so the existing cue discipline is unchanged. `qc`, `plan`, `issue` and `triage` keep their review cue.

**Options:** as proposed (recommended) · other cue words (say which) · a different host for a role (say which and why, e.g. spec tests under `/codeo:plan` rather than `implement`).

**Answer:**
Go with your picks (engineer, 2026-12-09, in the session). As proposed: `agy map` at `/codeo:init`, `agy tests` at `/codeo:implement`; any other agy wording there still prints the no-review-point line.

### Q3 — May the inputs be copies derived from the dossiers, since the dossiers themselves are refused?

**Why it matters:** the issue's text says the spec tests are written "from `issue.md` and `plan.md` alone" and the notes from `close.md`. The guard in `review.sh` refuses those files, and that guard is what keeps dossiers off the machine; loosening it is a bigger decision than this issue. The alternative keeps the guard and builds the inputs the way `qc` already does: the issue's acceptance criteria from the GitHub issue body, and the approved plan under `docs/plans/` (a plan document, not a dossier). That plan can name implementation files in its File Structure and tasks, so the test says it is the plan *as approved*, and the manifest lists it, which is the "agy input holds no implementation file" check. For release notes the inputs would be the issue body, the changelog fragment and the pull request's number and title, not `close.md`.

**Options:** derived inputs, guard unchanged (recommended) · relax the guard for a named list of dossier files (say which; I would want a separate issue for it) · no preference.

**Answer:**
Go with your picks (engineer, 2026-12-09, in the session). Derived inputs, guard unchanged (recommended option).

### Q4 — How does the context map learn about a second repository?

**Why it matters:** the config has no key for one, so a project that names a second repository needs a new input. A new config key means `lib/config-keys.tsv`, the `lib/env.sh` header, `docs/configuration.md`, `review.sh` validation and tests; naming paths on the invocation means none of that, but nothing is remembered between runs.

**Options:**
- **Paths in the words**: `agy map ../other-repo`. Nothing to register; each extra path must be a git repository whose committed tree codeo exports, as `repoContext` does, and the manifest lists each with its file and byte counts. The engineer types the paths each time.
- **A key** `review.agy.mapRepos` (a list of local paths) that names the repositories available; it never turns the role on, only `agy map` does. Listed in the manifest like the other. (recommended when a project has the same siblings every time)
- **Both**: the key as the default, paths in the words as an override.

Either way the map reads committed trees only (the existing `repoContext` copy: no `.codeo/`, no symlinks, no dossier-named files), and it is the engineer's call to name a repository, because it goes to Google.

**Answer:**
Go with your picks (engineer, 2026-12-09, in the session). A key, `review.agy.mapRepos` (a list of local paths), that never turns the role on (my reading of the recommendation in the question; a path in the words as an override is not built).

### Q5 — Keep the release-note role, or drop it?

**Why it matters:** the issue marks it "optional, last" and says that dropping it in planning needs the decision recorded in the issue. Claude already writes `changelog.d/<N>.md` per issue, so a draft adds the least, and with Q3's derived inputs its source would be those same fragments. Keeping it adds a point, a prompt, a `close` skill change, a rule, docs and tests. Dropping it leaves the other two roles in one plan with a smaller change to `close` (none).

**Options:** drop it, and I post the decision on the issue at the hand-off (recommended) · keep it, in the same PR · keep it, as a separate follow-up issue filed with `/codeo:issue`.

**Answer:**
Go with your picks (engineer, 2026-12-09, in the session). Drop it. The decision is posted on the issue at the hand-off.

### Q6 — One pull request, or one per role?

**Why it matters:** all roles share the new `review.sh` machinery (points with their own schema and prompt), so a split puts that shared change in the first PR and leaves the later ones depending on it. Each host skill edit takes its exclusive `skill:<name>` lease, so splitting also frees `skill:implement` and `skill:close` for other workflows sooner. One PR is one review and one set of doc and inventory pin updates.

**Options:** one plan, one PR, tasks ordered shared machinery → context map → spec tests (recommended: the roles are small once the machinery exists, and the docs change together) · one plan, executed as two PRs (machinery with the context map, then the spec tests) · a separate plan per role.

**Answer:**
Go with your picks (engineer, 2026-12-09, in the session). One plan, one PR, tasks ordered shared machinery, then context map, then spec tests (recommended option).

### Q7 — #322 overlaps on `scripts/review.sh` and four more paths: proceed, sequence after it, or re-scope?

**Why it matters:** #322 (`docs/322-add-user-facing-github-wiki`, kbajpai, at `init`, plan pushed) adds a `pages` review point to `scripts/review.sh` with its own schema and prompt (`lib/wiki/pages.schema.json`, `tests/fixtures/agy/pages-sample.json`). This plan's Task 1 makes the same change for `map` and `tests`: a per-point schema and prompt, an answer check per point, and a new stub mode. Both edit the point `case`, the argument list and `stub-agy.sh`, so whichever merges second rebases over the other's design, and two ways of choosing a schema per point would be a defect.
Overlap printed by `overlap.sh`: `glob:scripts/review.sh`, `glob:lib/config-keys.tsv`, `glob:lib/env.sh`, `glob:docs/configuration.md`, `glob:docs/review-engine.md`, `glob:docs/skills.md`, `glob:docs/skills-inventory.md`, `glob:tests/agy-cue.test.sh`, `glob:tests/agy-fixtures.test.sh`, `glob:tests/fixtures/agy/README.md`, `glob:tests/fixtures/agy/stub-agy.sh`, `glob:tests/fixtures/skills-inventory.rules.sha256`. No `exclusive` overlap: #322 holds `skill:close` and `skill:wiki`, this plan `skill:init` and `skill:implement`. (The inventory pin file conflicts on a rebase only when both add rules in the same skill.)
**Recommendation:** sequence after #322, then re-plan Task 1 on its per-point mechanism instead of building a second one. If you would rather not wait, proceed and coordinate, with Task 1 first and #322 rebasing onto it.
**Options:** sequence after #322 (recommended) · proceed and coordinate (say who rebases) · re-scope.

**Answer:**
Go with your picks (engineer, 2026-12-09, in the session). Sequence after #322 (recommended option).

### Q8 — #325 overlaps on `docs/review-engine.md` and the agy fixtures: proceed, sequence after it, or re-scope?

**Why it matters:** #325 (`feat/325-decide-prove-real-read-only`, kbajpai, at `init`, waiting on its own plan Q7) is the read-only boundary research. It edits `docs/review-engine.md` (Limits) and adds fixtures under `tests/fixtures/agy/`, with `tests/agy-fixtures.test.sh` and `tests/review-docs.test.sh`. This plan adds a section to the same page and its own fixtures and checks. The edits are in different sections, so the risk is a text conflict, not a design clash; no code overlaps.
Overlap printed by `overlap.sh`: `glob:docs/review-engine.md`, `glob:tests/agy-fixtures.test.sh`, `glob:tests/fixtures/agy/**`, `glob:tests/review-docs.test.sh`.
**Recommendation:** proceed and coordinate: whichever branch is behind rebases, and this plan's documentation task (Task 7) is done last.
**Options:** proceed and coordinate (recommended) · sequence after #325 · re-scope.

**Answer:**
Go with your picks (engineer, 2026-12-09, in the session). Proceed and coordinate (recommended option).

### Q9 — #322 also overlaps on its two agy fixtures: does Q7's answer cover them?

**Why it matters:** `overlap.sh` found three more paths after Q7 and Q8 were raised, each under this plan's `tests/fixtures/agy/**` glob, and it drops a pair as raised only when a question names it. Printed for #322 (`docs/322-add-user-facing-github-wiki`, kbajpai, at `init`): `glob:tests/fixtures/agy/pages-sample.json` and `glob:tests/fixtures/agy/pages-spike.txt`. They are #322's own new files; this plan adds `map-sample.json`, `tests-sample.json`, `shapes.sh` and `shapes-result.txt` beside them, so only `tests/fixtures/agy/README.md` (a row each) can conflict.
**Recommendation:** it is covered: sequence after #322, as Q7 decided.
**Options:** covered by Q7, sequence after #322 (recommended) · proceed and coordinate · re-scope.

**Answer:**
Go with your picks (engineer, 2026-12-09, in the session). Covered by Q7: sequence after #322 (recommended option).

### Q10 — #325 also overlaps on `tests/fixtures/agy/README.md`: does Q8's answer cover it?

**Why it matters:** the same reason as Q9. Printed for #325 (`feat/325-decide-prove-real-read-only`, kbajpai, at `init`): `glob:tests/fixtures/agy/README.md`. Both branches add rows to its table, which is a text conflict resolved by keeping both rows.
**Recommendation:** it is covered: proceed and coordinate, as Q8 decided.
**Options:** covered by Q8, proceed and coordinate (recommended) · sequence after #325 · re-scope.

**Answer:**
Go with your picks (engineer, 2026-12-09, in the session). Covered by Q8: proceed and coordinate (recommended option).

## Notes

- 2026-12-09 — exploration only; no spike run yet. agy 1.5.27 is installed and signed in here (`review.sh status`), so a throwaway spike that checks agy will answer with the new structured shapes can be a plan task instead of a question.
- Calls made without a question; object under any answer if one is wrong. **No `review.agy.<role>` mode keys:** the cue is the engineer's words only, so no key turns a role on. **Every call stays `--mode plan`** and prints the manifest first, as `review.sh` does now; failures reuse the six named causes and exit codes unchanged and never fail the calling skill. **Spec-test landing:** agy names relative paths, codeo rejects any absolute path, `..`, a path outside the suite's configured test paths or an existing file, writes the rest into its own scratch directory, shows the diff, and copies only after the engineer says yes. **The context map** lands in `init.md` as its own `## Context map` section marked `(agy, editable)`; `dossier-check.sh` does not reject an extra section.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-09-agy-context-map-spec-tests-326.md`, approved 2026-12-09, left unstaged |
| Shape | an executable plan under `docs/plans/` (eight tasks); the reference page it changes is `docs/review-engine.md`, so no separate spec |

**Decisions.** agy hands every result back as text and stays in `--mode plan` (Q1), so the spec-test role does not wait for #325. `agy map` at `/codeo:init` and `agy tests` at `/codeo:implement` are the only cues; any other agy wording there still prints the refusal line (Q2). The dossier guard is unchanged: the spec-test inputs are copies outside the repository (the issue's criteria, the approved plan, a conventions file), and `review.sh` refuses any input inside the repository for `tests` (Q3). A new key `review.agy.mapRepos` names the further repositories a map reads and never turns the role on (Q4). The release-note role is dropped, and the decision is posted on the issue (Q5). One plan, one PR (Q6). Sequenced after #322, whose `pages` point Task 1 reuses (Q7, Q9); beside #325, documentation last (Q8, Q10).

**Options rejected.** agy writing into a scratch area (waits for #325); tests under `/codeo:plan`; relaxing the dossier guard; paths typed in the cue words; keeping release notes here or as a follow-up; one PR or plan per role; building a second per-point schema mechanism beside #322's.

**Documentation the plan changes.** `docs/review-engine.md`, `docs/skills.md` (init, implement), `docs/skills-inventory.md`, `docs/configuration.md`, `docs/dossier.md`, and `changelog.d/326.md`.

**Intake questions resolved here.** Whether the spec-test role needs a writable scratch area (no: text hand-back, codeo's own staging), which host skill it runs under (`/codeo:implement`), and whether release notes are kept (no).

**Leases.** `skill:init` and `skill:implement` are held for #326.

### Footprint

```
files:      scripts/review.sh, scripts/spec-tests.sh, lib/review/**, lib/config-keys.tsv, lib/env.sh, skills/init/SKILL.md, skills/implement/SKILL.md, docs/review-engine.md, docs/skills.md, docs/skills-inventory.md, docs/configuration.md, docs/dossier.md, docs/plans/2026-12-09-agy-context-map-spec-tests-326.md, tests/review.test.sh, tests/spec-tests.test.sh, tests/agy-roles.test.sh, tests/agy-cue.test.sh, tests/agy-fixtures.test.sh, tests/dossier-check.test.sh, tests/init-skill.test.sh, tests/implement-skill.test.sh, tests/review-docs.test.sh, tests/fixtures/agy/**, tests/fixtures/skills-inventory.rules.sha256, changelog.d/326.md
wiki:       none
exclusive:  skill:init, skill:implement
sequenced:  after #322 — both add a review.sh point with its own schema and prompt, so this plan reuses #322's mechanism (Q7, Q9); beside #325 — docs/review-engine.md and the agy fixtures, whichever branch is behind rebases, documentation last (Q8, Q10)
```

## Log

- 2026-12-09 — Q1-Q6 raised · cost: codeo 1.1.0 · 3m · fable-5-2 93k in + 647k cached / 5k out · sonnet-5-5 100k in + 1.1M cached / 16k out
- 2026-12-09 — Q1-Q6 answered; plan drafted for review · cost: codeo 1.1.0
- 2026-12-09 — plan approved; overlap with #322 and #325 raised as Q7-Q8 · cost: codeo 1.1.0 · 34m · sonnet-5-5 58k in + 2M cached / 32k out
- 2026-12-09 — Q7-Q8 answered; further overlap paths raised as Q9-Q10 · cost: codeo 1.1.0
- 2026-12-09 — planned: docs/plans/2026-12-09-agy-context-map-spec-tests-326.md · cost: codeo 1.1.0 · 131m · sonnet-5-5 72k in + 3.9M cached / 44k out
