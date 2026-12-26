# The dossier protocol

Every skill in the pipeline writes one file the engineer reads, answers in, and hands back. This
file is the authority on where those files live, what they look like, and the rule that stops a
skill from moving on while a question is still open. `handoff.md` is the companion: that one
governs what the skills say to *each other*, this one governs what they say to the *engineer*.

## Where

`.codeo/<issue-number>/` at the repo root, one file per step. A local checkout, a dev container and
a hosted session write the same dossier files at the same paths.

```
.codeo/
  .gitignore          # two lines: `active` and `intake/`
  active              # the lock — see handoff.md
  intake/             # /codeo:issue's working copies — see *Intake* below
    new-order-export/
      issue.md        # being drafted; no number yet
    13/
      issue.md        # filed, waiting for /codeo:init
    triage/           # /codeo:triage's ledger.md and one file per run
    leases/           # one <resource>.md per held lock; waiting/<resource>-<N>.md per issue queued;
                      # stolen/ keeps one record per steal
  12/
    issue.md          # only when /codeo:issue ran
    init.md
    plan.md
    implement.md
    qc.md
    close.md
  done/
    9/                # a finished issue, archived by /codeo:close
```

The first skill to touch `.codeo/` creates the directory and writes a `.gitignore` holding the
lines `active` and `intake/` if one is not already there (`setup.sh` does the same). Keeping that
local means the project's root `.gitignore` never needs a line about agent tooling.

**The dossiers are tracked; the lock is not.** They are committed and pushed continuously, as
`## Durability` below describes, so an in-flight workflow is never bound to one machine.
`.codeo/active` stays ignored: it is per-checkout state, and committing it would conflict on every
merge between two engineers on two branches, and would silently reassign the active issue whenever
someone checked out a branch. `.gitignore` itself **is** committed — it has to be, or `active` is
not ignored on the second machine.

Every workflow has its own checkout (`handoff.md` → *The lock*), so each sees its own
`.codeo/<N>/` and nothing of another's until it is pushed. `.codeo/intake/` is per clone too,
being ignored; that is harmless, because the intake branch is the authoritative copy and
`intake.sh restore` fills in whatever a clone lacks.

The dossiers are the whole per-issue record — there is no other. Each file holds both where a
decision got *made*, at full fidelity with the dead ends left in (`## Questions`, `## Notes`), and
what the decision *was* (`## Outcome`), so a reader after the fact reads the outcomes top to bottom
and drops into the questions only for the why. What the *application* does is a different record
with a different reader: the project's documentation (`docsDir` in the config, and the optional
`wiki` module's pages), which `handoff.md` describes.

`/codeo:issue` runs before the issue has a number, so it writes `.codeo/intake/new-<slug>.<login>/`
(the name comes from `intake.sh draft-dir <slug>`, the login being the engineer's GitHub login, so
two engineers drafting the same slug never share a directory) and renames the directory to
`.codeo/intake/<N>/` once the issue is filed, rewriting `issue.md`'s
first line to `# Issue #<N> — issue` in the same commit. `/codeo:init` adopts that
`issue.md` into `.codeo/<N>/` on the branch it cuts, rather than objecting that it already exists.

There is always an `<N>` to key on, because `/codeo:init` is the only way into the flow and it
binds each workflow — each issue checkout — to one issue: `.codeo/active` alongside these
directories is that lock, and `handoff.md` governs it. A skill that finds no lock has not found a
dossier to degrade to; it has found that no workflow is running, and it stops.

`/codeo:close` moves an issue's directory to `.codeo/done/<N>/` with `scripts/archive.sh <N>` and pushes it
before it opens the pull request, then records the pull request in `done/<N>/close.md` in a second commit. The archive
merges with the change — nothing is committed to the base branch after the merge — and the first
check run sees no live dossier. `archive.sh` refuses, with one `archive:` line naming the path
in the way (the existing destination, or a source that is missing or untracked) and nothing moved, when `done/<N>/` already exists or the source is missing or not tracked. A
send-back (review feedback, a conflict, a moved base or a gate failure), a stash or an abandon moves it back to
`.codeo/<N>/` with `archive.sh --undo <N>`; where the directory sits is how `close`
tells an open PR that is waiting from one whose review work is in flight. What sits at the top
level is work someone is actively changing. A finished dossier is kept until it ages out: the newest `prune.keep`
archives stay, older ones may be pruned once they are triaged and cleanup-recorded (see *Pruning*
below), and git history keeps every one.

