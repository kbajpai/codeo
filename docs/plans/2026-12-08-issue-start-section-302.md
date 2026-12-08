# A "How to start this issue" section on every filed issue — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** every issue `/codeo:issue` files ends with a "How to start this issue" section, before `Reference`, with the real issue number in each command. A project can replace the section's text through an overlay point; without one, a default is used. A test fails when the default names a command `codeo --help` does not list (#302).

**Architecture:** the skill drafts the body as today. At the review gate a new script, `scripts/issue-start.sh add`, puts the section into the body, with `<N>` where the number goes, so the engineer approves the body as it will be filed. After the create call returns the number, `issue-start.sh fill <N>` replaces `<N>` inside the section and the skill edits the issue once with `gh api -X PATCH` (Q1). The section's text comes from the new overlay point `issue/start-section` when the project has one, else from `lib/issue-start.md`; both are literal Markdown, which is what makes the default testable (Q2). The default links codeo's two docs pages by full URL on `main` (Q3).

```mermaid
sequenceDiagram
    participant E as Engineer
    participant S as /codeo:issue
    participant X as issue-start.sh
    participant G as GitHub
    S->>X: add body.md
    X-->>S: body + section (placeholder N)
    S->>E: full draft at the review gate
    E->>S: approve
    S->>G: POST issues (body with placeholder)
    G-->>S: number
    S->>X: fill number body.md
    X-->>S: body with the number in the section only
    S->>G: PATCH issues/number (once)
    Note over S,G: A failed PATCH is reported with its retry, never fails the filing
```

**Tech Stack:** bash and awk, the repository's `tests/*.test.sh` pattern.

**Spec:** none; the issue (`.codeo/302/issue.md`) and Q1-Q3 in `.codeo/302/plan.md` are the design.

## Global Constraints

