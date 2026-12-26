---
name: issue
description: Turn a raw idea, bug report, or out-of-scope finding into a well-formed GitHub issue — problem statement, requirements, and acceptance criteria — through a question-and-answer pass with the engineer, with agy reviewing the draft on request, then file it with `gh api`, Issue Type included. Trigger on "file an issue", "draft an issue for X", "turn this into an issue", "write up a bug report", or when /codeo:plan, /codeo:implement or /codeo:triage hits work that belongs in an issue of its own. Standalone — it files the issue and hands off to nobody. Never writes application code or plan docs.
argument-hint: "<idea, bug, or problem to turn into an issue>"
model: opus
---

Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

**Host runtime & plugin root.** This skill runs natively on both Claude Code (`claude` mode) and Antigravity (`agy` mode). On Claude Code, `${CLAUDE_PLUGIN_ROOT}` is set by the host; on `agy`, shell commands do not export `CLAUDE_PLUGIN_ROOT` or `PLUGIN_ROOT`, so resolve the plugin root from the directory two levels above this `SKILL.md` (default `${HOME}/.gemini/config/plugins/codeo`, or via `agy plugin list --json`) and substitute it (or prefix `CLAUDE_PLUGIN_ROOT="<path>"`) wherever `${CLAUDE_PLUGIN_ROOT}` appears below. On `agy`, use native tools (`read_file`, `edit_file`, `write_file`, `run_command`, `invoke_subagent`) in place of Claude tool names (`Read`, `Edit`, `Write`, `Bash`, `Agent`), follow chained skills (including `superpowers:*`) by reading their `SKILL.md` directly instead of calling a `Skill` tool, use `run_command` with `WaitMsBeforeAsync` instead of `run_in_background`, and read host-adapted subagent models from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/host.sh" models`. Single-engine isolation is the default: in `claude` mode, cross-engine `agy` calls require explicit opt-in (`CODEO_CROSS_ENGINE=1` or `"review": {"crossEngine": true}` in `.codeo/config.json`; otherwise `review.sh` exits 16 with the single-engine message), and in `agy` mode `claude` is never invoked or required. In single-engine mode, advisory draft review via `review.sh` is off by default; in `claude` mode it runs only with explicit cross-engine opt-in.

# Filing an issue for `$ARGUMENTS`

This skill drafts and files a GitHub issue in this project's repository and, with a board, puts it in the board's Backlog, and that is all it does. It
captures the *what and why* — problem, requirements, acceptance criteria — not the *how*. Contracts,
diagrams, and design belong to `/codeo:plan`; sketching them here duplicates work it will redo
properly with the codebase open in front of it. **It hands off to nobody**: it files the issue,
reports the number, and stops. Don't cut a branch and don't start the next skill — the engineer
decides when. It does end with the closing block, whose next goal is starting the issue, or marking it Ready first when the board says it is not.

**Other skills call it.** When `/codeo:plan` or `/codeo:implement` hits work that is real
but out of scope for what it is doing, it delegates here rather than widening its own scope or
dropping the finding on the floor; `/codeo:triage` does the same for every loose end the
engineer chooses to file. The caller passes the finding and the context it already has; it
does *not* answer the questions below on the engineer's behalf. Filing returns control to the
caller with the new issue's number, nothing more.

The repository is read from the project's config, never typed into a command:
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get .repo.owner` and
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get .repo.name`.

**Engine cue.** The engineer's words in the invocation can add a second opinion on the issue's draft:
`agy`, `agy & claude`, `agy and claude` or `both`. Claude drafts as before whatever the words; agy
only reviews the draft. Since Claude drafts anyway, `agy & claude`, `agy and claude` and
`both` mean the same here as `agy`. Nothing in the project's configuration turns agy on. When no cue
is typed in the invocation, run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/review.sh" default` once to
check the engineer's personal `CODEO_REVIEW_DEFAULT` environment variable (`agy`, `both`, `claude`,
or `unset`; on exit 2, report the stderr warning and treat it as `unset`). A typed cue always
overrides it (typing `claude` skips agy even when `CODEO_REVIEW_DEFAULT=agy`); when pre-filled by
`CODEO_REVIEW_DEFAULT`, always show the manifest and wait for an explicit yes before sending. With
no cue and `unset` (or `claude`), nothing changes. When the words are ambiguous — `agy` appearing
inside an unrelated sentence, say — ask which is meant instead of guessing. The mechanics are in step 6.