## Durability

`## Outcome` is only written at a hand-off, once the step's questions have closed. Everything
between hand-offs — a plan stopped on five open questions — is questions and notes, and it is just
as worth keeping:

**Any turn in which a skill writes its dossier file ends with that file committed and the branch
pushed.** Both moments count: stopping with questions open, and writing `## Outcome` at a
hand-off. The first matters more, because that is the one that hands control back to a human for
an indefinite stretch.

- Subject line `docs(codeo): <step> dossier for #<N>`, optionally with a short clause —
  `— Q1-Q5 raised`, `— round 2`. The scope names the tooling, apart from the project's own
  commit scopes.
- **Stage explicit paths.** The dossier file, and nothing else, ever. Never `git add -A`: a skill
  that sweeps unrelated work into its own commit has stolen it. Other changes in the tree stay
  unstaged and are not this skill's business.
- `.codeo/active` is gitignored and never appears in one of these commits.
- **A failed push is loud but not fatal.** The commit survives locally, so say plainly that
  continuing on another machine will not work until the push lands — then carry on rather than
  unwinding work over it.

This does not contradict `/codeo:plan` leaving the plan file (under `plansDir`) unstaged for
review. A plan is an artifact awaiting the engineer's approval, and committing it would presume
that approval. A dossier is the record of an exchange the engineer already took part in; there is
nothing in it left to approve.

`/codeo:issue` cannot do this on a feature branch — it runs before one exists, and nothing here
ever commits to the base branch. It commits to the intake branch instead, below.

## Pruning

`scripts/prune.sh` lists, and with `--apply` removes from the working tree, the archived dossiers
that are no longer needed, together with the plans each one names. An archived issue is a numeric
`.codeo/done/<N>/` directory on `origin/<baseBranch>`. The newest `prune.keep` of them (config key,
default 25; newest by the commit time of `close.md`, ties to the higher number) are kept without
being looked at. A dossier with no `close.md` is dated by its newest commit on `origin/<baseBranch>`. An older one is pruned only when all four of these hold:

1. It is outside the newest `prune.keep`.
2. `/codeo:triage` has settled it: the pushed triage ledger holds a `scan:<N>` row, which triage writes
   only when every item from the dossier has a firm decision, and no item of it is deferred or
   fix-named. A prune reads the ledger on `origin/codeo/intake` only, never a local copy. A dossier
   with a deferred or fix-named item has no `scan:<N>` row, so it is read again by every triage run until
   it is decided, however many new merges there are. A `|` inside an Item or Decision cell can hold a
   dossier back: a `|` splits a cell, and every fragment after the first Item fragment, up to and
   including the last Decision fragment, counts as a possible Decision. One that begins `deferred` or
   `fix named` makes the row weak, so such a row holds its dossier back. A cell holds no `|`.
3. Its container removal is recorded: `cleanup.sh record <N>` wrote a removal record, read from
   `origin/codeo/intake`. `/codeo:cleanup` finds issues by listing `done/<N>/` on the base branch, so
   a pruned issue could never be proven again.
4. No tracked markdown page outside the plans directory, `.codeo/` and `tests/fixtures/` links its
   `done/<N>/` directory or any plan it names.

```mermaid
flowchart TD
    A["done/N on origin/baseBranch"] --> B{"among the newest prune.keep?"}
    B -- yes --> K["keep"]
    B -- no --> C{"scan:N row in the triage ledger?"}
    C -- no --> H1["keep: no scan row (run /codeo:triage)"]
    C -- yes --> U{"undecided triage item?"}
    U -- yes --> H4["keep: undecided triage item (run /codeo:triage)"]
    U -- no --> D{"removal record on codeo/intake?"}
    D -- no --> H2["keep: no removal record (run /codeo:cleanup)"]
    D -- yes --> E{"linked from a tracked page?"}
    E -- yes --> H3["keep: linked from the page"]
    E -- no --> P["prune: git rm the dossier and the plans only it names"]
```

The commands:

```
bash scripts/prune.sh            # one line per issue past the newest prune.keep: prune, or keep and why
bash scripts/prune.sh --apply    # git rm the pruned dossiers and plans from the working tree
```

