# Issue #261 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/261 |
| Branch | `docs/261-make-readme-short-landing-page` |
| Updated | 2026-12-01 |

## Where this stands

Round 1. Q1-Q7 are answered, the plan is approved and written to `docs/plans/2026-12-01-readme-landing-page-261.md` (unstaged), both leases are held and the footprint is in `## Outcome`. The next step is `/codeo:implement`, once #259 and #265 have merged.

What the survey found that shapes the questions:

- Troubleshooting (173 lines) and Configuration (88 lines) are only about a third of the README. Under 200 lines needs Installing, Setting a project up (with Adopting containers, 148 lines), Your first workflow, Updating and Uninstalling to leave too.
- The anchors other files use are less scary than they look. In-repo links into the root README name only six `##`/`###` slugs: `#installing`, `#requirements`, `#your-first-workflow`, `#setting-a-project-up`, `#configuration`, `#adopting-codeo-with-containers` (from `docs/quickstart.md`, `docs/home-checkout.md`, `docs/container-templates.md`, `CONTRIBUTING.md`, `.devcontainer/README.md`). The six `.devcontainer/README.md#…` and `.sbx/README.md#…` anchors you may have seen belong to those sub-READMEs and do not move. No script, skill, hook or template names a README section.
- The tests are the real cost. `tests/readme.test.sh` pins the 13 headings in order, the Configuration table (against the config key list), the Troubleshooting entries, Setting a project up and Adopting codeo, and `](docs/quickstart.md)` appearing exactly twice. `tests/install.test.sh` pins the install transcripts and the first JSON block, and requires 13 headings and at least 8 install blocks across README and `docs/updating.md`. Five more tests pin single phrases (`meta-skill`, `cleanup-skill`, `init`, `close-removal`, `quickstart`, `sandbox`). Every one is repointed at the page the text moves to, with the assertion unchanged, so that "the moved sections are complete" is checked by the existing tests rather than by me.
- Link checking exists only for five hard-coded pages (`readme.test.sh` L93-96) and checks anchors there only. `docs/handoff.md`, `docs/skills.md`, `docs/dossier.md`, `CONTRIBUTING.md` and both sub-READMEs are never checked. `.devcontainer/README.md:18` already points at a README heading that does not exist, and `:296` points at `#adopting-codeo-with-containers`, which no test would catch moving.
- `codeo update`'s output is quoted nowhere in the README today (only prose at the `## Updating` section), and #260 has not started (no branch, nothing in flight). Its output cannot be shown until it exists.

## Questions

### Q1 — How far does the move go?

**Why it matters:** it sets the file list for the whole plan. The issue names Troubleshooting and Configuration, but those two alone leave about 530 lines, so "under about 200 lines" cannot be met by moving them only.

**Options:**

- **A. Move every long section, verbatim, to its own page under `docs/` (my recommendation).** Configuration to `docs/configuration.md`; Troubleshooting to `docs/troubleshooting.md`; Requirements and Installing to `docs/installing.md`; Setting a project up, Running on the host and Adopting codeo with containers to `docs/setting-up.md`; Your first workflow to `docs/first-workflow.md`; the Updating section (with its `codeo update` paragraph) to `docs/updating.md`, which already exists and the README already links; Uninstalling to `docs/uninstalling.md`. The text moves unchanged, as the issue's out-of-scope line requires; each new page gets a one-line intro, a back link to the README and, where it is long, `<details>` blocks (Q3).
- **B. Move only Troubleshooting and Configuration, and trim the rest in place.** Trimming is rewriting content, which the issue puts out of scope, and the README would still not reach 200 lines without cutting the install transcripts and the first-workflow steps.
- **C. As A, but fold Uninstalling into `docs/updating.md`** instead of a page of its own: one page fewer, but `updating.md` is titled for updating, replacing and restoring and would grow a topic it was not written for.

**Answer:**
A. Move every long section verbatim to its own page under `docs/`, as listed in the option (the engineer: "Go with your picks").

### Q2 — What stays in the README, and what does it show?

**Why it matters:** this is the design of the landing page, and the criteria say only "short, attractive, diagram renders".

Proposed shape, about 110-130 lines, which you can correct line by line:

```
# codeo                       one-line tagline
[ci badge] [release badge]
what it is, in two sentences (keeps: unrelated to SYSGO's CODEO IDE and GoCodeo)

## How it works               a Mermaid flowchart of the six steps, each node labelled
                              with its dossier file; the qc→implement and close→implement
                              send-back edges; "merged → archived in .codeo/done/N"
## Quick start                one install command and a numbered list of 6 lines:
                              install · restart · /codeo:setup · /codeo:doctor ·
                              /codeo:issue · the six steps
## Documentation              one table: Install · Set a project up · First workflow ·
                              Configuration · Troubleshooting · Update · Uninstall · Quick
                              start for the host command · every existing docs/ page
## The skills                 the nine-row skills table, as it is today
## Contributing               the two sentences, as they are today
```

My calls inside it: the badges are the `ci` workflow status and the latest release tag; the diagram is simpler than the one at README line 326 (which moves to `docs/first-workflow.md` with the steps) so that it reads at a glance; the requirements line (bash 4.3, `jq`, `git`, `gh`, `claude`) stays as one sentence above the install command because the install command fails without them.

**Options:** approve as drawn · change which sections stay · different badges or no badges.

**Answer:**
Approve as drawn, with the badges, diagram and sections proposed (the engineer: "Go with your picks").

### Q3 — Which long lists become collapsible, and how?

**Why it matters:** the issue asks for "collapsible sections for long lists" and the tests read these pages with awk helpers (`section`, `subsection`, `entry`) that find text by `##`, `###` and `**lead.**` lines.

**Options:**

- **A. Keep every `##`/`###` heading and bold lead outside a `<details>`, and wrap what follows the heading in it (my recommendation):** the Configuration table's five groups (a `<summary>` naming the group), the three Troubleshooting groups' entries, the install transcripts and the 25-line `codeo-init.sh` output block. The headings stay visible and linkable, the helpers keep finding them, and nothing needs a different slug. GitHub renders Markdown inside `<details>` when blank lines surround it; the plan's link check treats the tags as plain text.
- **B. Wrap each entry or table row individually:** more clicks, and a bold lead inside a `<summary>` is not found by `entry`.
- **C. No collapsing in Troubleshooting** (readers search it by Ctrl-F, which does not open a closed `<details>`); collapse Configuration and the transcripts only.

**Answer:**
A. Headings and bold leads stay outside `<details>`; the content under them is wrapped (the engineer: "Go with your picks").

### Q4 — What happens to the old anchors, and what does the link check cover?

