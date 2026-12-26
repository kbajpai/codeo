---
name: plan
description: Brainstorm, architect, and document a feature or change for this project before any code is written — explores existing conventions, asks clarifying questions in the dossier, produces Mermaid diagrams, checks the change's footprint against every other workflow in flight, and saves a reference doc or implementation plan under the project's docs or plans directory only after explicit review, with agy reviewing the draft on request. Trigger on "plan out", "design", "architect", before starting non-trivial implementation work, or right after /codeo:init hands off. Never writes application code.
argument-hint: "[optional: which part of the locked issue to plan]"
model: fable
---

Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

**Host runtime & plugin root.** This skill runs natively on both Claude Code (`claude` mode) and Antigravity (`agy` mode). On Claude Code, `${CLAUDE_PLUGIN_ROOT}` is set by the host; on `agy`, shell commands do not export `CLAUDE_PLUGIN_ROOT` or `PLUGIN_ROOT`, so resolve the plugin root from the directory two levels above this `SKILL.md` (default `${HOME}/.gemini/config/plugins/codeo`, or via `agy plugin list --json`) and substitute it (or prefix `CLAUDE_PLUGIN_ROOT="<path>"`) wherever `${CLAUDE_PLUGIN_ROOT}` appears below. On `agy`, use native tools (`read_file`, `edit_file`, `write_file`, `run_command`, `invoke_subagent`) in place of Claude tool names (`Read`, `Edit`, `Write`, `Bash`, `Agent`), follow chained skills (including `superpowers:*`) by reading their `SKILL.md` directly instead of calling a `Skill` tool, use `run_command` with `WaitMsBeforeAsync` instead of `run_in_background`, and read host-adapted subagent models from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/host.sh" models`. Single-engine isolation is the default: in `claude` mode, cross-engine `agy` calls require explicit opt-in (`CODEO_CROSS_ENGINE=1` or `"review": {"crossEngine": true}` in `.codeo/config.json`; otherwise `review.sh` exits 16 with the single-engine message), and in `agy` mode `claude` is never invoked or required. In single-engine mode, advisory draft review via `review.sh` is off by default; in `claude` mode it runs only with explicit cross-engine opt-in.

# Planning `$ARGUMENTS`

This skill produces a reviewed planning artifact under the project's docs or plans directory. It
never edits application code — that is a separate, later step, `/codeo:implement`, which hands the
plan to `superpowers:executing-plans` or `superpowers:subagent-driven-development` once this
skill's output is approved.

This is the pipeline's thinking step, so it runs on the strongest model available and draws on
whatever `superpowers:*` skill fits the work — `brainstorming` and `writing-plans` below are the
two that always apply, not the only two it may use. A skill that would sharpen the design is worth
the tokens here; this is the one place in the flow where that trade is obviously correct.

Where things go is read from the project's config, never assumed:

```bash
DOCS=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.docsDir // "docs"')
PLANS=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.plansDir // "docs/plans"')
INVARIANTS=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get .invariants)
ENV_RESOURCE=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get .environment.resource)
WIKI=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.modules[]? | select(. == "wiki")')
```

`$DOCS` and `$PLANS` always have a value. The other three exit 1 with nothing printed when the key
is absent, and that is an answer, not a failure: no invariants document (nothing to check the plan
against), no shared environment (no environment tasks and no lease marker — step 8), no `wiki`
module (no wiki pages to name, and the footprint's `wiki:` line says `none`). The test suites the
plan's proofs run are the config's `suites[]`, each with a `name`, the `paths` that trigger it, and
its `build` and `test` commands, and an optional `filter` — a command template that runs one test,
`{}` standing for the test's name (`pytest -k {}`, say):

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.suites[]? | .name'
bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.suites[]? | select(.name == "<suite>") | .test'
```

(and the same with `.build`, `.filter` or `.paths[]?`). The `?` forms matter: an absent array or
field then exits 1 with nothing printed rather than a config fault. No suites configured is an
answer too: each task then names its own proof command in full (step 8).

**Engine cue.** The engineer's words in the invocation can add a second opinion on the plan's draft:
`agy`, `agy & claude`, `agy and claude` or `both`. Claude drafts as before whatever the words; agy
only reviews the draft. Since Claude drafts anyway, `agy & claude`, `agy and claude` and
`both` mean the same here as `agy`. Nothing in the project's configuration turns agy on. When no cue
is typed in the invocation, run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/review.sh" default` once to
check the engineer's personal `CODEO_REVIEW_DEFAULT` environment variable (`agy`, `both`, `claude`,
or `unset`; on exit 2, report the stderr warning and treat it as `unset`). A typed cue always
overrides it (typing `claude` skips agy even when `CODEO_REVIEW_DEFAULT=agy`); when pre-filled by
`CODEO_REVIEW_DEFAULT`, always show the manifest and wait for an explicit yes before sending. With
no cue and `unset` (or `claude`), nothing changes. When the words are ambiguous — `agy` appearing
inside an unrelated sentence, say — ask which is meant instead of guessing. The mechanics are in step 9.

