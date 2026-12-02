# README as a short landing page (#261) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `README.md` becomes a landing page of about 120 lines (the criterion is under about 200): tagline, badges, a Mermaid diagram of the six steps, one install command, a 6-line quick start and links into `docs/`. Every long section moves verbatim to its own page under `docs/`, with collapsible blocks for long lists. Every link and anchor in the repo still resolves, proved by a new link check, and no behaviour changes.

**Architecture:** Documentation and tests only. The text moves; the only edits to moved text are the heading level (the section's `##` becomes the page's `#`, its `###` become `##`), link targets rewritten for the new location, and `<details>` wrappers. The tests that pin README text are repointed at the page the text moved to, assertion unchanged. The README is rewritten last, so each task leaves the suite green.

**Tech Stack:** Markdown, Mermaid, bash tests under `tests/`. Spec: `.codeo/261/init.md` (`## Outcome`, the four acceptance criteria); no separate reference doc.

**Sequencing:** this plan runs `/codeo:implement` only after #259 (`fix/259-doctor-s-containers-check-cannot`) and #265 (`feat/265-add-release-script-that-bumps`) have merged: #259 edits the README's `containers` troubleshooting entry (Q5, Q6), and #265's release script edits the README `--version` and `codeo vA -> vB` lines that Task 4 and Task 7 move, with `docs/release-checklist.md` and `tests/install.test.sh` (Q7). After #265 merges, Task 4 and Task 8 retarget the script and its test at `docs/installing.md` and `docs/updating.md` along with the checklist. Task 0 re-reads the README as it is then. Anything that the line numbers of today's README say is a guide only: every task names text by heading.

## Global Constraints

