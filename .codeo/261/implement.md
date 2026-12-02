# Issue #261 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/261 |
| Branch | `docs/261-make-readme-short-landing-page` |
| Updated | 2026-12-02 |

## Where this stands

Round 1 is built and handed to `/codeo:qc`. Tasks 0-9 are done, the build passes, and nothing here is open. #265 had not merged, so its release script is not on this tree.

## Questions

### Q1 — #259 changes `.devcontainer/README.md`, which this plan also edits

**Why it matters:** `overlap.sh` printed `259	.devcontainer/README.md`. #259 (branch `fix/259-doctor-s-containers-check-cannot`, assignee kbajpai, step implement, waiting on `/codeo:qc`) has already changed that file, and this plan's Task 8 retargets its README links. Its footprint does not list the file, so Q5-Q7 in `plan.md` did not cover it. Whichever merges second has to redo or merge the other's edits to that page.

**Options:** proceed and coordinate · sequence after #259 · re-scope.

**Answer:**
Proceed and coordinate (my pick, on the engineer's "Go with your picks"). The plan edits only link targets in `.devcontainer/README.md`, so a later merge with #259 is a small conflict; resolve it when whichever branch lands second syncs the base.

## Notes

## Outcome

Round 1 — plan `docs/plans/2026-12-01-readme-landing-page-261.md`, built on `docs/261-make-readme-short-landing-page`.

**Built (Tasks 0-9, all complete):**

- `README.md` is a 76-line landing page: tagline, badges, a Mermaid diagram of the six steps, one install command, a 6-line quick start, a documentation table and the skills table. Invisible `<a id>` shims keep the eleven old section anchors resolving.
- New pages: `docs/installing.md`, `docs/setting-up.md`, `docs/first-workflow.md`, `docs/configuration.md` (table in five `<details>` groups), `docs/troubleshooting.md` (three `<details>` groups, 26 entries), `docs/uninstalling.md`. `docs/updating.md` gained the `superpowers is left alone` paragraph and a `## Updating the codeo host command` section; `docs/skills.md` gained its introduction paragraph.
- `tests/links.test.sh` is new: it checks every file link and anchor in the live Markdown, including `<a id>` shims. The tests that pinned README text read the new pages instead, with the assertions unchanged; absence checks cover README.md and the pages, and no minimum was lowered.
- Inbound links retargeted in `docs/quickstart.md`, `docs/home-checkout.md`, `docs/container-templates.md`, `docs/updating.md`, `docs/release-checklist.md`, `CONTRIBUTING.md` and `.devcontainer/README.md`. `changelog.d/261.md` added; a comment is posted on #260 saying `codeo update` text now lives only in `docs/updating.md`.

**Documentation pages changed:** the six new pages above, `docs/updating.md`, `docs/skills.md`, `docs/quickstart.md`, `docs/home-checkout.md`, `docs/container-templates.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `.devcontainer/README.md`.

**Build:** the `shell` suite's build command (`true`) exits 0. No shared environment is configured, so there was no lease or deploy.

**Base branch:** `sync-main.sh` merged #259 (3e45139). It also changed `README.md`, `.devcontainer/README.md`, `CONTRIBUTING.md`, `docs/container-templates.md`, `docs/skills.md` and `docs/updating.md`; every moved text was taken from the tree as it stood after that merge, including the `containers` Troubleshooting entry. Q1 (overlap with #259 on `.devcontainer/README.md`) was answered: proceed and coordinate.

**Deviations from the plan:**

- #265 had not merged. `tools/release.sh` and `tests/release.test.sh` are not on this tree, so Task 0/4/8's repointing of the release script was skipped; #265 must repoint them to `docs/installing.md` and `docs/updating.md` after it merges.
- The plan's slug map sent `#quick-start-for-the-host-command` to `quickstart.md`, which has no such heading (it was a README-only heading). The link goes to plain `quickstart.md`.
- Troubleshooting entries sit inside one `<details>` per group, so their bold leads are inside it. This follows Q3's own list; the plan's generic "leads outside" line contradicts it. If wrong: re-wrap per entry.
- Old README Updating paragraphs (old lines 681, 696, 700) and the long `/codeo:doctor` sentence (old line 770) are not copied verbatim: `docs/installing.md`, `docs/updating.md` and `docs/skills.md` already hold fuller equivalents, and the plan forbids copying a paragraph a page already holds. If wrong: paste them into `docs/updating.md`.
- Two edits beyond the brief's list, both link retargets: `docs/release-checklist.md` (installer transcripts now named at `docs/installing.md`) and `.devcontainer/README.md` ("top-level README.md shows the table" now links `docs/home-checkout.md`). `bash scripts/containers.sh --check` exits 0.
- `changelog.d/261.md` uses `Config schema: none`, matching 256 and 259, where the plan wrote "unchanged".
- The `superpowers is left alone` sentence is now on `docs/updating.md` twice (the `readme.test.sh` pin needs the one-line form).

**Left for the engineer:** open the README and `docs/first-workflow.md` on GitHub and confirm both Mermaid diagrams and the `<details>` blocks render (no renderer runs in the suite). `docs/dev-environment-sbx-evaluation.md` line 79 still says "the README's documented flow"; it is a dated record and was left alone.

**Checked before the hand-off:** `bash tests/run.sh` exits 0, `wc -l < README.md` is 76, `bash scripts/containers.sh --check` exits 0, and the whole-branch review found nothing Critical or Important.

## Log

- 2026-12-02 — Q1 raised · cost: unavailable
- 2026-12-02 — round 1: Q1 answered, plan committed, Tasks 0-9 built and reviewed · cost: codeo 1.0.14 · 102m · sonnet-5-5 937k in + 24.1M cached / 139k out