## Workflow

**Check the role first, before anything else.**
<!-- point: issue/role-guard -->
Fetch `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" issue role-guard`. On exit 0 follow the
printed text, which runs the project's role check; when the check refuses, print its one line and
stop — nothing else is done. On exit 3 there is no guard and the step runs as before. On exit 1, 2
or 4 report the one `codeo:` line and carry on unguarded.
<!-- rule: issue-08 -->
A refusal from the role check ends the step. The engineer's words do not lift it; the way forward
is the container the message names.

**Check team RBAC.** Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/authz.sh" check skill issue` before
doing anything else (exits 0 immediately when `.codeo/config.json` has no `team` block). On non-zero
exit, report its `authz:` line and stop — nothing else is done; the engineer's words do not lift a
team RBAC refusal.

**Detect no-git mode.** Next, run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/authz.sh" check git-push`
(exits 0 immediately when `.codeo/config.json` has no `team` block, or when the caller holds
`owner`, `sde`, or `sdet` with git push permission). If `authz.sh check git-push` exits non-zero
(e.g. `stakeholder` / GitHub `triage` or `read` role), or if an `intake.sh` push fails with a
repository push-permission refusal, run this skill in **no-git mode**:
- Operate purely through the GitHub Issues and Projects API — never call `intake.sh draft-dir`,
  `intake.sh restore`, or `intake.sh commit`, and never attempt to push to `origin/codeo/intake`.
- Run the step 3 Q&A pass and the step 6 review gate directly in the conversation (all rules
  `issue-01` through `issue-11` still apply; if no local clone is open, skip local code skimming
  and note that in the summary).
- At step 8, instead of committing `.codeo/intake/<N>/issue.md`, post the Q&A reasoning as a
  collapsed `<details>` comment tagged with `<!-- codeo-intake-qa -->` on the newly created issue
  using `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" issue comment <N> <qa-file>` so
  `/codeo:init` and `/codeo:plan` still see the intake context. A failed comment post never fails
  the filing: report the issue number and quote the error. Still run the Backlog board move when a
  board is configured (`stakeholder` is permitted to move a new issue to Backlog).

0. **Invoked with no arguments? Stop and ask before doing anything else.**
   <!-- rule: issue-01 -->
   Don't infer the idea, bug, or problem to file from conversation context or recent activity —
   ask the engineer what they want turned into an issue. A skill delegating here always passes its
   finding, so an empty argument means a human invoked it bare. This skill is exempt from the lock
   every other skill reads: it runs before a number exists, and filing an issue is not starting work
   on it, so a bare invocation here really is ambiguous. It neither reads nor writes
   `.codeo/active`.

1. **Restate the request** as a one-paragraph problem statement before drafting anything, so
   misunderstandings surface immediately rather than after a draft is written.

