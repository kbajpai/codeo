# The hand-off protocol

Six pipeline skills, each with its own artifacts. This file is the authority on who owns what, how they
talk to each other, and what they spend on subagents; each `SKILL.md` states only its own half of
the contract and points here. `dossier.md` is its companion — the same discipline applied to what
a skill asks the *engineer*, and to the file it asks in.

## The rule

**A skill writes only its own artifacts.** It may read anything. It never edits what another skill
owns — not to fix a typo, not to resolve a question it just answered, not to bring a stale line up
to date. If something in another skill's area is wrong, say so and stop.

There are two records, and they answer different questions:

- **`.codeo/<N>/`, the dossiers, record the work** — what was asked, what was decided and why,
  what was built, how it was checked, what it cost. One file per step, committed on the branch,
  archived to `.codeo/done/<N>/` when the workflow closes. This is the only per-issue record there
  is.
- **The project's documentation records the application** — what it does *now*, for the people
  who use it and the people who work on it: the config's `docsDir`, and the pages of the `wiki`
  module when the project's `modules` include it. It is not a log of work and nothing in it is
  keyed to an issue. It lives in the repository so a change and its documentation land in the same
  pull request, reviewed together, and describe what is merged, never what is merely proposed.

Design reasoning sits between them: *why* the application is built the way it is — options
rejected, and the plans under `plansDir`. The documentation says what the system does and links to
the reasoning for why; it does not repeat the reasoning, and the reasoning does not become the user
or developer guide.

## The lock

`/codeo:init` does not merely cut a branch — it **starts a workflow**, and a workflow is bound to
exactly one issue until it is closed or stashed. **Each workflow runs in a checkout of its own**,
and `.codeo/active` in that checkout is the binding:

```
issue:   12
branch:  feat/12-order-export
started: 2026-03-04
host:    local
codeo: 1.0.14
user:    alice
```

`bash "${CLAUDE_PLUGIN_ROOT}/scripts/lock.sh" take <container|web|local> [session-id]` writes it,
from the `init.md` that names the branch the checkout has checked out; it never comes from anything
typed by hand, and it never fails its caller — what it could not do it prints as a `TODO` line. On
the base branch it takes no lock. `user` is the login `github.sh user whoami` resolved when it took
the lock; without a resolved login, or when the issue's recorded owner or assignees are someone
else, it takes no lock and prints a `TODO`. `codeo` is the version of the codeo that took the lock, and `take` writes it after `host:`. `host` says what kind of checkout took it:

- **`container`** — a dev container; a `volume:` line follows, identifying the container so it can
  be found again. When its start script ran in an sbx sandbox, a `sandbox:` line with the sandbox's
  name (for example `sandbox: codeo-113`) follows instead; a lock never carries both.
- **`web`** — a hosted session; a `session:` line follows. It is the only host that checks the
  issue's branch out at bind time, when the session started on another branch, and it refuses —
  taking no lock, with a `TODO` saying how to reconcile — when the two have diverged or a local
  branch of that name holds commits the checkout would discard.
- **`local`** — a plain checkout, with nothing further to identify it.

The lock is gitignored, so it belongs to one checkout — which is the whole of how several workflows
run at once. One engineer holds as many issues as they have checkouts; several engineers each hold
their own. *Parallel workflows* below is what keeps workflows out of each other's way.

