# Skills

This page describes each codeo skill: what it is for and when it triggers, what it reads and writes, where it hands off and what it refuses to do, and which extension points it registers. The sections follow the order a workflow meets the skills in, then the three that stand apart from the workflow: `setup`, `doctor` and `meta`. `docs` and `release` follow `cleanup`.

Every skill runs natively on either engine, Claude Code or `agy` (the Antigravity CLI; [the engine](../.devcontainer/README.md#running-on-claude-or-agy)). By default one engine does the whole workflow: under Claude Code, calling `agy` as a second reviewer is an opt-in ([the second reviewer](review-engine.md)). Where a skill below says it never runs on agy, it means the skill has no `agy` review to ask for, not that `agy` cannot run the skill.

Six skills form the pipeline: `issue`, `init`, `plan`, `implement`, `qc` and `close`. They run in that order inside one workflow, and the workflow is bound to one issue by the lock (`.codeo/active`, written by `init` and released by `close`). Each skill hands the next one a dossier file, `.codeo/<N>/<skill>.md`, under the protocol in `docs/handoff.md`. `qc` can send a change back to `implement` or `plan`, and `close` can send review feedback or a conflict with the base branch back to `implement`. `issue` runs before an issue number or a branch exists, so it sits outside the lock.

`triage` runs outside the lock too, between workflows: it collects the loose ends development left behind and routes anything worth filing through `issue`. `cleanup` also runs outside the lock, in the checkout the project's role check allows, and only prints: it proves which finished issues' dev containers can go and prints the commands that remove them. `docs` also runs outside the lock, in the checkout the project's role check allows: it refreshes the docs and man pages, which arrive as a pull request on the engineer's yes, and the pages of the project's GitHub wiki, which are pushed on the engineer's yes (see [the generated user wiki](wiki.md)). `release` also runs outside the lock, in codeo's own repository: it cuts and publishes a release of the plugin. `setup`, `doctor` and `meta` are not part of any workflow: `setup` creates the project's codeo state, `doctor` checks that the project is ready and `meta` shows the live facts of the container, sandbox or checkout and the record of the host that created it. `meta` and `doctor` are standalone and lock-free.

```mermaid
flowchart LR
    issue --> init --> plan --> implement --> qc --> close
    qc -. send-back .-> implement
    qc -. send-back .-> plan
    qc -. no independent review, re-run .-> qc
    close -. review feedback / conflict .-> implement
    triage -. files loose ends through .-> issue
    close -. after a merge .-> triage
    close -. after a merge .-> cleanup
```

The six pipeline skills run in order inside one workflow. Each one other than `issue` owns one dossier file under `.codeo/<issue>/`; `issue` keeps its dossier on the intake branch as `.codeo/intake/<N>/issue.md` until `/codeo:init` adopts it; `triage`, `cleanup` and `docs` run outside the workflow lock, between workflows, and a project's role guard (see [`.devcontainer/README.md`](../.devcontainer/README.md#roles-and-the-guard)) keeps each skill in the checkout it belongs in; `setup` and `doctor` set a project up and check it; `meta` is standalone and lock-free like `doctor`, and shows the live facts and the host record. `triage` and `cleanup` each keep a run in `.codeo/intake/triage/<YYYY-MM-DD>.<login>.md` and `.codeo/intake/cleanup/<YYYY-MM-DD>.<login>.md`, a second run the same day in `<YYYY-MM-DD>.<login>.2.md`. `/codeo:triage` resumes only your own unfinished run, from any day, and never rewrites an older run file named `<YYYY-MM-DD>.md`, which belongs to nobody. Committing a triage or cleanup run pushes only your own run files, plus the triage ledger and the cleanup removal records. [`docs/skills.md`](skills.md) describes each one: what it does, what it reads and writes, what it hands off to and never does, and its extension points.

A project shapes a skill without editing it through overlay files, `.codeo/overlays/<skill>.md`.
Each skill's extension points are listed in `docs/skills.md` and documented in
`docs/extension-points.md`, which also gives the file format. The dossier and hand-off protocols are
in `docs/dossier.md` and `docs/handoff.md`.

## issue

### Purpose and triggers

Turns a raw idea, bug report, or out-of-scope finding into a well-formed GitHub issue (problem statement, requirements, and acceptance criteria) through a question-and-answer pass with the engineer, then files it with `gh api`, Issue Type included. It triggers on "file an issue", "draft an issue for X", "turn this into an issue", "write up a bug report", or when `/codeo:plan`, `/codeo:implement` or `/codeo:triage` hits work that belongs in an issue of its own.

The skill drafts and files the issue, puts it in the board's Backlog when the project has a board, and does nothing else. It captures the what and why (problem, requirements, acceptance criteria), not the how: contracts, diagrams and design belong to `/codeo:plan`. It is standalone: it files the issue, reports the number, and stops. When another skill calls it, that skill passes the finding and the context it already has but does not answer the questions on the engineer's behalf, and filing returns control to the caller with the new issue's number.

With `issue.priority` on (only the boolean `true`; the text "true" is off, as for `/codeo:doctor`), the skill also proposes one of the labels `priority: blocker`, `priority: high`, `priority: medium` or `priority: low`, with a one-line reason, at the review gate, and files the engineer's choice as a label on the issue. With the setting off or absent it proposes no priority and adds no priority label. A priority label that does not exist in the repository never fails the filing: the issue is filed without it and the report names the `github.sh label create` command that creates it. The skill never sets Effort.

Every issue the skill files ends with a "How to start this issue" section, placed before `Reference`. It lists the six ways to start the issue and says the issue must be Ready first, with the real issue number in each command. The review gate shows the section with `<N>` in place of the number, and one edit after filing fills the number in. The text is `lib/issue-start.md` unless the project's overlay has an `issue/start-section` section.

With the engineer's words `agy`, `agy & claude`, `agy and claude` or `both` in the invocation, agy reviews the issue draft; Claude drafts as before, whatever the words. The review is advisory. Nothing in the project's configuration turns agy on. See [the second reviewer](review-engine.md).

### Reads and writes

- Reads existing issues, the relevant code, and whatever context a calling skill passes.
- Reads the new issue's board Status (`board.sh status`) when a board is configured.
- Reads the repository's labels when `issue.priority` is on.
- Writes the issue's priority label, under `issue.priority` only.
- Writes the new issue's board Status, to Backlog only, through `board.sh set <N> backlog`, when a board is configured; a failed move is reported and never fails the filing. With no board it makes no `board.sh` call.
- Writes the GitHub issue, and `.codeo/intake/<N>/issue.md`, drafted under `new-<slug>.<login>/` (named by `intake.sh draft-dir <slug>`, so two engineers never share a draft) and renamed once the number exists. The dossier is committed only to the intake branch, through `scripts/intake.sh`, which never checks that branch out. Nothing goes on the default branch or on a feature branch: no branch is cut and no commit is made where a PR could pick it up.
- Writes the issue once more after filing, to fill the number into its start section (`issue-start.sh fill`); a failed edit is reported with the commands that retry it and never fails the filing.
- Runs `scripts/review.sh manifest issue`, then `run issue`, only with that cue, handing it `draft.md` (the title and body) and `request.md` (the engineer's own words) from a scratch directory outside the repository, never a dossier file. Writes the findings to the intake dossier's `## Notes` as `### agy review — <date>`, and `agy not run: <cause>` there when agy did not run. See [the second reviewer](review-engine.md).

### Hand-offs and non-goals

- Hands off to nobody: it sits outside the workflow's lifecycle, before an issue number or a branch exists. It still ends with the closing block, whose next command is `/codeo:init #<N>`, or `/codeo:triage` first when the project has a board and the new issue is not Ready (the Status read with `board.sh status`; see `docs/handoff.md` → Closing block), or the fix first when that Status cannot be read because the script failed.
- Never touches the project's docs, code, the branch, the lock, any board Status other than that Backlog, or another skill's dossier file. When another skill calls it, that caller records the new number in its own outcome and log line.
- Does not design a solution, request/response contract, or architecture diagram; that is `/codeo:plan`'s purview.
- Does not write code or plan docs.
- Does not commit to the default branch or to whatever branch is checked out; its dossier goes only to the intake branch.
- Does not cut a branch, open a dossier on a feature branch, or hand off to another skill; `/codeo:init` is a separate step the engineer runs when ready.
- Does not let agy edit a draft, file an issue or approve anything: its findings are shown at the gate, and a `blocking` one is a question for the engineer, not a veto.
- Does not edit an issue it did not file.

### Extension points

- `issue/role-guard` — None; the skill runs wherever it is invoked. ([detail](extension-points.md#issuerole-guard))
- `issue/start-section` — The default text in lib/issue-start.md: the six start paths and the Ready-first sentence. ([detail](extension-points.md#issuestart-section))

## init

### Purpose and triggers

Starts work on an already-filed GitHub issue. It validates and claims the number, gates on the project board's Ready status when a board is configured and moves the card to in progress, cuts and pushes the branch off the updated base branch with its dossier, takes the workflow lock, and hands off to `/codeo:plan` in the same session, unless the project's host workflow says where the later steps run. It has one agy role: with the words `agy map`, and after an explicit yes to what is sent, agy answers with a context map of the new branch's tree, each `review.agy.mapRepos` repository and the issue, which codeo writes into `init.md`. It triggers on "start issue #N", "init #N", "let's work on issue N", or once `/codeo:triage` has marked a newly filed issue Ready.

The skill turns a filed issue into a place to work: a pushed branch carrying a dossier, a checkout bound to it, and a dossier handed to `/codeo:plan`. It also starts the workflow: the checkout the issue's later steps run in takes `.codeo/active` from what this skill pushed, every skill after it reads that lock to learn which issue it is bound to, and it stays bound until `/codeo:close`. The create-only push is the claim: of two `init` runs on one issue exactly one push succeeds, and every check before it is advisory.

### Reads and writes

- Reads the GitHub issue, its board Status (`board.sh status`, when a board is configured), `.codeo/intake/<N>/issue.md` when there is one, the list of workflows already under way from `inflight.sh` (it stops on the one line `inflight.sh` prints when origin cannot be read), origin's `codeo-claim/<N>` before it derives a branch name (`git ls-remote`, then `claim.sh --claimed`), and the project's `init/host-workflow` overlay section when there is one.
- Resolves who is acting before any claim, with `github.sh user whoami`: it refuses an unresolved login and an account that is not a person (a bot, an organization), and takes `CODEO_GITHUB_LOGIN` only in a hosted web session, as an `unverified` login that is compared with the owner and the assignees like any other. It records the login as the `| Owner |` row of `init.md`, on a fresh init and on a resume, and as the login of a resume line.
- Writes the branch and the issue's claim ref `codeo-claim/<N>` in one atomic create-only push through `claim.sh`, which is the claim: a second `init` on the issue, under any branch name, is refused with the claimant's name; on a resume, one `resumed:` log line in `init.md`, pushed against the tip it saw, and the claim ref is created when a workflow started without one has none. The assignees are re-read before the claim push and the engineer is added to them after it.
- Writes the issue's assignee, and its board Status from Ready to in progress through `board.sh set --from`, when a board is configured, so a card that is no longer Ready is reported as skipped and never overwritten. When the board answers `unavailable` (a hosted web session) it stops until the engineer confirms in so many words that the card is Ready, and records those words. A failed `assignee-add` is recorded as an `assignee-add failed` line under `## Notes` of `init.md`, committed and pushed on its own, and reported in the closing message.
- Writes `.codeo/<N>/init.md`, the adopted `.codeo/<N>/issue.md` and, when it is the first to need it, `.codeo/.gitignore`, all committed onto the branch. Its `## Log` line ends with the time part of [the clock](clock.md#the-log-time-part), and, only when [`clock.chat`](clock.md#the-settings) is `step`, the compact clock table is printed above its closing block, not written to a file.
- Reads `intake.sh lease list --tsv` and prints `#<M> holds <resource>` for each lease another issue holds and `#<M> waits for <resource>` for each lease another issue waits for, and nothing when there are none; this issue's own rows are left out. It asks nothing and blocks nothing, a failed read is reported in one line, and the overlap is decided at `/codeo:plan`. `init` only prints these lines; it writes them into `init.md` in no mode. `codeo go` prints the same lines as `codeo: note:` lines on stderr, so a successful `go` shows them; its stdout carries only `container:` (or `sandbox:`), `branch:` and `host:`.
- With `agy map` only: makes a scratch worktree of the branch at `origin/<branch>`, runs `review.sh manifest map`, then `run map`, from it, so the tree sent and the settings read (`command`, `model`, `effort`, `timeout`, `mapRepos`) are the branch's committed ones, handing it `task.md` (the issue's title and body) from a directory outside every repository. It writes agy's answer into `init.md` as `## Context map` before `## Outcome`, with a first line saying agy wrote it, on what date and with which model; a second `agy map` asks before replacing it. A relative `mapRepos` entry is not sent at init: the step records `agy map not run: relative mapRepos entry <entry>`. Any failure is recorded as `agy map not run: <cause>`, and a *no* to the send as `agy map declined by the engineer`, under `## Notes`, and never fails or delays init. See [the second reviewer](review-engine.md#roles-beyond-review).
- Writes the lock: by default `lock.sh take local` writes it in this checkout from the pushed `init.md`; with a host workflow, wherever that workflow says.

### Hand-offs and non-goals

- Takes `--approved` after the issue number (`#<N> --approved`), which `codeo go` passes to a headless run: it is the engineer's approval of the review gate given in advance by that command, recorded as one line under `## Notes` of `init.md`. It is never inferred, and it answers no question: a question in the file, a closed issue, another assignee, a workflow already under way, a resume needing the engineer's words or a failed script still stops the skill, which says so in its last message.
- Hands off to `/codeo:plan`, naming `.codeo/<N>/init.md` as the thing to read first, and only once nothing in that file is still open. It tells `plan` to read the dossier rather than re-fetch the issue or re-ask the engineer what it already answers.
- After a `lock: TODO` its closing block names the fix first: with no lock, the recovery and not `/codeo:plan`; with the lock taken, `/codeo:plan` after the fix (see `docs/handoff.md` → Closing block).
- Never touches the issue's text, the project's docs or wiki, any code, or another skill's dossier file.
- Does not draft, refine, or re-scope the issue's content; that is `/codeo:issue`'s purview.
- Does not design anything or write a plan doc; that is `/codeo:plan`'s purview.
- Does not write code, documentation, or open a PR. It commits and pushes only the dossier, and only onto the branch it just created or is resuming.
- Does not touch the project's wiki.
- Does not release the lock it takes, and does not stash or close someone else's: a workflow already running on this issue stops this skill rather than being overwritten by it.
- Does not switch branches before the push; the branch exists only in a scratch worktree until it is on origin.
- Has no review point and one agy role, the context map, which only the words `agy map` start. Any other agy wording (`agy`, `agy & claude`, `agy and claude`, `both`, or `agy tests`) prints one line saying so and stops before doing anything else. See [the second reviewer](review-engine.md#roles-beyond-review).

### Extension points

- `init/role-guard` — None; the skill runs wherever it is invoked. ([detail](extension-points.md#initrole-guard))
- `init/host-workflow` — None; the skill hands off to plan in the same session. ([detail](extension-points.md#inithost-workflow))

## plan

### Purpose and triggers

Brainstorms, architects, and documents a feature or change before any code is written. It explores existing conventions, asks clarifying questions in the dossier, produces Mermaid diagrams, checks the change's footprint against every other workflow in flight, and saves a reference doc or implementation plan under the project's docs or plans directory only after explicit review. It triggers on "plan out", "design", "architect", before starting non-trivial implementation work, or right after `/codeo:init` hands off.

The skill produces a reviewed planning artifact and never edits application code; that is the later step `/codeo:implement`, which hands the plan to `superpowers:executing-plans` or `superpowers:subagent-driven-development` once the output is approved. It is the pipeline's thinking step, so it runs on the strongest model available and draws on whatever `superpowers:*` skill fits the work, `brainstorming` and `writing-plans` being the two that always apply.

With the engineer's words `agy`, `agy & claude`, `agy and claude` or `both` in the invocation, agy reviews the plan draft; Claude drafts as before, whatever the words. The review is advisory. Nothing in the project's configuration turns agy on. See [the second reviewer](review-engine.md).

### Reads and writes

- Runs `lock.sh verify` at step 0, after the lock checks, and stops when the person acting is not the owner. When it exits 3 because another session is live on the issue, it prints that line and asks the engineer whether to carry on alongside it; `--confirm-live` runs only on their answer in so many words, and a no stops the step.
- Reads `.codeo/<N>/init.md` and `issue.md`, the pages under the docs directory (and the wiki pages, with the `wiki` module), the plans under the plans directory, the invariants document when one is configured, the codebase, the project's overlay sections for this skill, and every other in-flight workflow's footprint through `inflight.sh` and `overlap.sh`.
- Writes `<plansDir>/YYYY-MM-DD-<slug>.md` or `<docsDir>/<slug>.md`, and `.codeo/<N>/plan.md` (its questions, its `## Outcome`, and one `## Log` line per invocation), committed and pushed on every turn it writes it. The plan doc itself stays unstaged while it awaits the engineer's approval; the dossier does not. Its `## Log` line ends with the time part of [the clock](clock.md#the-log-time-part), and, only when [`clock.chat`](clock.md#the-settings) is `step`, the compact clock table is printed above its closing block, not written to a file.
- Writes the leases on the exclusive resources its footprint names, through `intake.sh lease`, at the hand-off. A parameterised resource such as `skill` is leased per directory (`exclusive: skill:<dir>`, the suffix being the path segment the first wildcard of the matching glob stands for); a refusal names the holder and the wait is recorded. Every answered overlap question is written to the footprint's `sequenced:` line as `after #M — <why> (Q<k>)`, `beside #M — <what overlaps> (Q<k>)`, `rescoped — <what was dropped> because of #M (Q<k>)` or `locked — <resource> behind #M (Q<k>)`, and `none` only when none was raised (see [dossier.md](dossier.md#the-footprint)).
- Marks a task the engineer runs on their own host `Runs on: the engineer's host` and writes its commands shell-neutral, or asks which shell the engineer uses (the host-task rule in `skills/plan/SKILL.md`).
- Runs `scripts/review.sh manifest plan`, then `run plan`, only with that cue, handing it a copy of the draft and the issue's acceptance criteria from a scratch directory outside the repository, never a dossier file. Writes the findings to `plan.md`'s `## Notes` as `### agy review — <date>`, and `agy not run: <cause>` there when agy did not run. See [the second reviewer](review-engine.md).

### Hand-offs and non-goals

- Hands off to `/codeo:implement`, naming the committed plan file, and only once nothing in `.codeo/<N>/plan.md` is still open.
- May call `/codeo:issue` for out-of-scope findings. This is a call, not a hand-off: control returns, and the skill records the number in its own outcome and log line.
- Never touches the issue's text, the documentation pages other than the reference doc it chose (it names them; `/codeo:implement` writes them), code, the branch, the lease on the shared environment, or another skill's dossier file. An intake question it resolves is recorded in its own `## Outcome`, never struck from `init.md`.
- Does not author a GitHub issue itself; that is `/codeo:issue`'s purview. It may delegate an out-of-scope finding back to that skill but never writes the issue's text.
- Does not write or edit application code, or run its own build/test/review loop; that is `/codeo:implement`'s purview once the doc is approved and committed.
- Only creates or modifies files under the plans and docs directories, besides its own dossier and the draft files beside it.
- Does not let agy edit a draft, file an issue or approve anything: its findings are shown at the gate, and a `blocking` one is a question for the engineer, not a veto.

### Extension points

- `plan/role-guard` — None; the skill runs wherever it is invoked. ([detail](extension-points.md#planrole-guard))
- `plan/plan-shape` — Use the generic plan shape in the skill. ([detail](extension-points.md#planplan-shape))
- `plan/proof-of-done` — The suite's filter with {} replaced by the name of the test the task writes; a suite without filter has no single-test form and its whole test command is the proof. With no suites configured, the task names its proof command in full. ([detail](extension-points.md#planproof-of-done))
- `plan/environment-lease-notes` — None; the plan adds no environment lease notes. ([detail](extension-points.md#planenvironment-lease-notes))
- `plan/wiki-rules` — Documentation rules are only the project's docsDir conventions. ([detail](extension-points.md#planwiki-rules))

## implement

### Purpose and triggers

Executes an approved, committed implementation plan task by task through the plan's own superpowers sub-skill, taking the project's shared environment lease when a task needs it, confirming the change builds, and handing off to `/codeo:qc` for grading. It has one agy role: with the words `agy tests`, agy answers with blind tests from the spec, which codeo stages and lands only on the engineer's yes. It triggers on "implement the plan", "let's build this", "start implementing <plan>", or right after a plan under the project's plans directory has been reviewed, approved and committed.

The skill executes an already-approved plan; it does not plan, draft issues, or decide architecture. If the plan looks wrong or stale once implementation starts, it stops and says so rather than silently deviating, and suggests re-running `/codeo:plan`. Work that surfaces mid-task but belongs to no task in the plan goes to `/codeo:issue` as its own issue.

### Reads and writes

- Runs `lock.sh verify` at step 0, after the lock checks, and stops when the person acting is not the owner. When it exits 3 because another session is live on the issue, it prints that line and asks the engineer whether to carry on alongside it; `--confirm-live` runs only on their answer in so many words, and a no stops the step.
- Reads the committed plan file, `.codeo/<N>/init.md` and `plan.md`, `qc.md` or `close.md` when sent back, the codebase, the pages under the docs directory (and the wiki pages, with the `wiki` module) that the plan's documentation tasks name, the project's overlay sections for this skill, and every other in-flight workflow's footprint through `inflight.sh` and `overlap.sh`.
- Takes the lease on the shared environment resource, when one is configured, at the first task that needs it, and records a wait when another issue holds it or has the turn, through `intake.sh lease` only. It takes it again before any round's hand-off when the change since the last deployed revision alters what the environment runs. It never releases it; that is `/codeo:qc`'s, at its clear verdict. The take publishes the lease first and then runs the environment's `start`, `preflight` and `activate` hooks: a hook that fails on a first take removes the lease again and runs `revoke`, and on a holder's re-take leaves the lease as it was; neither is a wait. A lease this issue holds from another checkout refuses the take, and the skill prints the refusal's line, including how the lease's recorded owner can take it over, and stops. It runs `intake.sh lease steal` only when the engineer says so in so many words, with their words as the reason, and never offers it as the default.
- With `agy tests` only: runs `review.sh manifest tests`, then `run tests`, handing agy `criteria.md`, `approved-plan.md` and `conventions.md` from a directory outside every git work tree, never an implementation file, a dossier file or a repository copy. Shows `spec-tests.sh stage`'s diff and lands the files with `spec-tests.sh land` only after the engineer says yes to it in so many words ("approve some files" restages only those and asks again). Landed files are unstaged; the first task's commit stages them by name and a check before the build commits any left over; they are changed, weakened or deleted only on the engineer's word, and `/codeo:qc` grades them like any other. A failure is recorded as `agy tests not run: <cause>`, and a declined send as `agy tests declined by the engineer`, under `## Notes`, and never fails the skill. See [the second reviewer](review-engine.md#roles-beyond-review).
- Writes application and test code, the documentation pages the plan names, and `.codeo/<N>/implement.md` (its questions, its `## Outcome`, and one `## Log` line per invocation), committed and pushed on every turn it writes it. Its `## Log` line ends with the time part of [the clock](clock.md#the-log-time-part), and, only when [`clock.chat`](clock.md#the-settings) is `step`, the compact clock table is printed above its closing block, not written to a file.

### Hand-offs and non-goals

- Hands off to `/codeo:qc`, naming the branch and the plan it worked from, and only once nothing in `.codeo/<N>/implement.md` is still open. It may be sent back with findings; that opens a new round in the same file, never an edit to an answered one.
- May call `/codeo:issue` for out-of-scope findings. This is a call, not a hand-off: control returns, and the skill records the number in its own outcome and log line.
- Never touches the plan's text, the issue's text, a documentation page the plan does not name, or another skill's dossier file. A plan that is wrong gets reported, not edited.
- Does not author an issue itself, though it delegates out-of-scope findings to `/codeo:issue` rather than absorbing them into the change.
- Does not design or write a plan; that is `/codeo:plan`'s.
- Does not invent its own task-execution loop: it delegates to the `superpowers:*` sub-skill the plan names, which owns task dispatch, checkbox tracking and per-task review.
- Does not grade its own work: the full test suites, the acceptance criteria, the invariants and the code review are `/codeo:qc`'s purview.
- Only touches the code the plan's File Structure names and the documentation pages its tasks name, plus optionally committing the plan file itself; it never edits the plan's content.
- Has no review point and one agy role, the blind spec tests, which only the words `agy tests` start. Any other agy wording (`agy`, `agy & claude`, `agy and claude`, `both`, or `agy map`) prints one line saying so and stops before doing anything else. See [the second reviewer](review-engine.md#roles-beyond-review).

### Extension points

- `implement/role-guard` — None; the skill runs wherever it is invoked. ([detail](extension-points.md#implementrole-guard))
- `implement/environment-lease-notes` — None; the lease and deploy paragraphs are the whole rule. ([detail](extension-points.md#implementenvironment-lease-notes))
- `implement/wiki-rules` — Documentation rules are only the project's docsDir conventions. ([detail](extension-points.md#implementwiki-rules))

## qc

### Purpose and triggers

Quality-checks what `/codeo:implement` produced: the build, the configured test suites, the issue's acceptance criteria, the project's invariants, an independent code review and, when the project has a shared environment, what it actually runs. It then reports findings and routes the engineer forward to a pull request, back to `/codeo:implement` or `/codeo:plan`, or back to `/codeo:qc` when no independent review ran. It triggers on "qc", "quality check", "run the checks", or right after `/codeo:implement` finishes a plan.

The skill is the gate between building and merging. It never fixes what it finds: a skill that both judges and repairs would quietly lower its bar, and would be doing `/codeo:implement`'s job besides. Reporting and routing are the whole job. Findings are scoped to the diff under review; pre-existing debt the change happens to sit next to is not a finding.

The code review in step 7 is Claude's, agy's or both, as the engineer's words `agy`, `agy & claude`, `agy and claude` or `both` in the invocation say; with none of those words, or with `claude`, it is Claude's alone. Nothing in the project's configuration turns agy on. See [the second reviewer](review-engine.md).

### Reads and writes

- Runs `lock.sh verify` at step 0, after the lock checks, and stops when the person acting is not the owner. When it exits 3 because another session is live on the issue, it prints that line and asks the engineer whether to carry on alongside it; `--confirm-live` runs only on their answer in so many words, and a no stops the step.
- Reads the diff, the plan file, every other skill's dossier file, the pages under the docs directory (and the wiki pages, with the `wiki` module), the project's overlay sections for this skill, every other in-flight workflow's footprint through `inflight.sh` and `overlap.sh`, and the output of the suites it runs.
- Merges `origin/<base>` into the branch before grading, and after a clean sync records in each round the base it graded (`Graded base: <sha>`, the base commit the graded tree contains, found with `git merge-base HEAD origin/<base>`) and, when the sync merged commits, `Behind: merged <n> commit(s) from origin/<base> before grading` (see [dossier.md](dossier.md#what-a-finished-dossier-looks-like)).
- Writes `.codeo/<N>/qc.md` (its questions, its `## Outcome` rounds with the `#### Environment` block when the project has a shared environment, and one `## Log` line per invocation), committed and pushed on every turn it writes it. Nothing else. Its `## Log` line ends with the time part of [the clock](clock.md#the-log-time-part), and, only when [`clock.chat`](clock.md#the-settings) is `step`, the compact clock table is printed above its closing block, not written to a file.
- Checks the lease on the shared environment resource, when one is configured, re-takes it only as its holder, and records no wait on it. A hook that fails on that re-take leaves the lease held and the criteria not yet checkable. A lease held by another checkout of this issue stops the step with the refusal's line, and `intake.sh lease steal` runs only on the engineer's words, never inferred. It releases the lease at a clear verdict and only then, through `intake.sh lease release` when this issue holds it, with the script's output appended to the round.
- Runs `scripts/review.sh manifest qc`, then `run qc`, only when the engineer's words ask for agy, handing it `criteria.md`, `diff.patch` (made with `.codeo` excluded) and `description.txt` from a scratch directory outside the repository, and tells the engineer, from `review.sh manifest`, which files and how many bytes will be sent before it runs agy. Records each reviewer in its own block of the `qc.md` round, `#### Review — Claude` and `#### Review — agy`; a reviewer that did not run reads `not run: <cause>`. See [the second reviewer](review-engine.md).

### Hand-offs and non-goals

- Hands off to exactly one of four routes: forward to `/codeo:close`, back to `/codeo:implement`, back to `/codeo:plan`, or, when no independent review ran (the verdict `not clear — no independent review; re-run /codeo:qc`), to `/codeo:qc` again, and only once nothing in `.codeo/<N>/qc.md` is still open. A send-back is still a hand-off: it names the findings and stops; it does not start the fixing.
- May call `/codeo:issue` for a real problem that is out of scope for the change. This is a call, not a hand-off: control returns, and the skill records the number in its own `## Outcome` and `## Log` line.
- Never touches code, tests, the plan's text, the issue's text, a documentation page, or another skill's dossier file. A test it wishes existed, or a page it wishes said something else, is a finding, not something to write.
- Does not fix anything it finds, not the code, a test, or a typo; that is `/codeo:implement`'s purview.
- Does not edit the plan or re-scope the work; that is `/codeo:plan`'s purview.
- Does not open, merge or approve a pull request; opening one on a clear verdict is `/codeo:close`'s. It pushes its own dossier commits and, when step 2's sync merged the base branch, that merge commit on the same push; nothing else.
- Does not deploy, build for the environment, or take the lease to change what the environment runs; it reads what is deployed and sends back what is stale.
- Does not invent acceptance criteria. If `init.md` has none to judge against, that is itself the finding, and it routes back to whoever owed them.
- A changed path outside the plan's footprint is a finding: non-blocking on a first-round plan, blocking once the plan has a second round, because the `qc-verdict` check fails the pull request on it.
- Never lets a round in which no reviewer reviewed pass: with `agy` alone and the engineer's choice of *stop* (or a failed Claude dispatch as well), it records the blocking finding `No independent review` and the verdict ``**Verdict: not clear — no independent review; re-run `/codeo:qc`.**``. With `agy & claude` there is no *stop* (only *go on with Claude's review alone*): Claude's review has run, so the round keeps its findings, records agy's block `not run: <cause>`, and the verdict follows them. It offers to switch to Claude (or go on with Claude's review alone) or, with `agy` alone, stop, never to skip the review; the switch gives an ordinary round with agy's block recorded `not run: <cause>`. A declined send is treated as agy not having run, cause `declined by the engineer`.
- Does not merge, rank or de-duplicate what two reviewers say; each is reported under its own label.

### Extension points

- `qc/role-guard` — None; the skill runs wherever it is invoked. ([detail](extension-points.md#qcrole-guard))
- `qc/environment-evidence` — None; the evidence is the deployed hook's output and nothing more. ([detail](extension-points.md#qcenvironment-evidence))
- `qc/wiki-rules` — Documentation checks are only the project's docsDir conventions. ([detail](extension-points.md#qcwiki-rules))
- `qc/invariants-extra` — None; each reviewer works from the criteria, the invariants file and the diff. ([detail](extension-points.md#qcinvariants-extra))

## close

### Purpose and triggers

Ends a codeo workflow. It archives the dossier with `scripts/archive.sh <N>` (which refuses, moving nothing, when `done/<N>/` exists, or the dossier is missing or not tracked) and pushes it, opens the pull request, records the pull request in the dossier, waits for the engineer to merge it, routes review feedback or a conflict with the base branch back through `/codeo:implement` and `/codeo:qc`, releases the shared environment at approval when it is still held, then proves the merge, deletes the remote branch on the engineer's yes, sweeps the caller's own leftover live-signal branches and releases its claim branch (a hosted web session deletes none: it cannot delete a branch), and releases every lease and the lock. It is also the way to stash a workflow (park it, Ready to start again) and to abandon one whose pull request was closed unmerged (back to the backlog). It triggers on "close", "close the workflow", "open the PR", "it's merged", "clean up", "stash this", or right after `/codeo:qc` returns a clear verdict.

The skill is the pipeline's last step. The workflow ends at the merge, not when the pull request opens: until then review feedback still has somewhere to go. It never merges, approves or reviews; the merge is the engineer's. It runs in phases and works out which one from facts (the lock, where the dossier sits, and the pull request's state on GitHub), so running it again is safe at any time. A first run does three things in order: it archives the dossier and pushes it as `docs(codeo): close dossier for #<N> — archived`, opens the pull request, and records it in `close.md` in a second commit, `docs(codeo): close dossier for #<N> — PR #<pr>`, so the first check run passes. A run interrupted between the first push and the pull request leaves an archived dossier with no pull request, which the next run finishes.

### Reads and writes

- Runs `lock.sh verify` first, after the lock checks and the role check, and stops with its one line when the person acting is not the owner (an override only on the engineer's own words). When it exits 3 because another session is live on the issue, it asks the engineer whether to carry on alongside it, and `--confirm-live` runs only on their answer in so many words.
- Reads the lock, every dossier file (`qc.md`'s last round above all), and the pull request's state, reviews and checks on GitHub. When `.gate.mode` is `"local"`, Phase 1 tells the engineer how to queue the pull request with `gate.queueLabel` (`codeo gate queue <PR#>`) without applying the label itself; Phase 2 reads `github.sh pr gate-status <PR> <label>` (labels and latest `<!-- codeo-gate -->` comment matched against the current `head_sha`) instead of treating absent GitHub Actions check runs as missing required checks, watches for either merge/close or a gate failure, and routes a non-stale gate failure comment as a `### Round <n> — gate failure` send-back to `/codeo:implement` → `/codeo:qc`.
- Writes `.codeo/<N>/close.md` (its questions, its `## Outcome` rounds and one `## Log` line per invocation), the commits carrying it (`— archived` for the archive push, `— PR #<pr>` for the record) and the archive moves, the pull request and its comments, and the clean base-branch merge it makes when the branch is behind, its one commit that is not a dossier commit. On every pass of its waiting phase (step 9), after the pull, also when the branch already holds the base through an *Update branch* merge, it runs `scripts/base-moved.sh <N>`: when it prints paths (exit 3) the base changed files QC graded, so it writes a `### Round <n> — base moved` round in `close.md` (the paths, `qc round at review: <k>`), un-archives the dossier, moves the card back to In progress and sends the branch to `/codeo:implement`, which merges the base and re-checks the named files before `/codeo:qc` grades the merged tree and records a new `Graded base:`; exit 0 merges as before, and exit 4 says the QC round predates `Graded base:` and merges as before. Any path both sides changed counts as moved, so a pull request that merges first can send a later one back through a round whenever they share a changed path. Nothing else. Its `## Log` line ends with the time part of [the clock](clock.md#the-log-time-part), the compact clock table is printed above its closing block when [`clock.chat`](clock.md#the-settings) is `step`, and when the workflow ends (a merge, an abandon or a stash) it prints the workflow summary unless `clock.chat` is `off` and posts [the workflow total](clock.md#the-workflow-total) as one comment on the issue unless `clock.comment` is `off`.
- Deletes `.codeo/active` (and clears the live signal with it, then sweeps the caller's own `codeo-live/<issue>/<login>/*` branches on origin with `live.sh sweep` and deletes its `codeo-claim/<N>` branch with `claim.sh --release`, neither of which a hosted web session can do itself) and the merged branch on the remote (or, on an abandon, the unmerged one, only when the engineer asks), and moves the dossier directory in and out of `.codeo/done/`. It is the only skill that may do any of these.
- Releases every lease the issue holds at every exit (the merge, a stash, an abandon) and the environment at approval when it is still held. It takes the shared environment resource only for a put-back, when the issue no longer holds it, and releases it with the rest. A `release-all` that exits 1 has left a lease held by another checkout: the skill names that holder from the line printed, keeps the lock as for any failed release (a stash ends as interrupted) and never steals the lease. On a stash or an abandon it removes the recorded owner (`lock.sh owner <N>`) from the issue's assignees, after putting the environment back. A legacy workflow records no owner: the stash then removes the verified caller (`user whoami`) only when `verify` passed without an override, and with an override it skips the removal and says so. It never removes a login that was not verified.
- Moves the issue's board card through `board.sh`, passing `--from` on every move but Done, with a board: In review when the pull request opens or is readied again, In progress on a send-back, Ready on a stash, Backlog on an abandon, Done once the merge is verified. Each move is part of its step, never a gate on it, and a card that is in none of the statuses the move expects is reported as skipped, not moved.
- Releases the issue's claim ref (`claim.sh --release <N> . <branch>`) with the sweep after a verified merge and at an abandon, never on a stash, which parks the workflow under the same claim. A claim that names another branch is left in place, and the delete is leased on the sha `--release` read, so a claim that changed since is never deleted. A failed release is reported like a failed sweep and never keeps the lock; where a hosted session cannot delete the branch, `/codeo:cleanup` and the closing message print the by-hand delete of `codeo-claim/<N>`.

### Hand-offs and non-goals

- Hands off to `/codeo:implement` when review asks for changes or the branch conflicts with the base branch (a send-back); otherwise to nobody. The workflow ends when the merged branch is cleaned up and the lock released.
- Its closing block is per exit (see `docs/handoff.md` → Closing block): `/codeo:close` while the lock is kept, after an interrupted abandon as well, `/codeo:close --stash` for an interrupted stash, and, once finished, `/codeo:triage` then the host clean-up, an abandon that finished included; when the unmerged branch was deleted (the checkout is then the last copy) the host clean-up is left out, `/codeo:triage` stays. A completed stash names `/codeo:init #<N>`, with a manual Ready repair first when the board move failed.
- Never touches code, tests, documentation pages, the plan's text, the issue's text, another skill's dossier file, or the base branch.
- Does not merge, approve or review the pull request, and does not answer review comments on the implementer's behalf beyond a summary of what changed.
- Does not re-run the build, the suites or the acceptance criteria; that is `/codeo:qc`'s.
- Does not fix anything, whether a problem found on the way past or a review comment; those are send-backs.
- Does not delete a branch without GitHub's merged state, a tip that matches the pull request's head and the engineer's yes (on an abandon, the engineer must ask in so many words, after the same confirmation). The one exception is the caller's own `codeo-live/<issue>/<login>/*` live-signal branches (another login's branch stays for that login or for `/codeo:cleanup`) and the issue's `codeo-claim/<N>` branch, which it deletes without asking: each holds an empty commit and no work. The claim branch is deleted only when it names this issue and this branch. It never deletes the base branch, force-pushes, or rewrites history.
- Does not commit to the base branch; its last commit is on the branch, before the merge.
- Does not start the next workflow; releasing the lock is the invitation, and `/codeo:init` is still the engineer's to run.
- Does not remove the checkout it runs in; it relays how, from the project's host workflow.
- Does not dispatch a workflow or make any write an overlay's text prints: what `close/ci-publish-check` and `close/host-workflow` print is relayed and reported, never executed.
- Has no review point, so it never runs on agy: given the words `agy`, `agy & claude`, `agy and claude` or `both`, it prints one line saying so and stops before doing anything else. See [the second reviewer](review-engine.md).

### Extension points

- `close/role-guard` — None; the skill runs wherever it is invoked. ([detail](extension-points.md#closerole-guard))
- `close/put-back` — None; a stash or an abandon releases what is held and records what the environment carries. ([detail](extension-points.md#closeput-back))
- `close/ci-publish-check` — None; no check of what CI did for the merge commit. ([detail](extension-points.md#closeci-publish-check))
- `close/host-workflow` — None; the report names the lock's host and says whether anything is left to remove. ([detail](extension-points.md#closehost-workflow))

## triage

### Purpose and triggers

Finds the loose ends development left behind: non-blocking QC findings and implementation deviations nobody filed, stashed or abandoned workflows, branches with no PR, issue drafts never filed, issues never started, and unresolved review threads on merged PRs. It checks each against existing issues and asks the engineer what to do with each one. Anything worth filing goes through `/codeo:issue`, and a filed issue the engineer calls workable moves to Ready on the project board. It triggers on "triage", "what did we forget", "any loose ends", "anything we should file", or after `/codeo:close` finishes a merge.

Every step of the pipeline notices things that are real but not its job, and nothing downstream picks those up once a dossier is archived. The skill gathers them and asks the engineer, item by item. It decides nothing and changes nothing but its own ledger and, on the engineer's answer, the board. It is what makes an issue startable: `/codeo:init` starts only an issue whose Status on the project board is Ready (when a board is configured), and this skill is where the engineer says an issue is. Like `/codeo:issue`, it runs outside the workflow lock. It takes optional flags: `--docs` also scans Not-built lists in the project's docs and wiki, `--todos` scans TODO/FIXME comments, and `--all` does both.

With the engineer's words `agy`, `agy & claude`, `agy and claude` or `both` in the invocation, agy reviews the items; Claude drafts them and their questions as before, whatever the words. The review is advisory. Nothing in the project's configuration turns agy on. See [the second reviewer](review-engine.md).

### Reads and writes

- Reads anything: every branch's dossiers (the `codeo-claim/` branch family is ignored: a claim is an empty commit with no dossier), of the archived ones only those without a `scan:<N>` ledger row or with an undecided item (`scripts/triage-scan.sh list`; the first run after the release that adds `scan:` rows lists every archived dossier, and later runs only the unscanned and undecided ones), the intake branch, the issue titles and states from `github.sh issue list` (an issue's body only when the item names it as a candidate), pull requests and their review threads, and, with the flags, the project's docs, its wiki pages and the code; `inflight.sh` also supplies its `live:`, `touched:`, `waits:` and `verdict:` lines. The config's `triage.parkedDays` (default 7) sets when a quiet workflow is asked about as parked work. A workflow assigned to nobody is asked about whatever its date, once: dismissing that question holds across pushes. Answering *resume* names the step and stops nothing; it comes back until the workflow has an assignee. `board.sh status` is compared with the dossier and the pull request for each workflow in flight; a mismatch is named, with its `board.sh set` command (or `/codeo:close` in that issue's checkout when there is no pull request or it was closed unmerged), and never fixed by triage; a live abandon is expected at Backlog or Ready.
- Writes `.codeo/intake/triage/` (the ledger, which also gains a `scan:<N>` row (`scripts/triage-scan.sh settle`) for each dossier on the run file's `Dossiers read:` line whose every item has a firm decision, in every run, including one that asks nothing; a dossier with a deferred or fix-named item gets no row and is read again until it is decided; `settle` is skipped when the `Dossiers read:` line names no dossier, and a run abandoned before step 6 writes no `scan:` row, so its dossiers are read again; and the run files, `<date>.<login>.md` and `<date>.<login>.2.md` for a later run the same day, named by `intake.sh run-file triage`, which resumes the caller's own unfinished run from any day), committed to `codeo/intake` through `intake.sh commit triage`, which pushes only the ledger and the caller's own run files, never to the checked-out branch.
- Writes an issue's board Status, to Ready or Backlog only, only through `board.sh set --from <the status it classified the issue with>`, re-checking the card before the move, and only on the engineer's answer of mark Ready, resume or leave in the backlog. A new issue arrives in Backlog already, because `/codeo:issue` writes that Status when it files it; this skill moves a card to Backlog only when it is not already there.
- Runs `scripts/review.sh manifest triage`, then `run triage`, only with that cue, handing it `items.md`, which holds only each item's one-line title and a short neutral quote, plus the open issues' titles, from a scratch directory outside the repository. The quotes come from the findings and deviations in the dossiers, bounded by the skill's text: a quote, never a whole dossier file, an `## Outcome` or `## Notes` section, a login, a branch name or a lease line. A finding is written as an `agy: …` line under the question it affects in the run file, and `agy not run: <cause>` under the run's `## Notes` when agy did not run. See [the second reviewer](review-engine.md).

### Hand-offs and non-goals

- Hands off to nobody: what to resume, and when, is the engineer's. It ends with the closing block naming the next issue to start.
- Calls `/codeo:issue` for every item the engineer chooses to file, and records the number it returns.
- Never touches the issues themselves, any other board Status, any branch, the lock, the project's docs or wiki, code, or any other skill's dossier, including the archived ones it reads.
- Does not file, edit, label or close issues; `/codeo:issue` files and the rest is the engineer's. Its board writes are Ready and Backlog only: In progress is `/codeo:init`'s, and In review and Done are `/codeo:close`'s.
- Does not resume, stash, rebase or delete a branch, and does not open or close a PR; it names the command.
- Does not fix anything it finds, however small.
- Does not re-judge a finding `/codeo:qc` already classified; it asks whether the finding still deserves an issue, not whether it was right.
- Does not decide what is noise; it ranks and says why something might not matter, and the engineer dismisses.
- Does not let agy decide anything: its findings are advisory lines beside the items, and the engineer answers each item as before.

### Extension points

- `triage/role-guard` — None; the skill runs wherever it is invoked. ([detail](extension-points.md#triagerole-guard))
- `triage/todo-excludes` — Scan tracked files only, with no exclusions. ([detail](extension-points.md#triagetodo-excludes))

## cleanup

### Purpose and triggers

Prints the commands that remove finished issues' dev containers, together with the one command that deletes each one's leftover `codeo-claim/<N>` and `codeo-live/<N>/<login>/<machine>` branches (the caller's own per-login ones; another login's branch appears as a `left for <login>: <branch>` note, and an unreadable caller login gives one note row saying so). For each issue under `.codeo/done` on the base branch it proves, through `scripts/cleanup.sh`, that the issue is closed, its pull request is merged, the pull request's branch is gone from origin, no branch still carries its dossier, and the issue holds no lease and waits for none on the intake branch. A command is printed only when the container name the project's overlay gives also matches the overlay's own pattern; an issue that fails a proof is listed with it and no container command (one that failed only `name` still gets its leftover branch delete). The overlay's body is three lines and an optional fourth (`name:`, `pattern:`, `command:` and `fallback:`); `scripts/cleanup.sh` prints the expanded `fallback:` as a fourth tab-separated field on every proven line (`-` when there is none), and the skill shows it beneath the command, for an engineer who cannot run the command ([detail](extension-points.md#cleanupremoval-command)). It lists the proven issues with the project's removal command and the rest with the proof that failed, and runs nothing. An issue whose removal the engineer has recorded is not listed when its proofs pass; a recorded issue that fails a proof is still listed with it, and the run says on stderr how many issues it left out (`cleanup: note: <k> issue(s) with a recorded removal are not listed`). It triggers on "clean up containers", "what can I remove", "cleanup".

It runs in the checkout the project's role check allows, outside the workflow lock. The list is every issue under `.codeo/done/` on the base branch, whether or not it ever had a container, and it grows with each merge until the removals are recorded; a printed command may name a container that no longer exists, and running it then removes nothing. It says every time what the proofs cannot see: unpushed work in a clone, whether a clone was left clean, and whether /codeo:close ran to its end there (the lock lives only in that clone; a lease the issue still holds is the one trace, and it lists the issue as not proven). It also says that the commands run on the host, in a shell, after `git status` in that clone. After a proven issue it prints the delete command, `git push origin --delete codeo-claim/<N> codeo-live/<N>/<login>/<machine>` (it names only the branches still on origin), beside the container command; an issue that failed only the `name` proof gets that delete command and no container command.

To record a removal, the engineer names the issues they removed and the skill runs `cleanup.sh record <N>…`, which writes one file per issue and never commits; the skill then runs `intake.sh commit cleanup`. A record is the engineer's statement and nothing verifies it. There is no undo command: a wrong record is deleted in two steps. First one engineer deletes their own local `.codeo/intake/cleanup/removed/<N>.md` and runs `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" commit cleanup "<message>" --drop cleanup/removed/<N>.md`, which removes the file from the intake branch (with the local copy still in place, the same commit would add it straight back and nothing would change); `restore` reads the branch, so no clone gets the file back from it. Then every other engineer deletes their local copy before their next `commit cleanup`, because a clone that still holds the file adds it back at that commit. The issue is then not recorded, and `cleanup.sh record <N>` can record it again. A record committed but not pushed is not read. An issue pruned from the base branch (see [Pruning](dossier.md#pruning)) is no longer listed, because `.codeo/done/<N>/` is gone from it.

### Reads and writes

- Reads `origin`: the base branch's `.codeo/done/` directories, branch listings, issues and pull requests, through `scripts/cleanup.sh`. For a proven issue, or one that failed only the `name` proof, it also reads `refs/remotes/origin/codeo-live/<N>/*` (every login's) and `refs/remotes/origin/codeo-claim/<N>`, the leftover live-signal and claim branches. It reads `refs/remotes/origin/codeo/intake` for the file names under `removed/`.
- Writes `.codeo/intake/cleanup/` (a record of what was printed, in `<date>.<login>.md` run files, `<date>.<login>.2.md` for a later run the same day, named by `intake.sh run-file cleanup`; it always prints a new name, since a cleanup run has no open question) and `.codeo/intake/cleanup/removed/<N>.md` (written by `cleanup.sh record`), committed to `codeo/intake` through `intake.sh`, never to the checked-out branch.

### Hand-offs and non-goals

- Hands off to nobody: the printed commands are the engineer's to run on the host. It ends with the closing block naming them and then the next issue.
- Never runs a container command, never mounts or asks for the container engine's socket, and never builds a name or a command itself; it relays what the script printed.
- Never touches the lock, any dossier, issue, board or pull request, or any branch other than `codeo/intake`.
- Has no review point, so it never runs on agy: given the words `agy`, `agy & claude`, `agy and claude` or `both`, it prints one line saying so and stops before doing anything else. See [the second reviewer](review-engine.md).

### Extension points

- `cleanup/role-guard` — None; the skill runs wherever it is invoked. ([detail](extension-points.md#cleanuprole-guard))
- `cleanup/removal-command` — None; the proven issues are listed and no command is printed. ([detail](extension-points.md#cleanupremoval-command))

## docs

### Purpose and triggers

Refreshes up to three surfaces: `/codeo:docs [docs] [man] [wiki] [--fresh]`, all three in that order when none is named. It triggers on "refresh the docs", "update the man page", "refresh the wiki", "update the wiki" and "publish the wiki". It runs in the home checkout, where the project's role check allows it, outside the workflow lock.

- `docs` and `man`: the session audits `README.md` and the docs directory against the code, and the tracked man pages against the CLI's help and source, in a scratch worktree on a `docs/refresh-<stamp>` branch. It shows the whole diff and asks whether to open a pull request, revise or discard. `scripts/docs-branch.sh` does every git write. A man page is a tracked file named `*.1` to `*.8` with a line starting `.TH` or `.Dd`. A new file that an ignore rule matches is named beside the diff and is not part of the pull request.
- `wiki`: turns the docs into the pages a user reads in the GitHub wiki, at `<repo>.wiki.git`. It stages `README.md`, the top-level pages under the docs directory and each skill's name and description from `origin/<base>` (`wiki.sh stage`), asks agy to write the pages once the engineer has said yes to the manifest of files and bytes that go to Google, checks the answer (`wiki.sh check`), shows the diff against the wiki as it stands with Claude's notes on every statement the sources do not support, and pushes only on a *publish* answer (`wiki.sh publish --confirmed --tree <id>`, the tree of the diff shown). *Regenerate* runs agy again with the notes as guidance; *discard* pushes nothing. `--fresh` hands agy none of the current pages. It needs `"wiki": {"publish": true}` in `.codeo/config.json`; with it off the surface prints how to turn it on.

When the same run pushed a docs branch, the wiki is not generated: the docs it would read are not merged yet, so `/codeo:docs wiki` is run after the merge. agy is not confined, so the wiki step fingerprints the repository (including its git config and hooks), the global git config, the whole plugin root and the staged files around `generate` and stops with exit 22 and one line when any of them changed. A wiki has no repository until a first page is saved in GitHub's wiki editor; until then the skill stops with one line saying so. A wiki failure ends in one `codeo:` line with the cause and `/codeo:docs wiki` as the retry. The wiki's flow, checks and limits are in [the generated user wiki](wiki.md).

### Reads and writes

- Reads the code, docs, man pages and CLI help in the docs worktree. For the wiki it reads the base branch's `README.md`, the top-level docs pages and the skills' front matter, through `wiki.sh stage`, and the wiki's repository through `wiki.sh clone`. Never `docs/plans/`, `.codeo/` or a dossier.
- Writes a `docs/refresh-<stamp>` branch and its pull request, through `scripts/docs-branch.sh`, only on the engineer's yes to the shown diff.
- Runs `scripts/review.sh manifest wiki` (through `wiki.sh manifest`), then `run wiki` (through `wiki.sh generate`), only on the engineer's yes at the offer, handing it the staged source, current-page and page-list files from a scratch directory outside the repository. See [the second reviewer](review-engine.md).
- Writes the wiki's repository, in a scratch clone, only through `wiki.sh publish --confirmed`, and scratch directories outside the repository. No dossier, no run file, no lock.

### Hand-offs and non-goals

- Hands off to nobody. It ends with the closing block: merging the pull request and then `/codeo:docs wiki`, or the wiki read once on GitHub after a push, or the retry its failure line named.
- Never touches the lock, any dossier, the home checkout's working tree or branch, an issue or the board; never commits or pushes to the base branch, merges or applies a queue label.
- Never edits a generated wiki page or the wiki clone.
- Never calls agy without the engineer's yes at the offer: a cue in the invocation's words is not a yes, and no configuration key is.

### Extension points

- `docs/role-guard` — None; the skill runs wherever it is invoked. ([detail](extension-points.md#docsrole-guard))
- `docs/pages` — The default list: Home, Getting-started, Troubleshooting and `_Sidebar`. ([detail](extension-points.md#docspages))
- `docs/man` — Edit the listed pages as they are; there is nothing to rebuild. ([detail](extension-points.md#docsman))

## release

### Purpose and triggers

Runs an end-to-end release of the `codeo` plugin without requiring a GitHub release issue: `/codeo:release [vX.Y.Z] [--dry-run] [--date YYYY-MM-DD] [--skip-pins] [--skip-docs]`. It triggers on "cut a release", "publish a release", "release codeo" and `/codeo:release`. It runs only in the `home` checkout of the `codeo` repository, outside the workflow lock, and shares its execution engine (`scripts/release.sh`) with the host CLI command `codeo release`.

Inside a dev container or sandbox it never mutates git or GitHub: it runs `scripts/release.sh --preview` to list pending `changelog.d/*.md` fragments and the recommended version bump, prints the exact host `codeo release` command, and stops. On a host home checkout it confirms the version bump, refreshes docs and man pages via `/codeo:docs` (`docs` and `man` surfaces merged via its normal docs PR before cutting the release branch, unless `--skip-docs`), runs `scripts/release.sh --prepare-only` (refreshing pins via `tools/pins.sh`, running `tools/release.sh prepare`, pushing `release/vX.Y.Z` and opening its pull request, validating it with `scripts/gate.sh run <PR> --no-merge`, and printing the full Release Summary including PR URL, gate results, release notes, `SHA256SUMS`, and pin changes), and pauses once for the engineer to run `codeo release <vX.Y.Z>` on their interactive host terminal to give final `[y/N]` approval. On explicit approval, `scripts/release.sh` resumes the open PR, merges it, runs `tools/release.sh publish --verified-tree` from the merged commit, verifies the tag, GitHub Release, and raw files, cleans up the release branch and worktree, and fast-forwards the home checkout; afterwards (unless `--skip-docs`), `/codeo:release` refreshes the GitHub Wiki via `/codeo:docs wiki` when `wiki.publish` is `true`.

### Reads and writes

- Reads `changelog.d/*.md`, `.codeo/config.json`, `.claude-plugin/plugin.json`, `tools/pins.sh`, `tools/release.sh`, `scripts/gate.sh`, and `scripts/wiki.sh`.
- Writes (only on the host, after version confirmation and final approval) the `release/vX.Y.Z` worktree, branch and pull request, the merged `main` commit, the `vX.Y.Z` tag and GitHub Release (`SHA256SUMS`), and (on confirmation) the GitHub Wiki. No dossier, no run file, no lock.

### Hand-offs and non-goals

- Hands off to nobody. It ends with the closing block naming either the host `codeo release` command (when previewed inside a container) or the host update steps (`codeo update`, plus `codeo home --rebuild` if Dockerfiles changed).
- Never releases a repository other than `codeo`, never edits `CHANGELOG.md` by hand, never bypasses `codeo gate`, and never merges, tags, publishes, or pushes the wiki without explicit engineer approval.
- Never touches `.codeo/active`, any workflow dossier, or any GitHub issue or board card.
- Has no review point, so it never runs on agy: given the words `agy`, `agy & claude`, `agy and claude` or `both`, it prints one line saying so and stops before doing anything else. See [the second reviewer](review-engine.md).

### Extension points

- `release/role-guard` — None; the skill runs wherever it is invoked. ([detail](extension-points.md#releaserole-guard))

## setup

### Purpose and triggers

Sets up codeo in a project. It runs `scripts/setup.sh` from the project root, which creates `.codeo/` (with a `.gitignore` for the per-checkout files), a starter `config.json`, and `docs/plans/`. It triggers on "set up codeo", "setup codeo", "initialise codeo", "install codeo in this repo".

The script reads the repository owner and name from the `origin` remote and the base branch from `origin/HEAD`; when one does not resolve, the value is the marker `TODO-set-me` and a line on stderr says so, so a guessed value never passes for a real one. Newly created configs default to `gate.mode: "github"` and `qc.requireDossier: true`. It refuses, exiting non-zero, when `.codeo/config.json` already exists, with one exception: `--containers` alone, or with `--codename <name>`, works over an existing config (below), and `--github` (alone or with `--containers`) likewise works over an existing config; `--codename <other>` is refused when the config already names a different codename; plain `setup.sh`, `--stack` and `--codename` without `--containers` still refuse. Any `--stack <name>` the engineer gives is passed through and recorded under the top-level `stacks` array, and does nothing else.

The repository and its `origin` remote must already exist: setup never creates a repository. `--codename <name>` records `codename` in the config, the name that prefixes the project's containers, sandboxes, images and volumes. `--containers` also writes the dev container, the sbx sandbox files and the `.codeo/overlays/` role-guard and host-workflow overlays, through `scripts/containers.sh`, named from the config; it also writes `codename` (the repository's name made to fit the rule, when `--codename` is not given) and the plugin pin `plugin.repo` and `plugin.ref` into the config, the pin failing soft with one line when no release is found; given alone (or with only `--codename`), with a config already present, it adds a missing `codename` and pin to it and writes those files. `--github` installs portable GitHub workflows (`.github/workflows/ci.yml` and `qc-verdict.yml`), `.github/CODEOWNERS`, `.github/actions-policies/qc-verdict.json`, and starter `.github/rulesets/*.json` without overwriting existing files, and fills a missing plugin pin; validate or apply those rulesets with `scripts/rulesets.sh --check` / `apply`. [`container-templates.md`](container-templates.md) lists what is codeo's and what is the project's.

### Reads and writes

- Reads the `origin` remote and `origin/HEAD` of the project's git repository.
- Creates `.codeo/`, `.codeo/.gitignore`, a starter `.codeo/config.json`, and `docs/plans/`. It never overwrites an existing `config.json`.
- With `--containers`, also writes `codename` and the plugin pin into the config when absent, and the files under `.devcontainer/`, `.sbx/` and `.codeo/overlays/` that `scripts/containers.sh` renders; the overlays and the other seed files are written only when absent.
- With `--github`, fills a missing plugin pin and seeds `.github/workflows/ci.yml`, `.github/workflows/qc-verdict.yml`, `.github/CODEOWNERS`, `.github/actions-policies/qc-verdict.json`, and `.github/rulesets/*.json` without overwriting existing files.

### Hand-offs and non-goals

- Hands off to nobody. The skill reports the script's output verbatim, then ends with the closing block and adds nothing else; if the script exits non-zero, it says so and stops.
- Has no review point, so it never runs on agy: given the words `agy`, `agy & claude`, `agy and claude` or `both`, it prints one line saying so and stops before doing anything else. See [the second reviewer](review-engine.md).

### Extension points

None.

## doctor

### Purpose and triggers

Checks that codeo is ready in a project: config, the plugin pin and its allow-list, the config keys, GitHub login and scopes, board, the ruleset set, suite commands and dependencies, the git identity and the host service, the container scripts and the container image's Dockerfile, and that `plugin.repo` and `plugin.ref` are set, when the project has them, reporting every failure. It runs `scripts/doctor.sh --markdown` from the project root. It triggers on "check codeo", "codeo doctor", "doctor", "is codeo set up", "why does codeo fail".

The script runs twenty-one checks: config, schema, plugin-pin, plugin-allow, codename, config-keys, gh-auth, gh-scopes, board, ruleset, ruleset-base, ruleset-review, ruleset-bypass, ruleset-branches, ruleset-tags, ruleset-claims, suites, deps, git-identity, overlays and superpowers, plus twelve that print only in some places: `priority-labels` when `issue.priority` is on (it checks that the four `priority:` labels exist), `actions-policy` when `.github/workflows/qc-verdict.yml` triggers on `pull_request_target` (it checks that an active GitHub Actions policy allows `pull_request_target` for `.github/workflows/qc-verdict.yml`, failing with the creation command when missing or disabled and marking ⚠️ `unverified` on an API lookup or permission error), `containers` when the project has `.devcontainer/codeo-container.sh` or `.sbx/codeo-sandbox.sh` (it classes each managed container script against the plugin's template as older, locally edited, newer or missing: older, edited and missing fail, and a newer one is an `ok` note to move `plugin.ref`; it also checks that `plugin.repo` and `plugin.ref` are set; it also fails when the config cannot be rendered), `agy`, printed when the configured `review.agy.command` is found or any `review.agy.*` key is set (it reports whether the command is installed, whether `agy usage` finds a sign-in, the model, and a warning when the model is a Claude model; it fails only for an invalid `review.agy.*` setting or a non-object `review.agy`, with the diagnostic `review.sh settings` prints, while an absent or signed-out agy stays `ok` (✅ for `sign-in yes` / `sign-in no`) and an unanswering or timed-out probe marks ⚠️ `unverified`), `tools`, printed in a dev container when `.codeo/config.json` lists `tools` (it checks that each listed command name resolves with `command -v`, and fails naming the ones that do not), and `image`, printed inside a dev container that is not a sandbox, when the clone has `.devcontainer/scripts/image-check.sh` (it compares the Dockerfile the image was built from with the clone's, fails on a difference and names the rebuild command, and is `ok` with `cannot verify` when the image carries no record or VS Code built it), and `wiki`, printed when `wiki.publish` is true (it never fails: it reports whether the wiki repository answers, or that this is not verified), and `gate`, printed only when the effective gate mode is `local` (your own setting, else `gate.mode`) (it checks that `flock`, `setsid` (util-linux, Linux only), `git`, `gh`, `jq` and `shellcheck` (and `tar` when `gate.macMode` is not `off`) are on the PATH and that `setsid` supports `--wait`, fails when the installed `shellcheck` is not the version `tools/shellcheck.sh --pin` prints (`codeo gate` stops on it with exit 4), warns when neither `timeout` nor `gtimeout` is, and, with `gate.macMode` not `off`, that the configured Mac host answers ssh: a Mac that does not answer fails the row under `required` and is `unverified` under `advisory`; inside a dev container or sandbox none of those probes runs: the row validates the settings and the user file and is `unverified` with `host-only checks skipped inside a container`; it also fails a mode that is neither `github` nor `local`, an unusable user file, or a multi-developer repository (`gate.requireApproval` active) using `runner: "host"` without `gate.allowHostRunner: true`; all seven ruleset rows follow the committed `gate.mode`, whatever your own setting says, staying active under `local` (with `ruleset` verifying `codeo/gate` and optional `gate.appId`, and degrading to `unverified` only on GitHub Free plan-unavailable HTTP 403 responses); see [The local merge queue](gate.md)), and `host-service`, printed inside a dev container that is not a sandbox, when the clone has `.devcontainer/scripts/home-launch.sh` and the serve directory exists (it asks every configured host whether its service answers: an answer is `ok` — a pool names each host — while silence, a pool where every host hung with `serve: docker did not answer`, no host service configured, missing `ssh`, no answer within 40 seconds, or neither `timeout` nor `gtimeout` on the PATH is `unverified` (⚠️), and a refused or malformed configuration fails with the script's message). The other three are `container-config`, printed when `.codeo/config.json` has `container`; `cloud-gcp`, printed when `cloud.gcp` is set or GCP credentials are active in a container; and `workspace`, printed when the config has `workspace`. The `git-identity` row is `ok` when git, run in the project, has both `user.name` and `user.email`, and fails naming `git is not installed` or whichever setting is empty, because every commit codeo makes needs both. The script prints one `ok` or `fail` line per check; with `--markdown`, which the skill passes, it prints the same checks as a `Check | Status | Detail` table with a mark per row: ✅ for a pass or an informational answer, ⚠️ for a row that could not be verified (read its detail) and ❌ for a failure. A row that could not be verified prints as `ok` in the plain form. The rows that can be ⚠️ are `plugin-pin` (`plugin.ref` is not `vX.Y.Z`, or the plugin's version is unreadable or not a release), `plugin-allow` (`plugin.sha` could not be looked up), `gh-scopes` (the token type reports no scopes), `ruleset-bypass` (bypass actors are visible to repository admins only), `actions-policy` (API lookup or permission error), `superpowers` (the installed-plugins file cannot be read), `agy` (sign-in not verified), `wiki` (not verified), `image` (no record, or built another way), `host-service` (silent, hung pool, no host service configured, no ssh, timed out after 40 s, or no `timeout`/`gtimeout`), and `gate` (an advisory Mac that does not answer, or valid settings inside a container, where the host probes are skipped). It runs every check even after a failure, and both forms exit non-zero only if a check failed (❌), never for a ⚠️ row. `--help` or `-h` prints the usage and exit statuses and exits 0. The independent network reads (GitHub, the board, the ruleset reads, agy and wiki status, the plugin's tag lookup, the host service) start together in the background and the checks then read their results, so the rows keep their order and only the waiting shrinks. The plugin-pin check compares the installed codeo plugin's version (the running plugin's when the installed-plugins file has no usable `codeo` entry) with `plugin.ref` and fails any difference, naming the install command for the pinned release (both the public `curl` form and the `gh api` form for a private repository) when the plugin is older than the pin and telling you to move the pin forward when the plugin is newer; it is `ok` with `cannot verify` (⚠️ in the table) when `plugin.ref` is not `vX.Y.Z`, or when the plugin's own version cannot be read or is not a release version (a development build such as `1.0.14-dev`). The config-keys check fails any key of `.codeo/config.json` that codeo does not read, with a `did you mean` hint when one known key is one edit away; the keys it accepts are listed in `lib/config-keys.tsv`, where a new config key is registered. The config-keys check also fails a flat dotted key such as `plugin.ref` or `environment: {"hooks.start": …}`, and, when the nested path it stands for is a known key, names that path in full. The ruleset check reads the effective rules for the base branch and compares the required status checks with `ci.requiredChecks`; `qc-verdict` must come from GitHub Actions (integration id 15368), and every other required check must be pinned to some integration id. The six rows after it read the same rules and the repository's rulesets: `ruleset-base` (pull request, no force-push, no deletion), `ruleset-review` (at least one approving review, code-owner review, and a CODEOWNERS file on the base branch that owns `/.github/` and `/.codeo/config.json`: read as GitHub reads it, the last line whose gitignore-style pattern matches the path decides, and it must name an owner, so an ownerless matching line removes ownership), `ruleset-bypass` (no actor bypasses the base branch `always` or `exempt`), `ruleset-branches` (the branch prefixes codeo cuts, `chore/**` and one per `labelTypes` value (`feat/**`, `fix/**` and `docs/**` by default), refuse force-push and deletion), `ruleset-tags` (judged only when `plugin.repo` names this repository, otherwise `ok` with `not checked`; an active tag ruleset on `v*` restricts creation, update and deletion) and `ruleset-claims` (no active branch ruleset that applies to `codeo-claim/**` or `codeo-live/**` has creation, update, deletion, non_fast_forward or required_signatures, which would block codeo's claim and live-session refs). The rows `ruleset-bypass`, `ruleset-branches`, `ruleset-tags` and `ruleset-claims` decide which refs a ruleset applies to the same way: an `include` pattern matches and no `exclude` pattern does, where `*`, `**`, `?`, `~ALL` and `~DEFAULT_BRANCH` are the patterns; doctor recognises only these patterns, so a ruleset written with `[...]` classes or `**/` is not matched by it. The rows `ruleset`, `ruleset-base` and `ruleset-review` read the effective rules GitHub reports for the base branch. The suites check ignores leading `KEY=VAL` words when it looks for each build and test command on the PATH (`CI=1 npm test` resolves `npm`). The plugin-allow check applies the rule `plugins.sh` applies before the dev container installs codeo: `plugin.repo` is listed in `plugin.allow` on `origin`'s default branch (by default its own `plugin.repo`), `plugin.ref` is a `vN.N.N` tag, and `plugin.sha`, when set, is 40 hex characters and, when it can be looked up, equals the commit the tag resolves to; it is `ok` with `not pinned` without a pin.

### Reads and writes

- Reads `.codeo/config.json`, `plugin.ref` and, for the `plugin-pin` check, the installed codeo plugin's version from the installed-plugins file (the running plugin's `plugin.json` version when the file has no usable `codeo` entry), the known-key list `lib/config-keys.tsv` (the `config-keys` check), the project's overlays and the extension-point registry `lib/extension-points.tsv` (the `overlays` check), the installed-plugins file `$CLAUDE_CONFIG_DIR/plugins/installed_plugins.json`, `~/.claude/plugins/installed_plugins.json` when `CLAUDE_CONFIG_DIR` is unset (the `superpowers` check; an unreadable file is ⚠️, never a failure), `.github/workflows/qc-verdict.yml` (to decide whether to query `repos/<repo>/actions/policies` for the `actions-policy` check), and git's `user.name` and `user.email` (the `git-identity` check). For a project with container scripts it also reads those managed scripts and `plugin.repo` and `plugin.ref`, and runs `scripts/containers.sh --check` (the `containers` check). Inside a dev container it checks the serve directory (`CODEO_SERVE_DIR`, default `~/.config/codeo-serve`) and runs `.devcontainer/scripts/home-launch.sh ping` (the `host-service` check) as well as `.devcontainer/scripts/image-check.sh`, which reads `CODEO_IMAGE_DOCKERFILE_SHA256`, `CODEO_IMAGE_REF` and the clone's `.devcontainer/Dockerfile` (the `image` check). Checks with `command -v` that `gh`, `jq`, `git` and the first word of each suite's build and test commands are on the PATH, and that bash is 4.3 or newer. Reads GitHub through `gh api` (the board check's `gh project view` is the one exception, being GraphQL-backed); when `ci.requiredChecks` is absent the ruleset check compares against `tests` and `qc-verdict`.
- Writes nothing but its report.

### Hand-offs and non-goals

- Hands off to nobody. The skill runs on `haiku`, writes the closing block out itself and does not read `docs/handoff.md`. It reports the script's output verbatim, then ends with the closing block and adds nothing else; if the script exits non-zero, it says so and stops.
- Has no review point, so it never runs on agy: given the words `agy`, `agy & claude`, `agy and claude` or `both`, it prints one line saying so and stops before doing anything else. See [the second reviewer](review-engine.md).

### Extension points

None.

## meta

### Purpose and triggers

Shows live context for this container, sandbox or checkout (runtime OS/arch/user, live memory usage/limit and OOM kills, CPU limit, checkout role/branch/SHA/status/ahead-behind, active workflow lock, codeo version and pin match, and image freshness) followed by the record of the host that created it: the machine's name, user, OS, architecture, CPUs and memory, the container engine, the LAN address and Wi-Fi network, and the host's pool role and pool host, as they were when the record was written (at creation, or later for a late record). Passing `--verbose` (alias `--full`) adds developer context to the live table: workspace path and free disk space, container uptime and timezone, git identity, auth/SSH presence (never secrets), local project config summary, core CLI versions and project tools from `.codeo/config.json`. On a host checkout, where there is no record, it shows the checkout table followed by the host's own facts read live. It runs `scripts/meta.sh` from anywhere (`-h` or `--help` prints its usage; `--verbose` / `--full` enables extended live facts) and reports the output verbatim. It runs on `haiku` and never reads `docs/handoff.md`. It is standalone and lock-free, like `doctor`. It triggers on "which machine is this", "host info", "meta", "where is this container running".

### Reads and writes

- Reads the host record, `$HOME/.codeo-host` (or the path in `CODEO_HOST_RECORD`), as text; it never evals or sources it. Without a record it reads the sandbox marker `~/.codeo-sandbox`, `/.dockerenv` and `/run/.containerenv`; the markers decide which answer is printed. With a readable record, the report prints the live table first (`### This container, now` or `### This sandbox, now`), then the host snapshot as a two-column `Fact | Value` table of fifteen rows under `### Host that created this container` (Captured, Created by, Container, Image, Host name, Pool role, Pool host, Host user, Host OS, Architecture, CPUs, Memory, Engine, LAN IP, Wi-Fi), with a `Created by` row (`Recorded by` for a record written after the environment existed); Captured carries the record's rounded age, such as `(3 days ago)`. Pool role is `controller`, `worker` or `none`, and Pool host is the serve name (`unnamed` when a role has no name, `none` with no pool). A record written by a sandbox says "sandbox" in its headings, its late note and its footer. A record written after the environment existed is headed `### Host record, written after this container was created`, carries a warning line above the table, and ends with a note that the snapshot was taken when the record was written, after the container was created. A record that exists but cannot be read prints `No host record: <path> exists but cannot be read.`; without a record in a sandbox or a container the output is one `No host record: …` line that says which it is: a sandbox (created without a record; run `codeo issue <N> --sandbox` on the host) or a container (run `codeo shell <N>` or `codeo home` on the host, or `bash .devcontainer/scripts/devcontainer-start.sh` in a container VS Code started), followed by the live table. The live table holds Runtime (container OS/arch/user), Memory (live usage and/or cgroup limit, plus OOM kill count when non-zero), CPU limit (capped CPUs or `uncapped`), Checkout (role, branch, short SHA, clean/dirty counts and local ahead/behind), Workflow lock (`.codeo/active` when present), codeo (version and local `plugin.ref` match) and Image freshness (`✅`/`⚠️`/`❌` status from `image-check.sh` with 40-char commit refs abbreviated to 12 chars, omitting `no-dockerfile`), each only when its source answers; `--verbose` / `--full` adds Workspace, Uptime & TZ, Git identity, Auth & SSH, Project config, Core CLIs and Project tools. With no record and no marker (a host checkout) the output starts with a `No host record: … host checkout` line (a sandbox whose start script has not run looks the same, and the line says to run `codeo issue <N> --sandbox` on the host), then `### This checkout, now` (Checkout, Workflow lock if present, codeo, plus verbose rows when requested), then `### This host, now`, the host's facts read live through `codeo-host.sh capture --source host` and never stored (the serve home comes from the project's codename, `~/<codename>`, unless `CODEO_SERVE_HOME` or `CODEO_HOME` is set), or `Host facts unavailable: …` when the script cannot run or no temporary file can be created.
- Reads, for the live table, the cgroup files (`CODEO_CGROUP`, default `/sys/fs/cgroup`), OS release (`CODEO_OS_RELEASE`, default `/etc/os-release`), `role.sh`, `image-check.sh`, `git`, `.codeo/active`, `.codeo/config.json` and the plugin's `plugin.json` (plus local `--version`, `df`, `date`, `git config` and credential-presence checks under `--verbose` / `--full`, never reading secret values or calling the network). On a host checkout it runs `codeo-host.sh capture --source host` (`CODEO_HOST` names the script, default `.devcontainer/codeo-host.sh` beside the plugin) into a temporary file that is removed afterwards. `CODEO_NOW` (epoch seconds) sets the time the record's age is measured against. `codeo-host.sh` reads `CODEO_SYS_NET` (the network-interface directory it checks for a wireless interface, default `/sys/class/net`) and finds the pool facts in `serve.conf` under `CODEO_SERVE_HOME`, else `CODEO_HOME`.
- Writes nothing but its report (the temporary file is removed).

```mermaid
flowchart TD
    start["/codeo:meta [--verbose|--full]"] --> rec{"host record?"}
    rec -- "readable" --> snap["live table, then host snapshot table"]
    rec -- "exists, unreadable" --> one["one line: No host record: path exists but cannot be read"]
    rec -- "none" --> mark{"sandbox or container marker?"}
    mark -- "yes" --> hint["recovery hint, then the live table"]
    mark -- "no" --> host{"codeo-host.sh runs?"}
    host -- "yes" --> ht["This checkout, now, then This host, now"]
    host -- "no" --> un["This checkout, now, then Host facts unavailable"]
```

### Hand-offs and non-goals

- Hands off to nobody. The skill reports the script's output verbatim, then ends with the closing block and adds nothing else. The record is a snapshot taken when it was written (at creation, or later for a late record); the skill never captures, rewrites or refreshes it, and never reads the public IP address or calls the network.
- Has no review point, so it never runs on agy: given the words `agy`, `agy & claude`, `agy and claude` or `both`, it prints one line saying so and stops before doing anything else. See [the second reviewer](review-engine.md).

### Extension points

None.