2. **Explore just enough to describe the problem accurately, not to design its solution.** Search
   existing issues (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" issue search "<words>"`) to
   check this isn't a duplicate. Skim the relevant code only to confirm the problem is real and
   correctly located — don't sketch a fix.
   <!-- rule: issue-02 -->
   **For a bug report**, invoke `superpowers:systematic-debugging` and run *Phase 1: Root Cause
   Investigation* only — reproduce it, read the error, note what changed — so the issue carries
   real steps to reproduce and the observed-versus-expected behaviour rather than a description of
   a symptom.
   Stop at the end of Phase 1: a hypothesis or a fix is `/codeo:plan`'s job, and a root cause you
   suspect but have not shown goes in the draft as an open question, not a claim.

3. **Run the question-and-answer pass in the dossier — this is the skill's core, not a
   formality.** There is no issue number yet, so the file is
   `.codeo/intake/$DRAFT/issue.md`, where `DRAFT=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" draft-dir <slug>)`
   prints `new-<slug>.<login>` — the caller's own draft directory, slugged from the working title
   and renamed in step 8, so two engineers drafting the same title never share one.
   Shell state does not persist between turns: re-derive `DRAFT` with that command before every
   command below that uses it, on every resume included.
   `intake/` is ignored on every branch; the file's durable copy lives on the intake branch
   instead — see `${CLAUDE_PLUGIN_ROOT}/docs/dossier.md → Intake`. Resuming a dossier this clone
   does not have yet (it was started on another machine), run
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" restore "$DRAFT"` first.
   `${CLAUDE_PLUGIN_ROOT}/docs/dossier.md` is the format. Write the questions there as numbered
   entries and cover:
   - The problem as they see it, and where their account and the code disagree — which is right.
   - What is explicitly *out* of scope for this issue versus a follow-up.
   - What "done" looks like, concretely enough to become acceptance criteria.
   - Non-functional constraints worth recording as requirements (perf, auth, backward
     compatibility) — not how they would be satisfied.

   Ask in small batches rather than one interrogation, and only about things whose answer would
   change the issue. Commit the file to the intake branch —
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" commit "$DRAFT" "docs(codeo): issue dossier for $DRAFT"`
   — then print the path and the numbers still open, end the turn, and resume from the file when
   re-invoked; ask follow-ups as new numbers until the issue's shape stops moving. Every turn that
   writes the file ends with that commit, which is how a question left open survives the machine.

   <!-- rule: issue-03 -->
   Distinguish the two kinds of unknown.
   A question the engineer *can* answer blocks this skill and lives in the dossier. One nobody can
   answer yet is content — it goes verbatim into the draft's own open-questions text and blocks
   nothing. Silently picking an answer is neither.
   <!-- rule: issue-04 -->
   When another skill delegated here, the questions still go to the engineer; the caller supplied
   the finding, not the answers.

4. **Draft the issue body** using this section order. Include only the sections that apply; never
   omit `Description` or `Acceptance Criteria`:

   ```markdown
   ### Description

   ### Motivation / Context

   ### Key Requirements

   ### Acceptance Criteria
   - [ ] ...

   ### Out of Scope

   <!-- start section: added in step 6, never written here -->

   ### Reference
   <!-- links to related code, docs, or other issues -->
   ```

   The body has no start section when drafted: step 6 adds it with `issue-start.sh`, and it is never
   written here by hand. The template's comment lines are drafting notes and are not copied into the body.

   <!-- rule: issue-05 -->
   Acceptance criteria are checkable outcomes ("returns 404 when X"), not a contract spec — if a
   requirement implies a specific request/response shape, state the requirement in prose under
   `Key Requirements` and let `/codeo:plan` design the actual contract. When another skill
   delegated this finding, `Reference` names where it surfaced — the plan doc, the PR, or the file
   and line — so the issue can be read without that conversation.

5. **Propose Issue Type and labels** as part of the draft, not a separate question. Look up what's
   available (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" issue-types`, and
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" label list`) and pick the type from the names
   `issue-types` printed, based on content (the names are whatever the organisation defines). When
   it prints nothing — a user-owned repository has no Issue Types — propose no type at all. Propose
   only labels that already exist and fit.
   With the priority on, propose no `priority:` label here: the priority pass below is the only source of one.

   **Priority** is proposed only when the project turned it on: read
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.issue.priority == true'`. When it prints `true`,
   propose exactly one of `priority: blocker`, `priority: high`, `priority: medium` or
   `priority: low`, chosen from this rubric, with a one-line reason naming the rubric line that
   applied:
   - `blocker`: work already in flight cannot continue, or the base branch or a release is broken, until this is fixed.
   - `high`: a defect or gap that affects normal use and has no acceptable workaround, or work a committed piece of work depends on.
   - `medium`: worth doing; there is a workaround, or the effect is limited, and the default when neither `blocker`, `high` nor `low` fits.
   - `low`: polish, cleanup, or a follow-up nobody is waiting on.

   When it prints anything else, or nothing, propose no priority and add no priority label. Only the boolean true turns it on; the text "true" does not, and doctor reads it the same way. A priority a calling skill passes along is ignored; the proposal is this skill's, made at the gate.
   <!-- rule: issue-07 -->
   Set a Priority only when `issue.priority` is on and only with the engineer's approval at the review gate, as a label; never set `Effort` or any custom field.

6. **Review gate — do not skip or shortcut this:**
   - First run
     `bash "${CLAUDE_PLUGIN_ROOT}/scripts/issue-start.sh" add <body file> > <body with section>`,
     then present that body, so the engineer approves the section too; `<N>` shows where the
     number goes.
     <!-- point: issue/start-section -->
     The script reads the `issue/start-section` point itself, so the skill relays only a `codeo:`
     line the script printed. The agy `draft.md` stays the body before the section.
   - Present the full drafted title, the body with the section, proposed Issue Type, and proposed labels in the
     conversation itself, and record the same draft in the dossier,
     committed to the intake branch as in step 3. With `issue.priority` on, the draft also shows
     the proposed priority and its one-line reason.
     Changing it at the gate files the issue with the engineer's choice. If the engineer wants no priority, say the setting makes one required
     and ask again.
     If the engineer names a priority other than `blocker`, `high`, `medium` or `low`, say that only those four are accepted and ask again; do not file with a priority that is not one of them.
   <!-- rule: issue-10 -->
   **The agy review (advisory).** Only with the cue above. Claude drafts as before: the draft is
   unchanged unless the engineer asks for a change. agy reviews the draft; it never edits a draft, files an issue or approves anything.
   agy is handed only files passed to `review.sh`, never a dossier file, so write `draft.md`, the title and body without the dossier's own text, and `request.md`, the engineer's own words to a
   `mktemp -d` directory outside the repository, as plain text: leave out any dossier header line
   (`# Issue #<N> — <step>`), because the helper refuses a file that holds one. Then run
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/review.sh" manifest issue <draft.md> <request.md>`:
   it makes the same checks and copies as `run`, prints on stdout every file it would send and its
   byte count, and never calls agy. Tell the engineer, in your own words, which files and how many
   bytes will be sent; when `repoContext` is true (`review.sh settings` prints it), say that the whole
   committed tree at `HEAD` goes to Google as well and wait for an explicit yes; otherwise tell the engineer what is sent and run, and a *no* the engineer gives still means agy did not run. If the engineer
   declines the send, *go on without agy*: nothing is sent, the gate proceeds without agy's findings,
   and the intake dossier's `## Notes` records `agy declined by the engineer`. Then run
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/review.sh" run issue <draft.md> <request.md>`.
   A run can last `review.agy.timeout` + 30 s (630 s by default), longer than the Bash tool's 120 s default and 600 s maximum, so run it in the background (Bash `run_in_background`) with stdout redirected to a findings file and stderr to a log file in that same directory, wait for the completion notice (never poll or sleep), then read the exit status, the log and the file. A call that ends without a status (the tool or session stopped it) is treated as `timed out`: the same choices as exit 12.
   On success stdout is only the findings document, `{"summary": …, "findings": [{"title",
   "severity", "where", "detail"}]}`. The findings are shown beside the draft at the review gate. They are advisory: a
   `blocking` finding is a question for the engineer, not a veto. The findings are recorded in the intake dossier under `## Notes` as `### agy review — <date>`, committed with it as in step 3. Remove the directory
   afterwards, whether or not the helper succeeded.

   **When agy did not run.** The helper exits non-zero and its stderr carries
   `codeo: agy not run: <cause> — <detail>` (exit 10 not installed, 11 not signed in, 12 timed out,
   13 agy error, 14 unusable output, 15 refused input). Name the cause as a warning and ask. For a
   missing sign-in the engineer can *sign in now and retry*: they run `agy` once in a terminal (the container's shell for a container, the host otherwise), sign in there, and answer *retry*; for exit 15 (refused input) no retry helps: report the refusal and offer only *go on without agy*; for any other cause, *retry*; or *go on without agy*. Every *retry*, whatever the cause, starts over: run `manifest` again (when agy was not installed, that first `manifest` is the first announcement, since `manifest` exits 10 itself), tell the engineer which files and how many bytes are sent, ask for the explicit yes again when `repoContext` is true, and only then run the helper. Exit 2 and exit 1 print a `codeo:`
   line without "agy not run": report it as it stands, say a retry cannot fix a bad setting, and
   offer only *go on without agy*. The review is advisory, so the work goes on after the engineer's
   answer, and the dossier records `agy not run: <cause>`. Nothing falls back without the answer.

   - Nothing below this line runs while a question in the dossier is still open.
   - Surface any unknown that is going into the issue as its own open question.
   - Ask for explicit approval, requested changes, or rejection.
   - Only create anything on GitHub after approval. This mutates shared state visible to every
     engineer and can't be `git diff`'d away before it lands — this gate matters at least as much
     as `/codeo:plan`'s gate before writing a file.

7. **Create the issue through the REST API.**
   <!-- rule: issue-06 -->
   Use the REST endpoint, not `gh issue create`: `gh issue create` has no flag for the Issue Type
   and the endpoint takes it, and the response's `number` and `html_url` are the issue — take them
   from it, never reconstruct them. Read the owner and name as above, write the body to a file,
   then (the body is the one with the section from step 6, never the body before it):

   ```bash
   OWNER=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get .repo.owner)
   NAME=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get .repo.name)
   gh api "repos/$OWNER/$NAME/issues" -f title='<title>' -F body=@<body with section> \
     -f type='<type from issue-types>' -f 'labels[]=<label>' -f 'labels[]=<label>'
   ```

   When `issue-types` printed nothing, leave `-f type=…` out of the call entirely:

   ```bash
   gh api "repos/$OWNER/$NAME/issues" -f title='<title>' -F body=@<body with section> \
     -f 'labels[]=<label>' -f 'labels[]=<label>'
   ```

   The call carries at most one `priority:` label, the approved one. With the priority on, add the approved label as `-f 'labels[]=priority: <name>'` only when
   `label list` printed it. When it did not, file the issue without it. A missing priority label never fails the filing: the report names the missing label and the command that creates it,
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" label create '<label>'`, and says the issue has no priority label.

   After the create call, with the `number` from the response, edit the issue once. The PATCH runs only after `fill` exited 0; when `fill` fails the PATCH is not run, because its output file is empty or partial and would blank the body:
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/issue-start.sh" fill <N> <body with section> > <filled body>
   gh api -X PATCH "repos/$OWNER/$NAME/issues/<N>" -F body=@<filled body>
   ```

   <!-- rule: issue-11 -->
   A failed `fill` or `PATCH` never fails the filing: the issue exists, so its number is reported as usual, and handed back to a caller, with the line the command printed and the two commands that retry it, quoted with `<N>` and the file paths filled in, so the engineer can run them. When `fill` failed, those lines are the `fill` line and the retry commands, and no PATCH ran.

   This needs nothing but `gh`'s login, so it works the same on any machine; no GitHub MCP server
   is involved anywhere in this skill.

8. **Rename the dossier directory, commit it, report, and stop.** In **no-git mode**, skip the
   `.codeo/intake/` rename and `intake.sh commit` call entirely: write the Q&A summary (questions
   asked, answers given, and any advisory review notes) to a temporary file inside a `<!-- codeo-intake-qa -->`
   collapsed `<details><summary>Intake Q&amp;A context (no-git mode)</summary>...</details>` block
   and post it via `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" issue comment <N> <qa-file>`
   (a failed comment never fails the filing — report the error and continue), then proceed directly
   to the Backlog board move below. Otherwise, `.codeo/intake/$DRAFT/`
   (`new-<slug>.<login>`; re-derive `DRAFT` first, as in step 3) becomes `.codeo/intake/<N>/` now that the number exists — that is what lets
   `/codeo:init` adopt it and what keeps the reasoning that produced the issue attached to the
   issue. The draft's title had no number to carry, so in the same commit as the rename,
   rewrite its first line to `# Issue #<N> — issue`, the title every dossier carries
   (`${CLAUDE_PLUGIN_ROOT}/docs/dossier.md → The shape of a file`). Commit the rename in one step:
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" commit <N> "docs(codeo): issue dossier for #<N> — filed" --drop "$DRAFT"`.
   `--drop` removes only the caller's own draft, never another login's.
   Then, with a board (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get .board` succeeds; exit 1
   with nothing printed means no board), put the new issue in the Backlog:
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh" set <N> backlog`, with `<N>` from the created
   issue's response. It adds the issue to the board when it is not on it, and prints
   one line per project it wrote, each naming the old and the new Status. Quote them in the report.

   <!-- rule: issue-09 -->
   A failed move never fails the filing: the issue exists, so its number is reported as usual, and handed back to a caller, and the line the script printed is quoted with the fix it names (`gh auth refresh -s project` when the token lacks the `project` scope; `board.statuses.backlog` in `.codeo/config.json` when the board has no Backlog option; in a hosted web session the script says to move the card by hand). Then read the new issue's Status once:
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh" status <N>`. With no board, make no `board.sh` call at all. The Ready name is
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.board.statuses.ready // "Ready"'`, as
   `/codeo:init` reads it. `board.sh status` prints the gate project's Status name, `unset`, `none`
   (not on the board) or `unavailable` (a hosted web session); it exits non-zero on a real failure.

   Report the created issue's URL and number, then end with the closing block
   (`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block`), chosen by what was read. `/codeo:init`
   gates on Ready, so a card that is not Ready cannot start until it is marked.

   **Closing block — Ready, no board or unavailable:** the Status equals the Ready name, there is no board, or it printed `unavailable` (then say above the block that the Status could not be read in a web session): the next goal is starting the issue, the first step `/codeo:init #<N>`.

   **Closing block — not Ready:** it printed `none`, `unset` or another column (`Backlog` is what a new issue normally gets once the move at filing worked, so anything else means the move failed or never ran, or the issue sits elsewhere on the board): the next goal is getting the issue to Ready, the first step `/codeo:triage` (its *mark Ready* moves the card), then `/codeo:init #<N>`.

   **Closing block — Status unreadable:** `board.sh status` exited non-zero: quote its line, then the first step is the fix it names (for example `gh auth refresh -s project` when the token lacks the `project` scope), then `/codeo:triage`, then `/codeo:init #<N>`.

   No branch is cut. If another skill delegated here, hand the number back to it with no block and
   let it resume what it was doing.

## Hand-off

`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md` is the protocol. This skill sits outside the workflow's
lifecycle — it runs before an issue number or a branch exists, and it hands off to nobody, though it ends with a closing block naming the next step.

- **Reads** existing issues, the relevant code, and whatever context a calling skill passes.
- **Writes** the GitHub issue, and edits it once, to fill in the number of its start section, and `.codeo/intake/<N>/issue.md` — drafted under
  `new-<slug>.<login>/` and renamed once the number exists — committed only to the intake
  branch, through `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh"`, which never checks that branch
  out. Nothing on the default branch or on a feature branch: no branch cut, no commit where a PR
  could pick it up. With a board, also the new issue's card: its board Status, to Backlog only, through `board.sh`.
- **Never touches** any issue it did not file, the project's docs, code, the branch, the lock, or another skill's dossier
  file, or any board Status other than the Backlog it sets at filing. When another skill calls it, that caller records the new number in its own outcome and
  log line; this skill does not.
- **Spins out subagents** on the configured subagent model (`models.subagent`, `sonnet` when unset), passed explicitly, and prefers a direct
  `grep`/`Read` over an agent when the target is already known — see
  `${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Spinning out subagents`.

## Non-goals

- Doesn't design a solution, request/response contract, or architecture diagram — that's
  `/codeo:plan`'s purview.
- Doesn't write code or plan docs.
- Doesn't commit to the default branch or to whatever branch is checked out. Its published output
  is the GitHub issue; its dossier goes only to the intake branch, so it never lands in an
  unrelated PR and never shows up in `git status`.
- Doesn't cut a branch, open a dossier on a feature branch, or hand off to another skill —
  `/codeo:init` is a separate thing the engineer runs when they are ready for it; the closing
  block names it, after `/codeo:triage` when the board says the issue is not Ready.

## Tips

- An issue that reads well to a stranger six months from now has succeeded; one that only makes
  sense with today's context in your head has not.
- Acceptance criteria should be checkable facts, not restatements of the description.
- The questions are the work. One round of guessing costs more to undo later than three rounds of
  asking cost now.
- If drafting starts to feel like designing, stop — that's the signal `/codeo:plan` should be
  doing this part, not this skill.