By default `/codeo:init` takes the lock itself: after it cuts and checks out the issue's branch and
writes and pushes its `init.md`, it runs `lock.sh take local`, and `plan` follows in the same
session. A project with an `init/host-workflow` overlay section takes the lock as that section
says, in whatever checkout it runs the issue's later steps. `/codeo:close` removes it —
once the pull request has merged and the branch is cleaned up (deleted on the engineer's yes, or kept on their no), or on a stash or an abandon; a release or deletion that failed keeps it (a branch deletion that a ruleset refuses is not a failure and does not), and so does a stash's or an abandon's push that failed, and running `/codeo:close` again finishes the job. Nothing
else ever writes it. **A workflow whose pull request is open is still running**: review can send it
back, and until the merge the issue is what the pipeline is working on.

**Every path the pipeline writes down or prints is relative to the repository root.** Nothing the
dossiers or the lock record may carry a home directory or any other absolute path: those are one
machine's, and the records travel.

**Every other skill reads it first and stops if it can't.** Five checks, in order — each against
the checkout the session is in:

1. **No `active` file?** No workflow is running *here*. Name `/codeo:init #<N>` as the step that
   was skipped — or, when the project's host workflow binds the lock in another checkout, say to
   run the step there, or that the lock was never taken there, as that workflow describes. Either
   way, stop. Do not proceed from a plan slug or a branch on its own — the pipeline is entered at
   the front or not at all.
2. **`branch` disagrees with `git branch --show-current`?** Hard stop. Either someone switched
   branches mid-flow or the lock is stale, and both are the engineer's to resolve. Never switch
   branches to make the lock true.
3. **An argument naming a different issue than `issue`?** Hard stop, naming both. A workflow is not
   redirected by an argument; it is closed or stashed first.
4. **Not the owner?** `bash "${CLAUDE_PLUGIN_ROOT}/scripts/lock.sh" verify` proves the person acting
   owns the issue. It resolves the acting login strictly (`github.sh user whoami`: a person's
   account, never a bot), reads the owner from the pushed `init.md` (the login on its last
   `resumed: by <login> after` line, else its `| Owner |` row), and passes only when the login is
   the owner, is among the issue's assignees when it has any, and equals the lock's `user:` line
   when the lock has one. Otherwise it exits 1 with one `codeo:` line, and the skill stops. The line is
   `codeo: #<N> belongs to <owner> (claimed) — you are <login>; …` (`(last resumed <date>)` after a
   resume), `codeo: #<N> is assigned to <assignees>, not <login> — …` (for the recorded owner it
   ends `… though you are its recorded owner — add yourself: github.sh issue assignee-add <N> <login>`) or
   `codeo: this checkout was locked by <user>, you are <login> — …`. When the
   engineer says in so many words to take the workflow over, `verify --override "<words>"` passes
   that one call and appends `- <date> — override: <login> over <owner>: "<words>"` to the local
   `init.md`'s `## Notes`; the next step judges again. A takeover that should last is
   `/codeo:init`'s resume path, which writes a resume line naming the new owner. A refusal that
   says ownership could not be checked (origin unreachable, a failed fetch of the pushed branch, a
   stale private ref in the way (the message names it and `git update-ref -d <ref>`; several below the branch's ref are all named, with one `git for-each-ref … | git update-ref --stdin` that removes them), no dossier on
   origin's branch, and assignees unreadable) is not lifted by an override.
   Once ownership and the version stamp pass, `verify` asks `live.sh others` who else is live on the
   issue: another login, or the same login on another machine. Each such session prints
   `codeo: #<N> is live in another session — <user> on <machine> (<host>), <age> ago; …` and the call
   exits 3, which is neither a pass nor a refusal: the skill shows the line and asks the engineer
   whether to carry on alongside that session. `verify --confirm-live "<the engineer's words>"` runs
   only on their answer in so many words; it records one `confirmed:` line per session under `## Notes`
   of the local `init.md`, remembers the session in this checkout's `codeo-live-confirmed` file so the
   next step does not ask again, and passes. `--no-live` skips the question. Signals that cannot be
   read pass with the note `live signals unreadable`, and an ownership refusal is decided
   first: without `--override` a foreign owner is refused before the question, and with `--override` the
   question comes first: while another live session is pending and `--confirm-live` is not given,
   `verify` exits 3 and records nothing, no `override:` line included. A step that needed
   `--override` re-runs with the same `--override "<words>"` beside `--confirm-live "<words>"`; it
   then records the override and the confirmation.
5. **A codeo version stamp newer than this plugin?** `lock.sh verify` also reads the stamps on the
   issue: the lock's `codeo:` line and the `cost: codeo <version>` of the bullets under `## Log` in each
   file of `.codeo/<N>/*.md`, or of `.codeo/done/<N>/*.md` once `/codeo:close` has archived it, each file read on its own and outside code fences. Nothing else counts: text elsewhere in a dossier that looks like a stamp cannot refuse a step. When the newest is newer than this plugin's version, or is not a version it
   can read, it exits 1 with one `codeo:` line and the skill stops: `codeo: #<N> was last written
   by codeo <X>, this is codeo <Y>; update this codeo to <X> or newer (docs/updating.md)`, or, for a stamp that is not `X.Y.Z`, `codeo: #<N> has a codeo version stamp this codeo cannot read (<stamp>); update this codeo (docs/updating.md)`. This is
   not an ownership refusal, so `--override` does not lift it; the fix is to update codeo, or, for a stamp that is not `X.Y.Z` (which no codeo can read), to correct that stamp in the lock (`.codeo/active`) or in the `## Log` line it came from. A lock or
   dossier with no stamp reads as older and says nothing. `inflight.sh` and `overlap.sh` only warn
   about the other workflows, one non-fatal `codeo:` line on stderr for each one written by a newer
   codeo.

```mermaid
flowchart TD
    A[lock.sh verify] --> B{lock file present?}
    B -- no --> X1["refuse: lock: no workflow lock here"]
    B -- yes --> C[codeo_whoami]
    C -- exit 1 --> X2[refuse with its codeo: line]
    C -- "User or unverified" --> E{origin reachable?}
    E -- error --> X3["refuse: could not check ownership"]
    E -- "no ref or no remote" --> F[read the local init.md, note it]
    E -- ref present --> E2{dossier on origin's branch?}
    E2 -- no --> X3
    E2 -- yes --> F2["read refs/codeo/verify/BRANCH"]
    F --> G
    F2 --> G{login equals owner?}
    G -- no --> X4["refuse: belongs to OWNER"]
    G -- "no owner recorded" --> H
    G -- yes --> H{an assignee, when there are any?}
    H -- no --> X5["refuse: is assigned to (names assignee-add when the caller is the owner)"]
    H -- "assignees unreadable" --> X3
    H -- yes --> I{equals the lock's user, when it has one?}
    I -- no --> X6["refuse: locked by USER"]
    I -- yes --> J{login verified by GET /user?}
    J -- no --> X7["refuse: LOGIN is not verified (hosted web session)"]
    J -- yes --> OK["pass; notes: legacy lock"]
    X4 -- "--override" --> OV[record the override line, pass once]
    X5 -- "--override" --> OV
    X6 -- "--override" --> OV
    X7 -- "--override" --> OV
    X7 -- "--recorded-override and a recorded line for this login" --> OK2["pass, writes nothing (take, release, steal, release-all, wait)"]
```

A lock with no `user:` line is legacy (see [Legacy fallbacks](#legacy-fallbacks)): `verify` falls back to the assignees and the pushed dossier
and says so. A web session's `unverified` login (`CODEO_GITHUB_LOGIN`, when `GET /user` is refused)
is compared like any other: with the owner, the assignees and the lock's `user:` line, so it names
the actor and can refuse them. It does not vouch: a login nobody verified is refused by `verify`, even
when it matches. `verify` refuses it with `codeo: <login> is not verified (hosted web session) — pass --override
with the engineer's words to act as them`, and it passes only with `--override "<words>"`, which records
`- <date> — override: <login> over unverified: "<words>"` under `## Notes` of the local `init.md` and
lets that one run through. A refusal that says ownership could not be checked is not lifted by it. The
lease verbs `take`, `release`, `steal`, `release-all` and `wait` call `verify --no-live --recorded-override`, which passes an unverified
login only when the issue's local `init.md` already holds an `override: <login> over unverified:` line, as
`verify --override` wrote it, for the same login (compared without regard to case); it prints
`lock: verified #<N> as <login> (by recorded override)` and writes nothing. It lifts the unverified refusal
and nothing else: an owner, lock-user or version refusal still refuses. A hosted session whose override is
not recorded is refused (`intake: #<N> is not yours to change — <the verify line>`), and every other
identity, a verified login, passes them for the issue the checkout's lock names.

`bash "${CLAUDE_PLUGIN_ROOT}/scripts/lock.sh" owner [<N>]` prints the recorded owner from the
**local** dossier: a display helper (`close` uses it to name the assignee a stash removes). Decisions
use `verify`, which reads the pushed copy from a private ref, `refs/codeo/verify/<branch>`, that its
fetch of the branch writes (never from `FETCH_HEAD`, which another fetch can overwrite). A branch not
on origin, or no origin remote, means the local dossier, said in a note.

## Legacy fallbacks

A record written before the owner checks may lack a field the checks read. No record is read as its
holder's by default: each row below says what a record without the field is read as, and how to
fix it.

| A record that has no ... | Is read as | Fix |
|---|---|---|
| owner in `init.md` and no assignee on the issue | refused: `codeo: #<N> has no recorded owner and no assignee — run /codeo:init #<N> to record one` | run `/codeo:init #<N>` to record the owner |
| login in a lease's `by:` (it holds the committer's email) | held by nobody. Take, release and release-all refuse it for everyone, and it has no signal check. Another engineer can take it over with `intake.sh lease steal` once the lease's `since:` and the lease branch's tip on origin are both older than `CODEO_LEASE_STALE_SECONDS` (default 86400) | `lease steal <resource> <N> "<reason>"` after the stale window |
| dot in an issue draft's `new-*` name | refused: `<draft> names no owner: rename it to <draft>.<your login> (git mv) and run it again` | rename the draft with `git mv` to `new-<slug>.<your login>` |
| `codeo.owner` label on a container or volume | refused, and `codeo list` shows a container as `unowned`; nothing is touched | remove it with `docker rm <name>` or `docker volume rm <name>` once nothing in it is needed |
| container label naming the OS user, not the caller's GitHub login | another owner's: refused | the owner runs the command, or `--override "<words>"` acts on it |
| container named `codeo-<N>` (the name without a login) that has no owner label | `codeo issue <N>` finds it before making the caller's own and refuses, saying it has no owner label; nothing is touched. One labelled for another login is left alone: the caller's own container is made beside it | remove it with `docker rm <name>` once nothing in it is needed |
| `refs/codeo/live/<N>/<machine>` (two segments, no login) | not written, deleted or swept | delete it by hand: `git push origin --delete refs/codeo/live/<N>/<machine>` |
| `codeo-live/<N>/<machine>` branch (one segment, no login) | not deleted or swept | delete it by hand: `git push origin --delete codeo-live/<N>/<machine>` |

Because the lock names the issue, **a bare invocation of `plan`, `implement`, `qc` or `close` in the
bound checkout is not ambiguous.** The engineer named the issue when they ran `init`; reading the
lock honors that rather than guessing at it. The rule that a bare invocation stops and asks still
holds whenever no workflow is active — which is exactly when there is no lock to read.

A checkout has one role: it is the home checkout, an issue's checkout, or neither. The roles and the guard that keeps a skill out of the wrong checkout are a project's own: each guarded skill reads its `<skill>/role-guard` extension point first and runs whatever check the project's overlay gives it, and the guard applies only where that check says it does. When the check refuses, the step ends there and nothing the engineer says overrides it. `plan`, `implement`, `qc`, `close` and the home-only skills (`issue`, `init`, `triage`, `cleanup`, `docs`, `release`) differ only in what the check allows.

`/codeo:issue` is the exception, as it is to most of this file. It runs before a number exists and
may be called mid-flow by `plan` or `implement` without disturbing the lock: filing an issue is not
starting work on it. `/codeo:triage` is outside the lock for the same reason: it reads across every
issue and branch, writes only its own ledger on the intake branch, and can run in the middle of a
workflow without touching it. `/codeo:docs` is outside the lock too: it neither reads nor writes `.codeo/active`, writes no dossier and never edits the home checkout's tree or branch. Its `docs` and `man` changes reach the repository only as a `docs/refresh-*` branch and its pull request, pushed on the engineer's yes to the shown diff; its `wiki` surface writes nothing in the repository but the fetch of `origin/<base>` that `wiki.sh stage` makes into its remote-tracking ref, and pushes to `<repo>.wiki.git` only on the engineer's *publish* answer (see [the generated user wiki](wiki.md)).

## Parallel workflows

Separate checkouts stop workflows sharing a working tree; they do not stop them colliding on
everything else. These things do, and none of them is a registry someone has to keep up to date —
each is either derived from what is already pushed or taken and released by the step that needs
it.

- **The claim.** One atomic, create-only push
  (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/claim.sh"`) writes the branch and the issue's claim ref,
  `codeo-claim/<N>` on origin, an empty commit naming the issue, the branch and the claimant, with the subject `codeo-claim #<N> [skip ci]`. Origin
  refuses the whole push when either name exists, so of two `init`s on one issue exactly one
  succeeds, even under two different branch names (an issue retitled between them). The loser
  writes nothing and is told who holds it, with `claim: #<N> is already claimed by <claimant> on
  <branch>, since <date>` and exit 2; it resumes that branch, or deletes both names on origin to
  start over. Before it derives a branch name, `init` also asks origin for the claim ref
  (`git ls-remote`), so a retitled issue finds its claim without a branch to match.

  ```mermaid
  sequenceDiagram
      participant A as init (engineer A)
      participant B as init (engineer B, after a retitle)
      participant O as origin
      A->>O: push --atomic feat/7-old + codeo-claim/7 (both create-only)
      O-->>A: both created
      B->>O: push --atomic feat/7-new + codeo-claim/7 (both create-only)
      O-->>B: rejected, nothing written (claim exists)
      B->>O: fetch codeo-claim/7
      B-->>B: claim: #7 is already claimed by A on feat/7-old
  ```

  `claim.sh --claimed <N> <repo>` reads a claim ref the caller fetched (exit 3 when there is none).
  A resume is claimed the same way: its `resumed:` line in `init.md` is pushed against the branch
  tip it read, so of two resumes exactly one succeeds, a stash it resumes is spent, and
  `claim.sh --resume` creates the claim ref when the workflow's branch has none.
  GitHub cannot add an assignee atomically, so `/codeo:init` re-reads the assignees just before the
  push and stops only on an assignee login that was not in step 3's reading (someone took the
  issue in the meantime); step 3 carries the engineer's override and the stop for an issue already
  started on a pushed branch. It adds the engineer to the assignees after the push. The
  assignee is what the rest of the team sees on GitHub.

  The claim lives as long as the workflow. A stash keeps it, because the workflow is parked and
  `codeo-claim/<N>` names the branch `/codeo:init` resumes it on. `/codeo:close` releases it
  (`claim.sh --release <N> . <branch>`) when it sweeps after the merge is proven and when it abandons a
  workflow. The delete is leased on the sha `--release` read, and a claim that names another
  branch is left in place. A failed release is reported like a failed sweep and never keeps the lock. A hosted
  session cannot delete a branch: it prints the by-hand delete, and `/codeo:cleanup` and the
  closing message print `git push origin --delete codeo-claim/<N>`. `/codeo:close` unassigns on a
  stash or an abandon; a merge closes the issue anyway.
- **The board.** When the config has a `board`, its Status carries the same claim: `init` starts
  only a **Ready** issue — read on `board.gateProject`, and marked by `/codeo:triage` on the
  engineer's answer — and moves it to **In progress**. A new issue is in Backlog before that:
  `/codeo:issue` puts every issue it files in **Backlog**, so marking it Ready moves Backlog → Ready.
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh"` is the only thing that reads or writes it: `set`
  writes each synced project whose Status has the option, adding the issue only to a project whose
  Status has the option, and removing the card again if the write fails after the add (a failed
  removal is reported with the item to remove by hand). The synced set is `board.projects[]` plus
  `board.gateProject`; a card the issue has on any other project is left as it is, without a line,
  so a project retired from the list stops being stamped. A status is named by its
  key in `board.statuses` (below), which maps it to the board's own option name; the keys `ready`,
  `backlog`, `inProgress`, `inReview` and `done` default to `Ready`, `Backlog`, `In progress`,
  `In review` and `Done` when the map leaves them out, a configured entry wins, and any other name
  passes through. Every transition moves the card, each write part of its step and never a
  gate on it — a failure is reported with what to do by hand, in the skill's `## Log` line as
  `board: failed — <reason>` (except `init`, whose dossier is already pushed when the card moves,
  and `issue`, whose dossier is committed before the card moves; each reports the failure in the turn), and the step carries on. Where the GraphQL it needs is refused (a
  hosted web session), `set` fails saying to move the card by hand. With no `board` configured,
  every verb prints `board: not configured` and exits 3: the board steps are skipped, and the skill
  says so once.

  The check and the write are two calls on a board nobody locks, so `set` takes
  `--from <status>[,<status>...]`: the card moves only while the gate project's card is in one of
  the statuses the caller saw (`none` and `unset` count). Otherwise nothing is written on any
  project, one line says `board.sh: #<N> is <current>, not <list> — nothing moved`, and the exit
  is 4, which a caller reports as `board: skipped — #<N> is <current>` and never as a failure.
  `init`, `close` (every move but Done) and `triage` pass it. Done does not: the merge is proven
  and the card goes there from any column. `--from` narrows the window between reading the card and writing it without closing it: the board is not locked. Where the board is `unavailable` (a hosted web session) `init`
  stops until the engineer confirms in so many words that the card is Ready, and records the words.

  | Moment | Skill | Status key |
  |---|---|---|
  | A new issue is filed | `issue` | `backlog` |
  | Engineer routes a never-started issue to *mark Ready*, or parked work to *resume* | `triage` | `ready` |
  | Engineer routes a never-started issue to *leave in the backlog* | `triage` | `backlog` |
  | The issue is claimed (a resume included) | `init` | `inProgress` |
  | The PR is opened, or re-readied after review work | `close` | `inReview` |
  | Review feedback, a conflict, a moved base or a gate failure is sent back to `implement` | `close` | `inProgress` |
  | The workflow is stashed | `close` | `ready` |
  | The workflow is abandoned | `close` | `backlog` |
  | The merge is verified | `close` | `done` |
- **Who else is in flight.** `bash "${CLAUDE_PLUGIN_ROOT}/scripts/inflight.sh" [--except <N>]`
  lists every workflow with a dossier on a pushed branch — its issue, branch, assignee, last
  finished step, its plan's footprint, the files the branch actually changes, when it was last
  touched and by what evidence (`touched:`), what it waits on (`waits:`), qc's last verdict when
  there is one (`verdict:`), and a `live:` line per live session. `waits:` names a live stash or an
  abandon first (`resume — …`), then open questions (`engineer — plan.md Q2`), then
  `/codeo:close` once `close` has archived the dossier and
  the archive is not on the base branch yet, until `done/<N>/close.md` holds a `— pull request opened` round with its `#<number> <url>`
  line, and `review — dossier archived` after it (the line is read from the pushed branch, with no
  GitHub lookup: from `close`'s archive push until `close` writes the pull request record, after
  `pr create`, the workflow waits for `/codeo:close`, not for review; a close interrupted between
  `pr create` and the record shows `/codeo:close` with the pull request already open), then the step the workflow
  owes next, read from the rounds' send-back markers, qc's verdict and the last finished step
  and stepping past any `close` outcome no earlier rule took, and `nothing known` when none applies. The `touched:`,
  `waits:` and `verdict:` lines are read from the
  pushed branch only, and `--tsv` does not carry them. It reads origin, so it sees other
  engineers' work as soon as they push, which every step does. `inflight.sh --tsv` and
  `intake.sh lease list --tsv` (held or waiting, resource, issue, login, since and checkout) are the
  forms a status reporter reads, and the config's `hooks.onLeaseChange` runs after every lease change
  that reaches origin and stands: a take, a wait, a release, a steal, and once per `release-all` that
  removed anything, since a push to the intake branch is all a lease change is. A take of the
  environment lease whose hook fails publishes the lease and removes it again. The take commit drops the issue's own wait and any expired waits, and the removal does not restore them; `hooks.onLeaseChange` does not run for the publish, and runs once for the removal when the take dropped a wait (the net state changed) and not at all when it dropped none. A failed steal runs it once for its removal, which leaves the steal's `leases/stolen/` record in place; a removal origin refuses, or that finds another checkout holding the lease, runs nothing. Any such report is a view of what is pushed: a row that looks wrong is fixed by
  pushing, never by editing the report. When origin cannot be read, `inflight.sh` and
  `overlap.sh` print one line and exit 1 instead of reporting no workflow in flight, and
  `/codeo:init` stops on it, and `/codeo:plan`, `/codeo:implement`, `/codeo:qc` and
  `/codeo:close` stop through their `overlap.sh` runs. The `codeo-claim/` branches are claims, not
  workflows: a claim commit has an empty tree, so no scan for dossiers counts one.
- **Who is working right now.** While a Claude session runs in a checkout holding `.codeo/active`,
  a hook publishes a signal — one parentless commit, force-pushed over itself — at most every 5
  minutes. A container or local session publishes `refs/codeo/live/<issue>/<login>/<machine>`, deletes it
  when the session ends, and `/codeo:close` clears it in the command that deletes the lock, at a finished close, a stash and an abandon.
  A hosted web session publishes `refs/heads/codeo-live/<issue>/<login>/<machine>` instead, because the
  proxy refuses a push to the first and accepts the second, and a REST write of the commit is
  refused. The proxy refuses branch deletions, so a web session cannot delete its signal: it expires
  after the TTL, and the branch stays on origin until it is swept. `/codeo:close`, run outside a web session, runs `live.sh sweep`, which deletes the caller's own `codeo-live/<issue>/<login>/*` branches on origin (a failure prints one `live:` line and the close goes on); `/codeo:cleanup` prints `git push origin --delete …` for a finished issue's leftover branches (the caller's own per-login branches and the claim; another login's branch appears as a `left for <login>: <branch>` note, and an unreadable caller login gives one note row saying so), and by hand the command is `git push origin --delete codeo-live/<issue>/<login>/<machine>`. A signal is one per login and machine: `clear` and `sweep` remove only the caller's own, never another login's signal on the same issue. A web session still working the issue republishes on its next beat. A web signal's commit subject is `codeo live signal [skip ci]`; in a project whose workflow runs `on: push` for all branches every beat is a push, GitHub Actions honours `[skip ci]` for push events, and another CI system may not; each new web branch also fires a `create` event, which `[skip ci]` does not suppress, so excluding `codeo-live/**` from its branch filter is the sure way. The claim branch's commit is `[skip ci]` too, and GitHub Actions honours it for push events, but the branch's `create` event is not suppressed: excluding `codeo-claim/**` from a workflow's branch filter is the sure way. A session with `CLAUDE_CODE_REMOTE` set to `true` publishes as a web session
  whatever its lock's `host` says. In a hosted web session the beat hook takes the lock itself, so no
  separate lock step is needed: on a `UserPromptSubmit` event, when the project has a `.codeo/`
  directory and there is no `.codeo/active`, the hook runs `lock.sh take web` with the session id
  without its `cse_` prefix and `CODEO_LOCK_SKIP_PARKED=1`, in the foreground, bounded by `timeout 8`, or `gtimeout 8` when `timeout` is absent (with neither the take is unbounded and the
  harness's 10-second limit ends it), at most once per `CODEO_LIVE_REFRESH_SECONDS` window (an atomic
  claim file settles which prompt takes it), and then beats, detached. A prompt in a session that
  already has a lock skips the take and beats. The take is never for a parked dossier: a stash
  counts as parked until `/codeo:init` has resumed it, and an abandon likewise, so a parked workflow
  stays lockless and a resumed one is taken again, with no checkout of its branch while it is parked. A tool call (`PostToolUse`) never takes the lock: with a lock it
  beats, detached, and with none it does nothing. Taking the lock may check out the dossier branch
  between turns. This repository's `.claude/settings.json` carries two gated groups
  (`UserPromptSubmit` and `PostToolUse`) that run this repository's own `hooks/live-signal.sh`, so
  they work only here. Another project gets the hook by installing the plugin, whose
  `hooks/hooks.json` runs the same script, through its environment's setup script, since cloud
  sessions do not install `enabledPlugins`; there the hook needs only a `.codeo/` directory and a
  committed dossier naming the branch. `inflight.sh` prints
  a `live:` line (`<user> on <machine> (<host>), <age> ago`) for a workflow with a signal at most 15
  minutes old, and `bash "${CLAUDE_PLUGIN_ROOT}/scripts/inflight.sh" --live` lists them as TSV
  (issue, user, machine, host, age in seconds). It fetches both refspecs: the `refs/codeo/live/*`
  signals stay under `refs/codeo/live/` and the `codeo-live` branches go to `refs/codeo/live-web/`, so a web and a container signal with one `<issue>/<login>/<machine>` show as two rows and the fetch does not abort. When the signals cannot be fetched the block says
  `live: unknown (could not fetch the signals)`. A crash needs no cleanup: the line stops after the
  expiry, and a session with no prompt or tool call for 10 to 15 minutes stops reading as
  live until its next one. Set `CODEO_MACHINE` in one of two containers with the same volume name and the same login working one
  issue: they share a ref, so one signal replaces the other. `bash "${CLAUDE_PLUGIN_ROOT}/scripts/live.sh" others` prints one `user<TAB>machine<TAB>host<TAB>age` row for each live signal on the lock's issue that is not this login on this machine (the same login on another machine is listed); it is what `lock.sh verify` asks, and it exits 1 with one `live:` line when the signals cannot be fetched. A `beat` up to the expiry ahead of
  the reader's clock counts as age 0, and one further ahead is not listed. The `SessionEnd` hook
  gets 20 seconds, the two bounds of a `clear` at the default `CODEO_LIVE_PUSH_TIMEOUT` of 8 (the push delete, then the REST delete; the login comes from the cache, so a third bound, the lookup, is spent only when none is cached); set it to 10 or more and the hook can end `clear` during the REST delete, so the signal then only expires. The signal adds nothing to the feature branch or its PR, and it never decides ownership:
  `lock.sh verify` exits 3 when another session is live on the issue (until `--confirm-live` or `--no-live`), and `intake.sh lease steal` refuses a holder whose live signal is fresh, but no script reads the signal to say who owns a workflow or a lease. On a public repository it names a user, a
  machine label and the host kind (container, web or local), and never an email address. The user
  is a real login or nothing: the login `github.sh user login` returns (what `GET /user` returns, else `CODEO_GITHUB_LOGIN` only in a hosted web session, where it is ignored elsewhere), looked up once per throttle window by a `beat` that publishes (and by `others`) and kept in `<git dir>/codeo-live-login`. A `beat` the throttle or the lock skips makes no call. When the lookup fails, `beat` publishes under the cached login, and `clear` and `sweep` read the cache first and look the login up only when none is cached. With no login at all `beat` publishes nothing, `clear` and `sweep` do nothing and `others` lists nothing, silently and with exit 0; an assignee, `git config user.name` or a placeholder never names a signal. The
  signal is never an ownership check: `lock.sh verify` compares `CODEO_GITHUB_LOGIN` with the
  owner and the assignees like any login and can only refuse with it. The machine is `CODEO_MACHINE`, else the
  container's volume, else its sandbox, else for a web session `web-` plus the first 8 characters
  of the session id without its `cse_` prefix (the lock's `session`, else
  `CLAUDE_CODE_REMOTE_SESSION_ID`), else the hostname. A web session keeps the label of its first beat in `<git dir>/codeo-live-machine` (`CODEO_MACHINE` wins and is never saved), and `clear` leaves it, so a session that ends and resumes, or whose id changes, shows as one row. The label names the checkout: a later issue worked there publishes under it. A reclaimed VM or a new checkout gets a new label, and the old row shows for up to the TTL. The
  reader's own clock judges the age. `CODEO_LIVE_REFRESH_SECONDS` (300), `CODEO_LIVE_TTL_SECONDS`
  (900), `CODEO_MACHINE` and `CODEO_LIVE_PUSH_TIMEOUT` (8) are its settings; the last bounds each git push or fetch, the login lookup and the REST fallback as a whole. Where a push to a
  container or local signal's ref is refused it is written through the REST API, and where neither works nothing is published;
  a web session has no REST fallback. Where nothing is published
  the hook discards the output of `beat` and says nothing, and `bash "${CLAUDE_PLUGIN_ROOT}/scripts/live.sh"
  beat --force` run by hand prints the one `live:` line that says why. A failed publish is not
  retried until the next refresh interval. Two beats started together from one checkout can both
  push the same ref, and one can lose the origin's ref lock; the other has then just published, so
  the signal is fresh either way. Two containers sharing a volume name are two checkouts of that
  kind, and `CODEO_MACHINE` separates them.

  ```mermaid
  sequenceDiagram
      participant S as Claude session (checkout bound to #N)
      participant H as hooks/live-signal.sh
      participant O as origin (refs/codeo/live/N/login/machine, refs/heads/codeo-live/N/login/machine)
      participant R as inflight.sh in another clone
      participant V as lock.sh verify (a later step)
      S->>H: UserPromptSubmit
      H->>H: web, .codeo/ present, no lock, interval claimed atomically?
      H->>H: foreground, bounded: CODEO_LOCK_SKIP_PARKED=1 lock.sh take web (a stashed or abandoned dossier takes nothing)
      H->>H: a lock already: no take, straight to the beat
      S->>H: PostToolUse
      H->>H: a lock: less than 5 min since last beat? no lock: nothing
      H-->>O: detached live.sh beat — force-push one parentless commit (REST if the push is refused; a web session pushes the codeo-live branch, no REST)
      R->>O: fetch +refs/codeo/live/*:refs/codeo/live/* and +refs/heads/codeo-live/*:refs/codeo/live-web/* (--prune)
      R->>R: beat within 15 min? print "live:" line
      S->>O: /codeo:close runs live.sh clear and live.sh sweep, and deletes the lock in one command
      V->>O: live.sh others — a live session of another login or machine ends verify in exit 3, and the engineer is asked before --confirm-live
      S->>H: SessionEnd
      H->>O: delete the ref (a web session deletes nothing: its branch waits for the sweep)
      Note over O,R: a crash or a web session deletes nothing; the line stops printing 15 min after the last beat, and live.sh sweep removes the caller's own web branches
  ```
- **The footprint.** `/codeo:plan` records what the change will touch — `dossier.md` → *The
  footprint* has the block — and compares it with every other workflow's before its review gate.
  The comparison does not stop there: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlap.sh" <N>` runs at
  every step — `plan`, `implement`, `qc` and `close` — from the branches' actual diffs as well as
  their footprints, and footprint against footprint through the files each glob resolves to. Work
  that has outgrown its plan still shows up that way, and an overlap already raised as a question
  in the issue's dossiers is not raised again. An overlap is a numbered question in that step's dossier,
  answered by the engineer, never a guess: proceed and coordinate, sequence after the other issue,
  or re-scope. A non-zero exit, with or without an `overlap: cannot diff …` or `overlap: cannot resolve …`
  line, is a stop to report, never "no overlap". An `overlap: skipping #<M>'s changed paths`
  warning with exit 0 is quoted to the engineer, and the step carries on with that workflow's
  footprint alone. An `exclusive` resource — one of the config's `resources[]` — is one where two
  branches cannot both change it and merge cleanly, so for those the plan takes a lock
  (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" lease take <resource> <N> <purpose>`), refused
  while another issue holds it. Skill files are leased per directory: when the project configures
  a parameterised `skill` resource, a plan that changes `skills/plan/**` holds `skill:plan`, and
  the refusal names the holder.
- **Leases and their queue.** Every lock goes through
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" lease`, and lives on the intake branch, where
  every engineer can see it; every decision is read from origin after a fetch, and with origin
  unreachable every lease verb but `list` fails rather than deciding from a stale ref. Held by
  another issue, a take stops and names the holder. The step records the wait
  (`lease wait <resource> <N>`), and the wait binds: a take by anyone but the waiter whose turn it
  is is refused. Each waiter in turn has right of way for `CODEO_LEASE_GRACE_SECONDS` (default one
  hour), starting at the latest of its wait, the moment the lease freed and the end of the turn of
  the waiter ahead (the clock never runs while the lease is held) — and a take that finds an
  expired wait drops it. A holder's own re-take is exempt, and the rule covers every lock. The queue's order is the order origin accepted the waits (the position of the commit that added each wait file, never the `since:` each writer stamped), and the right of way is measured as a duration from the writer's clock, never started before the lease freed or the wait ahead ended, never later than now and never later than the commit time that last wrote the wait. A commit time in the future slides the start to now until that time passes, so such a wait holds right of way for the grace from then. A renewed wait keeps its position and gets a new start, which pushes back the waiters behind it; a wait removed and recorded again goes behind everyone queued meanwhile. The step
  stops at that task, never in a loop; everything before it is done and pushed. A background watch
  on `lease list` may resume it, costing nothing while it waits.
  A lease has an owner: it records the login that took it (`by:`) and the checkout (`checkout:`, the machine label of the lock's host, and the host's own name when no lock is present). Only that login in that checkout re-takes it, releases it or passes `lease check`; a lease taken before leases recorded a checkout is held by the issue alone for `lease check`, which returns 0 for it without comparing a login, and is compared on the login, for a re-take, a release and `release-all`. A lease whose `by:` is an email (a lease written by codeo 1.0.14 or earlier, or one written when the login could not be resolved) is held by nobody: take, release and release-all refuse it for everyone, and `lease steal` takes it once its `since:` and its branch's tip on origin are both older than the stale window. A take of the issue's own lease from another checkout or login is refused before any hook, naming the holder and the steal line, and `release-all` leaves such a lease, releases the rest and exits 1. Because the checkout label falls back to the host's name when no lock is present, a lease taken under a lock but released with no lock is refused: release it from the checkout that took it, or steal it as the issue's owner.
  A lease file written by `lease take` carries a `take:` line after `purpose:`, `<pid>-<random>-<epoch seconds>`, the nonce of that take: a retry whose push landed but whose answer was lost finds its own nonce and treats the lease as taken. Every other reader ignores the line, and a steal writes a fresh file without it. Two local checkouts of one issue on one machine share a checkout label unless `CODEO_MACHINE` is set, so each sets it. A second `lease take` in one checkout while a first runs its hooks is the holder's re-take by design: it is exempt from the queue and runs the hooks again.
  `intake.sh lease steal <resource> <N> "<reason>"` takes a lease from a holder that has gone quiet and leaves an audit record. It is refused while the resource is free, when the caller already holds it, when another waiter has right of way (unless the caller is the lease issue's own owner, whose takeover jumps nobody), when the holder's live signal is fresh or the signals cannot be read (even for the owner), when the lease's branch cannot be read (unless the caller is the lease issue's recorded owner), and, unless the caller is the lease issue's own owner, until the holder's last sign of life (the newer of the lease's `since:` and the tip of its branch on origin) is older than `CODEO_LEASE_STALE_SECONDS` (default 86400). The owner, running it for the same issue from another checkout, passes `lock.sh verify --no-live` and needs no wait. One commit rewrites the lease to the caller with a `stolen-from:` line, drops the caller's own wait and adds `leases/stolen/<lease-file>-<N>-<UTC time>.md` (the resource with `:` spelled `_`; `-<pid>` is added on a name collision), which nothing removes; of two simultaneous steals one wins and the other is refused, and when the one that lost its push finds the lease held by its own issue it changes nothing and runs no hook: it exits 1 with `a concurrent steal or take by #<N> won <resource> — it runs its own hooks; look at who holds it with: intake.sh lease list`. The environment resource then runs its hooks as a take does, and a failing hook releases the lease again, runs `revoke` and keeps the record. A step runs a steal only on the engineer's words, never on its own.

  ```mermaid
  flowchart TD
      S["lease steal R N reason"] --> H{R held?}
      H -- no --> X1["refuse: use take"]
      H -- yes --> M{caller already the holder?}
      M -- yes --> X2["refuse: already holds"]
      M -- no --> Q{"another waiter has right of way, and the caller is not the lease issue's owner?"}
      Q -- yes --> X3["refuse: names whose turn"]
      Q -- no --> L{"holder's live signal fresh, or signals unreadable?"}
      L -- yes --> X4["refuse, the owner too"]
      L -- no --> O{"caller is the recorded owner of the lease's issue?"}
      O -- yes --> P
      O -- no --> B{"lease's branch readable?"}
      B -- no --> X6["refuse: cannot read it"]
      B -- yes --> A{"last sign of life older than CODEO_LEASE_STALE_SECONDS?"}
      A -- no --> X5["refuse: not stale, says when it will be"]
      A -- yes --> P["one commit: lease to caller, stolen/ record, caller's wait dropped; the push is the compare-and-swap"]
      P --> K["environment resource: start, preflight, activate; a failing hook releases the lease again and runs revoke"]
  ```
- **The environment lease.** When the config has an `environment`, its `resource` — an entry of
  `resources[]` — is the one lock with side effects. Everything before it runs in parallel: each
  checkout builds and runs the suites on its own. The shared environment is where the branch runs
  integrated, and **one issue has it at a time**, from its first task that needs the environment
  until `/codeo:qc` returns a clear verdict. The plan does not declare it in its footprint; the
  `/codeo:implement` takes it when it reaches that task, and is the only step that deploys to it. What the environment is, and anything a project
  must say about holding it, belongs to the project — its hooks, and its overlay sections such as
  `plan/environment-lease-notes`.
  - `intake.sh lease take <environment.resource> <N> "<purpose>"` takes it. It refuses a branch that
    does not contain `origin/<baseBranch>`, because the environment is about to run the branch, and
    one missing already-merged work would roll it back.
  - It then publishes the lease, the push being the compare-and-swap, and only then runs `environment.hooks` in
    order — `start`, `preflight`, `activate`; a take that loses the push runs no hook and no `revoke`.
    A non-zero exit from any hook refuses the take, `--override` or not: on a first take the lease is
    removed again in a second commit, `revoke` runs and the take exits 1, and an interruption while the hooks run does the same.
    Each hook is a shell command run from the project root with `CODEO_ISSUE`, `CODEO_RESOURCE` and
    `CODEO_OVERRIDE` exported; an absent hook is skipped, and the hooks see the lease already on origin's intake
    branch. `revoke` runs whenever a take that published the lease does not end holding it — a hook
    refused, the take was interrupted — and on a release, so it must be safe to run when activation
    never finished or was already given back. When origin refuses the removal of that lease, the line
    says to run `intake.sh lease release` and `revoke` still runs. A holder's own re-take runs the hooks
    again and keeps the lease, and its activation, whatever they answer. A failed take publishes the lease and removes it again; the take commit dropped the issue's own wait
    and any expired waits, and the removal does not restore them. `hooks.onLeaseChange` runs once for the
    removal when waits were dropped and not at all otherwise, and only when the removal landed; the removal
    takes only the lease this login and checkout took.
  - `--override "<reason>"` applies to the environment resource only. The reason is exported to the
    hooks as `CODEO_OVERRIDE` — whether it excuses anything is the hooks' decision — and recorded
    on the lease as its `override:` line; the step repeats it in its `## Log` line. It bypasses no
    hook failure: a hook that exits non-zero refuses the take, override or not.
  - `intake.sh lease check <resource> [N]` exits 0 when the issue holds the lease on origin, 1 when
    it does not (naming the holder), 2 when origin cannot be asked or, for a lease that records a checkout, the caller's login cannot be resolved — which is how a project's own
    deploy command refuses a caller whose issue does not hold it.
  - `/codeo:qc` releases it at a clear verdict, after recording what the environment ran and its
    results in `qc.md` — `environment.hooks.deployed` is how `qc` learns what the branch left
    deployed, and it names any workload the environment does not declare. `/codeo:close` releases everything at every exit (`lease release-all <N>`),
    so a finished or parked workflow never keeps the environment, and releases the environment at
    approval only when `qc` could not. It takes the environment only to put it back on a stash or
    an abandon, when the issue no longer holds it, and releases it with the rest. Before every hand-off to `qc`, the first round included,
    `/codeo:implement` checks whether the round changed what the environment runs —
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/scope.sh" --delivered-since origin/<base> <the revision it last deployed> HEAD` prints
    `deploy=true` — and if so takes the lease again, behind whoever is waiting, and redeploys; a
    round that prints `deploy=false` does not take the lease again or redeploy. Either way `qc`
    then runs its pass in full, its environment checks included.
  - With no `environment` configured, no lease has side effects and none of this applies.

And one thing only happens because another workflow merged first: a pull request that conflicts
with the base branch. `/codeo:close` checks for it and sends it back to `/codeo:implement`, like any
other change the code needs. Every `implement` and `qc` round starts by merging
`origin/<baseBranch>` (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/sync-main.sh"`, with
`--abort-on-conflict` in `qc`, which resolves nothing), so a conflict surfaces in the round that can
fix it rather than at `close`. A pull request that is merely behind the base branch, with a clean merge, `/codeo:close`
brings up to date itself: that merge is the one commit it makes that is not its own dossier.

## Who owns what

| Artifact | Owner |
|---|---|
| The GitHub issue | `/codeo:issue` |
| The issue's assignee | `/codeo:init`, cleared by `/codeo:close` on a stash or an abandon |
| The issue's board Status | `ready`: `/codeo:triage`, and `/codeo:close` on a stash; `backlog`: `/codeo:issue` at filing, `/codeo:triage`, and `/codeo:close` on an abandon; `inProgress`: `/codeo:init`, and `/codeo:close` on a send-back; `inReview` and `done`: `/codeo:close` |
| The branch | `/codeo:init`; `/codeo:close` deletes it on the engineer's yes once the merge is verified, or on an abandon when the engineer asks in so many words, after the same confirmation |
| `<plansDir>/YYYY-MM-DD-<slug>.md` and `<docsDir>/<slug>.md` | `/codeo:plan` |
| Application and test code, and the documentation pages the plan names | `/codeo:implement` |
| The quality verdict on a change | `/codeo:qc` |
| The pull request, and deleting the branch (on the engineer's yes) once it has merged — or on an abandon, when the engineer asks | `/codeo:close` |
| `.codeo/<N>/<step>.md` | the one step named in the filename |
| `.codeo/intake/` and the `codeo/intake` branch | `/codeo:issue`; `/codeo:init` only reads it, copying `issue.md` out when it adopts one |
| `.codeo/intake/triage/` — the ledger and run files | `/codeo:triage` |
| The wiki's repository, `<repo>.wiki.git` | `/codeo:docs`; a push only on the engineer's *publish* answer |
| A `docs/refresh-*` branch and its pull request | `/codeo:docs`, through `scripts/docs-branch.sh`; a push only on the engineer's yes to the shown diff |
| A `release/v*` branch, pull request, tag and GitHub Release | `/codeo:release` (and `codeo release`), through `scripts/release.sh`; merge and publish only on explicit engineer approval |
| `.codeo/intake/leases/` — the locks on exclusive resources and who waits for them | `/codeo:plan` takes those its footprint names; `/codeo:implement` takes `environment.resource` and is the only step that deploys to it; `/codeo:qc` re-takes only a lease its issue already holds (to activate it in its own checkout), reads what is deployed, records no waits, and releases it at a clear verdict; every other wait is recorded through `intake.sh lease` only; `/codeo:close` takes `environment.resource` only for a put-back, and releases the rest at every exit |
| `.codeo/active`, the lock, one per issue checkout | `/codeo:init`, taken in the checkout that runs the later steps; cleared by `/codeo:close` |

Documentation is documentation in the same sense code is code: `/codeo:plan` decides which pages
under `docsDir` (and, with the `wiki` module, which wiki pages) a change affects and names them as
tasks, `/codeo:implement` writes them alongside the code they describe, and `/codeo:qc` judges them
against the diff — a page that no longer matches what the code does is a finding like any other.
Nobody else edits those pages inside a workflow. A project's own rules for them are its
`plan/wiki-rules` overlay section.

Each skill owns exactly one dossier file and may read every other. `dossier.md` has the file's
shape, including the two sections that carry a step's result forward: `## Outcome`, written at the
hand-off, and `## Log`.

**The log carries the cost.** Every invocation appends one line to `## Log` in its own dossier,
ending with ` · cost: ` and the output of `bash "${CLAUDE_PLUGIN_ROOT}/scripts/usage.sh" <your-step>`
— wall time since this invocation began and tokens per model, subagents included. One `agy <model>` group per agy model that ran in the invocation
follows the Claude groups (the headless runs `review.sh run` recorded). `--since` must be an ISO-8601 time,
zone `Z`, `±HH:MM` or `±HHMM`; anything else stops the script with one line naming the value. Model tiers are a
guess until a few issues' worth of these lines say where the time and the money actually go; a line
without it is a data point lost. If the script cannot find the invocation (a resumed session), pass
`--since <ISO-8601>`; if it cannot run at all, write `cost: unavailable` and why, never an estimate.
The five skills that do the work (`init`, `plan`, `implement`, `qc`, `close`) append one more part after the cost output, ` · time: ` and
the output of `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" log <snapshot>`: the five buckets, the wall time and the machine tag.
When `clock.sh` cannot run, the line ends ` · time: unavailable`, never an estimate. [The clock](clock.md) has the format. Exits without a clock (the list in [the clock](clock.md#exits-without-a-clock), which names them skill by skill) are the role-guard and lock stops and init's stops before a Log line: they write no Log line, take no snapshot and print no table. Every other exit, every skill's question stop and `/codeo:qc`'s and `/codeo:close`'s overlap stops included, always writes the time part and prints the table only when `clock.chat` is `step`.

## A hand-off

The only sanctioned channel between skills. Four parts, in order:

1. **Close your questions.** Nothing in your own dossier may still be open — see `dossier.md` →
   *The gate*. A hand-off that carries an unanswered question hands the next skill a decision
   nobody made.
2. **Write your outcome, and make it durable.** Write your dossier's `## Outcome` and append your
   `## Log` line, then commit the file and push the branch, before announcing anything. A hand-off
   that is only spoken is lost at the next compaction; one that is only local is lost with the
   machine. `dossier.md` → *Durability* has the commit convention.
3. **State it.** Name the next skill, the artifact it should read first, and any decision it must
   not reopen.
4. **Read before acting.** The receiving skill's first move is to read the dossier files of the
   steps before it — their `## Outcome` sections first — rather than re-deriving from the
   conversation or asking the engineer what those already answer.

The order is `/codeo:issue` → `/codeo:init` → `/codeo:plan` → `/codeo:implement` → `/codeo:qc` →
`/codeo:close`. A skill that finds the previous step wrong or missing says so and stops; it does not
do that step's work itself.

## A send-back

Two steps may hand work *backwards*, and everywhere else the flow runs forwards only:

- `/codeo:qc`, to `/codeo:implement` when the code doesn't do what the plan says, or to
  `/codeo:plan` when the code is faithful and the plan was wrong.
- `/codeo:close`, to `/codeo:implement` when review on the pull request asks for changes, when
  the pull request conflicts with the base branch because a parallel workflow merged first, or when
  the base changed files QC graded (a `— base moved` round, which lists those paths), or when a local `codeo gate` run failed (a `— gate failure` round). The fix
  then goes through `/codeo:qc` in full before it returns to `/codeo:close`, and onto the same pull
  request. Each such round in `close.md` records `qc round at review: <k>`, the number of the latest
  `qc.md` round when it was written; `/codeo:close` accepts only a clear `qc` round numbered above
  every recorded `<k>`, comparing round numbers and never dates.

A send-back is a hand-off, with the same four parts and one extra rule: **the sender never starts
the fixing.** Naming a finding and then repairing it is doing the receiving step's work, and it
destroys the independence that made the finding worth anything. Write the round, name what must
change, route it, and stop.

The receiving step opens a new round in its own dossier rather than editing the round that was
already answered, so the file shows what the send-back changed. One edit is sanctioned: a
`plan.md` round answering a send-back replaces the earlier round's `### Footprint` block with its
own, since `overlap.sh` and `inflight.sh` read every block and a stale one goes on producing
overlaps. The replacing block carries every earlier path the branch still changes, so it covers
the whole
branch. A send-back returns to the sender
once the receiving step is done, and the pass then runs again in full. Re-checking only the part
that changed is how a regression ships.

## What GitHub enforces

What is enforced is what the project's ruleset on the base branch requires — one line each here:

- **Required checks** on every pull request to the base branch, listed in the config's
  `ci.requiredChecks`; `/codeo:doctor`'s `ruleset` check reports any the base branch does not
  actually require. `qc-verdict` is the pipeline's own
  (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/qc-verdict.sh" <base> <head>`), and `scope.sh` decides which
  test suites a change needs, for CI and the local quality gate alike.
  It also fails a pull request that archives a `plan.md` with a `### Round 2` or later whose
  footprint omits a path `overlap.sh --outside` prints for the branch; an archive the pull request
  only edits is not judged.
- **The live-dossier rule.** A send-back moves the dossier back to `.codeo/<N>/`, and the
  `qc-verdict` check fails closed on a live dossier the head still carries, so the open PR stays
  unmergeable until `/codeo:close` archives it to `done/` again.
- **Admin bypass only through a pull request.** The default-branch ruleset lets the admin role
  bypass in `pull_request` mode; `main-checks` has no bypass actor, and `codeo-gate`, which requires the
  [`codeo/gate` status](gate.md#the-codeogate-status-and-ruleset), has none either. `/codeo:doctor`'s
  `ruleset-bypass` check fails any `always` bypass on the base branch.
- **Review and code-owner rule.** The base branch always requires a pull request. Under a committed
  `gate.mode` `github` it also requires an approving review and code-owner review;
  `.github/CODEOWNERS` names the owner for the paths that decide what ships (`ruleset-review`). There,
  with one collaborator the owner cannot approve their own pull request, so every merge by the owner
  is a recorded bypass of the review rule, not only a merge that touches a code-owner path.
- **No force-push, no deletion** of the base branch (`ruleset-base`), and none of an issue branch
  (`chore/**` and one per `labelTypes` value: `feat/**`, `fix/**` and `docs/**` by default) for anyone but an admin (`ruleset-branches`), so
  `/codeo:close` treats a refusal of its branch deletion as expected and names the admin's command.
- **`qc-verdict` from the base branch.** The `qc-verdict` workflow runs on `pull_request_target`
  (opened, synchronize, reopened and edited) from the base branch's copy, so a pull request cannot
  change what that workflow runs. It fetches the head by the event's SHA and reads it as data only;
  nothing in the pull request runs, and `ci.yml` has no job named `qc-verdict`. On a public repository
  GitHub runs `pull_request_target` only when an Actions policy allows it
  (`.github/actions-policies/qc-verdict.json`); see
  [Troubleshooting](troubleshooting.md). The ruleset requires the check from GitHub Actions.

  ```mermaid
  flowchart TD
      PR[pull request opened, pushed, reopened or edited] --> EV{pull_request_target allowed for qc-verdict.yml?}
      EV -->|no policy| SF[startup_failure, no job, no check]
      EV -->|policy| RUN[runs the base branch's copy of qc-verdict.yml]
      RUN --> CO[checkout of the base branch, fetch-depth 0]
      CO --> FE[fetch the head by its SHA, read as data only]
      FE --> SC[the base branch's scripts/qc-verdict.sh origin/base head-sha]
      SC --> CK[required check qc-verdict, from GitHub Actions]
  ```
- **The plugin allow-list.** The dev container installs codeo only from a repository in the default
  branch's `plugin.allow`, at a `vN.N.N` tag, checked against `plugin.sha` when set
  (`plugin-allow`).

The checks bind only as far as the rulesets do.

## A call is not a hand-off

`/codeo:plan`, `/codeo:implement`, `/codeo:qc` and `/codeo:triage` may *call* `/codeo:issue` when they turn up
real work belonging in an issue of its own. That is a call, not a hand-off: control returns to the
caller with a number, and the caller — not `/codeo:issue` — records it in its own dossier's
`## Outcome` and `## Log` line. `/codeo:issue` writes nothing into the running workflow's dossiers
even when called mid-flow; its own file lives under `.codeo/intake/`. `/codeo:triage` records the
number in its ledger.

When the project's role check refuses the call,
record the finding in this skill's own dossier as a line under `## Notes` that promises the
later work and carries no issue number — the form `/codeo:triage` collects once the dossier
is archived — and say to file it with `/codeo:issue` in the checkout the project's role check allows.

## Closing block

Every skill's final message ends with the same three-part block, and nothing comes after it. It is
for the engineer, who should never have to work out where they stand or what to type next:

```
---
**Done:** <what this run did, in plain words>
**Next goal:** <the one outcome to reach next, and the skill that gets there>
**Steps:**
1. <the first action — the exact command to run>
2. <the action after it>
3. <…>
```

- **Done** is one to three short sentences, in plain words. Detail (findings, URLs, tables) goes
  above the rule, not inside it.
- **Next goal** is one sentence naming the outcome, not the command.
- **Steps** are two to five numbered actions, each one thing the engineer or a skill can do. The
  first names the exact command. No step is "decide what to do".
- **A skill with several exits states the one it took.** `/codeo:qc` is clear, back to
  `/codeo:implement`, back to `/codeo:plan` or, with no independent review, `/codeo:qc` again (the
  goal is an independent review of the change); `/codeo:close` is waiting on a merge, sent back,
  finished, stashed or abandoned. The block describes that exit and no other.
- **The clock tables go above the rule.** For `/codeo:init`, `/codeo:plan`, `/codeo:implement`, `/codeo:qc` and `/codeo:close`, the [clock](clock.md#the-step-tables) compact table is printed immediately above the block only when `clock.chat` is `step`. `/codeo:close` also prints the workflow summary there at its three ends, unless `clock.chat` is `off`. The block is still the last thing printed.
- **It names only a command that can run.** The first step is the command that can run in the
  state the exit leaves behind. A lock a failed step kept, a lock never taken and a Ready gate not
  yet passed each change which command that is. The block never names the command the state
  refuses, nor, while the lock is kept, a clean-up that destroys the checkout the lock lives in.
- **It reports state; it is not a hand-off.** The hand-off's four parts above still happen first.
  The block is what the engineer reads once they have.
- **A call returns no block.** When `/codeo:issue` runs because another skill called it (see *A
  call is not a hand-off*), it returns the number and the caller's own block closes the turn.

The default next goal of each skill:

| Skill | Next goal |
|---|---|
| `setup` | a working install — `/codeo:doctor` |
| `doctor` | everything green, or failures fixed — then `/codeo:issue` or `/codeo:init #<N>` |
| `meta` | nothing further: the engineer carries on with whatever they were doing, unless the output flagged a rebuild or recovery command, which is then the goal |
| `issue` | the issue started — `/codeo:init #<N>` |
| `init` | a reviewed plan — `/codeo:plan` |
| `plan` | the plan built — `/codeo:implement` |
| `implement` | the build graded — `/codeo:qc` |
| `qc` | by verdict: a pull request (`/codeo:close`), fixes (`/codeo:implement`) or a re-plan (`/codeo:plan`) |
| `close` | by exit: the PR merged, review fixed, or loose ends found (`/codeo:triage`) |
| `triage` | the next issue started — `/codeo:init #<N>` |
| `cleanup` | the printed commands run on the host, then the next issue — `/codeo:init #<M>` |
| `docs` | by exit: the docs pull request merged, then `/codeo:docs wiki` when the run said the wiki waits; the wiki read once on GitHub after a push; nothing further after no change or a discard; after a `docs: left on origin:` line, checking that no pull request uses the branch and then running the delete command it gave, then `/codeo:docs wiki` when the run said the wiki was not published; the retry the failure line named, or the path of a kept worktree |
| `release` | by exit: run `codeo release` on the host (after a container preview); update hosts with `codeo update` (and `codeo home --rebuild` when Dockerfiles changed); nothing further after a dry-run or decline |

Exits whose next command is not the default:

| Exit | First step |
|---|---|
| `close — lock kept` | `/codeo:close` |
| `stash — interrupted` | `/codeo:close --stash` |
| `stash — completed` | `/codeo:init #<N>`, after the manual Ready repair when the board move failed, in the checkout the project's host workflow names, when it names one |
| `init — no lock` | the fix the `lock: TODO` line names, then, with a host workflow, the recovery its text names, otherwise `lock.sh take local` again |
| `init — lock taken, TODO` | the fix the `lock: TODO` line names, then `/codeo:plan`, in the checkout the project's host workflow names, when it names one |
| `issue — not Ready` | `/codeo:triage`, then `/codeo:init #<N>` |
| `issue — Status unreadable` | the fix its line names (for example `gh auth refresh -s project`), then `/codeo:triage`, then `/codeo:init #<N>` |
| `abandon — finished` | `/codeo:triage`, then the host's checkout clean-up, in the checkout the project's host workflow names, when it names one, unless the engineer had the unmerged branch deleted: the checkout is then the last copy, theirs to keep or remove knowingly |
| `abandon — interrupted` | `/codeo:close` |

## Spinning out subagents

Every flow delegates some work to subagents, and **every subagent runs on the configured subagent
model** — the config's `models.subagent`, `sonnet` when it is unset — and never on an omitted
`model`, because omitting it inherits the skill's own model. Pass that `model` explicitly on every
`Agent` dispatch, including the ones a `superpowers:*` skill makes on the flow's behalf
(`subagent-driven-development`'s implementers and reviewers, for one): the skill's pinned model is
for the flow's own judgment, not its delegates. A `fork` subagent cannot be held to this — it
ignores `model` and inherits — so use a named type.

**The one exception is `/codeo:qc`'s code reviewer**, which runs on the configured reviewer model
— `models.reviewer`, `opus` when unset — with a `description` that starts `QC review:`. The grader
has to be at least as strong as what it grades, and the review is the one delegated call whose
wrong answer ships.

**The agy review is not a subagent.** When the engineer asks for agy (see
[the second reviewer](review-engine.md)), `/codeo:qc`, `/codeo:plan`, `/codeo:issue` and
`/codeo:triage` run `scripts/review.sh`, and so do `/codeo:init` (`agy map`), `/codeo:implement`
(`agy tests`) and `/codeo:docs wiki` (through `wiki.sh generate`). It is a script in the skill's own
shell, not an `Agent` dispatch: the hook below does not see it and the models above do not apply to it. Its input is
guarded by the script itself, which refuses a dossier file and anything under `.codeo`, and agy runs
from a scratch directory outside the repository.

The plugin enforces both with a `PreToolUse` hook (`hooks/subagent-model.sh`): while
`.codeo/active` exists in the session's checkout, any other dispatch is denied with the reason —
a fork, an omitted model, any model but those two (by name or as `claude-<name>-…`), or the
reviewer model without the `QC review:` description — so a flow that forgets finds out on the call
rather than on the bill. Outside a workflow — a checkout holding no lock — the hook allows
everything, and a missing or unusable config falls back to the defaults rather than breaking the
session.

Two rules that save more than the model choice does:

- **Don't spin an agent at all when a direct tool call answers the question.** An agent costs a
  whole context window to start. A known path is a `Read`; a known symbol is a `grep`. Agents earn
  their cost on open-ended questions, not lookups.
- **Say what you want back.** A subagent told "report in under 200 words" returns under 200 words;
  one told nothing returns everything it saw, and the caller pays for all of it.
