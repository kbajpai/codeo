# Issue #302 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/302 |
| Branch | `docs/302-make-codeo-issue-add-how` |
| Updated | 2026-12-08 |

## Where this stands

Round 1 done. Q1-Q3 answered, the plan is approved and written (unstaged) at `docs/plans/2026-12-08-issue-start-section-302.md`, the `skill:issue` lease is held, and `## Outcome` is written. Next: review and commit the plan, then `/codeo:implement`.

## Questions

### Q1 — How should the real number get into the section: file the issue with the section already in it and fix the number with one edit, or file without it and add it afterwards?

**Why it matters:** the number exists only once GitHub has created the issue, and the issue leaves the way to the plan. Guessing the next number before filing is a race with every other filer, and wording the section without a number fails the first acceptance criterion, so both are rejected; one edit after filing (`PATCH repos/<owner>/<name>/issues/<N>`, plain REST, so it works in a web session too) is the only sound way. What is left is what the issue holds between the two calls and after a failed edit, and what GitHub's notification e-mail (sent at creation, never re-sent on an edit) carries.
**Options:**
- **File with the section in place, placeholder `<N>`, then edit once (recommended).** The body the engineer approves at the review gate already shows the section, with `<N>` where the number goes. It is filed like that, and one edit replaces the section with the same text carrying the real number. If the edit fails, the issue still has a readable section, the report says the number was not filled in and names the one command that retries it, and the filing does not fail (as for a failed board move). The e-mail carries the section with `<N>`.
- **File without the section, then add it with one edit.** The first body is exactly today's. A failed edit leaves an issue with no section at all, and the e-mail never shows one. Slightly simpler: the section is inserted once instead of twice.

**Answer:**
File with the section in place, `<N>` as placeholder, then edit once (engineer, in the conversation, 2026-12-08: "Go with your picks").

### Q2 — What does a project write in its overlay section: the section's literal text, or instructions for the skill?

**Why it matters:** every existing extension point holds instructions that the skill reads and follows (`plan/plan-shape` included). The issue says a project "can replace the default text", and the fifth acceptance criterion needs a test that reads the default text and checks its commands against `codeo --help`. That is only reliable when the default is a file a test can read and a script fills in, not prose inside `SKILL.md` that the model retypes for each issue. The answer decides where the default lives and whether a script or the model puts the number in.
**Options:**
- **Literal Markdown, with `<N>` where the number goes (recommended).** A new point `issue/start-section`. Its section in `.codeo/overlays/issue.md` is the body of "How to start this issue", verbatim; the heading stays the skill's. The default is a new file, `lib/issue-start.md`, in the same form. A new script, `scripts/issue-start.sh <N> <body-file>`, takes the overlay's text or else the default, replaces `<N>` inside the section only (an issue's own text can contain `<N>`, as #302's does), and prints the body with the section placed before `### Reference`, or at the end when there is none. Same text for every issue, testable without a model. It is the first point whose text is data and not instructions, and `docs/extension-points.md` will say so.
- **Instructions, like every other point.** The overlay tells the skill what the section should say, and the skill writes it. Consistent with the other points and more flexible (a project could say "leave out the sandbox path"), but the text can differ from issue to issue, and the `codeo --help` test can only check a default that sits in `SKILL.md` as an example.

**Answer:**
Literal Markdown with `<N>`, new point `issue/start-section`, default in `lib/issue-start.md`, filled by `scripts/issue-start.sh` (engineer, in the conversation, 2026-12-08: "Go with your picks").

### Q3 — The default text ends "See `docs/quickstart.md` and `docs/first-workflow.md`". Those pages are in codeo's repository, not in a project that uses codeo. What should the default point at?

**Why it matters:** #301 and #302 were filed in codeo's own repository, where the bare paths are right. In any other project the same words name files that do not exist, and the reader the section is for, a developer new to codeo, is the one who cannot tell where they are. Nothing under `skills/`, `lib/` or `templates/` links to codeo's documentation by URL today, so this sets a precedent.
**Options:**
- **Full URLs to codeo's repository, on its default branch (recommended).** `https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md` and the same for `first-workflow.md`, as Markdown links. They resolve from any project and never point at a tag that does not exist (a development checkout has none). Cost: `main` can describe a newer codeo than the one the project has installed.
- **Full URLs at the installed version's tag.** The script reads the plugin's version and links to `blob/v<version>/…`. The pages always match the installed codeo, but the script needs the version and a fallback for an untagged checkout.
- **Bare paths, as in #301.** Right only in codeo's own repository; a project that wants working links writes its own overlay section.

**Answer:**
Full URLs to codeo's repository on `main` (engineer, in the conversation, 2026-12-08: "Go with your picks").

## Notes