**Why it matters:** "keep every inbound anchor working" has an inside and an outside. Inside the repo I can retarget every link and the check proves it. Outside it (GitHub issues, closed PRs, blog posts, a teammate's bookmark) a link like `README.md#configuration` can only land somewhere sensible if the README keeps something at that slug.

**Options:**

- **A. Retarget every in-repo link to the page the text moved to, and leave the old README slugs to dangle outside.** Smallest README; a bookmark to `#troubleshooting` lands on the top of the page.
- **B. As A, plus an invisible `<a id="installing"></a>` shim at the right place in the README for each old `##` slug (`installing`, `requirements`, `setting-a-project-up`, `your-first-workflow`, `configuration`, `troubleshooting`, `updating`, `uninstalling`) (my recommendation).** Each shim sits in the README's section that now links to the moved page (the Documentation table row), so an outside link lands next to the way to the content. The `###` slugs inside moved sections (`#adopting-codeo-with-containers`, `#checks-from-codeodoctor`, …) are not shimmed; they move with their text, and the in-repo links to them are retargeted.
- **C. Keep all 13 `##` headings in the README as two-line sections that link out.** Every old `##` slug works without shims, the 13-heading tests would barely change, but the README becomes an index of 13 stubs rather than a landing page.

The link check is a new `tests/links.test.sh`, and I need your call on its reach too. My recommendation: every tracked `*.md` outside `docs/plans/`, `.codeo/`, `tests/fixtures/` and `examples/` (historical plans and archived dossiers link to things that have since moved on purpose); it checks that each relative link's file exists and each `#anchor` is a heading slug of the target, an explicit `<a id>`, or an `id` in a `<details>`'s heading, using the slug function `readme.test.sh` already has. Its own self-check includes a deliberately broken link, as `readme.test.sh`'s `slugs` does. It fails today on `.devcontainer/README.md:18` (a heading that does not exist); I fix that link to `docs/home-checkout.md` in the same change, since a link check that starts red helps nobody.

**Options for the check:** that reach (recommended) · only the pages this change touches · as recommended but also `docs/plans/**` (it will fail on old plans, which I would not edit).

**Answer:**
B, with the link check reaching every tracked `*.md` outside `docs/plans/`, `.codeo/`, `tests/fixtures/` and `examples/` (the engineer: "Go with your picks").

### Q5 — #259 also edits the README. Proceed, sequence after it, or re-scope?

**Why it matters:** `#259`, branch `fix/259-doctor-s-containers-check-cannot`, assigned to kbajpai, is at `init (working)` with its plan questions Q1-Q3 open and no footprint yet. Its own plan names `README.md` (the `containers` entry under Troubleshooting) as a page it changes, and `docs/container-templates.md`, `docs/skills.md`, `docs/updating.md`, `docs/release-checklist.md` and `CONTRIBUTING.md`. This plan moves that README entry to `docs/troubleshooting.md`, so whichever lands second has to redo its edit by hand: git cannot carry a change to a paragraph into the file it moved to. Overlap: `README.md` (and `docs/updating.md`, which Q1 also edits). `inflight.sh` shows #259 `changed: none`, so there is nothing to diff yet; `overlap.sh` runs again at the footprint step and will raise anything else it finds.

**Options:**

- **A. Sequence after #259 (my recommendation).** This plan is written now; `/codeo:implement` starts once #259 has merged. #259's README edit is one paragraph; redoing it in the new place is small, whereas moving 700 lines and then asking #259 to find its paragraph is not. The `sequenced:` line reads `after #259 — both edit the README's containers entry (Q5)`.
- **B. Proceed and coordinate.** Both run now; #259 is told its README edit will have to follow the move into `docs/troubleshooting.md`. Whoever merges second rebases.
- **C. Re-scope:** leave Troubleshooting's `containers` entry in the README until #259 merges. It keeps one anchor in the README and breaks the "moved sections are complete" criterion.

**Answer:**
A. Sequence after #259 (the engineer: "Go with your picks").

### Q6 — #259's plan is written; its footprint overlaps this one in five files. Still sequence after it?

**Why it matters:** Q5 was raised from #259's plan notes, before it had a footprint. `overlap.sh` now reads #259's pushed footprint and prints five overlaps, which it counts as new because Q5 did not quote them as printed: `glob:README.md`, `glob:docs/updating.md`, `glob:docs/container-templates.md`, `glob:docs/skills.md` and `glob:CONTRIBUTING.md`. #259 is `#259`, branch `fix/259-doctor-s-containers-check-cannot`, assigned to kbajpai, at step `plan`, and it now waits on `/codeo:implement`; its plan is `docs/plans/2026-12-01-container-template-stamps-259.md`. Of the five, `README.md` and `docs/updating.md` are the ones this plan moves text out of and into, so a conflict there is the expensive kind; `docs/skills.md` and `CONTRIBUTING.md` get small link and paragraph edits from this plan; `docs/container-templates.md` gets link retargets. There is no `exclusive:` overlap (#259 lists `none`; this plan's `skill:meta` and `skill:cleanup` are not held by it). #265 (`feat/265-add-release-script-that-bumps`, kbajpai, step `init`) has no footprint yet; `overlap.sh` printed nothing for it, and if it edits `docs/release-checklist.md` this plan also edits that page, so it will be compared again when it plans.

**Options:** *sequence after #259* (my recommendation; it is the answer to Q5 and covers all five, since `/codeo:implement` for this issue starts only after #259 merges and its edits are then part of what moves) · *proceed and coordinate* · *re-scope* (leave the five pages alone and move only text that #259 does not touch, which fails the criteria that the README shrink and moves be complete).

**Answer:**
A. Sequence after #259, covering all five overlaps (the engineer: "Go with your picks").

### Q7 — #265 (the release script) overlaps this plan, and its script would edit lines this plan moves. Sequence after it too?

**Why it matters:** `overlap.sh` prints two new lines for `#265`, branch `feat/265-add-release-script-that-bumps`, assigned to kbajpai, at step `init`, now waiting on `/codeo:plan`: `glob:docs/release-checklist.md` and `glob:tests/install.test.sh`. Its footprint also lists `README.md`, `docs/updating.md` and `CONTRIBUTING.md`, which this plan also changes (Q6 already settles those against #259). The overlap that matters is not the file list. `docs/release-checklist.md` tells the engineer to move, at each release, the README's `--version` example and the left side of the `codeo vA -> vB` replace line, and a release script that does it for them will name `README.md` lines. This plan moves those lines to `docs/installing.md` and `docs/updating.md` and rewrites the checklist step to match, and `tests/install.test.sh` pins the README's install transcripts, which this plan repoints. Whichever of the two lands second has to redo its edits against the other's. #265 itself is `beside #259`, so a chain is possible; there is no `exclusive:` overlap.

**Options:** *sequence after #265* (my recommendation: its script is built around the README's current text, and it is the smaller change to land first, after which this plan moves the lines the script edits and repoints the script's target and its test in the same tasks) · *proceed and coordinate* (this plan lands first or alongside; #265's plan then targets `docs/installing.md` and `docs/updating.md` from the start, which needs a comment on #265 now) · *re-scope* (leave `docs/release-checklist.md` and the `--version` and replace lines in the README, which breaks the criterion that the README shrinks).

**Answer:**
A. Sequence after #265 (the engineer: "Go with your picks then plan").

## Notes

Calls I am making unless you say otherwise (each follows from the issue, the survey or what the code does today):

- One pull request. The diff is mostly moved text, which a reviewer follows with `git diff --color-moved`, and splitting it would leave the repo with half the README moved and a test list that mixes both states.
- `#260`: the README and the new pages do not quote `codeo update`'s output. `docs/updating.md` gets the moved `codeo update` paragraph unchanged, and #260, which already lists "update the README, `docs/updating.md` and the man page" as a requirement, changes it there. I add a comment on #260 saying the README no longer holds update text. This is the one acceptance-adjacent line in the issue ("show the new `codeo update` output") that cannot be met before #260 exists; I need you to confirm it (it is not among the four acceptance criteria). If you would rather #261 wait for #260, say so and Q5 gains a second overlap.
- Tests are repointed, not weakened: every assertion in `readme.test.sh`, `install.test.sh`, `meta-skill.test.sh`, `cleanup-skill.test.sh`, `init.test.sh`, `quickstart.test.sh`, `close-removal.test.sh` and `sandbox.test.sh` that reads moved text reads the new page with the same pattern. Absence checks (`powershell`, `fetches the five host scripts`, `never macOS`, `Claim line`, `23 written`) cover the new pages too, so moved text does not escape them. The `pages` array in `readme.test.sh` gains the new pages, which also puts them under its path, command and link checks. New README heading list replaces the 13-heading pin in `readme.test.sh` and `install.test.sh`.
- Install blocks: `install.test.sh` requires at least 8 install transcripts across README and `docs/updating.md`; it is changed to read `docs/installing.md` and `docs/updating.md`, with the minimum unchanged.
- `docs/release-checklist.md` lines 75 and 79 tell the engineer to edit `README.md`'s `--version` example and the `codeo vA -> vB` replace line at each release; those lines move to `docs/installing.md` and `docs/updating.md`, so the checklist is updated to name them.
- Documentation pages moved by this change: all of the above, plus the links in `docs/quickstart.md`, `docs/home-checkout.md`, `docs/container-templates.md`, `CONTRIBUTING.md` and `.devcontainer/README.md`. No skill file changes, but two tests match the configured `skill` resource glob `tests/*-skill.test.sh` and are edited (`tests/meta-skill.test.sh`, `tests/cleanup-skill.test.sh`), so the footprint's `exclusive:` is `skill:meta, skill:cleanup`; this corrects an earlier line here that said `none`. The #260 line above is confirmed by the same answer.
- `changelog.d/261.md` is added (a documentation change with no behaviour or schema effect, `Safe to bump mid-workflow: yes`).
- This lock's `host` is `container`, so no task runs on the engineer's host and no shell question is needed. There is no shared environment (`environment.resource` unset) and no `invariants` document, so there are no lease markers and no invariant check.
- Test proof per task is `bash tests/run.sh <pattern>` for the file the task repoints (the suite has no single-test filter), and `bash tests/run.sh` at the end.
- `engineering:system-design` and `engineering:architecture` are not used: nothing here is a new component or a technology choice.




## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-01-readme-landing-page-261.md` (left unstaged for review) |
| Shape | A plan under `docs/plans/`; no separate reference doc, since nothing here is a standing decision, only a move of existing text |

**Decisions.**
- Move every long README section verbatim to its own page: `docs/installing.md`, `docs/setting-up.md`, `docs/first-workflow.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/uninstalling.md`, and the Updating text into `docs/updating.md` (Q1). Only heading levels, link targets and `<details>` wrappers change.
- README becomes about 120 lines: tagline, CI and release badges, a Mermaid diagram of the six steps, one install command, a 6-line quick start, a docs table, the skills table and Contributing (Q2).
- `<details>` wraps the content under headings and bold leads, never the headings (Q3): the five configuration groups, the three troubleshooting groups, the install transcripts and the wizard output.
- In-repo links are retargeted; the README keeps invisible `<a id>` anchors for the eleven old `##` slugs; a new `tests/links.test.sh` checks every live `*.md` outside `docs/plans/`, `.codeo/`, `tests/fixtures/` and `examples/` (Q4).
- Tests that pin README text are repointed at the new pages with the assertion unchanged; the 13-heading pin becomes the five new headings; absence checks widen to the new pages.
- `/codeo:implement` starts only after #259 and #265 have merged (Q5-Q7); Task 0 re-reads the README as it then stands, and Tasks 4 and 8 retarget #265's script and test.

**Options rejected.** Moving only Troubleshooting and Configuration and trimming the rest (rewrites content, cannot reach 200 lines); folding Uninstalling into `docs/updating.md`; wrapping each entry in its own `<details>`; shimless anchors; keeping all 13 `##` headings as stubs; proceeding alongside #259 or #265; leaving `containers` in the README (Q1, Q3, Q4, Q5-Q7).

**Documentation pages the plan changes.** The six new pages, `README.md`, `docs/updating.md`, `docs/skills.md`, `docs/quickstart.md`, `docs/home-checkout.md`, `docs/container-templates.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `.devcontainer/README.md`.

**Intake questions resolved here.** What stays in the README and what the diagram shows (Q2). #260's `codeo update` output is not shown: the paragraph moves into `docs/updating.md` for #260 to change, and the plan's last task comments on #260.

**Leases held.** `skill:meta` and `skill:cleanup` (two tests matching `tests/*-skill.test.sh` are edited). `/codeo:close` releases them.

### Footprint

```
files:      README.md, docs/installing.md, docs/setting-up.md, docs/first-workflow.md, docs/configuration.md, docs/troubleshooting.md, docs/uninstalling.md, docs/updating.md, docs/skills.md, docs/quickstart.md, docs/home-checkout.md, docs/container-templates.md, docs/release-checklist.md, CONTRIBUTING.md, .devcontainer/README.md, tests/links.test.sh, tests/readme.test.sh, tests/install.test.sh, tests/meta-skill.test.sh, tests/cleanup-skill.test.sh, tests/init.test.sh, tests/close-removal.test.sh, tests/quickstart.test.sh, changelog.d/261.md, docs/plans/2026-12-01-readme-landing-page-261.md
wiki:       none
exclusive:  skill:meta, skill:cleanup
sequenced:  after #259 — both edit the README's containers entry (Q5); after #259 — its footprint also covers docs/updating.md, docs/container-templates.md, docs/skills.md and CONTRIBUTING.md (Q6); after #265 — its release script edits the README lines this plan moves, and its footprint covers docs/release-checklist.md, tests/install.test.sh and the same pages (Q7)
```

## Log

- 2026-12-01 — Q1-Q5 raised · cost: unavailable
- 2026-12-01 — planned: docs/plans/2026-12-01-readme-landing-page-261.md · cost: codeo 1.0.14 · 46m · fable-5-2 107k in + 617k cached / 7k out · sonnet-5-5 280k in + 5.3M cached / 70k out