## Workflow

**Check the role first, before anything else.**
<!-- point: plan/role-guard -->
Fetch `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" plan role-guard`. On exit 0 follow the
printed text, which runs the project's role check; when the check refuses, print its one line and
stop — nothing else is done. On exit 3 there is no guard and the step runs as before. On exit 1, 2
or 4 report the one `codeo:` line and carry on unguarded.
<!-- rule: plan-09 -->
A refusal from the role check ends the step. The engineer's words do not lift it; the way forward
is the container the message names.

**Check team RBAC.** Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/authz.sh" check skill plan` before
doing anything else (exits 0 immediately when `.codeo/config.json` has no `team` block). On non-zero
exit, report its `authz:` line and stop — nothing else is done; the engineer's words do not lift a
team RBAC refusal.

0. **Read `.codeo/active` before anything else.** The lock names the issue this workflow is
   bound to, which is what makes a bare invocation unambiguous here — the engineer named the issue
   when they ran `/codeo:init`. No lock means no workflow here: name `/codeo:init #<N>` as the
   step that was skipped — or, when the project's host workflow binds the lock in another checkout,
   say to run this step there — and stop. A lock whose `branch` disagrees with
   `git branch --show-current`, or an argument naming a different issue, is a hard stop too.
   `${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → The lock` has all three checks. `<N>` below is the
   lock's `issue`.
   <!-- rule: plan-10 -->
   Then run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/lock.sh" verify`: it proves the person acting
   owns this workflow. On exit 0 carry on. On exit 3 print its line and ask the engineer whether to carry on alongside that live session;
   run `verify --confirm-live "<the engineer's exact words>"` only on their answer in so many words, never inferred,
   and a no answer stops. When this step needed `--override`, the exit 3 recorded nothing: re-run with the same
   `--override "<words>"` beside `--confirm-live "<words>"` (the script accepts both together). On exit 1 print its one line and stop — nothing else is
   done. Pass `--override "<the engineer's exact words>"` only when the engineer has said in so
   many words to take the workflow over; it is never inferred, and a refusal that says it could
   not check is not lifted by it. The override line the script writes under `## Notes` goes into this skill's next dossier commit. The role check's refusal above has no override.

1. **Read what came before, then restate the request.** Read `.codeo/<N>/init.md` — its
   `## Outcome` carries the issue restated, the acceptance criteria verbatim, and what intake left
   open, so don't re-fetch the issue or re-ask what it already answers — and `.codeo/<N>/issue.md`
   when `init` adopted one. An argument, when there is one, narrows scope *within* the locked issue
   rather than replacing it. Then skim the project's agent instructions (its `CLAUDE.md` or
   equivalent), the pages under `$DOCS` for the area the change touches — and, with the `wiki`
   module, the wiki pages for it — and recent plans under `$PLANS` for prior art, terminology, and
   conventions already in use. With `$INVARIANTS` set, read that document in full: it is what the
   plan is checked against at step 8. Don't reinvent a pattern that already exists in this
   project.

2. **Explore read-only.** Look at the actual code, the shared abstractions, and the test patterns
   the change would touch, so the plan is grounded in what's really there rather than assumed
   structure. For anything beyond a quick, targeted lookup, delegate to an Explore agent, on the
   configured subagent model (below).

3. **Invoke `superpowers:brainstorming` via the Skill tool, then write the questions into the
   dossier.**
   <!-- rule: plan-01 -->
   Brainstorming runs *before* the questions, not after — superpowers' own rule is that it
   precedes any creative work, and it is what structures this exploration. Then open
   `.codeo/<N>/plan.md` and put everything materially ambiguous in it as numbered questions:
   scope, which components are affected, PR-splitting preference, non-functional requirements.
   This is the step that most needs a file rather than the conversation — planning questions take
   prose to answer and they arrive in batches. `${CLAUDE_PLUGIN_ROOT}/docs/dossier.md → The shape
   of a file` is the format, and `${CLAUDE_PLUGIN_ROOT}/docs/dossier.md → Questions, and the cycle`
   the rules for a question.