- 2026-12-08 — decided by the issue, not asked: the section goes before `### Reference` (at the end when the issue has no `Reference`); it is added to every issue the skill files, a delegated one from `/codeo:plan`, `/codeo:implement` or `/codeo:triage` included, and to none filed another way; issues already filed are left alone; the default lists all six start paths #301 carries plus the Ready-first sentence, in every project. Paths 1-5 need the container files (`/codeo:setup --containers`); the default text says so in its own words, and a project without them can replace the text through the overlay.
- 2026-12-08 — decided by convention, not asked: the edit is plain REST through `gh api`, next to the create call in step 7, because `github.sh` has no issue-edit verb and the create is already a raw `gh api` call; a failed edit never fails the filing, as for the board move (rule issue-09), and gets its own rule (issue-11) in `SKILL.md`, `docs/skills-inventory.md` and the inventory pin. On overlay exit 1, 2 or 4 the one `codeo:` line is reported and the default is used, as at every other point. One pull request, with a `changelog.d/302.md` fragment.
- 2026-12-08 — the help test (fifth criterion), as I mean to plan it: every `codeo <word>` in the default text must be a command `.devcontainer/codeo --help` lists, every `/codeo:<name>` must be a directory under `skills/`, and every `--flag` written after a `codeo <command>` must appear in `codeo help <command>`. The test proves itself on a scratch copy of the text that names a command which does not exist.
- 2026-12-08 — the start paths in #301's section were checked against `docs/quickstart.md` (sections 5-8), `docs/first-workflow.md` (step 2 and *Where each step runs*) and `codeo --help`: `home`, `shell`, `go`, `issue`, `open` are all listed commands, and `--sandbox` and `--approved` are documented.
- 2026-12-08 — other workflows in flight (`inflight.sh --except 302`): #308 (`feat/308-keep-host-tools-out-path`, kbajpai) is at `init` with no footprint and `changed: none`, so there is nothing to compare yet. No lease is held or waited for. This plan's footprint will name `exclusive: skill:issue` (`skills/issue/SKILL.md`, `tests/issue-skill.test.sh`); `overlap.sh` is run once the footprint is committed.
- 2026-12-08 — no project overlay for `plan-shape`, `proof-of-done` or `wiki-rules` (exit 3 each); no invariants document, shared environment or wiki module is configured. The `engineering` plugin's skills are not needed: one script, one text file and one skill step, with no new component boundary or technology choice.

- 2026-12-08 — decided in drafting, not asked: the section is wrapped in `<!-- codeo: how-to-start -->` markers (invisible on GitHub) so `fill` touches only the section, an overlay text may hold `###` lines, and `add` is idempotent. Two facts found in the docs: `codeo go` has no `--approved` flag (it is `/codeo:init`'s, passed by `go`), so the default drops #301's sentence about it, which the help test would reject; and `docs/quickstart.md` and `docs/first-workflow.md` exist only in codeo's own repository, hence Q3.
- 2026-12-08 — draft approved by the engineer ("Approved"); written, unstaged, to `docs/plans/2026-12-08-issue-start-section-302.md`.


## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-08-issue-start-section-302.md` (unstaged, for the engineer to review and commit) |
| Shape | an executable plan under `docs/plans/`: six tasks, each with its own proof of done. No reference doc: the design is small and lives in the plan's Architecture and Global Constraints. |

**Decisions.**
- Q1: the issue is filed with the section already in the body, `<N>` as placeholder, so the engineer approves it at the gate; one `gh api -X PATCH` after the create fills the number. A failed edit never fails the filing (new rule issue-11) and the report names the commands that retry it.
- Q2: the overlay point `issue/start-section` holds literal Markdown, not instructions; the default is `lib/issue-start.md`; the new `scripts/issue-start.sh` (`add`, `fill`) does the placing and the filling, so a test can read the default.
- Q3: the default links `docs/quickstart.md` and `docs/first-workflow.md` by full URL on `main`.
- The section sits between invisible markers so `fill` touches only the section; `--approved` is dropped from the default because `codeo go` has no such flag; the help test checks commands, flags, `/codeo:` skills and linked doc files.

**Options rejected.** File without the section and add it by edit (a failed edit leaves none); instructions-style overlay (text varies per issue and the default is untestable); links at the installed version's tag; bare doc paths.

**Documentation the plan changes.** `docs/extension-points.md`, `docs/skills.md`, `docs/first-workflow.md`, and `changelog.d/302.md`. No wiki module.

**Intake questions resolved here.** None; intake left none open.

### Footprint

```
files:      skills/issue/SKILL.md, scripts/issue-start.sh, lib/issue-start.md, lib/extension-points.tsv, docs/extension-points.md, docs/skills.md, docs/skills-inventory.md, docs/first-workflow.md, docs/plans/2026-12-08-issue-start-section-302.md, tests/issue-start.test.sh, tests/overlay.test.sh, tests/issue-skill.test.sh, tests/fixtures/skills-inventory.rules.sha256, changelog.d/302.md
wiki:       none
exclusive:  skill:issue
sequenced:  none
```

## Log

- 2026-12-08 — Q1-Q3 raised · cost: unavailable (not measured per turn)
- 2026-12-08 — Q1-Q3 answered; draft written, awaiting the review gate · cost: unavailable (not measured per turn)
- 2026-12-08 — planned: docs/plans/2026-12-08-issue-start-section-302.md · cost: codeo 1.1.0 · 6m · sonnet-5-5 142k in + 1.7M cached / 24k out