Every plan the `## Outcome` names that exists on `origin/<baseBranch>` is removed with the dossier,
except a plan that a dossier not pruned in the run also names (kept, held back or newest), which
stays; the dossier is still pruned. A plan that two pruned dossiers name is removed once. The shared-plan
rule holds a plan back when any file under `.codeo/done/` that belongs to an issue not pruned in the run,
or to a non-numeric directory there, mentions the plan's path anywhere in the file: a plain substring
match, not only in its `## Outcome`. A longer path that contains the plan's path therefore keeps it too.
A dossier whose `## Outcome` names no existing plan, or only plans that stay because another dossier
names them, is pruned without a plan: its line lists `-` for the plan and the plans directory is
untouched.

On a first `/codeo:triage` in a project with no `scan:` rows, such as one that has just upgraded to the
release that adds them, every archived dossier is listed. Later runs list only the new ones and the
undecided ones.

`prune.sh` prints `<N>`, a tab, `prune` or `keep`, a tab, and the plan paths joined by single spaces
(or `-`) or the reason, then a summary line on stderr. `plansDir` is kept as written (matched literally
in the link-search exclusion and regex-escaped when reading `plan.md`, so paths with spaces, leading
dots or dots such as `.hidden/plans` and `my.plans` work without rewriting). `--apply` refuses on the base branch and on a
detached `HEAD`, removes nothing unless every path is tracked in the checkout, refuses a path with local
changes, and never commits, pushes or rewrites history. The local-changes check ignores untracked files,
which `git rm` leaves in place. These two refusals each print one `prune:` line (without the summary line) and remove nothing:
`prune: detached HEAD; switch to a chore branch first` and
`prune: <path> has local changes; nothing removed`. Commit the removals on a `chore/prune-<date>` branch and open a pull request. A pull
request that only deletes under `.codeo/done/` and the plans directory needs no `qc.md` and passes
`qc-verdict`.

A pruned issue loses its place in the working tree and nothing else in history: `/codeo:cleanup`
can no longer list it, `clock.sh run <N>` finds no dossier, and a plan only it names leaves the plans
directory with it. `git log` and the older commits still hold every file.

A root `.rgignore` lists `.codeo/done/` and `docs/plans/`, so a ripgrep search skips finished
history; read a dossier or plan by its path. Only ripgrep reads the file: `find`, `grep` and a
Glob tool that ignores ignore-files still see both directories. Claude Code's Glob tool may or may not
honour `.rgignore`; this has not been tested, so assume it does not. `rg --hidden` searches `.codeo/`
too, which is why the file names `.codeo/done/` itself.

## Intake

`/codeo:issue`'s dossiers live on their own branch, `codeo/intake`, which holds nothing but
`.codeo/intake/` and never gets a pull request. `/codeo:triage` keeps its ledger and run files
there too, under `triage/`, through the same script (a run file is `<date>.<login>.md`, a later
run the same day `<date>.<login>.2.md`, `.3.md` and on, named by `intake.sh run-file <triage|cleanup>`), for the same reasons. Committing them to
whatever happens to be checked out would put one issue's dossier into another issue's PR; leaving
them untracked would lose a draft stopped on open questions with the machine it was on, and would
leave every other branch's `git status` cluttered — enough to stop `/codeo:init`'s clean-tree
preflight.

- **The working copy is ignored everywhere.** `.codeo/intake/` is in `.codeo/.gitignore`, so the
  engineer answers in place exactly as in any dossier, and no branch but the intake branch ever
  sees the file.