4. **Stop until they are answered.**
   <!-- rule: plan-02 -->
   Commit `.codeo/<N>/plan.md` and push before saying anything — staged by name, with the subject
   `docs(codeo): plan dossier for #<N> — Q<first>-Q<last> raised`
   (`${CLAUDE_PLUGIN_ROOT}/docs/dossier.md → Durability`). This is the stop that hands control
   back to a human indefinitely, so it is the one that most needs to survive the machine. Append
   this invocation's `## Log` line first, `- <date> — Q<first>-Q<last> raised · cost: …`, as at step 10
   sub-step 4, with its cost and its time part: the one clock snapshot is taken right before writing
   that line, and the compact table is printed (step 11 says where) above what the stop prints only when `clock.chat` is `step`. Then
   print the dossier's path and the numbers still open, and end the turn. Do not draft past an
   unresolved unknown. Re-invoking this skill resumes *from the file*: re-read it, take the
   answers, and either raise follow-ups as new numbers or carry on. Raise the follow-ups — a plan
   drafted around a half-answer costs more to unpick later than another round costs now.
   <!-- rule: plan-03 -->
   When exploration turns up real work that doesn't belong in this plan, neither widen the scope
   to absorb it nor drop it: delegate it to `/codeo:issue`, which files it as its own issue and
   hands the number back.

   When the project's role check refuses the call,
   record the finding in this skill's own dossier as a line under `## Notes` that promises the
   later work and carries no issue number — the form `/codeo:triage` collects once the dossier
   is archived — and say to file it with `/codeo:issue` in the checkout the project's role check allows.

5. **Decide the output's shape, and say so before drafting.**
   <!-- point: plan/plan-shape -->
   Fetch the project's house conventions with
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" plan plan-shape`: on exit 0, follow the
   printed text — exemplar plans and reference docs to match, and the sections the project's
   documents carry — as it adds to or narrows the shapes below; on exit 3, use the generic shape
   below as it stands; on exit 1, 2 or 4, report the one `codeo:` line it printed to the engineer
   and use the generic shape.
   - **`$DOCS/<slug>.md`** (a status banner and a `## Contents` table of contents) when the output
     is a *standing decision or subsystem reference* that will still be read long after the work
     ships.
   - **`$PLANS/YYYY-MM-DD-<slug>.md`** (Goal / Architecture / Tech Stack / Spec / Global
     Constraints, checkbox tasks, opening with the `REQUIRED SUB-SKILL` banner that
     `superpowers:writing-plans` writes) when the output is a *scoped, executable body of work*
     meant to be picked up task-by-task.
   - If both apply — a real architectural choice plus concrete build steps — produce the plan doc
     with a `**Spec:**` line pointing at a `$DOCS/<slug>.md` reference doc, creating or updating
     that reference doc too.

6. **Pull in `engineering:system-design`** via the Skill tool when the work involves new
   components, data flows, or API/service boundaries, to structure the deep-dive (data model, API,
   caching, error handling, scale).

7. **Pull in `engineering:architecture`** via the Skill tool whenever a real technology or
   architectural choice is being decided, even if the final artifact is an implementation plan
   rather than a standalone ADR. Fold its Context / Decision / Options Considered / Trade-off
   Analysis / Consequences / Action Items structure into the doc chosen in step 5 instead of always
   emitting a separate file.

   <!-- rule: plan-08 -->
   A missing optional plugin means apply its structure directly; a missing required skill is a
   stop. Steps 6 and 7 use the `engineering` plugin, which is optional and may not be installed
   where this runs. When its skill is not listed, apply the structure above directly — the section
   names are all this step needs — and say in `plan.md`'s `## Log` line that the skill was
   unavailable. The `superpowers:*` skills are different: the pipeline requires them, and a missing
   one is a broken installation, so stop and say to install `superpowers` (`/codeo:doctor`'s
   `superpowers` check reports it).