- **The section is wrapped in markers.** `add` writes `<!-- codeo: how-to-start -->`, the heading `### How to start this issue`, a blank line, the text, then `<!-- /codeo: how-to-start -->`. GitHub does not show comments. They are what lets `fill` change the section and nothing else (an issue's own text can hold `<N>`: #302's does), what keeps an overlay text with `###` lines from ending the section early, and what makes `add` idempotent (a body that already has the opening marker is printed unchanged). My call, not in the issue.
- **Placement.** Before the first line that is exactly `### Reference` (trailing blanks ignored); with none, at the end after a blank line. A `### Reference` inside a code fence is not special-cased.
- **Overlay.** `issue-start.sh` fetches `overlay.sh issue start-section` itself: exit 0 uses the printed text, exit 3 the default, and exit 1, 2 or 4 prints the one `codeo:` line on stderr and uses the default, as at every other point. The overlay holds the section's body only; the heading and markers stay the script's. A project whose text has no `<N>` simply gets no number in it. Grammar caveat for `docs/extension-points.md`: a `## ` line ends the overlay section, so an overlay text with a heading uses `###` or deeper.
- **Default text.** Six start paths and the Ready-first sentence, from #301's hand-written section, with three changes: `<N>` for the number; the sentence "`--approved` skips the init review gate" is dropped, because `codeo go` has no such flag (`codeo help go` lists `--container`, `--sandbox` and `--yes`; `--approved` is an argument `codeo go` passes to `/codeo:init`), and the help test would be right to reject it; and the closing "See `docs/quickstart.md` and `docs/first-workflow.md`" becomes two links on `main` (Q3). Paths 1-5 need the container files, so the text says they come from `/codeo:setup --containers`; a project without them replaces the text through the overlay.
- **The help test (criterion 5)** reads `lib/issue-start.md` and fails when: a `` `codeo <word>` `` names a word that is not a command in the `Commands:` block of `codeo --help`; a `--flag` written in a code span that starts `codeo <command>` is absent from `codeo help <command>`; a `/codeo:<name>` has no `skills/<name>/SKILL.md`; or a `blob/main/<path>` link names a file this repository does not have. It proves itself on scratch text that breaks each rule.
- **Rule issue-11** goes in `skills/issue/SKILL.md`, `docs/skills-inventory.md` and the pin `tests/fixtures/skills-inventory.rules.sha256` (`bash tests/inventory.test.sh --update`, per `CONTRIBUTING.md`): the section is added by `issue-start.sh` to every issue the skill files, the number is filled by one edit after the create, and a failed edit never fails the filing (as rule issue-09 for the board).
- **Out of scope, kept:** issues already filed are not edited; no start path changes; no other section is added to the template; an issue filed some other way is untouched, because the script runs only inside this skill.
- **Not testable end to end:** the skill is prose run by a model, so "an issue filed through `/codeo:issue` contains the section" is proved in two halves: `tests/issue-start.test.sh` proves `add` and `fill` produce it, and `tests/issue-skill.test.sh` proves the skill's steps 6 and 7 call them in that order.
- Tests run under `set -euo pipefail`: no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`). `scripts/` and `lib/` stay plain bash (`CONTRIBUTING.md`); the one-line `codeo` strings the test needs come from `codeo help`, run with `env -i` so the machine's state cannot change a result.
- **Documentation:** four pages move, each its own task: `docs/extension-points.md` (Task 1), `docs/skills.md` (Tasks 1 and 4), `docs/first-workflow.md` (Task 4), and the changelog fragment (Task 5). No wiki module is configured. `docs/quickstart.md` describes no `/codeo:issue` output and does not move.
- **Proofs:** the `shell` suite has no `filter`, so a task's proof is its test file run through the suite's own runner, `bash tests/run.sh <pattern>`; the last task runs all of it.
- No shared environment is configured: no task carries a lease marker, and none runs on the engineer's host.
- **Footprint:** `exclusive: skill:issue` (`skills/issue/SKILL.md`, `tests/issue-skill.test.sh`). #308 is at `init` with no footprint and `changed: none`; `overlap.sh` runs once this plan's footprint is committed, and any overlap becomes a question.

## Review Focus

- Task 2 step 3: the default text. It is what every developer new to codeo reads.
- Task 3: the wording of step 6 (the section is shown before approval) and step 7 (the edit after the create, and what a failed edit reports).
- Task 1 step 3: the new point is the first whose text is data and not instructions; the documentation says so.

---

### Task 1: The extension point, registered and documented

**Files:**
- Modify: `tests/overlay.test.sh` (a case and the loop at the end)
- Modify: `lib/extension-points.tsv` (a row after `issue	role-guard`)
- Modify: `docs/extension-points.md` (a `### issue/start-section` section after `### issue/role-guard`; the intro of *The points* if it lists how points differ)
- Modify: `docs/skills.md` (the `issue` section's `### Extension points` list)

- [ ] **Step 1: Write the case.** In `tests/overlay.test.sh` add `issue_start_section_is_registered`: in a scratch repo, `run_overlay "$repo" issue start-section` gives rc 3 with no output; after `write_overlay "$repo" issue '## start-section\n\nStart with `codeo go <N>`.\n'` it gives rc 0 and exactly `Start with \`codeo go <N>\`.`. Add it to the `for c in` list.
- [ ] **Step 2: Run to see it fail.** Run: `bash tests/run.sh overlay`. Expected: exit 1, `FAIL: rc=2 … unknown extension point issue/start-section`.
- [ ] **Step 3: Register and document.** Add the row `issue	start-section	The default text in lib/issue-start.md: the six start paths and the Ready-first sentence.` Write the `### issue/start-section` section in `docs/extension-points.md` in the page's own form (Where / May rely on / Expected back / Default when absent / Example): **Where** `/codeo:issue`, step 6, when `issue-start.sh add` builds the body shown at the gate; **May rely on** the project root as the working directory and nothing else; **Expected back** the section's body as literal Markdown, not instructions, with `<N>` where the issue number goes, no `## ` line, and not the heading, which the script writes; **Default when absent** the row's text; **Example** a three-line overlay. Add the bullet `- \`issue/start-section\` — <the row's text> ([detail](extension-points.md#issuestart-section))` to `docs/skills.md` under `issue` → `### Extension points`.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh overlay`, `bash tests/run.sh skills`, `bash tests/run.sh doctor`. Expected: each ends `all cases passed`. (`skills.test.sh` fails here until Task 3 adds the marker; run it at Task 3. `skills-doc` passes now.)
- [ ] **Step 5: Commit** the four files, `feat: register the issue/start-section extension point (#302)`.

**Proof of done:** `bash tests/run.sh overlay` and `bash tests/run.sh skills-doc` each print `all cases passed`.

### Task 2: The default text and `issue-start.sh`, test first

**Files:**
- Create: `tests/issue-start.test.sh`
- Create: `lib/issue-start.md`
- Create: `scripts/issue-start.sh`

- [ ] **Step 1: Write the test.** `tests/issue-start.test.sh`, in the style of `tests/overlay.test.sh` (scratch repo, `fail`, a `for c in … ; do "$c"; done` list, `all cases passed`), with these cases:
  1. `add_puts_the_section_before_reference`: a body with `### Description`, `### Reference` and a link gives the markers, the heading and the default text between the end of the previous section and `### Reference`, with the rest of the body byte-identical.
  2. `add_appends_when_there_is_no_reference`: no `### Reference`, so the section comes last, after one blank line.
  3. `add_twice_is_add_once`: `add` of `add`'s output is identical to its input.
  4. `fill_replaces_the_number_in_the_section_only`: a body whose Description holds `<N>` and whose section holds several; after `fill 302` the Description keeps `<N>`, and the section holds no `<N>` and every `codeo`/`/codeo:init` command carries `302` (`/codeo:init #302`, `codeo go 302`, `codeo issue 302 --sandbox`).
  5. `fill_refuses_a_bad_number_or_a_body_without_the_section`: `fill abc`, `fill 0` exit 2; a body without markers exits 1 with one `codeo:` line.
  6. `an_overlay_replaces_the_default`: with `.codeo/overlays/issue.md` holding `## start-section` and the text `Ask in #dev.`, `add` carries that text and not the default's first sentence, and `fill 7` leaves it as it is; an overlay with no `<N>` is accepted.
  7. `a_broken_overlay_uses_the_default_and_says_so`: a duplicate `## start-section` (overlay exit 4) gives the default text, one `codeo:` line on stderr, exit 0.
  8. `the_default_names_only_real_commands` — criterion 5. A helper `check_text <file>` prints one `FAIL` line per finding by the four rules in Global Constraints (commands from `env -i HOME="$scratch/home" PATH="$PATH" bash "$plugin_root/.devcontainer/codeo" help`, flags from `… help <command>`). It is run on `$plugin_root/lib/issue-start.md` and must print nothing.
  9. `the_command_check_sees_a_bad_text`: `check_text` on scratch text with `` `codeo frobnicate 5` ``, with `` `codeo go 5 --approved` ``, with `` `/codeo:nosuch` `` and with a link to `blob/main/docs/nosuch.md` prints a line for each, and nothing for a text that has none of them.
- [ ] **Step 2: Run to see it fail.** Run: `bash tests/run.sh issue-start`. Expected: exit 1; `scripts/issue-start.sh` and `lib/issue-start.md` do not exist.
- [ ] **Step 3: Write the default text.** `lib/issue-start.md`, the body only (no heading, no markers), with `<N>`:

  ```markdown
  Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

  1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
  2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
  3. **One command from the host.** In a home checkout, run `codeo go <N>`. It starts the issue and opens its container.
  4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
  5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens it in VS Code.
  6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

  Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
  ```
- [ ] **Step 4: Write `scripts/issue-start.sh`.** Header in the repository's form (what it does, `add <body-file>` and `fill <N> <body-file>`, exit codes 0, 1 a fault with one `codeo:` line, 2 a usage error). Sources `lib/env.sh`; takes the text from `overlay.sh issue start-section` (exit 0 → its stdout; 3 → `$CODEO_PLUGIN_ROOT/lib/issue-start.md`; any other → its stderr line passed through, the default used); `add` and `fill` are one `awk` each, as `overlay.sh` is, reading the body file and the text through `ENVIRON`, never `-v`.
- [ ] **Step 5: Run to see it pass.** Run: `bash tests/run.sh issue-start`, then `shellcheck scripts/issue-start.sh tests/issue-start.test.sh` when shellcheck is on `PATH`. Expected: `all cases passed`; no shellcheck output.
- [ ] **Step 6: Commit** the three files, `feat: issue-start.sh adds a start section to an issue body, filled with the number after filing (#302)`.

**Proof of done:** `bash tests/run.sh issue-start` prints `all cases passed`, and its case 9 fails when `lib/issue-start.md` is changed to hold `` `codeo frobnicate <N>` `` (try it once, then `git checkout -- lib/issue-start.md`).

### Task 3: The skill calls it, and rule issue-11

**Files:**
- Modify: `tests/issue-skill.test.sh` (cases at the end, before the failure summary)
- Modify: `skills/issue/SKILL.md` (steps 4, 6 and 7, the Hand-off paragraph, one rule marker and one point marker)
- Modify: `docs/skills-inventory.md` (the `[issue-11]` bullet after `[issue-10]`, a blank line between)
- Modify: `tests/fixtures/skills-inventory.rules.sha256` (by `--update`)

- [ ] **Step 1: Write the cases** in `tests/issue-skill.test.sh`: `must_contain` for `<!-- point: issue/start-section -->`; `<!-- rule: issue-11 -->`; `scripts/issue-start.sh" add`; `scripts/issue-start.sh" fill <N>`; `gh api -X PATCH`; the sentence that a failed edit never fails the filing and the report names the two commands that retry it; and `must_follow` that the `add` call comes before the engineer is asked to approve and the `fill` call after the create call. `doc_has` for the inventory's `[issue-11]` text.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh issue-skill`. Expected: exit 1, a `FAIL` line for each new case.
- [ ] **Step 3: Edit the skill.**
  1. Step 4: after the template, say the body has no start section when drafted: step 6 adds it, and it is never written here by hand (list it in the template as a comment line between `Out of Scope` and `Reference`).
  2. Step 6's first bullet: run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/issue-start.sh" add <body file> > <body with section>` first and present that body, so the engineer approves the section too; `<N>` shows where the number goes. Put `<!-- point: issue/start-section -->` here with the sentence that the script reads the point itself, so the skill relays only a `codeo:` line the script printed. The agy `draft.md` stays the body before the section.
  3. Step 7: file the body with the section, then — with the number from the response — `bash … issue-start.sh fill <N> <body with section> > <filled body>` and `gh api -X PATCH "repos/$OWNER/$NAME/issues/<N>" -F body=@<filled body>`. `<!-- rule: issue-11 -->` over the sentence: a failed `fill` or `PATCH` never fails the filing; the issue exists, so its number is reported as usual, with the line the command printed and the two commands, so the engineer can run them. With the board and closing block steps unchanged.
  4. The Hand-off paragraph's **Writes** gets "and edits it once, to fill in the number of its start section"; **Never touches** gets "any issue it did not file".
- [ ] **Step 4: Inventory.** Add `- [issue-11] Every issue the skill files gets the start section from issue-start.sh, the number filled by one edit after the create; a failed edit never fails the filing.` to `docs/skills-inventory.md`, then run `bash tests/inventory.test.sh --update`.
- [ ] **Step 5: Run to see them pass.** Run: `bash tests/run.sh issue-skill`, `bash tests/run.sh skills`, `bash tests/run.sh inventory`. Expected: each ends `all cases passed` (`skills` and `skills-lint` now see the marker and the rule).
- [ ] **Step 6: Commit**, `feat: /codeo:issue adds a How to start this issue section to every issue it files (#302)`.

**Proof of done:** `bash tests/run.sh issue-skill`, `bash tests/run.sh skills` and `bash tests/run.sh inventory` each print `all cases passed`.

### Task 4: Describe the section in the docs

**Files:**
- Modify: `docs/skills.md` (`issue`: Purpose paragraph, Reads and writes, Hand-offs and non-goals)
- Modify: `docs/first-workflow.md` (`## 1. /codeo:issue`)

- [ ] **Step 1: `docs/skills.md`.** After the paragraph about `issue.priority`, add one: every issue the skill files ends with a "How to start this issue" section before `Reference`, listing the six start paths and the Ready-first requirement, with the real number in each command; it is shown at the review gate with `<N>`, and filled by one edit after filing; the text is `lib/issue-start.md` unless the project's overlay has `issue/start-section`. In **Reads and writes**: "Writes the issue once more after filing, to fill the number into its start section (`issue-start.sh fill`); a failed edit is reported with the commands that retry it and never fails the filing." In **Hand-offs and non-goals**: "Does not edit an issue it did not file."
- [ ] **Step 2: `docs/first-workflow.md`.** In `## 1. /codeo:issue`, `It writes`: add that the issue ends with a "How to start this issue" section listing the ways to start it, with its number filled in.
- [ ] **Step 3: Check.** Run: `bash tests/run.sh skills-doc`, `bash tests/run.sh links`, `bash tests/run.sh issue-skill`. Expected: each ends `all cases passed`.
- [ ] **Step 4: Commit**, `docs: describe the issue skill's start section (#302)`.

**Proof of done:** `bash tests/run.sh skills-doc` and `bash tests/run.sh links` each print `all cases passed`.

### Task 5: Changelog fragment

**Files:**
- Create: `changelog.d/302.md`

- [ ] **Step 1: Write `changelog.d/302.md`**: header line `Safe to bump mid-workflow: yes`, a blank line, then the bullets: `/codeo:issue` adds a "How to start this issue" section to every issue it files, with the issue's number filled in by one edit after filing (#302); the new extension point `issue/start-section` replaces its text (#302); `tests/issue-start.test.sh` fails when the default text names a command `codeo --help` does not list (#302).
- [ ] **Step 2: Prove it assembles.** Run: `bash tools/changelog.sh cat | grep -F '(#302)'`. Expected: exit 0 and three lines.
- [ ] **Step 3: Commit**, `docs: changelog entry for #302`.

**Proof of done:** the `grep` in step 2 prints three lines.

### Task 6: The whole suite

- [ ] **Step 1: Run** `bash tests/run.sh`. Expected: no file in the `failed:` line. Anything failing is listed in `implement.md` with its cause.
- [ ] **Step 2: Run** `shellcheck scripts/issue-start.sh tests/issue-start.test.sh tests/overlay.test.sh tests/issue-skill.test.sh` when shellcheck is on `PATH`; expected: no output.
- [ ] **Step 3: Read the filed result once.** Run `bash scripts/issue-start.sh add` on a copy of `.codeo/302/issue.md`'s Description-to-Reference body and then `fill 302` on its output; confirm by eye that no `<N>` remains in the section and the `Description` is untouched.

**Proof of done:** `bash tests/run.sh` prints `all cases passed` for every file and exits 0.