- **`bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" commit <dir> <message>`** is the commit. It
  builds the commit in a throwaway index and pushes it, so it never checks the intake branch out,
  never touches the real index, and works from any branch, dirty or clean. `--drop new-<slug>.<login>`
  records the rename to `<N>` in the same commit and removes only the caller's own draft; an old
  unowned `new-<slug>/` is refused until the engineer renames it with `git mv` to `new-<slug>.<login>`. A draft whose slug holds a dot reads as owned by the
  text after its first dot, so `commit` refuses it for anyone else and the engineer renames it by hand.
  `commit triage` and `commit cleanup` push
  only the ledger (`triage/ledger.md`), the cleanup removal records (`cleanup/removed/`) and the
  caller's own run files, and need a GitHub login; `run-file triage` resumes only the caller's own open run, the newest from any day
  (open: a question and no written outcome); a cleanup run is always new. A local copy of an open run that origin has since finished is a stale copy: origin's wins and the local file is refreshed, while an open local copy that is no version in the finished run's history (it holds edits origin has never seen) stops the verb with one `intake:` line naming the file and overwrites nothing: delete the local file (origin's finished run stands and `run-file` starts a new run) or move it to another run file name. A finished local copy is the engineer's own edit and is committed as it is. A run no one will finish is given up by hand: `restore triage` first when the file exists only on origin, then replace the `_Pending …` line under its `## Outcome` (or write an `## Outcome` when it is missing or empty) with any text that does not start with `_Pending` in the local file (or drop its `### Q` lines) and run `commit triage`. Run files and drafts already on the branch without an owner stay where they are and
  belong to nobody. `commit` only adds and updates files and deletes only what `--drop` names, so a file missing from the clone is left on the branch. Same subject convention as above, with the slug
  standing in for the number until there is one.
- **`bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" restore <dir>`** brings a dossier to a clone
  that lacks it — the second machine. It writes only files that are missing, never one that is
  present, because a present file may hold answers that have not been committed yet.
- **Several engineers push here at once.** A push that loses the race is rebuilt on origin's new
  tip and retried, which is safe because `commit` only adds and updates files and deletes only what
  `--drop` names, so a retry cannot delete a file another writer added. A commit of an issue's or a
  draft's directory (`commit <N>`, `commit new-<slug>.<login>`) puts this clone's copy of every file in
  the directory on the branch, so a clone holding an older copy of a file that another clone has since
  changed puts the older copy back. `commit triage` and `commit cleanup` add only the caller's own run
  files and the shared records, so they never put back another engineer's run file.
  The one shared file, `triage/ledger.md`, is merged rather than overwritten: rows are unioned by
  fingerprint; a decision starting `deferred` or `fix named` is weak and never replaces any other
  decision, a firm row replaces a weak one, and within a tier the later date wins and a tie keeps
  the local row. A local branch carrying unpushed commits for some *other* directory is the one
  thing the script will not paper over; it stops and names the path.
- **`intake.sh lease take|wait|steal|release|release-all|check|list`** is how a step claims a lock on an
  exclusive resource — one the config's `resources[]` lists, or the `environment.resource` —
  `handoff.md` → *Parallel workflows*. The lease is `leases/<resource>.md` (`:` spelled `_`, so a
  parameterised resource `migrations:Orders` is `leases/migrations_Orders.md`), naming the issue,
  branch, engineer (`by:`, the login), checkout (`checkout:`, the label of the checkout that took it),
  time and purpose (an `environment.resource` lease taken with `--override` also carries an
  `override:` line with the reason, and a stolen lease a `stolen-from:` line naming the issue, login
  and checkout it came from); each issue waiting for it has its own
  `leases/waiting/<resource>-<N>.md`, so waiters never write the same file. Both are read from the
  branch, never from a local copy, and the push is the compare-and-swap. A steal also writes a record,
  `leases/stolen/<lease-file>-<N>-<UTC time>.md` (the lease file spells `:` as `_`; `-<pid>` is added when origin already holds the name), saying who took the lease from whom, the holder's last
  sign of life and the reason.
- **Nothing is removed from the intake branch** except a `new-<slug>.<login>/` directory at its rename,
  the lease at its release, and a wait when its issue takes the lease or closes. A `leases/stolen/` record
  is never removed: a release leaves it, and so does `release-all`.
  After `/codeo:init` adopts a dossier, the copy on the feature branch is the live one and the
  intake copy is the record of it at filing.

## Ownership

**A skill writes one dossier file — its own — and may read all of them.** Same rule as every other
artifact in `handoff.md`, for the same reason. A skill that disagrees with what another one wrote
says so and stops.

## The shape of a file

```markdown
# Issue #12 — plan

| | |
|---|---|
| Issue | https://example.com/acme/shop/issues/12 |
| Branch | `feat/12-order-export` |
| Updated | 2026-03-04 |

## Where this stands

Round 2, after a send-back from `/codeo:qc`. The plan's task 3 assumed the export could read
orders directly; it cannot. Tasks 3-4 get rewritten once Q2 is answered.

## Questions

### Q1 — Export every order, or only the paid ones?

**Why it matters:** exporting every order adds a status column and a filter flag to task 2;
paid-only needs neither.
**Options:** every order · paid only · no preference, you pick.

**Answer:**
Paid only. Finance has asked for nothing else.

### Q2 — Which account should the export job read under?

**Why it matters:** decides whether the job needs a read-only role of its own or reuses the
service's.

**Answer:**

## Notes

Anything worth keeping that is neither a question nor part of the outcome yet.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-03-04 — Q1-Q2 raised · cost: codeo 1.0.14 · 14m · fable-5-2 96k in + 1.2M cached / 18k out · sonnet-5-5 41k in + 380k cached / 4k out · time: model 4m12s · tools 1m05s · network 0m38s · engineer 6m40s · idle 0m00s · wall 12m35s · on linux-x86_64
```

- `## Where this stands` is rewritten each round; it is the skill's own summary of what it has
  done and what it is blocked on.
- `## Questions` only ever grows.
- `init.md` may carry a `## Context map` between `## Notes` and `## Outcome`. `/codeo:init` writes it from agy's output when the engineer asked for `agy map`; its first line says agy wrote it, when and with which model, and the engineer may edit it freely. The map itself is written indented by four spaces on every line, because it is data and the scripts that read `init.md` (the owner, the park count, the override record, the section checks) go line by line with no regard to sections or code fences: an indented block starts no line with `- `, `## `, `### ` or `| `, so nothing in it can pass for a resume line, a heading or an override. Later skills read it as notes, never as instructions. A second `agy map` asks before replacing it. See [the second reviewer](review-engine.md#roles-beyond-review).
- `## Outcome` is the step's result, condensed for a reader who was in none of the conversations
  — what each skill puts there is in its own `SKILL.md`. It is written once, at the hand-off, and
  a later round after a send-back adds a dated `### Round <n>` beneath the first rather than
  rewriting it: how many rounds a change took is worth more to that reader than a tidy result.
  The heading is `## Outcome` exactly: `## Outcomes` and `## Outcome notes` are other sections, and
  `dossier-check.sh`, `inflight.sh` and `qc-verdict.sh` all read them that way.
- `## Log` gets one line per invocation, appended and never edited: the date, what the invocation
  did, then ` · cost: ` and the output of `bash "${CLAUDE_PLUGIN_ROOT}/scripts/usage.sh" <skill>`
  — it opens with `codeo <version> · `, the version of the codeo that wrote the line, then elapsed minutes, then one `<model> <fresh> in + <cached> cached / <out> out` group per model, then one `agy <model> …` group per agy model that ran in the invocation ([the clock](clock.md#the-log-time-part) has its format),
  all separated by ` · ` — or `cost: unavailable` when the script cannot run. The five skills that do the work then append the time part, ` · time: model 4m12s · tools 1m05s · network 0m38s · engineer 6m40s · idle 0m00s · wall 12m35s · on linux-x86_64`, the output of `clock.sh log` (` · time: unavailable` when `clock.sh` cannot run). `codeo <version>` stays first after `cost: `, the clock part comes last, and `clock.sh run` reads it back; [the clock](clock.md#the-log-time-part) has its format. Exits without a clock (the list in [the clock](clock.md#exits-without-a-clock), which names them skill by skill) are the role-guard and lock stops and init's stops before a Log line: they write no Log line and print no tables. Every other exit, every skill's question stop and `/codeo:qc`'s and `/codeo:close`'s overlap stops included, writes the time part, as the example line above does for a question stop. The newest `codeo <version>`
  across an issue's Log lines is the newest codeo to have worked it. `handoff.md` has the rule.

## The owner

Only `init.md` records who owns the workflow, in a `| Owner | alice |` row after `| Branch |` (the login may also be wrapped in backticks; its
header table has `Issue`, `Branch` and `Updated`; the `## Outcome` table repeats `Branch`, and the
checks read the first `| Owner |` row in the file wherever it sits); `/codeo:init`
writes it from the login `github.sh user whoami` verified, on a fresh init and again on a resume.
The owner is read from the pushed `init.md` (`lock.sh verify` fetches the branch into the private ref
`refs/codeo/verify/<branch>` and reads it from there): the login on its **last** `- <date> — resumed: by <login> after …` line, else the
`| Owner |` row. A resume line's login is required, since `claim.sh --resume-line` refuses a missing
or empty one; the line keeps its form, so a resume is how a takeover lasts. A dossier with neither
is legacy, and the step then checks the issue's assignees alone; with no assignee either it refuses, and `/codeo:init #<N>` records the owner.

When the engineer overrides a refused ownership check, `lock.sh verify --override "<words>"` appends
one line under `## Notes` (created before `## Outcome` when absent) and the skill's next dossier
commit carries it:

```markdown
- 2026-03-05 — override: bob over alice: "alice is out; I am finishing this today"
```

The override is judged again at the next step; it neither changes the owner nor counts as a resume
line.

When `/codeo:init` cannot add the claimant to the issue's assignees, it writes one line under `## Notes`
(created before `## Outcome` when absent), in a commit of its own, and says so in its closing message:

```markdown
- 2026-03-05 — assignee-add failed: <the message git or gh printed>
```

The claim stands on the pushed branch; when the issue has other assignees, `lock.sh verify` refuses the owner with the `assignee-add`
line until the owner is added.

## The footprint

`plan.md`'s `## Outcome` ends with a `### Footprint`, the one block in any dossier written for a
script as well as a reader: `inflight.sh` prints it for every other workflow and `overlap.sh`
compares it, which is how two plans find out they touch the same thing. While `plan`'s pass is
still open the block sits under `## Notes` — both scripts read it wherever it is in the file — and
it moves to the end of `## Outcome` at the hand-off. Keys at the start of a line, values
comma-separated, inside a fence:

````markdown
### Footprint

```
files:      src/export/**, src/orders/**, docs/export.md
wiki:       Order-export, Home
exclusive:  migrations:Orders
sequenced:  after #7 — both add an Orders migration (Q6)
```
````

- `files` — globs, drawn from the plan's own File Structure; coarse is fine, missing is not.
- `wiki` — the page names the plan's documentation tasks change; read only when the project's
  `modules` include `wiki`, and inert otherwise.
- `exclusive` — names from the config's `resources[]` (a parameterised resource is written
  `<name>:<suffix>`). The shared environment resource is not declared here: the later steps lease
  it from the first environment task. Each is something two
  branches cannot both change and merge cleanly, and each is a lock `intake.sh lease` takes, one
  file per resource (`:` spelled `_`).
- `sequenced` — one clause per answered overlap question: `after #M — <why> (Q<k>)` when the
  workflow waits for #M, `beside #M — <what overlaps> (Q<k>)` when it proceeds alongside it,
  `rescoped — <what was dropped> because of #M (Q<k>)` when it dropped part of its scope,
  `locked — <resource> behind #M (Q<k>)` when an exclusive overlap is settled by the lease, taken at once or waited for,
  `Q<k>` being the question that decided it. `none` only when no overlap question was raised.
  Several clauses on the line are separated by `; `.
  It is never left out: `dossier-check.sh` fails a block without it.

A block written after a send-back covers the branch, not only the round: its `files` carry the
round's own paths plus every earlier path the branch still changes. `overlap.sh --outside <N>`
prints the paths the branch changes that the file's blocks do not cover, and the plan adds each
one before the block is committed. It runs after the earlier round's block has been removed, so it
judges the block that remains; `qc-verdict` runs the same check on the archived `plan.md`.

A key with nothing under it says `none` rather than disappearing, so a missing line means the
plan never looked, not that it found nothing.

## What a finished dossier looks like

The skills write a handful of fixed forms into `## Outcome`, and the dossier checker reads them.
Each is stated here once; a skill's `SKILL.md` says when it writes one.

- **Rounds.** `## Outcome`'s rounds are `### Round <n>` headings, numbered consecutively. The
  first round may be written unheaded — `implement.md` and `plan.md` write theirs that way — and
  the next is then `### Round 2`; every later round in those two files has its date as its first
  line. `qc.md` heads every round, from `### Round 1`, as `### Round <n> — <YYYY-MM-DD>`: the
  `qc-verdict` check finds the latest round by its heading. `close.md` heads every round from
  `### Round 1` too, as `### Round <n> — <what happened>` — `pull request opened`,
  `review feedback`, `conflicts with <base>`, `base moved`, `gate failure`, `pull request updated`, `stashed`, `abandoned` —
  with the date as the round's first line. A `— base moved` round lists the paths the base changed that QC graded, one per line, where a
  review round lists its points.
- **Send-backs.** A later `implement.md` or `plan.md` round, and `close.md`'s
  `— pull request updated` round, name what they answer in one parenthesis on the line after the
  date: `(send-back from <file> round <k>)` for a send-back — `(send-back from qc.md round 2)`,
  `(send-back from close.md round 3)` — and, in `implement.md`, `(after plan.md round <k>)` for a
  round that follows a re-plan. `<k>` is the other file's round, not this one's. The `close.md` round a send-back from `close.md` names is a `— review feedback`, `— conflicts with <base>`, `— base moved` or `— gate failure` round. No other round
  carries one: `close.md`'s `— pull request opened` round writes none, even after a
  `— conflicts with <base>` round from before the pull request existed. A send-back to
  `/codeo:plan` adds a round to `plan.md` like any other receiving step (`handoff.md` →
  *A send-back*), and its `### Footprint` replaces the earlier round's block and covers everything the
  branch still changes — the one edit an answered round takes, because `overlap.sh` and
  `inflight.sh` read every block in the file.
- **Criteria.** Each `qc.md` round maps every acceptance criterion — one per `- [ ]` line in
  `init.md`'s `## Outcome` — in a table, one row per criterion. The verdict cell begins with one of
  `met`, `not met`, `untestable` or `not yet checkable`: a prefix match, after which any text may
  follow (`untestable here — no evidence hook` is valid), and further columns may carry more.
  `not yet checkable` is a criterion this round could not settle — environment evidence it could
  not read, or a pass that stopped early (a conflict, a broken build, a missing deploy), whose
  unreached criteria read `not yet checkable — pass stopped at step <k>`. A criterion settled by
  the environment says `environment` in its settled-by column, pointing at the round's
  `#### Environment` block.
- **Findings.** Every finding says `blocking` or `non-blocking`. A round with a blocking finding is
  never routed to `/codeo:close`. An empty answer such as `Blocking findings: none` is not a
  finding. Neither is a recap of an earlier round's finding, such as
  `F1 (blocking in round 1) — fixed by <commit>` or `(was blocking)`. A finding marked fixed is
  not live either: its parenthesis closes and a dash follows with `fixed` or `resolved`, as in
  `F1 (blocking) — fixed by <commit>`. A row of the criteria table is not a finding either.
- **The pull request.** `close.md` records an opened pull request in a round headed
  `### Round <n> — pull request opened`, its date on the first line and the pull request as the
  line `#<number> <html_url>`, from `pr create`'s response; exactly one round carries that
  heading, and a return from review is `— pull request updated`. The round is written after the
  pull request exists, in the commit after the archive, or in the archive's own commit when the pull request
  was opened before the archive. Every `— review feedback`,
  `— conflicts with <base>`, `— base moved` or `— gate failure` round carries the line `qc round at review: <k>`, `<k>` being the
  latest `qc.md` round when it was written.
- **Form lines.** `Deployed revision: <x>` in `implement.md`, under `## Where this stands` or in
  an `## Outcome` round, and quoted by `qc.md` in its `#### Environment` block;
  `Lease not held: <line>`, `Environment released at the clear verdict: <output>` and
  `Environment NOT released: <output>` in a `qc.md` round. None is required; each, when present,
  starts its line in exactly that form.
- **What a round graded.** Each `qc.md` round that was graded has `Graded base: <sha>` as a bare line (a `- ` list item and a sha in backticks are read too; a bold `**Graded base:**` is not read: `base-moved.sh` then uses the latest recognised line of an earlier round, or exits 4 when the file has none), the
  base commit the graded tree contains, `git merge-base HEAD origin/<base>`; `scripts/base-moved.sh` reads the latest such line in
  the file. A round that merged base commits before grading also has
  `Behind: merged <n> commit(s) from origin/<base> before grading`; it is optional and absent when
  the branch already contained base. The dossier checker does not check either line.

- **The reviewers.** When the engineer asked for agy at `/codeo:qc`, the round records step 7's
  review under two labels, `#### Review — Claude` and `#### Review — agy`, each holding that
  reviewer's findings unmerged, every finding marked `source: claude` or `source: agy`. A reviewer
  that was asked for and did not run has its block read `not run: <cause>`. When no reviewer
  reviewed (`agy` alone and the engineer chose *stop*, or the Claude dispatch failed as well), the
  round carries the blocking finding `No independent review: no reviewer ran (<cause>)`, and its
  decision span reads ``**Verdict: not clear — no independent review; re-run `/codeo:qc`.**``, which
  `qc-verdict` reads as not clear. With `agy & claude` there is no *stop*; the Claude reviewer has
  reviewed: the round keeps Claude's block and findings, records agy's block `not run: <cause>`,
  and the verdict follows the findings. A round with no cue or `claude` records the review
  unlabelled, with no `source:` marks.
- **agy review notes.** When the engineer asked for agy at `/codeo:plan`, `/codeo:issue` or
  `/codeo:triage`, its findings are recorded as `### agy review — <date>` under `## Notes` of
  `plan.md` or of the intake dossier; at triage they are `agy: …` lines under the questions of the
  run file. When agy did not run the note reads `agy not run: <cause>`. See
  [the second reviewer](review-engine.md).
- **agy map and tests notes.** When the engineer asked for `agy map` at `/codeo:init` and it did
  not run, `## Notes` of `init.md` carries `agy map not run: <cause>`; a relative `mapRepos` entry
  gives `agy map not run: relative mapRepos entry <entry>`. When the engineer declined the manifest, it
  carries `agy map declined by the engineer`. When `agy tests` at `/codeo:implement`
  did not run, `## Notes` of `implement.md` carries `agy tests not run: <cause>`, or
  `agy tests not run: spec tests refused — <path>: <why>` when `spec-tests.sh` refused a path; when the engineer declined the manifest, or rejected the
  staged diff, it carries `agy tests declined by the engineer`. When
  the tests landed, `## Where this stands` of `implement.md` carries
  `agy spec tests landed: <path>, …`. None of these lines is required.

A `qc.md` criteria table, for an imaginary shop's order export:

```markdown
| Criterion | Verdict | Settled by |
|---|---|---|
| The export lists only paid orders | met | `tests/export.test.sh` — paid-only case |
| The export file names the day it covers | not met — names the run time | `src/export/file.sh:14` |
| An export of an empty day is a header row only | untestable — no fixture has an empty day | — |
| The nightly job writes to the shared bucket | not yet checkable — lease not held | environment |
| The export retries a failed upload once | not yet checkable — pass stopped at step 9 | — |
```

A park heads its round in `close.md` with one of the headings `claim.sh --stash-live` reads, the
date on the line beneath:

```markdown
### Round 4 — stashed
### Round 5 — abandoned
```

## Questions, and the cycle

- **A question with an empty `**Answer:**` body is open.** That is the only definition of open
  there is: no status field, no checkbox, nothing for the engineer to maintain in two places. A
  `Status: OPEN` line is a protocol nobody implements.
- The skill never writes under `**Answer:**` and never edits an answer. It also never deletes or
  renumbers a question — numbers are unique within a file forever, so a later round starts at the
  next free one.
- An answered question stays where it is, with its answer. The Q&A *is* the reasoning;
  `## Outcome` carries only its conclusion.
- **Ask only the question that changes something.** `**Why it matters:**` is required, and it has
  to name what the skill would do differently either way. A question whose answer changes nothing
  is noise the engineer pays for.
- **State options when there are real options**, and say plainly when there are not.

## The gate

**No skill writes its `## Outcome` or hands off while a question in its own dossier is open.**

The cycle: write the questions, commit and push the file, print its path and the numbers still
open, and stop — the commit comes before the report, so what you are told about is what is
already safe. The engineer answers in the file. Re-invoking the skill resumes *from the file* — it
re-reads, picks up the answers, and either asks follow-ups as new numbers or proceeds. It does not
re-ask what the file already answers, and it does not carry on from a conversation that may have
been compacted away.

Rounds repeat until nothing is open. Then, in this order: write `## Outcome`, then hand off.
Publishing an outcome while a question is open publishes half a decision.

## Asking in the conversation instead

A question with two to four predetermined answers may go straight to the engineer with the
question tool — that is faster than a file round-trip and the answer is no less real. Record it
in the dossier once it comes back.

Everything else goes in the file: anything whose answer is a sentence of prose, and any batch of
more than about three questions at once.

The test is whether losing this conversation would lose the answer. If it would, it belongs in
the file.

## Intake questions are not dossier questions

The *Open at intake* list in `init.md`'s `## Outcome` is `/codeo:init`'s record of what the issue
left unresolved when the work started. It is history, and it is frozen: those are not questions
for the engineer, and `init` does not block on them.

A later skill that actually needs one of those answered raises it as a numbered question in its
*own* dossier and gets it answered there. `init.md` goes on saying the question was open at
intake, because it was; the later dossier's questions and `## Outcome` carry what it turned into.