8. **Draft the document** — pull in `superpowers:writing-plans` via the Skill tool when step 5
   chose a plan under `$PLANS`, since that skill owns the task-decomposition shape the plans use.
   Follow the convention chosen in step 5 exactly: section names, ordering, and tone should match
   the existing files under `$DOCS` and `$PLANS` rather than invent a new format. Add Mermaid
   diagrams (fenced ` ```mermaid ` blocks) wherever they clarify flow, state, or sequencing; they
   render natively in Markdown on GitHub, so the diagram travels with the doc. With `$INVARIANTS`
   set, check the draft against that document and state under Global Constraints each invariant
   the change touches and how the plan keeps it; with none set, there is no such check to make.

   <!-- rule: plan-04 -->
   **Every task in a plan under `$PLANS` ends with its own proof of done**: the exact command and
   the result it must give. Each task is executed by a subagent that sees only the plan, so "done"
   has to be something it can run rather than something it has to judge.
   <!-- point: plan/proof-of-done -->
   Fetch the project's form for it with
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" plan proof-of-done`: on exit 0, follow the
   printed text; on exit 3, the proof is the default — for the configured suite whose `paths` the
   task touches, the suite's `filter` with `{}` replaced by the name of the test the task writes; a
   suite without `filter` has no single-test form, and its whole `test` command is the proof. A
   task with no test to write is proved by the suite's `build`; a documentation-only task by a
   check the task names — the documentation builds, its links resolve, or the suite's `build` —
   never by no proof at all. On exit 1, 2 or 4, report the one `codeo:` line and use the default.
   With no suites configured, the task names its proof command in full — whatever runs the check
   it writes. Name the suite and the test, never a tool the config does not name. Write the tasks the
   way `superpowers:test-driven-development` runs them — the failing test first, its expected
   failure, then the code that makes it pass — so that check exists before the code it proves.

   **Mark the tasks the engineer runs on their own host.** A task the engineer runs on their own
   machine, not in this session's shell — a build or run there — is marked with a line
   `Runs on: the engineer's host`. That is every such task when the lock's `host` is not `local`,
   and also when it is `local` on Windows: the checkout is the same, but Claude Code then runs
   commands in Git Bash while the engineer may type in PowerShell or cmd. Its command is neutral —
   one command a shell passes through unchanged: no shell variable or substitution (`$PWD`,
   `$(…)`), no nested quotes or single-quoted arguments, no glob, no `~`, no `./script` path, no
   `&&` or line continuation, because bash, PowerShell and cmd read these differently. Anything
   longer becomes a script in the repository, run as one command,
   in a language the engineer's host is known to have.
   Where none is known, the script cannot be neutral: it is asked about and labelled like any other command that cannot be neutral.
   A command that cannot be neutral is asked
   about and then labelled: the plan asks which shell they use as a numbered question in plan.md
   (`.codeo/<N>/plan.md`), repeats step 4's stop (commit, push, end the turn; resume from the
   file), and labels the command `Shell: <name>`. A `host: local` lock on any platform but Windows
   needs no question. The reason: the session's shell tells nothing about the machine the engineer
   types on (#67's Task 3 wrote bash that failed in their PowerShell). `Runs on:` and
   `Needs lease:` are independent: a task on the engineer's own machine against the environment
   carries both markers, each on its own line, in either order, and a `Needs lease:` task is not a
   host task by itself.

   **Name the documentation the change moves.** A change to what the application does — an
   endpoint, a flow, a status, a configuration key, a screen, a deployment step — makes some page
   under `$DOCS` (and, with the `wiki` module, some wiki page) wrong the moment it merges. Find
   which, and give each its own task: the page, the section, and what it must say afterwards, with
   any diagram that has to change. A flow, a sequence or a state machine is Mermaid. A change that
   moves no page says so in one line under Global Constraints, so `/codeo:qc` can tell a
   deliberate "nothing to document" from a forgotten one. The *why* stays in the plan and the
   reference docs; the documentation task describes what the system does and links there.
   <!-- point: plan/wiki-rules -->
   Fetch the project's documentation rules with
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" plan wiki-rules`: on exit 0, follow the
   printed text — how its pages are written, linked and indexed, and which diagrams are drawn with
   which tool — for every documentation task; on exit 3, the rules are only the conventions the
   existing pages under `$DOCS` already follow; on exit 1, 2 or 4, report the one `codeo:` line and
   use those conventions.

   **Mark the tasks that need the shared environment, and put them last** — when one is
   configured. With `$ENV_RESOURCE` empty there is no shared environment: no task carries a lease
   marker, and every task is proved in the issue's own checkout. With one, a task that runs against
   the environment rather than in this checkout — deploys to it, runs something there, changes it
   — carries a line `Needs lease: <the value of $ENV_RESOURCE>`. Everything else runs in the issue's
   own checkout — builds and the configured suites, in parallel with every other issue — so order
   the plan with every task the suites can prove first, and the environment tasks after them, and
   say so under Global Constraints. The reason is the lease: `/codeo:implement` takes it at the
   first `Needs lease:` task and keeps it until `/codeo:qc`'s clear verdict releases it, so every
   task placed after the first environment task holds the environment away from every other issue
   while it runs — `${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Parallel workflows`. Whether a review
   round needs the environment again is not the plan's business: `/codeo:implement` decides that
   from `scope.sh`'s `deploy=` line.
   <!-- point: plan/environment-lease-notes -->
   Fetch the project's notes on environment tasks with
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" plan environment-lease-notes` when
   `$ENV_RESOURCE` is set: on exit 0, follow the printed text — what counts as an environment task
   here, and anything the project says about holding the lease; on exit 3, there are none and the
   paragraph above is the whole rule; on exit 1, 2 or 4, report the one `codeo:` line and carry on
   without notes.

   **Check the footprint against every other workflow in flight.** Draft the `### Footprint`
   block (`${CLAUDE_PLUGIN_ROOT}/docs/dossier.md → The footprint`) from the plan's File Structure
   (`files:`), its wiki tasks (`wiki:`, the page names — `none` without the `wiki` module), and the
   exclusive resources it changes (`exclusive:`, names from
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.resources[]? | .name'` — nothing printed
   means none are configured — whose `paths` the plan's files fall under; a parameterised one is
   written `<name>:<suffix>`). A plan whose files fall under a configured resource's `paths` has
   that resource listed under `exclusive:`, never left to judgment. A parameterised resource's
   suffix is the path segment the first wildcard of the matching glob stands for, up to the next
   `/`: `skills/close/SKILL.md` under `skills/**` and
   `tests/close-skill.test.sh` under `tests/*-skill.test.sh` both give `skill:close`, and
   a file matching several globs gives several entries. A path with no directory segment where the
   wildcard stands (a file directly under `skills/`) names no lease and is not listed under `exclusive:`. `exclusive:` never
   lists `$ENV_RESOURCE`: the later steps lease the environment from its first task, not the plan.
   `sequenced:` is the fourth key and reads `none` when no overlap question was raised; step 10 fills it in
   when an overlap question is answered. A key with nothing under it says
   `none`, and `dossier-check.sh` fails a footprint that lacks any of the four. Then run
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/inflight.sh" --except <N>` — one block per other workflow:
   its issue, branch, assignee, last finished step, its plan's footprint lines when it has one,
   and the files its branch has changed — and compare. Each overlap becomes a numbered question in
   `plan.md`: shared files, a shared page, or above all a shared `exclusive` resource. The
   question names the other issue as `#M`, its branch, its assignee, its step and exactly what
   overlaps — a path, a page, or `exclusive:<name>` — and offers *proceed and coordinate* ·
   *sequence after #M* · *re-scope*. Quote `#M` and the printed token verbatim (`wiki:<Page>`,
   `glob:<glob>`, `exclusive:<name>`, or the path), as at step 10 sub-step 2: that is what lets
   `overlap.sh` recognise the pair as already raised.
   <!-- rule: plan-05 -->
   For an `exclusive` overlap, recommend sequencing: two changes to one exclusive resource on
   parallel branches do not merge cleanly, whatever the diff looks like. The gate below waits on
   these like any other open question. A workflow that is only at `init` has no footprint yet, so
   say so rather than assuming it touches nothing — its `changed:` line is all there is to compare.