- **Nothing about behaviour changes.** No script, hook, skill, template or config is edited. `bash scripts/containers.sh --check` must stay green (`.devcontainer/README.md` is edited in Task 8; if the check names it, restore the file's managed content).
- **Moved text is verbatim.** Out of scope: rewriting it. Only the three edits above are allowed, and a sentence found missing from a new page is a bug in the move.
- **Documentation moved:** the new pages `docs/installing.md`, `docs/setting-up.md`, `docs/first-workflow.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/uninstalling.md`; changed pages `README.md`, `docs/updating.md`, `docs/skills.md`, `docs/quickstart.md`, `docs/home-checkout.md`, `docs/container-templates.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `.devcontainer/README.md`. No page under `docs/plans/` or `.codeo/done/` is edited.
- **`codeo update`:** neither README nor the new pages gain `codeo update` output. The existing `codeo update` paragraph moves unchanged into `docs/updating.md`; #260 changes it there. A comment on #260 says so (Task 9).
- **Tests are repointed, not weakened.** Absence checks (`powershell`, `fetches the five host scripts`, `never macOS`, `Claim line`, `23 written`, `three scripts`, `or the sbx script`) are widened to the new pages. A minimum count (8 install blocks, 3 curl lines) is never lowered; if a count falls, keep the transcript instead.
- **Collapsing rule (Q3):** a `##` heading, a `###` heading and a bold lead (`**Lead.**`) are never inside `<details>`; the content under them is. A `<details>` is surrounded by blank lines, its `<summary>` is plain text (no `**`), and nothing else sits on the tag lines.
- **Anchors (Q4):** in-repo links are retargeted to the new page. The README keeps invisible `<a id="…"></a>` shims for the old `##` slugs. The `###` slugs inside moved sections move with their text and are not shimmed.
- **Test helpers on the new pages:** `tests/readme.test.sh`'s `section` and `entry` helpers match `## <title>` and stop at `###`. A moved section is now `# <title>` with `## ` subsections. Task 2 gives `section` and `subsection` a `level` argument (default 2, subsection default 3) and the moved pages are read with level 1 and 2; `entry` ends at the next bold lead or the next heading of the subsection level.
- **No invariants document, no shared environment, no `Needs lease:` tasks, no task on the engineer's host.** The documentation change for the whole plan is the plan itself.
- **Footprint of the skill resource:** `tests/meta-skill.test.sh` and `tests/cleanup-skill.test.sh` match `tests/*-skill.test.sh`, so the footprint has `exclusive: skill:meta, skill:cleanup`.

## File Structure

| File | Change |
|---|---|
| `tests/links.test.sh` | new: link and anchor check over every live `*.md` |
| `docs/installing.md` | new: README `Requirements` and `Installing` (with `Options`) |
| `docs/setting-up.md` | new: `Setting a project up`, its steps, `Running on the host`, `Adopting codeo with containers` |
| `docs/first-workflow.md` | new: `Start here`'s list, then `Your first workflow` with the diagram, six steps, closing block |
| `docs/configuration.md` | new: `Configuration` |
| `docs/troubleshooting.md` | new: `Troubleshooting` |
| `docs/uninstalling.md` | new: `Uninstalling` |
| `docs/updating.md` | the README's `Updating` text it lacks, the `codeo update` paragraph |
| `docs/skills.md` | the two README paragraphs of `The skills` that describe it |
| `README.md` | rewritten (Task 8) |
| `tests/readme.test.sh`, `tests/install.test.sh`, `tests/meta-skill.test.sh`, `tests/cleanup-skill.test.sh`, `tests/init.test.sh`, `tests/close-removal.test.sh`, `tests/quickstart.test.sh` | repointed at the new pages |
| `docs/quickstart.md`, `docs/home-checkout.md`, `docs/container-templates.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `.devcontainer/README.md` | links retargeted |
| `changelog.d/261.md` | new |

## Where each README section goes

```mermaid
flowchart LR
  R["README.md (794 lines)"] --> L["README.md (landing page)"]
  R -->|Requirements, Installing| I["docs/installing.md"]
  R -->|Setting a project up, Adopting codeo with containers| S["docs/setting-up.md"]
  R -->|Start here, Your first workflow| F["docs/first-workflow.md"]
  R -->|Configuration| C["docs/configuration.md"]
  R -->|Troubleshooting| T["docs/troubleshooting.md"]
  R -->|Updating| U["docs/updating.md"]
  R -->|Uninstalling| X["docs/uninstalling.md"]
  R -->|The skills, two paragraphs| K["docs/skills.md"]
```

Link rewriting rule for moved text (each page is in `docs/`): a link to `docs/<x>.md` becomes `<x>.md`; to `.devcontainer/…`, `.sbx/…`, `.codeo/…`, `CHANGELOG.md`, `CONTRIBUTING.md`, `README.md` becomes `../<same>`; a self link `](#<slug>)` whose heading moved to another page becomes `](<page>.md#<slug>)`. Slug to page: `installing`, `requirements`, `options` → `installing.md`; `setting-a-project-up`, `1-run-codeosetup`, `adopting-codeo-with-containers` → `setting-up.md`; `your-first-workflow` → `first-workflow.md`; `configuration` → `configuration.md`; `troubleshooting`, `checks-from-codeodoctor` → `troubleshooting.md`; `updating` → `updating.md`; `quick-start-for-the-host-command` → `quickstart.md`.

## Tasks

- [ ] **Task 0: sync with #259 and #265 and take the baseline.** Preconditions: #259 and #265 are merged (for #265 the same check; its `tools/release.sh` and `tests/release.test.sh` then exist and name README lines) (`gh pr list --state merged --search "259 in:title,body"` or `git log origin/main --oneline | grep 259`). `/codeo:implement` has merged `origin/main`. Re-read the README's `containers` entry under Troubleshooting: it moves as it now stands. Record `wc -l README.md` in the task notes.
  Task 4 and Task 8 also repoint whatever `tools/release.sh` and `tests/release.test.sh` read from the README (`--version` example, replace line) to `docs/installing.md` and `docs/updating.md`.
  **Proof of done:** `bash tests/run.sh` exits 0 on the unchanged tree (the baseline; a failure here is not this change's).

- [ ] **Task 1: the link check, `tests/links.test.sh`.** Write the failing test first, then make it pass.
  - Scope: every `git ls-files '*.md'` outside `docs/plans/`, `.codeo/`, `tests/fixtures/` and `examples/`.
  - For each `](target)` outside fences (strip fenced blocks as `readme.test.sh`'s `prose` does; ignore `http(s):` and `mailto:` targets): the file, resolved relative to the page, must exist; a `#anchor` on a `.md` target must be a GitHub slug of one of its headings (reuse `slugs` from `readme.test.sh`, copied into this file with its self-check) or an `id` or `name` in an `<a id="…"></a>` of that file. A bare `#anchor` resolves in the page itself.
  - Self-checks, each with a temp file: a broken file link, a broken anchor, an `<a id>` shim and a fenced link are each judged correctly.
  - A case `old_readme_slugs` asserts that `README.md` carries each of `contents`, `start-here`, `requirements`, `installing`, `setting-a-project-up`, `your-first-workflow`, `configuration`, `troubleshooting`, `updating`, `uninstalling`, `more-documentation` as a heading slug or an `<a id>`. This case fails until Task 8; mark it `# armed in Task 8` and skip it behind a variable `CODEO_LINKS_OLD_SLUGS=1` that Task 8 sets by default.
  - Expected failure before the fixes: the other cases pass on today's tree; if the check names a link that is already dangling, fix that link (not by editing a plan or a dossier) and list it in the task notes.
  **Proof of done:** `bash tests/run.sh links` exits 0 and prints `all cases passed`.

- [ ] **Task 2: `docs/configuration.md`.**
  1. In `tests/readme.test.sh` add the `level` arguments described under Global Constraints, add `docs/configuration.md` (and, to be filled by later tasks, the other new pages as they appear) to `pages`, and point the `config-keys` case at `docs/configuration.md`. Take the key column from rows that start with a backticked key (`^| \``), not from `sed '1,2d'`, because the table is about to be split into five. The "read by nothing" check on `stacks` moves with it. Run it: it fails with `docs/configuration.md is missing`.
  2. Create `docs/configuration.md`: `# Configuration`, a one-line intro and a back link (`[README](../README.md)`), the two paragraphs, the table and the two JSON examples of the README's `## Configuration` section, with the link rewriting rule. Split the table into its five named groups (required keys; project and suites; board and issues; environment and leases; models and checks), each table with the same header row, each inside `<details><summary>…</summary>` with the group's name in the summary. Keep the paragraph that says the table runs in five groups.
  **Proof of done:** `bash tests/run.sh readme` exits 0.

- [ ] **Task 3: `docs/troubleshooting.md`.**
  1. Repoint every `readme.test.sh` case that reads `Troubleshooting` (`troubleshooting`, `lock-entry`, `troubleshooting-groups`, `adopting-guard`, `identity-docs`' lock-entry phrases, `doctor-skips`' `config.` entry) and the two `cleanup-skill.test.sh` pins (`records that so the next run`, `still listed`) at `docs/troubleshooting.md`, with level 1 and subsection level 2. Run: they fail.
  2. Create the page from `## Troubleshooting` with its intro (`three groups` stays in the text before the first `##`), the three groups as `## During a workflow`, `## Checks from /codeo:doctor`, `## Installing and the pin`, and every entry verbatim under them. Each group's entries go inside one `<details><summary>`, summary text `<group name> (<n> entries)`. The README's `containers` entry is moved as it reads after #259.
  **Proof of done:** `bash tests/run.sh readme` and `bash tests/run.sh cleanup-skill` exit 0.

- [ ] **Task 4: `docs/installing.md` and `docs/uninstalling.md`.**
  1. Repoint the install pins: `tests/install.test.sh`'s `readme_snippet` (first ```json block), `t_readme_links_resolve`, the `curl -fsSL … install.sh` lines (README plus `docs/installing.md` together, still at least 3, one plain, one `--version`, one `--scope project`), `t_readme_names_only_real_options`, `readme_install_blocks` (`docs/installing.md` and `docs/updating.md`, minimum 8 unchanged), `readme_install_prose`, the `offered again` absence, and the `$ cd ` block check (add `docs/uninstalling.md`). In `readme.test.sh` repoint the `host-command` link pin (`](../.devcontainer/README.md#installing-the-codeo-command)` in `docs/installing.md`) and `quick-start`'s nothing else. Run: they fail.
  2. Create `docs/installing.md` from `## Requirements`, `## Installing` and its `### Options`; each long install transcript and the `.claude/settings.json` listing goes inside `<details><summary>What it prints</summary>`; the two `curl` command lines stay outside. Create `docs/uninstalling.md` from `## Uninstalling`.
  **Proof of done:** `bash tests/run.sh install` and `bash tests/run.sh readme` exit 0.

- [ ] **Task 5: `docs/setting-up.md`.**
  1. Repoint `setup-steps`, `adopting-paths`, `containers-transcript`, `adopting-install-line`, `adopting-notes`, `host-command-go-done`, `quick-start`'s `24 written, 1 kept` / `23 written` pair and the `doctor-skips` sentence in "Setting a project up", and `tests/init.test.sh` L183 (`build command cannot contain a colon`), and the eight `tests/meta-skill.test.sh` pins (`/codeo:meta` and `codeo-host.sh` stay in README only if the new README keeps them; the host-record pins `hostname -I` skips only the default Docker bridge, 172.17.* and `and so do IPv6 fc00::/7…` read `docs/setting-up.md`). Run: they fail.
  2. Create the page from `## Setting a project up` (steps 1-3, `### Running on the host`, `### Adopting codeo with containers`, including its Mermaid-free transcripts). `Adopting codeo with containers` and `Running on the host` become `##`. The 25-line `codeo-init.sh` output block and the `/codeo:doctor` table sit inside `<details>`; the long host-record paragraph is moved as one paragraph (no wrapping).
  **Proof of done:** `bash tests/run.sh readme`, `bash tests/run.sh init`, `bash tests/run.sh meta-skill` exit 0.

- [ ] **Task 6: `docs/first-workflow.md`.**
  1. Repoint `start-here` (links to `installing.md`, `setting-up.md`, `first-workflow.md`'s own steps; its step 6 phrases `/codeo:close`, `again`, `send-back`, `background watch`, `` `host` is `web` ``), `walkthrough` (six headings matching `^## [1-6]\. `, in order, each naming `/codeo:issue`, `init`, `plan`, `implement`, `qc`, `close`), and the two phrases `The assignees are re-read before the claim push and you are added to them after it.` and ``releases the issue's `codeo-claim/<N>` branch with `claim.sh --release` on a merge and an abandon, never on a stash`` at `docs/first-workflow.md`. Run: they fail.
  2. Create the page: `# Your first workflow`, then `## Start here` (the seven-step list, links rewritten, the "Quick start for the host command" paragraph replaced by a link to `quickstart.md`), the section's intro, the Mermaid flowchart unchanged, the six `## N. /codeo:<step>` steps, `**Where each step runs.**` and `**The closing block…**`. Collapse nothing here (the steps are the content).
  **Proof of done:** `bash tests/run.sh readme` exits 0.

- [ ] **Task 7: `docs/updating.md` and `docs/skills.md`.**
  1. Repoint the `updating` pin (`superpowers is left alone` … `restart`) at `docs/updating.md`, and run `bash tests/run.sh readme` expecting it to fail until the sentence is there.
  2. Compare the README's `## Updating` text paragraph by paragraph with `docs/updating.md`. Add, as new paragraphs under the `## Updating` of that page, every paragraph that the page lacks, verbatim: in particular `superpowers is left alone by the installer…` and the `codeo update` paragraph (for the latter, a `## Updating the codeo host command` section). A paragraph or transcript the page already holds is not copied twice, except that the install-block count of Task 4 must stay at least 8.
  3. Append the README's two paragraphs of `## The skills` that describe `docs/skills.md` (the one that begins `The six pipeline skills run in order`, and the one that begins `A project shapes a skill without editing it through overlay files`) to the introduction of `docs/skills.md`, before its first `##`, rewriting links as above.
  **Proof of done:** `bash tests/run.sh readme`, `bash tests/run.sh skills-doc`, `bash tests/run.sh install` exit 0.

- [ ] **Task 8: rewrite `README.md` and retarget the links that point at it.**
  1. **Failing first.** In `tests/readme.test.sh` and `tests/install.test.sh` replace the thirteen expected `##` headings by the new five, in order: `How it works`, `Quick start`, `Documentation`, `The skills`, `Contributing`. Replace the `Contents` check by: `README.md` has no `## Contents`. Set `CODEO_LINKS_OLD_SLUGS=1` by default in `tests/links.test.sh`. Widen the absence checks (`powershell`, the old-update phrases, `Claim line`, `three scripts`, `or the sbx script`, `offered again`) to `README.md` plus the six new pages. Add a check that `README.md` is under 200 lines (`wc -l`) and that its `mermaid` block names each of `/codeo:issue`, `init`, `plan`, `implement`, `qc`, `close`. Keep `](docs/quickstart.md)` exactly twice. Run `bash tests/run.sh readme` and `bash tests/run.sh links`: they fail on the 794-line README.
  2. **Write `README.md`** as follows (copy exactly; this is the whole file):

````markdown
# codeo

**Take a GitHub issue to a merged pull request in six steps, with a written record of each one.**

[![ci](https://github.com/kbajpai/codeo/actions/workflows/ci.yml/badge.svg)](https://github.com/kbajpai/codeo/actions/workflows/ci.yml)
[![release](https://img.shields.io/github/v/tag/kbajpai/codeo?label=release&sort=semver)](https://github.com/kbajpai/codeo/tags)

codeo is an agent-workflow plugin for Claude Code, for engineers who work from GitHub issues. It carries a piece of work from issue to merged pull request through six steps (issue, init, plan, implement, QC and close) and keeps a dossier of each step in the repository, so the next step, and you, can read what was decided. It needs bash 4.3 or later, `jq`, `git`, `gh` and `claude`, and a GitHub repository to work in. It is unrelated to SYSGO's CODEO IDE and to GoCodeo.

## How it works

```mermaid
flowchart LR
  I["/codeo:issue<br/>issue.md"] --> N["/codeo:init<br/>init.md"]
  N --> P["/codeo:plan<br/>plan.md"]
  P --> M["/codeo:implement<br/>implement.md"]
  M --> Q["/codeo:qc<br/>qc.md"]
  Q -->|clear| C["/codeo:close<br/>close.md"]
  Q -->|findings| M
  Q -->|plan is wrong| P
  C -->|review feedback or conflict| M
  C -->|merged| D(["archived in .codeo/done/N"])
```

Each step owns one file under `.codeo/<N>/`, its dossier, and ends by telling you the one command to run next. A step that was interrupted runs again and carries on from its dossier and from GitHub.

## Quick start

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash
```

1. Restart Claude Code, so the new session lists the codeo commands.
2. In your project, run `/codeo:setup`, then `/codeo:doctor` until every check passes.
3. File your first issue with `/codeo:issue`.
4. Run `/codeo:init #<N>`, then `/codeo:plan`, `/codeo:implement` and `/codeo:qc`; each hands off to the next.
5. Run `/codeo:close`, merge the pull request it opens on GitHub, and run `/codeo:close` again to finish.
6. If something stops, find its message in [Troubleshooting](docs/troubleshooting.md).

Starting from a bare machine with none of these tools? Follow the [quick start from a bare host](docs/quickstart.md).

## Documentation

<a id="contents"></a><a id="start-here"></a><a id="more-documentation"></a>

| Page | What it covers |
|---|---|
| <a id="requirements"></a><a id="installing"></a>[Installing](docs/installing.md) | Requirements, the install command and its options, a project-scope install |
| <a id="setting-a-project-up"></a>[Setting a project up](docs/setting-up.md) | `/codeo:setup`, `/codeo:doctor`, running on the host, adopting codeo with containers |
| <a id="your-first-workflow"></a>[Your first workflow](docs/first-workflow.md) | The six steps in order, what each reads, writes and commits |
| <a id="configuration"></a>[Configuration](docs/configuration.md) | Every key of `.codeo/config.json` |
| <a id="troubleshooting"></a>[Troubleshooting](docs/troubleshooting.md) | A refused skill, a stuck lock, every `/codeo:doctor` check, installing and the pin |
| <a id="updating"></a>[Updating](docs/updating.md) | Updating, replacing and restoring codeo, moving a project's pin, `codeo update` |
| <a id="uninstalling"></a>[Uninstalling](docs/uninstalling.md) | Removing codeo for you, for a project, or from the machine |

More: [`docs/skills.md`](docs/skills.md) (each skill), [`docs/extension-points.md`](docs/extension-points.md) (overlay files), [`docs/dossier.md`](docs/dossier.md) and [`docs/handoff.md`](docs/handoff.md) (the dossier and hand-off protocols), [`docs/home-checkout.md`](docs/home-checkout.md) (the home checkout and role guard), [`docs/container-templates.md`](docs/container-templates.md) (the dev container and sandbox files), [`docs/quickstart.md`](docs/quickstart.md) (from a bare host to `codeo home`), [`docs/skills-inventory.md`](docs/skills-inventory.md), [`docs/release-checklist.md`](docs/release-checklist.md), [`.devcontainer/README.md`](.devcontainer/README.md) (the dev container, roles and the `codeo` host command) and [`CHANGELOG.md`](CHANGELOG.md).

## The skills

| Skill | Purpose |
|-------|---------|
(the nine rows of the README's skills table, unchanged, links `docs/skills.md#…` unchanged)

[`/codeo:setup`](docs/skills.md#setup) writes `.codeo/` with a starter `config.json` and creates `docs/plans/`; [`/codeo:doctor`](docs/skills.md#doctor) checks the whole set-up and reports every failure.

## Contributing

(the README's `## Contributing` paragraph, unchanged)
````

  3. **Retarget every in-repo link that named a moved README section,** the survey's list: `docs/quickstart.md` (`#requirements` → `installing.md#requirements`, `#installing` → `installing.md`, `#your-first-workflow` → `first-workflow.md`; the link texts that say "README" say "Installing" / "Your first workflow"), `docs/home-checkout.md` (`#installing` → `installing.md`), `docs/container-templates.md` (`../README.md` → `setting-up.md`, `#configuration` → `configuration.md`, `#setting-a-project-up` → `setting-up.md`), `docs/updating.md` (`[README](../README.md)` → `installing.md`; "as in the README" → "as in [Installing](installing.md)"), `docs/release-checklist.md` (the two lines that name `README.md` for `--version` and the `codeo vA -> vB` replace line name `docs/installing.md` and `docs/updating.md`), `CONTRIBUTING.md` (`README.md#installing` → `docs/installing.md`), and `.devcontainer/README.md` (`../README.md#adopting-codeo-with-containers` → `../docs/setting-up.md#adopting-codeo-with-containers`; the prose "see *The home checkout* in the top-level `README.md`" → a link to `../docs/home-checkout.md`). Then `grep -rniE "(the|top-level) README" docs/*.md skills scripts templates .devcontainer .sbx` and fix any other mention of a section that moved.
  4. `bash tests/run.sh readme`, `links`, `install` and `quickstart` now pass.
  **Proof of done:** `bash tests/run.sh` exits 0, `wc -l < README.md` prints a number under 200, and `bash scripts/containers.sh --check` exits 0.

- [ ] **Task 9: changelog, the #260 note and the final proof.**
  1. Add `changelog.d/261.md` in the shape of `changelog.d/256.md`: documentation only, `Config schema: unchanged`, `Shared state: none`, `Safe to bump mid-workflow: yes`.
  2. `gh issue comment 260 --body "#261 moves the README's Updating text, including the codeo update paragraph, to docs/updating.md. The README no longer holds codeo update text, so #260 changes it only in docs/updating.md (and the man page)."`
  3. **Engineer check, not a command:** open the branch's README and `docs/first-workflow.md` on GitHub and confirm both Mermaid diagrams render (the same syntax the old README used; no renderer runs in the suite) and that a `<details>` block opens and its Markdown inside renders.
  **Proof of done:** `bash tests/run.sh` exits 0 and `bash scripts/dossier-check.sh .codeo/261` exits 0.

## Footprint

```
files:      README.md, docs/installing.md, docs/setting-up.md, docs/first-workflow.md, docs/configuration.md, docs/troubleshooting.md, docs/uninstalling.md, docs/updating.md, docs/skills.md, docs/quickstart.md, docs/home-checkout.md, docs/container-templates.md, docs/release-checklist.md, CONTRIBUTING.md, .devcontainer/README.md, tests/links.test.sh, tests/readme.test.sh, tests/install.test.sh, tests/meta-skill.test.sh, tests/cleanup-skill.test.sh, tests/init.test.sh, tests/close-removal.test.sh, tests/quickstart.test.sh, changelog.d/261.md, docs/plans/2026-12-01-readme-landing-page-261.md
wiki:       none
exclusive:  skill:meta, skill:cleanup
sequenced:  after #259 — both edit the README's containers entry (Q5); after #259 — its footprint also covers docs/updating.md, docs/container-templates.md, docs/skills.md and CONTRIBUTING.md (Q6); after #265 — its release script edits the README lines this plan moves, and its footprint covers docs/release-checklist.md, tests/install.test.sh and the same pages (Q7)
```
