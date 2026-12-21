# Your first workflow

What to do first, and the six steps a piece of work goes through from issue to merged pull request.

[README](../README.md)

## Start here

1. Run the one install command in [Installing](installing.md#installing) and watch it print an `install:` line for each step.
2. Restart Claude Code, so the new session lists the codeo commands.
3. In your project, run `/codeo:setup` and then `/codeo:doctor`, and see `.codeo/config.json` written and every check pass or each failure explained ([Setting a project up](setting-up.md#setting-a-project-up)).
4. File your first issue with `/codeo:issue` and see it created on GitHub.
5. Run the six steps for that issue, each handing off to the next ([Your first workflow](#your-first-workflow)).
6. Merge the pull request that `/codeo:close` opens, then run `/codeo:close` again, which proves the merge and finishes the workflow; a review send-back adds runs before that, and when you accept `/codeo:close`'s background watch (not offered when the lock's `host` is `web`; run `/codeo:close` again instead) the same session finishes without a second command.
7. If something stops, find its message in [Troubleshooting](troubleshooting.md#troubleshooting).

To start on a machine with none of codeo's tools, follow the [Quick start](quickstart.md).

A piece of work goes through six slash commands, one after the other. Each step owns one file under `.codeo/<N>/`, where `<N>` is the GitHub issue number. That file is the step's *dossier*: it records what the step decided, so the next step (and you, later) can read it. `/codeo:close` moves the folder to `.codeo/done/<N>/` and pushes it before it opens the pull request, so the archive is part of the pull request and lands on the base branch when the pull request merges.

The example is issue #143, which fixed leftovers from an earlier change. Its finished workflow is archived in this repository under `.codeo/done/143/`, so you can open the file each step wrote: [issue.md](../.codeo/done/143/issue.md), [init.md](../.codeo/done/143/init.md), [plan.md](../.codeo/done/143/plan.md), [implement.md](../.codeo/done/143/implement.md), [qc.md](../.codeo/done/143/qc.md) and [close.md](../.codeo/done/143/close.md). For the long detail of each skill, follow its link to [docs/skills.md](skills.md).

```mermaid
flowchart LR
  I["/codeo:issue"] --> N["/codeo:init"]
  N --> P["/codeo:plan"]
  P --> M["/codeo:implement"]
  M --> Q["/codeo:qc"]
  Q -->|clear| C["/codeo:close"]
  Q -->|findings| M
  Q -->|plan is wrong| P
  C -->|review feedback or conflict| M
  C -->|"--stash, or PR closed unmerged"| S(["parked: back to Ready or Backlog"])
  C -->|merged| D(["archived in .codeo/done/N"])
```

## 1. /codeo:issue

- **Run:** `/codeo:issue <idea, bug, or problem to turn into an issue>`.
- **It asks:** numbered questions (the problem, what is out of scope, what done looks like, constraints) in a draft file, `.codeo/intake/new-<slug>.<login>/issue.md`. It shows you the finished draft in the conversation and files nothing on GitHub until you approve.
- **It writes:** `.codeo/intake/<N>/issue.md` on the project's `codeo/intake` branch only (the example: [issue.md](../.codeo/done/143/issue.md)), and the GitHub issue itself, which ends with a "How to start this issue" section listing the ways to start it, with its number filled in. With a project board, the card goes to Backlog.
- **It commits:** `docs(codeo): issue dossier for #<N> — filed`.
- **Second reviewer:** say `agy` when you run it and agy reviews the draft; Claude still drafts, and the review is advisory ([the second reviewer](review-engine.md), [docs/skills.md#issue](skills.md#issue)).
- **Next:** `/codeo:init #<N>` when the issue is Ready (or the project has no board). Otherwise `/codeo:triage` first, then `/codeo:init #<N>`.

Details: [docs/skills.md#issue](skills.md#issue).

## 2. /codeo:init

- **Run:** `/codeo:init <number> [--approved]`. The number can be `42`, `#42` or the issue's URL. `--approved` is your approval given in advance, which `codeo go` passes: the review gate is skipped only when nothing in `init.md` is open and no stop applies, and the run records `approved in advance by the command that started this run` under `## Notes`. A bare `--approved` still stops and asks for the issue. `codeo go <N>` needs no host clone and no host `claude` (see the [prerequisites](quickstart.md#1-prerequisites)): it runs this step in the home container.
- **It asks:** almost nothing. It stops for one review of `init.md` (approve, change or reject; `--approved` skips it when nothing else is open), and for an override if you are taking over someone else's claim. Its own question list normally reads `None.`
- **It checks who you are:** `github.sh user whoami` must name a person's GitHub account. It refuses when it cannot tell who you are (`CODEO_GITHUB_LOGIN` counts only in a hosted web session, where it is compared with the owner and the assignees like any login but cannot vouch for you) and when the account is a bot or an organization, and it records you as the owner in `init.md`. When it cannot add you to the issue's assignees it records an `assignee-add failed` line under `## Notes` and says so. Every later step then checks you are that owner (see Troubleshooting, "A lock that is stuck or not yours"). Every later step also asks, before it goes on with `--confirm-live`, when another session is live on the issue (see Troubleshooting, ["A step that says another session is live"](troubleshooting.md#during-a-workflow)).
- **It writes:** [.codeo/<N>/init.md](../.codeo/done/143/init.md): the issue, the branch, the state, and the acceptance criteria word for word. It also copies the approved draft to `.codeo/<N>/issue.md`. Before it derives a branch name it asks origin whether the issue is already claimed (`codeo-claim/<N>`), so retitling an issue never starts a second workflow on it. It cuts the branch (`<type>/<N>-<slug>`) and pushes it together with the issue's claim ref `codeo-claim/<N>` in one atomic push: of two `init`s on one issue exactly one succeeds, and the other is told who holds it. It then moves the card to In progress (only from Ready, so a card someone moved meanwhile is left alone) and takes the workflow lock. The assignees are re-read before the claim push and you are added to them after it. `/codeo:close` releases the claim ref after the merge or an abandon; a stash keeps it. A failed assignment is recorded as an `assignee-add failed` line under `## Notes` of `init.md`, in a commit of its own that is pushed, and reported in the closing message; the claim stands on the pushed branch. Init stops before any of this when it cannot tell who you are.
- **It names leases:** it reads `intake.sh lease list --tsv` and prints `#<M> holds <resource>` for each lease another issue holds and `#<M> waits for <resource>` for each lease another issue waits for, and nothing when there are none. This issue's own rows are left out. It asks nothing and blocks nothing; a failed read is reported in one line, and the overlap is decided at `/codeo:plan`. `init` only prints these lines; it writes them into `init.md` in no mode. `codeo go` prints the same lines as `codeo: note:` on stderr, so a successful `go` shows them; its stdout carries only `container:`, `branch:` and `host:`.
- **Context map:** say `agy map` when you run it and, once the branch and its dossier are pushed, it lists the files and bytes that would go to Google (the whole committed tree of the new branch, and each repository `review.agy.mapRepos` names) and sends nothing until you say yes in so many words. On a yes it writes agy's map into `init.md` as a `## Context map` section that you can edit; on a no, or a failure, it records that under `## Notes` and goes on ([the second reviewer](review-engine.md)).
- **It commits:** `docs(codeo): init dossier for #<N>`, and a second commit, `docs(codeo): init dossier for #<N> — assignee-add failed`, only when the assignment failed.
- **Next:** `/codeo:plan`, usually in the same session.

Details: [docs/skills.md#init](skills.md#init).

## 3. /codeo:plan

- **Run:** `/codeo:plan [optional: which part of the locked issue to plan]`.
- **It asks:** its questions go in the dossier, `.codeo/<N>/plan.md`, each with why it matters and the options. The run stops until you answer there; run the command again to continue. You then review the plan in the conversation.
- **It writes:** [.codeo/<N>/plan.md](../.codeo/done/143/plan.md), the decisions. The plan itself goes under `docs/plans/` only after you approve it, and is left uncommitted for you to review. The output can also be a reference doc under `docs/`, or both. While you review it, the draft is a preview file, `.codeo/<N>/plan-draft.md`, which is not committed and is deleted once the real file is written. It never writes application code.
- **It compares:** the plan's footprint with every other workflow in flight. Each overlap becomes a numbered question in `plan.md`, and the run stops until you answer it. Every answer is written to the footprint's `sequenced:` line as `after #M — <why> (Q<k>)`, `beside #M — <what overlaps> (Q<k>)`, `rescoped — <what was dropped> because of #M (Q<k>)` or `locked — <resource> behind #M (Q<k>)`, and `none` only when no overlap was raised. For an exclusive resource it takes the resource's lease at the hand-off and, when another workflow holds it, the refusal names the holder, the wait is recorded and the run stops until the lease is free. A plan whose files fall under a parameterised resource such as `skill` (see [Configuration](configuration.md#configuration)) writes `exclusive: skill:<dir>`, one lease per skill directory, so two plans for different skills run side by side and two for the same skill queue. The footprint block is described in [docs/dossier.md](dossier.md#the-footprint).
- **Second reviewer:** say `agy` when you run it and agy reviews the plan draft; Claude still drafts, and the review is advisory ([the second reviewer](review-engine.md), [docs/skills.md#plan](skills.md#plan)).
- **It commits:** only the dossier: `docs(codeo): plan dossier for #<N>`, or with a suffix such as `— Q1-Q9 raised` or `— footprint`.
- **Next:** review and commit the plan, then `/codeo:implement`.

Details: [docs/skills.md#plan](skills.md#plan).

## 4. /codeo:implement

- **Run:** `/codeo:implement [optional: plan path or slug]`. With no argument it uses the plan `plan.md` names.
- **It asks:** in the dossier, `.codeo/<N>/implement.md`, when the plan looks wrong or unclear or when another workflow overlaps this one (`overlap.sh`); and in the conversation when the plan is uncommitted or only staged, where it offers to commit it. A design question goes back to `/codeo:plan`.
- **It writes:** [.codeo/<N>/implement.md](../.codeo/done/143/implement.md), with an `## Outcome` of what was built, the documentation pages changed, the build result and any deviations from the plan. The code is built task by task through the plan's superpowers skill. It builds each configured suite but does not run its tests.
- **Spec tests:** say `agy tests` when you run it and, before the first task, it lists the files and bytes that would go to Google and waits for your yes. agy then writes blind spec tests from the acceptance criteria, the plan, and the names of the files matched by the suites' `paths` globs (never their contents); `scripts/spec-tests.sh` stages them as a diff, and they land in the repository only after you approve that diff, all of it or only the files you pick (each point can also configure its own `review.agy.points.<point>.*` model/effort/timeout/role settings; see [the second reviewer](review-engine.md)).
- **It commits:** a round starts by merging `origin/<base>` into the branch (`sync-main.sh`; a merge commit when the base branch has moved, nothing when the branch already contains it), then one commit per task, then `docs(codeo): implement dossier for #<N>`.
- **Next:** `/codeo:qc`.

Details: [docs/skills.md#implement](skills.md#implement).

## 5. /codeo:qc

- **Run:** `/codeo:qc`. It checks the workflow that holds the lock.
- **It asks:** nothing in the conversation by default, and a question in the dossier, `.codeo/<N>/qc.md`, when one must be answered; overlap with another workflow (`overlap.sh`) is one such question. When you asked for agy, it also asks what to do after an agy failure, and for a yes to the send when `review.agy.repoContext` is `true`. It fixes nothing.
- **It writes:** [.codeo/<N>/qc.md](../.codeo/done/143/qc.md): one `### Round` per pass, a table of the acceptance criteria, findings marked blocking or not, and a bold verdict with where to go next.
- **It commits:** a round starts by merging `origin/<base>` into the branch (`sync-main.sh --abort-on-conflict`; a merge commit when the base branch has moved, and a conflict aborts the merge and sends the branch back to `/codeo:implement`). After a clean sync the round records the base it graded as `Graded base: <sha>` (the base commit the graded tree contains, found with `git merge-base HEAD origin/<base>`) and, when the sync merged commits, `Behind: merged <n> commit(s) from origin/<base> before grading`. Then `docs(codeo): qc dossier for #<N>` (`— round <n>` for a later pass).
- **Reviewer:** the code review is Claude's alone unless you say `agy` (agy instead) or `agy & claude` (both) when you run it; each reviewer's findings are recorded under its own label in the round. See [the second reviewer](review-engine.md).
- **Next:** `/codeo:close` when the verdict is clear; `/codeo:implement` or `/codeo:plan` when findings send the work back; `/codeo:qc` again when no independent review ran.

Details: [docs/skills.md#qc](skills.md#qc).

## 6. /codeo:close

- **Run:** `/codeo:close [--stash]`. `--stash` parks the workflow instead of finishing it.
- **It asks:** whether to delete the remote branch, once, after the merge. It never merges: you merge the pull request on GitHub, then run the command again. Overlap with another workflow (`overlap.sh`) is a numbered question in `close.md`, and so is what to do with a pull request closed unmerged: reopen it, stash the work or abandon it.
- **It writes:** [.codeo/<N>/close.md](../.codeo/done/143/close.md). It archives the dossier to `.codeo/done/<N>/` and pushes it before opening the pull request, so the first check passes. The move into `.codeo/done/<N>/`, and back out on a send-back or a stash, goes through `scripts/archive.sh`, which changes nothing and refuses when the source is missing or not tracked or the destination already exists; `/codeo:close` stops on its one `archive: …` line (see Troubleshooting, "An `archive:` line from `/codeo:close`"). It then opens the pull request and records it. With a board, the card goes to In review when the pull request opens, back to In progress on a send-back, and to Done once the merge is proved and the issue is closed. On every pass of its waiting phase, after the pull, whether or not the pull request is behind the base branch, it first runs `scripts/base-moved.sh <N>`: when the base changed files QC graded, it sends the branch back to `/codeo:implement` as a `### Round <n> — base moved` round in `close.md` (the paths, `qc round at review: <k>`, the dossier un-archived, the card back to In progress); `/codeo:implement` merges the base and re-checks the named files, and `/codeo:qc` grades the merged tree and records a new `Graded base:`. The check also holds when the branch already holds the base through an *Update branch* merge. Exit 4 from the script says the QC round predates `Graded base:`. Any path both sides changed counts as moved, so a pull request that merges first can send a later one back through a round whenever they share a changed path. When the base changed nothing QC graded, or on exit 4, and the branch is behind the base branch (which GitHub reports only where the base requires branches to be up to date) with a clean `git merge-tree`, a clean `git merge --no-edit origin/<base>` is pushed for you. A conflict is a send-back. It comments on the pull request when it returns from review, listing what changed, and again after the merge, recording what it checked and released. After you merge and run it again, it proves the merge, releases every lease, asks about deleting the branch, then deletes the caller's own `codeo-live/<issue>/<login>/*` branches on origin (another login's stays for that login or for `/codeo:cleanup`) and releases the issue's `codeo-claim/<N>` branch with `claim.sh --release` on a merge and an abandon, never on a stash (a hosted web session deletes none: it cannot delete a branch, and the closing message names the command to run), and removes the lock. A stash sends the card back to Ready. A stash or an abandon removes you from the issue's assignees. A pull request closed unmerged can be abandoned, which sends the card to Backlog. After a merge whose pull request changed docs, when `wiki.publish` is on, it also asks "Refresh the wiki?"; a no, or a failure, ends in one `codeo:` line and the close goes on ([docs/wiki.md](wiki.md)).
- **It commits:** `docs(codeo): close dossier for #<N> — archived`, then `docs(codeo): close dossier for #<N> — PR #<pr>`. Review feedback, a conflict with the base branch or a moved base is another round (`— review feedback`, `— conflicts with <base>`, `— base moved`) and goes back through `/codeo:implement` and `/codeo:qc`.
- **Next:** the first run ends by telling you to review and merge the pull request, then run `/codeo:close` again. After the merge, `/codeo:triage`, which looks for loose ends the work left behind. A stash ends with `/codeo:init #<N>`, to start it again.

Details: [docs/skills.md#close](skills.md#close).

**Where each step runs.** `/codeo:issue` and `/codeo:init` run in a home checkout when the project has a role guard. `/codeo:plan`, `/codeo:implement`, `/codeo:qc` and `/codeo:close` run in the issue's own checkout, the one that holds the lock. On a Linux, macOS or WSL2 host with the host service installed, `/codeo:init` run in the home container starts the issue's container itself; without it, init prints the commands to run on the host. With a pool of hosts (`codeo serve add`), it asks every host for its status and starts the container on the next host that answers after the one used last: the hand-off prints `home-launch: started on <name>`, and a line `home-launch: skipped <name>: did not answer` for each host that was down. When no host could take a start (each was down, or its docker did not answer) it names each with a `skipped` line, prints `home-launch: no host answered` and then the manual commands. See [A pool of hosts](../.devcontainer/README.md#a-pool-of-hosts). The overlay `.codeo/overlays/init.md` is a seed, so a project that already has one keeps its old text and `/codeo:init` prints the commands as before until its host-workflow paragraph is brought up to date ([Starting an issue's container from the home container](../.devcontainer/README.md#starting-an-issues-container-from-the-home-container)). To work in the issue's container from VS Code, run `codeo open <N>` on the host (`codeo open home` for the home container): it attaches VS Code to the container at its clone folder in one window load, and `codeo open <N>` applies the ownership gate and the `--override` of `codeo shell` and refuses a container that another pool host holds (open it on that host) (see [.devcontainer/README.md](../.devcontainer/README.md#opening-a-container-in-vs-code)). A project with no role guard, such as one just set up with `/codeo:setup`, has no such split: `/codeo:init` switches this checkout to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session. See [docs/home-checkout.md](home-checkout.md).

**The closing block, and running a step again.** Every step ends with the same three-part block, so you never have to work out what to type next:

```
---
**Done:** <what this run did, in plain words>
**Next goal:** <the one outcome to reach next, and the skill that gets there>
**Steps:**
1. <the exact command to run first>
2. <the action after it>
```

Above that block, the five steps that keep a clock (`/codeo:init`, `/codeo:plan`, `/codeo:implement`, `/codeo:qc` and `/codeo:close`) print a compact time row for their own run only when `clock.chat` is `step`, and `/codeo:close` prints the workflow summary once, unless `clock.chat` is `off` ([the clock](clock.md#the-settings)).

Run the command in Steps 1. A step that was interrupted can be run again: it works out where the workflow stands from its dossier and from GitHub, and carries on. If it does not, see [Troubleshooting](troubleshooting.md#troubleshooting).