9. **Review gate — do not skip or shortcut this:**
   - **Write the draft to a preview file first**, then present it in the conversation. The file
     goes under `.codeo/<N>/` as `plan-draft.md` (and `<slug>-draft.md` for a reference doc) — a
     Mermaid diagram is unreadable as fenced text, and a long draft can exceed what one message may
     carry, so the file is what the engineer actually reviews; the conversation carries the whole
     draft too, or a faithful summary plus the path when it will not fit.
     <!-- rule: plan-07 -->
     The draft file is a working artifact: it is not committed, and it is deleted once the real
     file under `$PLANS` or `$DOCS` is written after approval — which itself stays unstaged, below.
   <!-- rule: plan-12 -->
   **The agy review (advisory).** Only with the cue above. Claude drafts as before: the draft is
   unchanged unless the engineer asks for a change. agy reviews the draft; it never edits a draft, files an issue or approves anything.
   agy is handed only files passed to `review.sh`, never a dossier file, so write `draft.md`, a copy of the draft under review (`plan-draft.md`, or the `<slug>-draft.md` reference document when the output is one), and `criteria.md`, the issue's acceptance criteria taken from the GitHub issue body, never from `issue.md`, so no dossier text or header is copied (read the body with `gh api repos/<owner>/<name>/issues/<N> --jq .body`, `<owner>` and `<name>` from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get .repo.owner` and `.repo.name`, `<N>` the lock's issue, and keep only its acceptance-criteria section), to a
   `mktemp -d` directory outside the repository, as plain text: leave out any dossier header line
   (`# Issue #<N> — <step>`), because the helper refuses a file that holds one. Then run
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/review.sh" manifest plan <draft.md> <criteria.md>`:
   it makes the same checks and copies as `run`, prints on stdout every file it would send and its
   byte count, and never calls agy. Tell the engineer, in your own words, which files and how many
   bytes will be sent; when `repoContext` is true (`review.sh settings` prints it), say that the whole
   committed tree at `HEAD` goes to Google as well and wait for an explicit yes; otherwise tell the engineer what is sent and run, and a *no* the engineer gives still means agy did not run. If the engineer
   declines the send, *go on without agy*: nothing is sent, the gate proceeds without agy's findings,
   and `plan.md`'s `## Notes` records `agy declined by the engineer`. Then run
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/review.sh" run plan <draft.md> <criteria.md>`.
   A run can last `review.agy.timeout` + 30 s (630 s by default), longer than the Bash tool's 120 s default and 600 s maximum, so run it in the background (Bash `run_in_background`) with stdout redirected to a findings file and stderr to a log file in that same directory, wait for the completion notice (never poll or sleep), then read the exit status, the log and the file. A call that ends without a status (the tool or session stopped it) is treated as `timed out`: the same choices as exit 12.
   On success stdout is only the findings document, `{"summary": …, "findings": [{"title",
   "severity", "where", "detail"}]}`. The findings are shown beside the draft at the approval gate. They are advisory: a
   `blocking` finding is a question for the engineer, not a veto. The findings are recorded under `plan.md`'s `## Notes` as `### agy review — <date>`. Remove the directory
   afterwards, whether or not the helper succeeded.

   **When agy did not run.** The helper exits non-zero and its stderr carries
   `codeo: agy not run: <cause> — <detail>` (exit 10 not installed, 11 not signed in, 12 timed out,
   13 agy error, 14 unusable output, 15 refused input). Name the cause as a warning and ask. For a
   missing sign-in the engineer can *sign in now and retry*: they run `agy` once in a terminal (the container's shell for a container, the host otherwise), sign in there, and answer *retry*; for exit 15 (refused input) no retry helps: report the refusal and offer only *go on without agy*; for any other cause, *retry*; or *go on without agy*. Every *retry*, whatever the cause, starts over: run `manifest` again (when agy was not installed, that first `manifest` is the first announcement, since `manifest` exits 10 itself), tell the engineer which files and how many bytes are sent, ask for the explicit yes again when `repoContext` is true, and only then run the helper. Exit 2 and exit 1 print a `codeo:`
   line without "agy not run": report it as it stands, say a retry cannot fix a bad setting, and
   offer only *go on without agy*. The review is advisory, so the work goes on after the engineer's
   answer, and `plan.md`'s `## Notes` records `agy not run: <cause>`. Nothing falls back without the answer.

   - Anything still unresolved goes back to the dossier as a new numbered question, and the gate
     waits. A draft presented over an open question asks the engineer to approve a guess.
   - Ask the engineer explicitly to approve, request changes, or reject.
   - Only write the file under `$PLANS` or `$DOCS` after approval.
   - Do not `git commit` or open a PR automatically. Leave the new or changed file unstaged so the
     engineer reviews it via `git diff`/`git status` like any other change in this project.
     Committing or opening a PR is a distinct step the engineer asks for separately, never implied
     by "save the plan."

10. **Check the footprint as written, then write `plan.md`'s `## Outcome` before reporting
    anything.** The checks come first and the outcome last, because an `## Outcome` that is not
    `_Pending — written at the hand-off._` tells every other workflow, through `inflight.sh`, that
    this one is past `plan` — and no outcome is written while a question is open
    (`${CLAUDE_PLUGIN_ROOT}/docs/dossier.md → The gate`).

    1. **Write the footprint down.** Put the `### Footprint` block, as step 8 drafted it and the
       answers since have amended it (its `sequenced:` line records each overlap question answered, and
       stays `none` only when no overlap question was raised), under `plan.md`'s `## Notes`,
       leaving `## Outcome` pending.

       **After a send-back, make the draft cover the branch.**
       On a pass after a send-back, `## Outcome` is not pending: it holds the earlier rounds, which
       stay as written, and "pending" in sub-steps 1-3 means no new round is written yet.
       On a pass after a send-back, sub-step 1 removes the earlier round's `### Footprint` block and puts the draft under `## Notes`
       as its first edit: the block is the only one `overlap.sh` would otherwise union with the
       new one. That removal is the one edit an answered round ever takes
       (`${CLAUDE_PLUGIN_ROOT}/docs/dossier.md → What a finished dossier looks like`).
       A block written after a send-back covers the branch, not only this round, so
       run `overlap.sh --outside <N>` and add every path it prints to `files:` before committing it;
       `qc-verdict` fails the pull request if one is still missing. A non-zero exit, with or without an
       `overlap: cannot diff …` or `overlap: cannot resolve …` line, is a stop to report, never "no
       overlap".

       <!-- rule: plan-11 -->
       An overlap question's answer is written to the footprint's `sequenced:` line before the footprint is committed:
       `after #M — <why> (Q<k>)` for *sequence after*, `beside #M — <what overlaps> (Q<k>)` for
       *proceed and coordinate*,
       `rescoped — <what was dropped> because of #M (Q<k>)` for *re-scope*,
       `locked — <resource> behind #M (Q<k>)` for an exclusive overlap the lease settles,
       `none` when no overlap was raised.

       Several clauses on the `sequenced:` line are separated by `; `.

       Commit it alone, staged by name, with the subject
       `docs(codeo): plan dossier for #<N> — footprint`, and push.
       <!-- rule: plan-06 -->
       Only now run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlap.sh" <N>` — step 8 compared a
       draft, which `overlap.sh` cannot read; it reads the `### Footprint` in this checkout's
       `plan.md`, wherever in the file it sits, and every other workflow's pushed branch. It prints
       one `M<TAB>what` line per overlap not already raised in this issue's dossiers, where `what`
       is a path, `glob:<glob>`, `wiki:<Page>` or `exclusive:<name>`, and nothing when there is
       none. A non-zero exit, with or without an `overlap: cannot diff …` or `overlap: cannot resolve …` line,
       is a stop to report, never "no overlap". An `overlap: skipping #<M>'s changed paths` warning
       with exit 0 is quoted to the engineer, and the step carries on with that workflow's
       footprint alone.
    2. **Raise what it prints.** Each line becomes a numbered question that quotes `#M` and the
       printed `what` verbatim — `overlap.sh` drops a pair as already raised only when a `### Q`
       block names both — together with the other issue's branch, assignee and step from
       `inflight.sh`, and the options *proceed and coordinate* · *sequence after #M* ·
       *re-scope*; for `exclusive:` a lock replaces *sequence after*. With any question raised,
       commit and push the dossier as at step 4 and stop, `## Outcome` still pending. Re-invoked
       once they are answered, amend the footprint in `## Notes` and run this step again from
       sub-step 1, which commits it (skip the commit when the footprint is unchanged).
    3. **Take the locks the footprint names.** For each `exclusive` entry,
       `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" lease take <resource> <N> "<plan slug>"`. A
       refusal names the holder: record the wait
       (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" lease wait <resource> <N>`), write it under
       `## Where this stands`, commit, push, and stop with `## Outcome` still pending — the
       hand-off waits for the lock as `implement` waits for the environment; re-invoked, run this
       step again from sub-step 1. For exclusive resources the lock replaces *sequence after*;
       `sequenced:` records that lock as `locked — <resource> behind #M (Q<k>)` for any exclusive
       overlap question the lock answers, whether the lease is taken at once or waited for, with #M the
       workflow the question named; it is written with the answer, before the footprint is committed. A
       *proceed and coordinate* or *re-scope* answer as `beside #M` or `rescoped`, not dropped;
       every form is listed at sub-step 1.
       In a hosted web session the lease verbs are refused until the override recorded at step 0 (lock.sh verify --override) is in init.md.
    4. **Write the outcome — only when nothing was raised and every lock is held.** Nothing in
       `.codeo/<N>/plan.md` may still be open. The outcome is the plan file's path, the shape
       chosen in step 5, the decisions made and the options rejected, the documentation pages the
       plan will change, any intake question this skill resolved, and — last, by the
       dossier convention — the `### Footprint`, moved out of `## Notes` to end it
       (`${CLAUDE_PLUGIN_ROOT}/docs/dossier.md → The footprint`). Append one `## Log` line —
       `- <date> — planned: <plan path> · cost: <output of bash "${CLAUDE_PLUGIN_ROOT}/scripts/usage.sh" plan>`
       (or `cost: unavailable` and why, when it cannot run), naming any `/codeo:issue` number
       filed and any optional skill that was unavailable.
       Take this invocation's one clock snapshot right before writing that line: the snapshot goes to `${TMPDIR:-/tmp}/codeo-clock-<N>-plan.json` (<N> is the issue number the lock names; a plan that tracks no issue has no <N> and uses the fixed name `${TMPDIR:-/tmp}/codeo-clock-plan.json` in every call below and at the table step; shell variables do not survive between Bash calls, so every call names this path itself):
       `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" snap plan >"${TMPDIR:-/tmp}/codeo-clock-<N>-plan.json"`, and append the output of
       `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" log "${TMPDIR:-/tmp}/codeo-clock-<N>-plan.json"` right after usage.sh's output, so the line reads
       `… · cost: <usage.sh output> · time: …`. When `clock.sh` exits non-zero, write ` · time: unavailable`
       there instead, never an estimate.
       Commit the dossier, staged by name, with
       the subject `docs(codeo): plan dossier for #<N>`, and push, as at step 4. A failed push is
       loud but not fatal (`${CLAUDE_PLUGIN_ROOT}/docs/dossier.md → Durability`).

       After a send-back from `/codeo:qc`, the earlier rounds stay as they were written: this
       pass's outcome goes beneath them as the next `### Round <n>` (the unheaded first is round
       1), with the date as its first line and, on the next line, `(send-back from qc.md round <k>)`
       naming the `qc.md` round it answers. The new `### Footprint` replaces the earlier round's:
       sub-step 1 already removed the old block, because `overlap.sh` and `inflight.sh` read every
       block in the file, and a stale one goes on producing overlaps; moving the new block out of
       `## Notes` to end the new round is all that is left to do.

11. **Report** the file path and a one-line summary.
    Immediately above the closing block print the output of
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" table "${TMPDIR:-/tmp}/codeo-clock-<N>-plan.json"`, which is empty unless `clock.chat` is `step`; when it is not empty, copy it into your own message text (not left in the tool output, which the chat collapses) (the same snapshot the exit's Log line used, taken right before that line), or, when `clock.sh` could not run or stopped on an invalid `clock.*` value, `clock: unavailable — <the one line it printed>` in its place (the line names the key, so an invalid `clock.*` value is shown there); a Log line written then still ends with its time part, because `snap` and `log` read no setting, and ` · time: unavailable`, never an estimate, only when `snap` or `log` itself failed; then `rm -f "${TMPDIR:-/tmp}/codeo-clock-<N>-plan.json"`. Exits that write no time part and print no tables, and take no snapshot: a role-guard or lock stop, which prints one line and writes no Log line. Its question stop (step 4, or step 8's shell question) writes the Log line as at step 10 sub-step 4, with the time part, and prints the compact table only when `clock.chat` is `step`.
    Then end with the closing block
    (`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block`): the next goal is building the plan,
    the steps are to review and commit it and then run `/codeo:implement`. If this plan tracks a GitHub issue but no branch
    exists yet, `/codeo:init #<number>` is the step that was skipped — it runs upstream of this
    one.

## Hand-off

`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md` is the protocol; this is this skill's half of it.

- **Reads** `.codeo/<N>/init.md` and `issue.md`, the pages under `$DOCS` (and the wiki pages,
  with the `wiki` module), the plans under `$PLANS`, the invariants document when one is
  configured, the codebase, the project's overlay sections for this skill, and every other
  in-flight workflow's footprint through `inflight.sh` and `overlap.sh`.
- **Writes** `$PLANS/YYYY-MM-DD-<slug>.md` or `$DOCS/<slug>.md`, and `.codeo/<N>/plan.md` — its
  questions, its `## Outcome`, and one `## Log` line per invocation — committed and pushed on
  every turn it writes it; and the leases on the exclusive resources its footprint names, through
  `intake.sh lease`. The plan doc itself stays unstaged — it is awaiting the engineer's approval;
  the dossier is not.
- **Never touches** the issue's text, the documentation pages other than the reference doc step 5
  chose (it names them; `/codeo:implement` writes them), code, the branch, the lease on
  `$ENV_RESOURCE`, or another skill's dossier file.
  An intake question this skill resolves is recorded in its own `## Outcome`, never struck from
  `init.md`.
- **May call** `/codeo:issue` for out-of-scope findings — a call, not a hand-off: control
  returns, and this skill records the number in its own outcome and log line
  (`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → A call is not a hand-off`).
- **Hands off to** `/codeo:implement`, naming the committed plan file — and only once nothing in
  `.codeo/<N>/plan.md` is still open.
- **Spins out subagents** on the configured subagent model (`models.subagent`, sonnet when unset),
  passed explicitly, and prefers a direct `grep`/`Read` over an agent when the target is already
  known — see `${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Spinning out subagents`.

## Non-goals

- Doesn't author a GitHub issue itself — that's `/codeo:issue`'s purview. This skill consumes a
  filed issue as input, and may delegate an out-of-scope finding back to that skill, but it never
  writes the issue's text.
- Doesn't write or edit application code, or run its own build/test/review loop — that's
  `/codeo:implement`'s purview once this skill's doc is approved and committed.
- Only creates or modifies files under `$PLANS` and `$DOCS`, besides its own dossier and the
  draft files beside it.

## Tips

- State constraints up front (as plans do under "Global Constraints") rather than discovering
  them mid-draft.
- Name explicit options when a real choice is being made — "we considered X, Y, Z" — even if the
  answer seems obvious; that's what the ADR's Options Considered table is for.
- A plan that reads as a checklist of surprises for the implementer has failed; a plan that reads
  as a checklist of already-resolved decisions has succeeded.
