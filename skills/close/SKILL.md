---
name: close
description: End a codeo workflow — open the pull request, wait for the engineer to merge it, route review feedback, a conflict with the base branch or a moved base that touched graded files back through /codeo:implement and /codeo:qc, release the shared environment at approval when it is still held, then prove the merge, delete the remote branch on the engineer's yes, sweep the caller's own leftover live-signal branches (a hosted web session deletes none: it cannot delete a branch), release every lease and the lock. Also the way to stash a workflow (park it, Ready to start again), and to abandon one whose pull request was closed unmerged (back to the backlog). Trigger on "close", "close the workflow", "open the PR", "it's merged", "clean up", "stash this", or right after /codeo:qc returns a clear verdict. Never merges the PR and never writes code.
argument-hint: "[optional: --stash to park the workflow instead of finishing it]"
model: sonnet
---

Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

**Engine cue.** This skill has no review point, and its wiki step (13a) is not one either: agy runs there only on the engineer's yes at the wiki offer, never on a cue in the invocation. If the engineer's words ask for agy, print `codeo: /codeo:close has no review point; say "claude" or leave the cue out` and stop, before anything else is done.

**Host runtime & plugin root.** This skill runs natively on both Claude Code (`claude` mode) and Antigravity (`agy` mode). On Claude Code, `${CLAUDE_PLUGIN_ROOT}` is set by the host; on `agy`, shell commands do not export `CLAUDE_PLUGIN_ROOT` or `PLUGIN_ROOT`, so resolve the plugin root from the directory two levels above this `SKILL.md` (default `${HOME}/.gemini/config/plugins/codeo`, or via `agy plugin list --json`) and substitute it (or prefix `CLAUDE_PLUGIN_ROOT="<path>"`) wherever `${CLAUDE_PLUGIN_ROOT}` appears below. On `agy`, use native tools (`read_file`, `edit_file`, `write_file`, `run_command`, `invoke_subagent`) in place of Claude tool names (`Read`, `Edit`, `Write`, `Bash`, `Agent`), follow chained skills (including `superpowers:*`) by reading their `SKILL.md` directly instead of calling a `Skill` tool, use `run_command` with `WaitMsBeforeAsync` instead of `run_in_background`, and read host-adapted subagent models from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/host.sh" models`. Single-engine isolation is the default: in `claude` mode, cross-engine `agy` calls require explicit opt-in (`CODEO_CROSS_ENGINE=1` or `"review": {"crossEngine": true}` in `.codeo/config.json`; otherwise `review.sh` exits 16 with the single-engine message), and in `agy` mode `claude` is never invoked or required. In `agy` mode, the optional wiki refresh (step 13a) runs natively on `agy`; in `claude` mode it requires explicit cross-engine opt-in.

# Closing the workflow

This is the pipeline's last step. It opens the pull request, keeps the workflow open while the
engineer reviews and merges it, and — once GitHub says it merged — proves that, cleans up the branch
and releases `.codeo/active`. The workflow ends at the merge, not when the pull request opens: until
then review feedback still has somewhere to go (a send-back to `/codeo:implement`, through
`/codeo:qc` again, onto the same pull request), and every pipeline rule, the subagent hook among
them, still holds. The work is mechanical and needs little judgment, which is why this skill runs on
Sonnet.

**It never merges, approves, reviews, or applies `gate.queueLabel`.** The merge — and queuing a pull request for local `codeo gate` — is the engineer's; a skill that merged or queued its own workflow's change would be grading it as well.

**It runs in phases and works out which one from facts, never from memory** — the lock, where the
dossier sits, and the pull request's state on GitHub. Every invocation starts at step 0, so running
it again is safe at any time, in any checkout that holds the lock, after any interruption.

Where things go is read from the project's config, never assumed:

```bash
BASE=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get .baseBranch)
DOCS=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.docsDir // "docs"')
ENV_RESOURCE=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get .environment.resource)
BOARD=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get .board)
GATE_MODE=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.gate.mode // "github"')
GATE_LABEL=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.gate.queueLabel // "ready-to-merge"')
SUBAGENT_MODEL=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.models.subagent // "sonnet"')
```

`$BASE`, `$DOCS` and `$SUBAGENT_MODEL` always have a value; `<base>` below is `$BASE`. The reads
behind `$ENV_RESOURCE` and `$BOARD` exit 1 with nothing printed when the key is absent, and that is
an answer, not a failure: no shared environment (nothing in this skill about releasing or putting
back an environment applies, and `close.md` says nothing about one), no board (every card move below
is skipped: make no `board.sh` call, and the `## Log` line says `board: not configured`). A
`board.sh` call that prints `board: not configured` and exits 3 is the same answer met late: skip
the move the same way, never as a failure.

With a board, its statuses are the board's own option names, as `board.statuses` maps them — the
conventional names only when the map leaves a key out:

```bash
IN_REVIEW=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.board.statuses.inReview // "In review"')
IN_PROGRESS=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.board.statuses.inProgress // "In progress"')
DONE=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.board.statuses.done // "Done"')
READY=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.board.statuses.ready // "Ready"')
BACKLOG=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.board.statuses.backlog // "Backlog"')
```

Every card move is part of its step and never a gate on it. Quote the `board.sh` `→` line(s) it
prints in the report and end that invocation's `## Log` line with `board: <status> on #<n>…`; a
failure — a refusal in a hosted session, a token without the `project` scope — is reported with
`#<N>` and the status to move it to by hand, the `## Log` line ends `board: failed — <reason>`, and
the step carries on. Every move but Done passes `--from`, the statuses the card may be in for it to
move, and `board.sh` exits 4 when it is in none of them, printing `board.sh: #<N> is <current>, not
<list> — nothing moved`: the card moved while the skill ran. That is reported as `board: skipped —
#<N> is <current>`, never as a failure; the `## Log` line ends `board: skipped — <current>`, the
step carries on, and the closing message says to check the card by hand.

## Phase detection

**Check the role first, before anything else.**
<!-- point: close/role-guard -->
Fetch `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" close role-guard`. On exit 0 follow the
printed text, which runs the project's role check; when the check refuses, print its one line and
stop — nothing else is done. On exit 3 there is no guard and the step runs as before. On exit 1, 2
or 4 report the one `codeo:` line and carry on unguarded.
<!-- rule: close-14 -->
A refusal from the role check ends the step. The engineer's words do not lift it; the way forward
is the container the message names.

0. **Read `.codeo/active` before anything else.** The lock names the issue this workflow is bound
   to, and it stays in this checkout from the first phase to the last: the pull request waiting for
   review is still this workflow. No lock means no workflow to close here: say so — or, when the
   project's host workflow binds the lock in another checkout, say to run this step there — and
   stop. A lock whose `branch` disagrees with `git branch --show-current`, or an argument naming a
   different issue, is a hard stop: this skill pushes and deletes branches, and acting on a stale
   lock is how the wrong branch ships or disappears.
   `${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → The lock` has the three checks. `<N>` below is the
   lock's `issue` and `<branch>` its `branch`; read its `host` line now, since step 8 and the last
   report depend on it.
   <!-- rule: close-15 -->
   Then run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/lock.sh" verify`: it proves the person acting
   owns this workflow. On exit 0 carry on. On exit 3 print its line and ask the engineer whether to carry on alongside that live session;
   run `verify --confirm-live "<the engineer's exact words>"` only on their answer in so many words, never inferred,
   and a no answer stops. When this step needed `--override`, the exit 3 recorded nothing: re-run with the same
   `--override "<words>"` beside `--confirm-live "<words>"` (the script accepts both together). On exit 1 print its one line and stop — nothing else is
   done. Pass `--override "<the engineer's exact words>"` only when the engineer has said in so
   many words to take the workflow over; it is never inferred, and a refusal that says it could
   not check is not lifted by it. The override line the script writes under `## Notes` is committed with close's own dossier commit. The role check's refusal above has no override.

   This step's dossier is `.codeo/<N>/close.md` (or `.codeo/done/<N>/close.md` while the pull
   request waits). Every question it raises is a numbered question in that file, in the form
   `${CLAUDE_PLUGIN_ROOT}/docs/dossier.md → The shape of a file` gives and under the rules in
   `${CLAUDE_PLUGIN_ROOT}/docs/dossier.md → Questions, and the cycle`. Re-invoked with questions
   answered, resume from the file rather than asking again.

1. **Look up the pull request and the dossier**, then say which phase this is before changing
   anything:

   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" pr list-for-branch <branch>
   ```

   <!-- rule: close-01 -->
   It prints one JSON object: `number`, `html_url`, `state`, `merged_at`, `merge_commit_sha`,
   `head_sha`, `base_ref` and `review_decision`. These are GitHub's REST fields, and REST's `state`
   is only ever `open` or `closed` — there is no `merged` value. Merged means `state` is `closed`
   with `merged_at` set; closed with `merged_at` empty is a pull request someone closed without
   merging it. The phase comes from these facts and from where the dossier sits, never from what an
   earlier invocation or the conversation says happened:

   | What the facts say | Phase |
   |---|---|
   | `--stash`, or the engineer parking the work, or `HEAD`'s `close.md` ends in a `— stashed` round while the lock is held — on any pull request not merged | → **Stash** |
   | No pull request for the branch (`number` is null), dossier at `.codeo/<N>/` | → **Phase 1 — archive, then open** |
   | No pull request, dossier under `.codeo/done/<N>/` at `HEAD` | → **Phase 1, resumed after the archive push** — run steps 2, 3 and 5 onward (step 4 is skipped: the archive is pushed) |
   | `state` is `open`, dossier under `.codeo/done/<N>/`, no round in `close.md` records this pull request | → **Phase 1, resumed after `pr create`** — run steps 2–3, then 6–8 (steps 4–5 are skipped): record it from this lookup (step 6) and commit and push it (step 7), then hand off (step 8) |
   | `state` is `open`, dossier under `.codeo/done/<N>/` | → **Phase 2 — waiting** |
   | `state` is `open`, dossier at `.codeo/<N>/`, and either a round records this pull request and no `— review feedback`, `— conflicts with <base>` or `— base moved` round comes after it, or no round records it, whatever other rounds exist (a `— conflicts with <base>` round with no record predates the pull request) | → **Phase 1, first open resumed** by an older plugin or a pull request opened by hand — step 5 skipped; steps 2 and 3, then 6, 4, 7 and 8, in that order, step 5 skipped (the verdict gate and the tree and conflict checks still run), archive and record in one commit |
   | `state` is `open`, dossier at `.codeo/<N>/`, a round records this pull request and a `— review feedback`, `— conflicts with <base>` or `— base moved` round comes after it (the dossier is back from a send-back) | → **Phase 1 — return from review** |
   | `state` is `closed` and `merged_at` is set | → **Phase 3 — clean up** |
   | `state` is `closed` and `merged_at` is empty, or `HEAD`'s `close.md` ends in a `— abandoned` round while the lock is held | → **Closed unmerged** |

   The table is read top to bottom and the first row that fits wins, so an open pull request with the
   dossier under `.codeo/done/<N>/` is Phase 2 once a round in `close.md` records it.

   Where the dossier sits is read from `HEAD`, the committed tree —
   `git ls-tree -d --name-only HEAD .codeo/<N> .codeo/done/<N>` — never from the working tree:
   a rename staged but never committed is not an archive, and origin still carries the live dossier.
   Whether a round in `close.md` records this pull request is read from `HEAD` too: a round that
   exists only in the working tree — step 6 wrote it and an interruption came before step 7 committed it —
   counts as not recorded. That run takes the "resumed after `pr create`" row, step 3 keeps the modified
   `.codeo/done/<N>/close.md` as it stands, step 6 adds no second round, and step 7 commits it.
   The first-open-resumed row is the open pull request with the dossier at `.codeo/<N>/` and no round recording it
   in `close.md`, or a recording round with no `— review feedback`, `— conflicts with <base>`, `— base moved` or `— gate failure` round after it;
   a conflict round from before the pull request existed does not make a return from review. That is the first open resumed, not a return from review: the pull
   request exists, so step 5 is skipped, and the archive rides in step 7's one commit with the record. A conflict found at step 3
   un-archives in its own send-back commit only when no pull request exists yet (the "resumed after the archive push" row), as step 11 does; when a pull request is open, step 3 sends nothing back and step 11 does, from the next run. A merged pull request cannot be
   stashed or abandoned: on `--stash`, or a request to abandon, with `merged_at` set, say so, and
   Phase 3 runs instead. A `close.md` at `HEAD` whose last round is `— stashed` (or `— abandoned`)
   while the lock is held is an interrupted park, which this run finishes — with or without
   `--stash`, and without asking the closed-unmerged question again.

   A pull request based on anything but `$BASE` (`base_ref`), or more than one pull request for the
   branch, is a stop: name them and ask.
   <!-- rule: close-02 -->
   The lookup cannot see that second case on its own: `pr list-for-branch` resolves to a single
   match, the newest, so an older pull request for the same branch never appears in its output.
   Account for the gap rather than read silence as proof. A pull request number that differs from
   the one `close.md`'s `## Outcome` recorded is a second pull request, and a stop; so is one the
   engineer, the issue or an earlier round names. With nothing recorded and nothing named, say in
   the report that the lookup sees only the newest pull request.

## Phase 1 — open the pull request

2. **The verdict is clear.** Read the latest `### Round <n>` in `qc.md`'s `## Outcome`
   (under `.codeo/<N>/`, or `.codeo/done/<N>/` on the two resumed rows of step 1's table) and its last bold `**Verdict: …**` or `**Routing: …**` span, the way `qc-verdict.sh` reads it:
   only that span counts, and the clear form is ``**Verdict: clear — forward to `/codeo:close`.**``.
   A clear verdict — no blocking finding — is the precondition. No `qc.md`, no round, or anything
   other than clear stops this skill: name exactly what is outstanding, route back to `/codeo:qc`,
   and stop. The lease stays held, the dossier stays live under `.codeo/<N>/`, and no card moves;
   never read a failing verdict as a reason to stash. The one way past it is the engineer's: an
   override they state is recorded verbatim in `close.md`, and the pull request may then be opened,
   but where the base branch requires the `qc-verdict` check it keeps that pull request from
   merging, and the route to a merge is a new, clear `/codeo:qc` round
   (`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → What GitHub enforces`). Never infer an override from
   impatience, and never re-run the checks yourself for a better answer — that is `/codeo:qc`'s.

   <!-- rule: close-03 -->
   After a send-back from this skill, the clear round must be newer than the send-back:
   `/codeo:qc` has to have seen the changes the review, conflict, or gate failure asked for. Every send-back
   round this skill writes in `close.md` — `— review feedback`, `— conflicts with <base>`, `— base moved` and `— gate failure` alike —
   records the line `qc round at review: <k>`, where `<k>` is the number of the latest `### Round`
   in `qc.md`'s `## Outcome` when it was written. The clear round's number must be greater than the
   highest `<k>` recorded in `close.md`; equal or lower means `/codeo:qc` has not run since the
   send-back, which is a stop routed to `/codeo:qc`.
   Before that stop, `git fetch origin` and `git log --format=%s @{u}..HEAD`: when the send-back's
   own commit (`docs(codeo): close dossier for #<N> — review feedback`,
   `— conflicts with <base>`, `— base moved` or `— gate failure`) is among the commits ahead, its push failed and `/codeo:implement`
   has never seen the round. `git push`, and on success hand off to `/codeo:implement` as step 11
   (or step 3) does; on failure report it as that step does and stop. Routing this to `/codeo:qc`
   would let a clear round on unchanged code pass the review. With no `qc round at review:` line in
   `close.md` — the first time the pull request is opened — any clear round passes. Compare the
   round numbers only, never dates.

3. **The tree is clean and pushed.**
   <!-- rule: close-04 -->
   `git status --porcelain` prints nothing. The one exception is this skill's own dossier:
   `.codeo/<N>/close.md` — or `.codeo/done/<N>/close.md`, on either resumed row — modified in place and nothing else — answers the engineer wrote in the
   file, or a round an interrupted invocation wrote — is kept as it stands and goes into this
   step's next dossier commit; step 6 adds no second `— pull request opened` round when one already
   records this pull request's number. A staged rename, or any other path, is still a stop.
   Anything else it prints — uncommitted code, a stray file — stops the skill and asks the engineer
   what it is: this skill commits its own dossier and
   nothing else, bar the clean base-branch merge step 9 makes, and never sweeps someone's work in
   progress into a pull request. A conflict with
   the base branch, below, is never resolved here either: resolving one is writing code, and the
   code is `/codeo:implement`'s.

   The branch has commits `origin/<base>` does not (`git log --oneline origin/<base>..HEAD`); none
   means `/codeo:implement` never landed anything — say so and stop. Then the upstream, after
   `git fetch origin`: `git status -sb` shows nothing ahead of or behind it, since every step pushed
   its own dossier. Commits ahead mean an earlier push never landed; they are pushed only when each
   is this skill's own — a `docs(codeo): close dossier for #<N>` commit touching only `.codeo/`, or
   step 9's base-branch merge — so say so and `git push` them. Any other commit ahead is work
   `/codeo:qc` never judged: name it, stop, and route to `/codeo:qc`. Behind and not ahead — on a return from review, an
   *Update branch* merge GitHub made while the pull request was open — means `git pull --ff-only`
   first, so nothing is committed on a stale tip. That pull brings the base in, which does
   not settle whether QC graded the files it changed: step 9's moved-base check runs on the next
   pass regardless. Ahead and behind both is a stop: name both sides
   and ask. A branch with no upstream at all is a stop.

   **It still merges.** Other workflows merge to `<base>` while this one runs. Run
   `git fetch origin`, then `git merge-tree --write-tree --name-only origin/<base> HEAD`. Exit 0
   is a clean merge. Exit 1 is a conflict: after the tree's id on the first line, the output lists
   each conflicting file by name, one per line, up to a blank line and git's messages. Any other
   exit is a stop — report what git printed. A conflict is a send-back to `/codeo:implement`, the same as
   review feedback:
   - On a resume after the archive push (no pull request yet), un-archive first: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/archive.sh" --undo <N>`, staged
     and committed with the round below, exactly as step 11 does. A refusal from `archive.sh` is a stop, reported as at step 4. Then add
     `### Round <n> — conflicts with <base>` to `close.md`'s `## Outcome` (under `.codeo/<N>/`) — the next round
     after the highest `### Round` already there, or `### Round 1` when there is none — with the
     date as its first line, then each conflicting file and the changes on `<base>` that touched it
     (`git log --first-parent --format='%h %s' $(git merge-base origin/<base> HEAD)..origin/<base> -- <file>`,
     which lists the merges and direct commits on `<base>` itself; their subjects usually carry the
     pull request number), then the `qc round at review: <k>` line
     close-03 above requires.
     When a pull request is already open (the "resumed after `pr create`" row) a conflict is
     step 11's send-back instead: step 3 sends nothing back there and the run goes on to steps 6-7
     (record it and push). The next run's step 9 finds `CONFLICTING` and goes to step 11, which
     un-archives and writes the round.
   - Append this invocation's `## Log` line, ending ` · cost: ` with what
     `bash "${CLAUDE_PLUGIN_ROOT}/scripts/usage.sh" close` prints.
     Take this invocation's one clock snapshot right before it: the snapshot goes to `${TMPDIR:-/tmp}/codeo-clock-<N>-close.json` (<N> is the issue number the lock names; shell variables do not survive between Bash calls, so every call names this path itself):
     `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" snap close >"${TMPDIR:-/tmp}/codeo-clock-<N>-close.json"`, and append the output of
     `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" log "${TMPDIR:-/tmp}/codeo-clock-<N>-close.json"` right after the cost, so the line reads
     `… · cost: <usage.sh output> · time: …`; step 8 says what to write when `clock.sh` cannot run.
   - Commit `close.md`, staged by name, with the subject
     `docs(codeo): close dossier for #<N> — conflicts with <base>`, and push. A failed push is
     reported loudly and the commit kept, and there is no hand-off until it lands.
   - Hand off to `/codeo:implement` and stop: it merges the base branch and resolves the conflict,
     `/codeo:qc` runs its whole pass again, and this skill comes back to step 2
     (`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → A send-back`).

   Then `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlap.sh" <N>`. Each line it prints is an overlap not
   already raised in this issue's dossiers, and becomes a numbered question in `close.md`: quote
   `#M` and the printed `what` verbatim, with the other issue's branch, assignee and step from
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/inflight.sh"`, and the options *proceed and coordinate* ·
   *sequence after #M* · *re-scope*. The step stops until it is answered: append this invocation's
   `## Log` line as at step 6, with its cost and its time part, commit `close.md`, staged by name, with the subject
   `docs(codeo): close dossier for #<N> — Q<a>-Q<b> raised`, push, print the path and the open
   numbers, and end the turn. A non-zero exit, with or without an `overlap: cannot diff …` or
   `overlap: cannot resolve …` line, is a stop to report, never "no overlap". An
   `overlap: skipping #<M>'s changed paths` warning with exit 0 is quoted to the engineer, and the
   step carries on with that workflow's footprint alone.

<!-- rule: close-17 -->
4. **Archive the dossier, before the pull request opens.** `bash "${CLAUDE_PLUGIN_ROOT}/scripts/archive.sh" <N>` —
   the files are tracked, so git records a rename. The script creates `.codeo/done/` itself on a
   project's first close. A refusal from `archive.sh` is a stop: it prints one `archive:` line
   naming the path in the way; report that line and do nothing else — no merging, no overwriting.
   The archive reaches `<base>` with the merge, which is the only way it can:
   nothing is committed to the base branch after the merge. Archive and push before opening the
   pull request: the head the pull request opens on carries no live dossier, so the first
   `qc-verdict` run passes, since that check fails closed on a live dossier.

   A first open commits the rename alone, staged by name, with the subject
   `docs(codeo): close dossier for #<N> — archived`, and runs `git push`. A failed push is a stop:
   report what git printed, keep the commit, and open nothing —
   no pull request is opened on a head that still carries the live dossier; the next invocation
   finds the dossier under `.codeo/done/<N>/` and step 1 says where it resumes. On a return from review, or when a pull
   request is already open on the live dossier (step 1's older-plugin row), the rename is only
   staged here and goes into step 7's single commit.

5. **Open the pull request** — or, on a return from review, skip this: the pull request exists, and
   the push at step 7 updates it.
   - **Title:** from the issue, in the conventional-commits form the repository's history already
     uses — read `git log --format=%s -20 origin/<base>` and match its types and scopes.
   - **Body:** drawn from the dossiers' `## Outcome` sections and quoted, not re-derived. What
     changed and why (`plan.md` and `implement.md`); each acceptance criterion from `init.md` and
     how it was met, as `qc.md`'s clear round settled it; the verdict it goes out on, quoted with
     its round number; the documentation pages the change touches — under `$DOCS`, and any other
     page `qc.md`'s documentation check named — so a reviewer reads them as part of the change; and
     the line `Closes #<N>`.

   <!-- rule: close-05 -->
   Check for a pull request template in the repository every time, never from memory: if the
   project has one, follow it, filling its sections from the same outcomes.

   Write the body to a file outside the working tree (`mktemp`), so the tree stays clean, and open
   the pull request with
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" pr create <title> <body-file> <branch> "$BASE"`.
   When the engineer asks for a draft, put `--draft` before the title; otherwise the pull request
   opens ready for review.
   It prints `{number, html_url}`; those are what step 6 records. A non-zero exit is a stop: report
   its one line, and nothing below runs.

6. **Record it.** Write `.codeo/done/<N>/close.md`'s (`.codeo/<N>/close.md` in step 1's older-plugin row, which step 4 then moves) `## Outcome` under `### Round <n> — pull request opened` —
   `### Round 1` when the outcome is empty, otherwise the next after the highest `### Round`
   already there: the pull request's number and URL as the
   response printed them (on a first open resumed, from step 1's lookup), not reconstructed; the `qc.md` round and verdict it went out on; any
   override from step 2, verbatim; and the date. When `## Outcome` already holds a round — a
   conflict send-back from step 3 before the pull request was ever opened — this record goes in as
   the next `### Round <n>` beneath it, never above it or in place of it. A return from review
   likewise adds the next `### Round <n>` beneath the last, saying which review round it answers
   and which `qc.md` round cleared it.
   In the `— pull request opened` round, the date is the round's first line, beneath the heading,
   and the pull request is the line `#<number> <html_url>`, from the two fields `pr create`
   printed (or step 1's lookup, on a first open resumed). It writes no send-back parenthesis, even
   after a `— conflicts with <base>` round from before the pull request existed.
   A return from review is headed `### Round <n> — pull request updated`, with the date as its
   first line and, on the next line, `(send-back from close.md round <m>)` naming the review round
   it answers. So
   `— pull request opened` heads exactly one round, and a re-run that finds a
   `— pull request updated` round after the latest review round adds no second one.

   **Move the card** — with a board — `bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh" set <N> "$IN_REVIEW" --from "$IN_PROGRESS,$IN_REVIEW"`,
   once the pull request is open; on a return from review the same call puts it back, since the
   send-back moved it to `$IN_PROGRESS`. Exit 3 (`board: not configured`) skips it. The card is
   handled as the preamble says: never a gate on the pull request or the dossier.

   Append one `## Log` line: the date, what this invocation did, the board result, then ` · cost: `
   with what `bash "${CLAUDE_PLUGIN_ROOT}/scripts/usage.sh" close` prints.
   Take this invocation's one clock snapshot right before it: the snapshot goes to `${TMPDIR:-/tmp}/codeo-clock-<N>-close.json` (<N> is the issue number the lock names; shell variables do not survive between Bash calls, so every call names this path itself):
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" snap close >"${TMPDIR:-/tmp}/codeo-clock-<N>-close.json"`, and append the output of
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" log "${TMPDIR:-/tmp}/codeo-clock-<N>-close.json"` right after the cost, so the line reads
   `… · cost: <usage.sh output> · time: …`; step 8 says what to write when `clock.sh` cannot run.

7. **Commit and push.** One commit carrying `.codeo/done/<N>/close.md`, staged by name — and, on a
   return from review or a pull request opened on the live dossier, the rename `archive.sh` staged at
   step 4 with it, since a first open archived and pushed it already — with the subject
   `docs(codeo): close dossier for #<N> — PR #<pr>` (`— round <n>` on a return from review, and
   only then: a first open resumed keeps the `— PR #<pr>` subject;
   `${CLAUDE_PLUGIN_ROOT}/docs/dossier.md → Durability`). Then `git push`; the open pull request
   picks it up. A failed push is reported loudly and the commit kept: the pull request does not
   carry the record until it lands, and step 9's first check pushes it on the next invocation. On
   a return from review — a review round in `close.md`, not a first open resumed — also leave one
   comment on the pull request, only once the push has landed (after a failed push, step 9 posts
   it when its first check pushes the `— round <n>` commit; a re-run into Phase 2 never skips it) —
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" pr comment <PR> <body-file>` — listing,
   for each review point, what changed, quoted from `implement.md`'s latest round, so the reviewer
   does not have to diff to find out. The body file is a `mktemp` file outside the working tree,
   as at step 5, so the tree stays clean for the next invocation's step 3.

8. **Hand the pull request to the engineer, and keep the lock.** Report its URL and say plainly
   that the workflow stays open until it merges, that merging is the engineer's, and that running
   `/codeo:close` again afterwards — in this checkout, or any checkout holding the lock — finishes
   it. When `$GATE_MODE` is `local`, also tell the engineer that applying the `$GATE_LABEL` label
   (or running `codeo gate queue <PR#>`) queues the pull request for local `codeo gate` (this skill
   never applies `$GATE_LABEL` and never merges the PR itself), and that running `/codeo:close`
   afterwards finishes cleanup once merged or routes a gate failure back to `/codeo:implement`. Every exit of this skill ends with the closing block
   (`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block`) for the exit taken, and immediately above every
   one of them prints the output of `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" table "${TMPDIR:-/tmp}/codeo-clock-<N>-close.json"`, which is empty unless `clock.chat` is `step`; when it is not empty, copy it into your own message text (not left in the tool output, which the chat collapses) (the same snapshot the exit's Log line used, taken right before that line, above the closing block), or, when `clock.sh` could not run or stopped on an invalid `clock.*` value, `clock: unavailable — <the one line it printed>` in its place (the line names the key, so an invalid `clock.*` value is shown there); a Log line written then still ends with its time part, because `snap` and `log` read no setting, and ` · time: unavailable`, never an estimate, only when `snap` or `log` itself failed. Then `rm -f "${TMPDIR:-/tmp}/codeo-clock-<N>-close.json"`. Exits that write no time part and print no tables, and take no snapshot: a role-guard or lock stop. Its question stop and overlap stop write the Log line as at step 6, with the time part, and print the compact table only when `clock.chat` is `step`. Here: the goal is
   the merged pull request; the steps are to review and merge it (or queue it with `$GATE_LABEL` / `codeo gate queue <PR#>` when `$GATE_MODE` is `local`), then run `/codeo:close` again.

   **Offer a background watch** rather than only ending the turn: the Monitor tool on an
   until-loop. When `$GATE_MODE` is `local`, poll `pr gate-status` so the session wakes on either a
   merge/close or a `<!-- codeo-gate -->` failure comment for the current head:

   ```bash
   until bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" pr gate-status <PR> "$GATE_LABEL" | jq -e '.state != "open" or .status == "failed"' >/dev/null; do sleep 60; done
   ```

   Otherwise (`$GATE_MODE` is `github` or unset), poll `pr list-for-branch`:

   ```bash
   until bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" pr list-for-branch <branch> | jq -e '.state != "open" or .review_decision == "APPROVED"' >/dev/null; do sleep 60; done
   ```

   which costs nothing while it waits and notifies the session when it ends. It ends on an approval
   as well as on a merge or a close, so a lease still held is released the moment review is done,
   not whenever someone next runs this skill. When it fires, continue from step 0; after an
   approval with no merge yet, step 10 runs and the watch is offered again for the merge only —
   this condition would fire at once on the approval it already saw:

   ```bash
   until bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" pr list-for-branch <branch> | jq -e '.state != "open"' >/dev/null; do sleep 60; done
   ```

   When the lock's `host` is `web`, the watch is unavailable — background work does not survive the
   hosted session being reclaimed — so say that instead, and offer only running `/codeo:close`
   again to check on the pull request.

## Phase 2 — waiting on the engineer

9. **Report where the pull request stands.** First, step 3's tree and upstream checks, before
   anything else here: anything `git status --porcelain` prints — a staged, uncommitted rename
   included — is step 3's stop. Then `git fetch origin`, and against the upstream: commits ahead
   mean an earlier push never landed — `git push` them only when each is this skill's own, as at
   step 3 (a `docs(codeo): close dossier for #<N>` commit touching only `.codeo/`, or step 9's
   base-branch merge); any other commit ahead is work `/codeo:qc` never judged: name it, stop, and
   route to `/codeo:qc`. When that push carries a `— round <n>` commit, post step 7's review-return
   comment now, on the pull request. Behind and not ahead means an *Update branch* merge GitHub
   made — `git pull --ff-only`, and nothing more; ahead and behind both is a stop. Steps 10 and 11
   then never act on a stale tip. Then `review_decision` from step 1's lookup; and whether it can
   merge, from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" pr view <PR>`, which prints
   `mergeable` and `mergeStateStatus`. When `$GATE_MODE` is `local`, inspect the local gate state
   with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" pr gate-status <PR> "$GATE_LABEL"` (plain
   REST: returns `queued`, `status`, `failed_gate`, `comment_kind`, `stale`, `comment_url` and
   `comment_body`) instead of treating absent GitHub Actions check runs (`pr checks` /
   `ci.requiredChecks`) as missing required checks: report whether the PR carries `$GATE_LABEL` and
   the latest `<!-- codeo-gate -->` state — `queued (<label>)`, `not queued (no <label> label)`,
   `re-validating (head/base moved)`, `validated`, or `gate failed (<failed_gate>)` (noting any
   failure with `stale: true` as superseded by a newer push so an older failure never triggers a
   false send-back). When `$GATE_MODE` is not `local`, read the state of its checks from
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" pr checks <PR>`, which prints the head commit's
   check runs as one array, each with its `name`, `status` and `conclusion`. When the config lists
   the checks the base branch requires — `bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '.ci.requiredChecks[]?'`, one
   per line, exit 1 when none are listed — report each of those by name first, and a required
   check with no run as missing; with none listed, report every run. Required checks are matched
   against check runs only, so one the base branch requires as a legacy commit status has no run
   here and reads as missing: say it may be a commit status, not that it failed. `mergeable` is
   `null` while GitHub is still working it out: say so, and read it again on the next invocation
   rather than waiting here. Until a send-back at step 11, this phase writes nothing to `close.md`
   — a dossier commit now would be a push onto a review in progress — and nothing in this step
   changes anything, except the first checks above and the three cases below.
   <!-- rule: close-18 -->
   - **A moved base** — QC graded this branch against the base as it stood then, so on every pass
     of step 9, after the pull above and whether or not the branch is `BEHIND`, run
     `bash "${CLAUDE_PLUGIN_ROOT}/scripts/base-moved.sh" <N>`, which prints every file this branch
     changed that the base changed since QC graded it. It holds after an *Update branch* merge
     too, since it compares the base commit the graded tree contains (`git merge-base <sha> HEAD`) with
     `origin/<base>` and the branch's own changes.
     Its stdout carries only paths, one per line; the exit-1 and exit-4 lines are on stderr. Act
     on its exit:
     - Exit 0, nothing moved under a graded file: carry on to the `BEHIND` handling below.
     - Exit 4, the last QC round has no `Graded base:` line: carry on exactly as for exit 0, and
       tell the engineer in one line that the QC round predates `Graded base:`, so the moved base
       could not be compared.
     - Exit 3, paths printed: merge nothing. Name each printed path, and say QC graded those
       files before the base changed them. This is a send-back to `/codeo:implement`, made at
       step 11 as a `— base moved` round — `/codeo:qc` reads `.codeo/<N>/` only, and the dossier
       is archived under `.codeo/done/<N>/` while the pull request is open. `/codeo:implement`
       merges the base (its step 2a) and re-checks the named files, then `/codeo:qc` grades the
       merged tree and its new round's `Graded base:` replaces the old one; then close again.
     - Exit 1, anything else: stop, quoting the stderr line, then name the way on. When the line says
       the sha is not a commit, run `git fetch --unshallow` (a shallow clone) or
       `git fetch origin` and run the step again; still failing, run `/codeo:qc` again, which records a new `Graded base:`.
   - **`BEHIND`** — the base branch moved since the last push, and where it requires branches to
     be up to date, that blocks the merge. Bringing the branch up to date is mechanical when the
     merge is clean, so it happens here, on the clean, up-to-date tree the first checks left, and
     only after the moved-base check above came back exit 0 or 4. If the pull above already
     brought in the engineer's *Update branch* merge, it is done. Otherwise run
     `git merge-tree --write-tree --name-only origin/<base> HEAD` as at step 3; exit 1 is a
     conflict, which goes to step 11 like `CONFLICTING` and is never resolved here. On exit 0,
     `git merge --no-edit origin/<base>` and `git push`, which runs the checks again.
   - **`CONFLICTING`** — a parallel workflow merged first. It is a send-back exactly like step 3's,
     made at step 11.

   Then step 11 when the review asked for changes, the branch conflicts, the moved-base check
   printed paths, or (`$GATE_MODE` is `local`) `pr gate-status` reports `status == "failed"` for the
   current PR head (`stale: false`), otherwise step 10 when the review approved. Otherwise stop here, and offer step 8's watch again — under `local`, the `pr gate-status` watch; otherwise, after an approval, the
   merge-only one, which ends on `.state != "open"` alone (on a `web` host, only running
   `/codeo:close` again, as step 8 says).

10. **Approved? Release the environment if it is still held.** This runs with `$ENV_RESOURCE`
    set and `review_decision` `APPROVED`. `/codeo:qc` releases the environment at its clear verdict, so
    usually nothing is held; the release lines it wrote into `qc.md` are information, not the
    answer, and this skill never writes them back. The answer is origin's:
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" lease list`. When it still shows this issue
    holding `$ENV_RESOURCE` — a qc release that failed, or a later round that took it again —
    release it with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" lease release "$ENV_RESOURCE" <N>`,
    which runs the project's revoke hook as well. Not held, there is nothing to release: say so,
    and leave no comment. Without `$ENV_RESOURCE` this step does nothing.

    In a hosted web session the lease verbs are refused until the override recorded at step 0 (lock.sh verify --override) is in init.md.
    <!-- rule: close-06 -->
    Record the release in a PR comment, never a commit: a push after approval is noise on a
    finished review, and it runs the checks again for nothing. The comment
    (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" pr comment <PR> <body-file>`, the body a
    `mktemp` file outside the working tree) quotes the script's output and says who is waiting for
    the environment — the waiting rows of the same `lease list` — since the first of them can now
    proceed; the report says the same. A release that fails is reported with its one line and
    never retried in a loop: step 14 releases everything this issue holds at the merge. A later
    review round that needs the environment again takes it again, behind whoever is waiting
    (`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Parallel workflows`).

11. **Review asked for changes, the branch conflicts with `<base>`, the base moved, or local `codeo gate` failed?** When
    `review_decision` is `CHANGES_REQUESTED`, when the engineer says review feedback needs acting
    on, when step 9 found a conflict, when step 9's moved-base check printed paths, or when
    `$GATE_MODE` is `local` and `pr gate-status` reported `status == "failed"` (`stale: false`, a
    `<!-- codeo-gate -->` failure comment on the current PR head — never `<!-- codeo-gate:moved -->`
    or a proof comment), this is a send-back to `/codeo:implement`, under the same rule as
    `/codeo:qc`'s: name what must change and stop; **never start the fixing** — not a one-line
    fix, not a suggested patch.
    - Collect the feedback verbatim: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" pr reviews <PR>`
      and `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" pr comments <PR>` for the review
      verdicts and the conversation, and
      `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" pr review-comments <PR>` for the inline
      comments, each with its `html_url`. For a conflict, collect the files and the changes on
      `<base>` that touched them instead, as at step 3. For a moved base, the paths `base-moved.sh` printed.
      For a local gate failure, quote the failed gate name (`failed_gate`), the comment link
      (`comment_url`), and the log tail from `comment_body` verbatim.
      The round has no review points, so the paths (or gate failure details) stand in for them. When review feedback and a moved base arrive in the same pass,
      the round is headed `— review feedback` and lists the moved paths after the review's points under the words `Base moved under graded files:`; one round, one send-back.
    - Un-archive first, so a refusal writes no round: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/archive.sh" --undo <N>`. A refusal from it is a stop, reported as at step 4. The dossier's place is what tells every
      later invocation that review work is in flight (step 1's table), and a live dossier keeps the
      `qc-verdict` check failing until step 4 archives it again — staged on this return path and
      committed with step 7's record, or committed alone and pushed when step 3 sent back a first open
      that had no pull request yet.
    - Add `### Round <n> — review feedback` (or `### Round <n> — conflicts with <base>`, `### Round <n> — base moved`, or `### Round <n> — gate failure`) to
      `close.md`'s `## Outcome` — the next round after the highest `### Round` already there —
      with the date as its first line; then each point verbatim with its link (or each file with
      its log, each path `base-moved.sh` printed, or the failed gate, comment URL and log tail); then the line `qc round at review: <k>`, where `<k>` is the number of the latest
      `### Round` in `qc.md`'s `## Outcome` now, which step 2 compares the next clear round
      against. This round is what `/codeo:implement` reads after the send-back.
    - Move the card back, with a board:
      `bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh" set <N> "$IN_PROGRESS" --from "$IN_REVIEW,$IN_PROGRESS"`, handled as the
      preamble says (exit 4 is `board: skipped — #<N> is <current>`); the send-back carries on whatever it prints.
    - Append this invocation's `## Log` line, ending ` · cost: ` with what
      `bash "${CLAUDE_PLUGIN_ROOT}/scripts/usage.sh" close` prints.
      Take this invocation's one clock snapshot right before it: the snapshot goes to `${TMPDIR:-/tmp}/codeo-clock-<N>-close.json` (<N> is the issue number the lock names; shell variables do not survive between Bash calls, so every call names this path itself):
      `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" snap close >"${TMPDIR:-/tmp}/codeo-clock-<N>-close.json"`, and append the output of
      `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" log "${TMPDIR:-/tmp}/codeo-clock-<N>-close.json"` right after the cost, so the line reads
      `… · cost: <usage.sh output> · time: …`; step 8 says what to write when `clock.sh` cannot run.
      Commit, staged by name — the
      rename `archive.sh` staged, and `.codeo/<N>/close.md` — with the subject
      `docs(codeo): close dossier for #<N> — review feedback` (or `— conflicts with <base>`), and
      push; a moved base's subject is `docs(codeo): close dossier for #<N> — base moved`, and a local
      gate failure's subject is `docs(codeo): close dossier for #<N> — gate failure`. A failed push is reported loudly and the commit kept, and there is no hand-off until
      it lands: `/codeo:implement` reads the round from origin. Say what failed, and that the
      round reaches `/codeo:implement` once `git push` from this checkout succeeds.
    - Hand off to `/codeo:implement` and stop. It works the feedback (for a moved base, it merges
      the base at its step 2a and re-checks each named file against the plan), `/codeo:qc` runs its whole
      pass again, and this skill comes back through Phase 1's return path
      (`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → A send-back`). End with the closing block: the
      goal is the requested changes, then `/codeo:implement`, `/codeo:qc`, `/codeo:close`.

## Phase 3 — merged: verify and clean up

12. **Prove the merge before deleting anything.** All of these, from the tools' output in this
    invocation:
    - `state` is `closed` with `merged_at` set, and `base_ref` is `$BASE` (step 1's lookup).
    - `git fetch origin`. If the local tip is behind `origin/<branch>` — `HEAD` is an ancestor of
      it and not equal to it, an *Update branch* merge GitHub made after the last push — run
      `git pull --ff-only` first, so the local branch carries that merge commit too. Then the
      local branch tip equals the pull request's `head_sha` (`git rev-parse <branch>`), and
      `git status --porcelain` prints nothing. A local commit the pull request never had is
      unmerged work: stop and ask.
    - `git merge-base --is-ancestor <merge_commit_sha> origin/<base>`: the base branch has the
      merge. No branch is switched and nothing is checked out.

    <!-- rule: close-07 -->
    A squash or a rebase merge leaves the branch's own commits out of the base branch's history,
    so git's ancestry check cannot tell a squashed branch from an unmerged one: the proof is
    GitHub's `state` and `merged_at` plus the tip match. That is what makes deleting the branch
    below safe; never delete on less. Any of these failing is a stop: name which, and nothing below
    runs.

13. **Check what the merge should have done**, and report anything that did not happen — it is
    evidence, never a blocker:
    - The issue closed: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" issue view <N>`, checking
      `state` and `closed_at`. If `Closes #<N>` did not close it, say so and offer to close it —
      the work has landed — but don't on your own. Until it is closed the card stays at In review,
      since Done waits on the closed issue; say so in the report and in step 15's comment.
    - The base branch carries the archive, not a live dossier:
      `git ls-tree -d --name-only origin/<base> .codeo/<N>` prints nothing. If it prints the
      directory, the merge bypassed the `qc-verdict` check: report it loudly — the base branch now
      carries a live `.codeo/<N>/`, and every later pull request's `qc-verdict` check fails closed
      until a pull request of its own archives it. This skill does not commit to the base branch
      to fix it; it names the problem for the engineer.
    - The card is Done, with a board, once the issue is verified closed:
      `bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh" set <N> "$DONE"`. The board's own automation
      may have moved it already, and a `→` line from Done to Done is fine. Its `→` line(s) go into
      step 15's comment with `board: <status> on #<n>…`, or `board: failed — <reason>` with `#<N>`
      to move by hand; with no board, the comment says `board: not configured`.
    <!-- point: close/ci-publish-check -->
    - What CI did for the merge commit:
      `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" close ci-publish-check`: on exit 0, the
      printed text names what to look at for `<merge_commit_sha>` — relay it, and read only what
      it names, never running a command it prints that writes anything — often a workflow run, read with
      `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" run list <workflow-file> <merge_commit_sha>`,
      which prints each run's `status`, `conclusion` and `html_url` — and report what it shows,
      still running with its URL, failed loudly. When `run list` prints nothing, report it as
      no run found for the merge commit — the workflow was not triggered, or is not configured
      for that branch — a finding, not a blocker; on exit 3, there is no such check, and the report
      says nothing about CI; on exit 1, 2 or 4, report the one `codeo:` line it printed and carry
      on. Whatever it shows is reported, never a blocker.

13a. **Offer a wiki refresh** — only when the project publishes one, and never a blocker.
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" settings` must print `publish=true`; a failure
    there is one `codeo:` line, and on to step 14. Then
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" touched <PR>`, with `<PR>` the merged pull
    request's number from step 1's lookup: exit 1, say nothing and go on; exit 2, one `codeo:`
    line and go on; exit 0, ask in one message: "The merged change touched the docs. Refresh the
    wiki? (it takes a few minutes; a first publish is better run with `/codeo:wiki`)". On a yes,
    read `${CLAUDE_PLUGIN_ROOT}/skills/wiki/SKILL.md` and follow its workflow preamble except its role check, and steps 1-9, in place: this skill's own role guard has already passed, so the wiki skill's `wiki/role-guard` point is not fetched or run from here (`/codeo:wiki` run by hand keeps its home-only role check). Also EXCEPT the closing block at the end of its step 9: this skill's own step 17 block replaces it, and no closing block is printed mid-close. The refresh runs before step 14's lease release and holds any lease and the lock for its duration (up to `review.agy.timeout` + 30 s plus the engineer's review of the diff), so a first publish is better run with `/codeo:wiki`. The wiki skill's failure lines take the retry suffix ` — run /codeo:wiki from the home checkout to retry` here, since `/codeo:wiki` is refused in this checkout. A no, or no answer, runs nothing
    and prints one line: `codeo: wiki not refreshed — run /codeo:wiki when you want it`.
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" clean <clone>`,
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" clean <stage>`,
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" clean <scratch>` and, when the wiki skill's step 6 made one,
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" clean <fresh>` (one call per
    directory the step made, each its own `mktemp -d` under `$TMPDIR`) run on every exit of this step; it never keeps the lock, and a
    failure never changes whether step 16 runs. The wiki skill's exit 22 (`wiki.sh fingerprint-check`: agy changed something outside its scratch copy)
    is such a failure: its one `codeo:` line, nothing published, and the close goes on. A re-run of `/codeo:close` after step 16 kept the
    lock goes through 13a again and asks again: a yes is a refresh, a no costs one line.

    <!-- rule: close-19 -->
    A failure of the wiki step, whatever its cause (agy not installed, signed out, timed out, a
    refused input, no wiki repository, a refused push, a declined offer), is one `codeo:` line and
    the close goes on; nothing in step 13a can keep the lock, skip a release or stop step 14 or 16.

14. **Release what the workflow holds, then confirm and delete the branch.**
    - `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" lease release-all <N>` — every lease this
      issue holds and every wait it still has queued: the environment, when neither qc nor the
      approval released it, and any other resource `/codeo:plan` took. A finished workflow keeps
      nothing. Quote what it prints, then confirm with
      `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" lease list` that nothing is left under `#<N>`.
      A release that fails is reported with its line and not retried in a loop; the rest of the
      phase still runs, and step 16 keeps the lock. `release-all` exiting 1 left a lease held by another checkout:
      name that holder from the line it printed, report it, and keep the lock as for any failed
      release; the lease is never stolen here.

    <!-- rule: close-08 -->
    - Deleting the branch is the one destructive thing this skill does, so show the evidence from
      step 12 and ask once, in the conversation — a pick-one, delete or keep, recorded in step 15's
      comment. On a yes, delete the remote branch only if it still exists, since the repository may
      delete merged branches itself: `git ls-remote --exit-code --heads origin <branch>`, and on
      exit 0 `git push origin --delete <branch>`; exit 2 means it is already gone, and the report
      says so. Never the base branch, and never a force-push. A refusal by a repository rule — git's
      stderr names `Repository rule violations`, `GH013` or `protected branch` — is not a failed deletion:
      origin's ruleset protects the branch prefixes codeo cuts (`chore/**` and one per `labelTypes` value: `feat/**`, `fix/**` and `docs/**` by default) from everyone but a repository admin, so the refusal is
      expected unless the closer is an admin: an admin's `always` bypass lets the deletion succeed, and then there is no refusal to report. Report that origin's ruleset keeps <branch>; a repository admin deletes it with `git push origin --delete <branch>`
      — print that exact command with the branch filled in — record it in step 15's comment, and carry on: step 16 releases the lock.
      Any other failure is reported with what git printed, and step 16 keeps the lock. The local branch stays in this checkout;
      step 17 says what is left of it.

    Declined, the branch is kept and the rest still runs; say so.

15. **Record it on the merged pull request.**
    <!-- rule: close-09 -->
    Nothing is committed to the base branch after the merge — the dossier reached it archived,
    with the merge — so this phase's record is one PR comment, not a dossier edit:
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" pr comment <PR> <body-file>`, the body a
    `mktemp` file outside the working tree. It carries the merge commit and time, each check from
    steps 12 and 13 with its result, the board line, what was released (`release-all`'s output),
    what was deleted and what kept — with the engineer's answer at step 14, and a ruleset refusal with the admin's delete command — and one line ending
    ` · cost: ` with what `bash "${CLAUDE_PLUGIN_ROOT}/scripts/usage.sh" close` prints.
    Take this invocation's one clock snapshot right before that line: the snapshot goes to `${TMPDIR:-/tmp}/codeo-clock-<N>-close.json` (<N> is the issue number the lock names; shell variables do not survive between Bash calls, so every call names this path itself):
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" snap close >"${TMPDIR:-/tmp}/codeo-clock-<N>-close.json"`, and append the output of
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" log "${TMPDIR:-/tmp}/codeo-clock-<N>-close.json"` right after the cost, so the line reads
    `… · cost: <usage.sh output> · time: …`. A comment
    that fails to post is reported loudly, with its body in the report, so the engineer can post it
    by hand. A re-run after step 16 kept the lock asks step 14's question again and posts a new
    comment: the earlier comment stands, and the new one records only what is new — the release or
    deletion that failed before, and how it went this time.

    <!-- rule: close-20 -->
    The workflow ends here, so post its total, once: one Bash command that builds the body and posts it, because shell variables do not survive between Bash calls:
    `BODY=$(mktemp) && bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" run <N> --state merged --comment >"$BODY" && if [[ -s "$BODY" ]]; then bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" issue comment <N> "$BODY"; fi; rm -f "$BODY"`. The `mktemp` file is outside the working tree and is removed whether or not the post succeeded. A skipped post under `clock.comment: off` is not a failure: the body is empty, nothing is posted and the close carries on.
    Then print the output of `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" run <N> --state merged --chat` in your own message text, which is empty when `clock.chat` is `off`; the workflow summary is printed immediately above the closing block, after the step table. A failed `run` is reported with its one line and never stops the close. Nothing is committed after the merge, so the
    total reads the Log lines of the archived dossier, `.codeo/done/<N>/close.md`, and this phase is
    recorded only on its own PR comment line above. A re-run that reaches this point again posts a new
    comment that carries the steps as they now stand: the earlier comment stands, and
    `clock.sh compare` reads the newest.
    <!-- rule: close-21 -->
    A failed `run` or post is reported loudly, with the body (or the error) in the report so the engineer can
    post it by hand, and never stops the close, skips a release or keeps the lock.

16. **Release the lock.**
    <!-- rule: close-10 -->
    Delete `.codeo/active` — last, so a failure anywhere above leaves the workflow intact and
    re-invokable rather than orphaned with no lock. Do it with the live-signal clear, the
    branch sweep and the claim release in one command,
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/live.sh" clear; bash "${CLAUDE_PLUGIN_ROOT}/scripts/live.sh" sweep; bash "${CLAUDE_PLUGIN_ROOT}/scripts/claim.sh" --release <N> . <branch>; rm -f .codeo/active`, where `<branch>` is
    the lock's `branch:` line, read before this step deletes it:
    `clear` and `sweep` need the lock to name the issue, and a separate call would let the next
    hook publish the signal again. A `clear` that cannot reach origin prints one `live:` line and changes
    nothing; the signal then expires (`docs/handoff.md`). `sweep` deletes the caller's own
    `codeo-live/<issue>/<login>/*` web signal branches on origin, never another login's; it does nothing in a hosted web session, which
    cannot delete a branch, and when it fails it prints one `live:` line and the lock still
    goes, as with `clear`. `--release` deletes the issue's `codeo-claim/<N>` branch on origin and
    prints `released` or `has no claim`; a claim naming another branch is left in place and the close goes on; in a hosted web session it deletes nothing and prints
    `claim: a hosted session cannot delete branches — delete codeo-claim/<N> on origin by hand`.
    A failed `--release` (exit 1) prints git's message and the lock still goes, as with `clear` and
    `sweep`: say what failed; step 17 names the claim branch as a leftover. A ruleset refusal of the branch deletion does not keep it: the admin command is reported and the lock goes. When a release, any other failed branch deletion or a
    push failed above, keep it: say what failed, and that running `/codeo:close` again in this
    checkout finishes the close.

17. **Report** how the close ended: finished when step 16 deleted `.codeo/active`, lock kept when it did not. Read the lock's `host` line, and its `volume:`, `sandbox:` or
    `session:` line, before step 16 deletes it. When step 16 deleted `.codeo/active`, fetch the
    project's host workflow, relay it, then the nothing-is-lost sentence and the `/codeo:triage`
    suggestion below. When it kept the lock, skip that fetch and say nothing of the checkout or
    of `/codeo:triage`: the checkout still holds the lock, and the first step is `/codeo:close`
    again. After a ruleset refusal at step 14 the branch stays on `origin`, and its admin delete command is part of what the engineer is told to run: the close is not reported as leaving nothing behind.
    <!-- point: close/host-workflow -->
    Fetch the project's host workflow with
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" close host-workflow`: on exit 0, relay the
    printed text to the engineer as what they do next with this checkout, filling in the lock's
    `volume:`, `sandbox:` or `session:` line where it asks — it is theirs to run, never this skill's; on exit 3, the default below, by the lock's host;
    on exit 1, 2 or 4, report the one `codeo:` line it printed and use the default.
    - **`host: web`** — no checkout to remove: the hosted session is done once the engineer closes it.
    - **`host: container`** — the checkout is a container, which this skill cannot remove from
      inside it. Name the lock's `volume:` or `sandbox:` line: either identifies what the host
      removes. Say that the removal is done with commands that run on the host, not inside this
      container, and that the engineer runs `git status` in that clone first: unpushed work is
      lost with the volume.
    - **`host: local`** — no checkout to remove: the checkout is the engineer's own, the local branch
      still in it, theirs to delete or keep.

    A hosted web session cannot delete a branch. For `host: web`, and for any lock when
    `CLAUDE_CODE_REMOTE` is `true`, step 16's `sweep` did nothing, so a `codeo-live/<issue>/<login>/<machine>`
    live-signal branch stays on `origin` only when a beat pushed one. On the finished exit, whatever the
    host workflow printed, read `origin` with the lock's issue filled in:
    `git ls-remote --heads origin 'codeo-live/<issue>/*'`. Each line it prints is `<sha>`, a tab, then
    `refs/heads/<branch>`; drop the `refs/heads/` prefix first. For each name that is
    `codeo-live/<issue>/` followed by two segments (`<login>/<machine>`), each made only of
    letters, digits, `.`, `_` or `-`, say it stays on `origin`. A branch with a login segment is the caller's own only when that
    segment is the caller's login (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" user login`, run through the label rule: any character outside letters, digits, `.`, `_` and `-` becomes `-`, and case is kept, so `Alice` stays `Alice`); print
    one `git push origin --delete <branch>` per such branch that passes, with that exact name, run outside the hosted session.
    A branch of another login is that login's own to delete: say it stays on `origin`, name its login, and print no delete command for it. When it prints
    none, say no live-signal branch is on `origin`; for a printed name that is outside that set,
    print no command for it and say it was skipped, and if every printed name was skipped say a live-signal branch
    with an unexpected name is on `origin` and to look at it by hand. A branch with one segment after the issue (`codeo-live/<issue>/<machine>`) is left alone by every script; delete it by hand if wanted. When the read fails, say so and give the fallback: the
    machine label is saved in `<git dir>/codeo-live-machine` (`git rev-parse --git-path codeo-live-machine`;
    `CODEO_MACHINE` wins when set), and the command is `git push origin --delete codeo-live/<issue>/<login>/<machine>` with the caller's login.
    `/codeo:cleanup` prints it with the branch's exact name once the issue is finished.
    When step 16's `--release` printed its `a hosted session cannot delete branches` line, or exited 1, `codeo-claim/<N>` stays on `origin`
    too: print `git push origin --delete codeo-claim/<N>` with the issue number filled in, that exact
    name and no other, run outside the hosted session, and say a claim branch is still on `origin`
    until it is.
    When the read printed a branch, or a claim branch stays on `origin`, never describe such a close as leaving nothing behind.

    On the finished exit only: everything the workflow committed is merged or on origin; anything
    left uncommitted or unpushed in the checkout is not, which is why the host workflow's clean-up
    asks for `git status` first. Suggest `/codeo:triage`: the moment a dossier is archived is when what it noticed but did
    not file is easiest to lose. `superpowers:verification-before-completion` applies to every claim: each
    comes from a tool's output in this invocation — the merge from `github.sh`, the deletion from
    `git ls-remote`, the leases from `lease list`, the lock from `.codeo/active` being gone — never
    from a step having been attempted. End with the closing block for the exit step 16 took:

    **Closing block — finished:** when step 16 deleted `.codeo/active`. The goal is the loose ends
    found; the first step is `/codeo:triage`, run in the checkout the project's host workflow names
    for it when it names one — this checkout holds no lock any more, and a project's role check may
    refuse the skill here — then the host's checkout clean-up above.

    **Closing block — lock kept:** when step 16 kept `.codeo/active`. The goal is a finished close;
    the first step is `/codeo:close` again, in this checkout, because it holds the lock that run
    needs; the later steps name what failed — the release, a deletion that failed other than by a ruleset refusal (step 14) or the push — and what
    the engineer does about it before or after that run.

## Stash, and closed unmerged

**Putting the environment back.** A stash or an abandon lets go of the shared environment, and the
next holder deploys onto whatever this branch left there. The put-back runs when `$ENV_RESOURCE`
is set and `.codeo/<N>/implement.md` records a `Deployed revision:`; with no `$ENV_RESOURCE`, or no
revision recorded there, this branch never deployed and there is nothing to put back.

When `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" lease list` does not show this issue holding
`$ENV_RESOURCE` — qc released it at the clear verdict, or approval did — take it first:
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" lease take "$ENV_RESOURCE" <N> "put-back"`, behind
any waiter, never with `--override`. A refusal — another holder, a waiter with right of way, a hook,
a stale base — means stop and ask, as a numbered question in `close.md` (step 0): wait, or proceed
without it. Proceeding without it still fetches the put-back below, does only the steps that do not
need the lease, and records every step that needs it as not put back.

On a re-run, when the stash or abandon round already records what the environment carries,
the put-back is done: skip it, and go on to the releases.

What the next deploy cannot repair on its own, and how to restore it to what the base branch
carries, is the project's:
<!-- point: close/put-back -->
fetch it with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" close put-back`: on exit 0, the
printed text is the put-back's steps in order, each marked irreversible or not — do them in that
order, under the rule below; on exit 3, there is no put-back — nothing is restored, so all of it
counts as not put back below: release what is held, and record what the environment carries;
on exit 1, 2 or 4, report the one `codeo:` line it printed and do as on exit 3.

<!-- rule: close-12 -->
Before anything irreversible — a step the put-back marks irreversible, or one that drops data or
destroys something it cannot recreate — **stop and show it to the engineer**, and do only what
they approve. Whatever was not put back is written into `close.md`'s outcome, beneath the stash or
abandon round, with the latest `Deployed revision:` in `implement.md`, so the next holder knows
what the environment is carrying: whatever was not put back is what the next holder's `/codeo:qc`
will name. A workload or resource this branch added is never removed by this skill, put-back or not: the next holder's `/codeo:qc` names it as an
orphan, a non-blocking finding, so it neither fails anyone's checks nor goes unnoticed. Only then
release.

**Stash** parks the work, deliberately and with a reason: the `--stash` argument, or the engineer
saying to park it.
<!-- rule: close-11 -->
Never infer a stash from a failing verdict — a change that isn't ready is a send-back, not a park;
step 2's stop leaves the lease held, the dossier live and the card where it is.

If the dossier is under `.codeo/done/<N>/`, move it back first — `bash "${CLAUDE_PLUGIN_ROOT}/scripts/archive.sh" --undo <N>` —
since parked work is not finished work. A refusal from `archive.sh` is a stop, reported as at step 4. Then add the next round to `close.md`'s `## Outcome` (the
next after the highest `### Round` there, or `### Round 1` when there is none), headed exactly:

<!-- example: stash -->
```markdown
### Round <n> — stashed
```

The heading is exactly that, with no date: the date goes in the first line beneath it and in the
`## Log` line. `claim.sh --stash-live` counts these headings, and `/codeo:init` resumes from them;
a date that breaks the `### Round <n> — ` prefix hides the park from it. Beneath the date, say why the work is
parked and what the next person needs to pick it up. Commit `close.md` (and the rename, when there
was one), staged by name, with the subject `docs(codeo): close dossier for #<N> — stashed`, and
push — a re-run that finds this round already at the tip adds no second one. From that push on,
`claim.sh --stash-live` already reads the stash as live; until the steps below finish, the issue
keeps its assignee and its card is not Ready, and those are what `/codeo:init`'s checks gate a
resume on. Then let go of what a parked workflow must not hold, in this order:

- Put the environment back, as above.
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/intake.sh" lease release-all <N>` — every lease the issue
  holds, the environment's and any other exclusive one, and every wait it still has queued. Quote
  what it prints; a release that fails is reported with its line and not retried in a loop. `release-all` exiting 1 left a lease held by
  another checkout: name that holder from the line it printed, and do not go on to hand the
  workflow back as free; the lease is never stolen here. The steps after it still run, as for any failed
  release, but a stash whose `release-all` exited 1 keeps the lock and ends as interrupted (the closing
  block below), since the lease is still held.
<!-- rule: close-16 -->
- Take the owner from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/lock.sh" owner <N>` and remove that
  login: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" issue assignee-remove <N> <owner>`, so the
  team sees the issue is free. When it prints no owner (a legacy stash), remove the login
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" user whoami` prints, the caller step 0 verified,
  only when step 0's `verify` passed without an override. With an override and no owner, skip the
  call and say so rather than stopping. Never remove a login that was not verified.
- With a board, `bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh" set <N> "$READY" --from "$IN_PROGRESS,$IN_REVIEW,$READY"`, so the board
  shows it free too, and so `/codeo:init`, which starts only a Ready issue, can start it again.
  Handled as the preamble says (exit 4 is `board: skipped — <current>`): a failure is written into `close.md`'s outcome with `#<N>` and the
  status to move it to by hand, and never stops the stash.

Then write beneath the round what the environment is left carrying, when a `Deployed revision:`
was recorded, and append this invocation's `## Log` line — the date, the stash, what was released, the board
result, then ` · cost: ` with what `bash "${CLAUDE_PLUGIN_ROOT}/scripts/usage.sh" close` prints. Take this invocation's
one clock snapshot right before that line: the snapshot goes to `${TMPDIR:-/tmp}/codeo-clock-<N>-close.json` (<N> is the issue number the lock names; shell variables do not survive between Bash calls, so every call names this path itself):
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" snap close >"${TMPDIR:-/tmp}/codeo-clock-<N>-close.json"`, and append the output of
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" log "${TMPDIR:-/tmp}/codeo-clock-<N>-close.json"` right after the cost, as step 6 does. Then commit `close.md`, staged by name, with the same subject, and push. Delete `.codeo/active`
last, with the signal cleared and its web branches swept, in one command:
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/live.sh" clear; bash "${CLAUDE_PLUGIN_ROOT}/scripts/live.sh" sweep; rm -f .codeo/active`.
That command does not run `claim.sh --release`, which step 16's does: a stash does not release the claim, since the
workflow is parked, not finished, and `codeo-claim/<N>` keeps naming the branch `/codeo:init` resumes it on. When the release or a push failed, keep the lock, say what failed, and that running
`/codeo:close --stash` again in this checkout finishes the stash. When the lock is gone, the workflow
has ended: post its total, once, as close-20 says for a merge:
one Bash command, body built and posted together:
`BODY=$(mktemp) && bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" run <N> --state stashed --comment >"$BODY" && if [[ -s "$BODY" ]]; then bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" issue comment <N> "$BODY"; fi; rm -f "$BODY"` (close-21 applies). A skipped post under `clock.comment: off` is not a failure: the body is empty, nothing is posted and the close carries on.
Then print the output of `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" run <N> --state stashed --chat` in your own message text, which is empty when `clock.chat` is `off`; the workflow summary is printed immediately above the closing block, after the step table. A failed `run` is reported with its one line and never stops the close. An interrupted stash posts nothing; the re-run does.
Once the lock is gone, everything
is pushed, so this checkout holds nothing the branch lacks: say what is left of it as step 17
does, by the lock's host, read before the lock goes. Fetch the project's `close/host-workflow` as step 17 does, with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" close host-workflow` and its exits handled the same way, and relay the part that is for this exit. An open pull request stays open; say so. End
with the closing block that matches how the stash ended.

**Closing block — stash interrupted:** `.codeo/active` is kept, because the release or a push
failed. The goal is a finished stash; the first step is `/codeo:close --stash`, run again in this
checkout. Say what failed. Name no other command: the lock is still held, so anything else would
stop at it.

**Closing block — stash completed:** `.codeo/active` is deleted. The goal is resuming the work.
When the board move failed (the failure `close.md`'s outcome records), the first step is to move
`#<N>` to the Ready status (`$READY`) by hand, naming the status the way the failure line does,
and the next is `/codeo:init #<N>`; otherwise the first step is `/codeo:init #<N>`, on any
machine.
Either way, `/codeo:init #<N>` runs in the checkout the project's host workflow names for it when it names one — this checkout holds no lock any more, and a project's role check may refuse the skill here.

**Closed unmerged** is the engineer's decision to read, not this skill's: ask, as a numbered
question in `close.md` (step 0), whether to reopen it (theirs to do on GitHub; running
`/codeo:close` again then finds it open), stash the work, or abandon it. Abandoning adds the next
round to `close.md`'s `## Outcome`, headed exactly:

<!-- example: abandon -->
```markdown
### Round <n> — abandoned
```

with the date and then the reason beneath it, never in the heading — it is the heading
`claim.sh --stash-live` reads, so `/codeo:init` stops an abandoned workflow as abandoned instead of
resuming it. Then everything a stash does, in the same order: the dossier back to `.codeo/<N>/` if
it was archived, committed and pushed with the subject
`docs(codeo): close dossier for #<N> — abandoned`; the environment put back; every lease released;
the assignee removed. Bar the board: an abandoned issue is not Ready, so with a board
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh" set <N> "$BACKLOG" --from "$IN_PROGRESS,$IN_REVIEW,$BACKLOG"` moves its card there, handled
as a stash's is (`board: Backlog on #<n>…`, `board: skipped — <current>` on exit 4, or `board: failed — <reason>` with the card left for
the engineer to move by hand). Then the `## Log` line, with its cost and its time as a stash's has them, and the last commit and push. It deletes
the branch only if the engineer asks, after the
same confirmation as step 14 — what the branch carries shown, and asked once, saying that
deleting an unmerged branch deletes the only copy of its dossier, `close.md` and the abandon round
included — with the same `git ls-remote` check, never the base branch, and never a force-push.
Work that never merged is kept unless someone says otherwise. Then the lock is deleted last,
as a stash does, as step 16 does, with the signal cleared and its web branches swept, and the claim released
(`bash "${CLAUDE_PLUGIN_ROOT}/scripts/claim.sh" --release <N> . <branch>`, in the one command step 16 gives), so the issue can be started afresh; a deletion that failed keeps it (a ruleset refusal, reported with the admin command as in step 14, does not), as
close-10 does on the merge path, and running
`/codeo:close` again finishes the abandon. The claim release is handled as step 16's is: a failed one prints git's message and the lock still goes.

When the lock is gone, the workflow has ended: post its total, once, as a stash does, with
one Bash command, body built and posted together:
`BODY=$(mktemp) && bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" run <N> --state abandoned --comment >"$BODY" && if [[ -s "$BODY" ]]; then bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" issue comment <N> "$BODY"; fi; rm -f "$BODY"` (close-21 applies). A skipped post under `clock.comment: off` is not a failure: the body is empty, nothing is posted and the close carries on.
Then print the output of `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" run <N> --state abandoned --chat` in your own message text, which is empty when `clock.chat` is `off`; the workflow summary is printed immediately above the closing block, after the step table. A failed `run` is reported with its one line and never stops the close. An interrupted abandon posts nothing; the re-run does.
Once the lock is gone, say what is left of the checkout as step 17 does, by the lock's host, read
before the lock goes. With the branch kept, the checkout holds nothing the branch lacks. Fetch the project's `close/host-workflow` as step 17 does, with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" close host-workflow` and its exits handled the same way, and relay the part that is for this exit. When the
engineer had the branch deleted,
the local branch is the only copy of the work and its dossier: say so, and do not call the checkout
safe to remove.
End with the closing block that matches how the abandon ended.

**Closing block — abandon finished:** `.codeo/active` is deleted. With a board the card is at
`$BACKLOG` (or the board move failed: say so, the card is the engineer's to move by hand);
with no board there is no card. The goal is the loose ends found; the first step is
`/codeo:triage`, run in the checkout the project's host workflow names for it when it names one — this checkout holds no lock any more, and a project's role check may refuse the skill here — then the host's checkout clean-up as step 17 relays it, unless the branch was
deleted: the checkout is then
the last copy, the engineer's to keep or to remove knowingly. Name no command that
resumes or stashes this work: an abandoned workflow is not resumed.

**Closing block — abandon interrupted:** `.codeo/active` is kept, because the branch deletion (other than a ruleset refusal, step 14), the
release or a push failed. The goal is a finished abandon; the first step is `/codeo:close`, run
again in this checkout. Say what failed. Name no other command: the lock is still held, so anything
else would stop at it.

<!-- rule: close-13 -->
Never use `superpowers:finishing-a-development-branch`: it looks like this skill's twin and is
not, since it offers to merge locally and to discard work, and re-runs checks `/codeo:qc` already
ran.

## Hand-off

`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md` is the protocol; this is this skill's half of it.

- **Reads** the lock, every dossier file — `qc.md`'s last round above all — and the pull request's
  state, reviews and checks on GitHub.
- **Writes** `.codeo/<N>/close.md` — its questions, its `## Outcome` rounds and one `## Log` line
  per invocation — and the commits carrying it and the archive moves; the clean base-branch merge
  step 9 makes on `BEHIND`, its one commit that is not a dossier commit; the pull request and its
  comments. Nothing else.
- **Deletes** `.codeo/active`; the caller's own `codeo-live/<issue>/<login>/*` live-signal branches on the
  remote, through `live.sh sweep` and without asking, since each holds only an empty signal
  commit and no work; and the issue's `codeo-claim/<N>` branch, through `claim.sh --release` and
  without asking for the same reason, only the one named for this issue and this branch; and the merged branch on the remote — or, on an abandon, the unmerged
  one, only when the engineer asks — and moves the dossier directory in and out of
  `.codeo/done/`. It is the only skill that may do any of these.
- **Releases** every lease the issue holds at every exit — the merge, a stash, an abandon — and
  the environment at approval when it is still held; `/codeo:qc` normally released that already.
  It takes `$ENV_RESOURCE` only for a put-back, when the issue no longer holds it, and releases it
  with the rest. It removes the issue's assignee on a stash or an abandon, after putting the
  environment back.
- **Moves** the issue's board card through `board.sh`, with a board: In review when the pull
  request opens or is readied again, In progress on a send-back, Ready on a stash, Backlog on an
  abandon, Done once the merge is verified. Each move is part of its step, never a gate on it.
- **Runs** `wiki.sh` at step 13a; that step may push to `<repo>.wiki.git`, only on the engineer's publish answer, through `/codeo:wiki`'s steps.
- **Never touches** code, tests, documentation pages, the plan's text, the issue's text, another
  skill's dossier file, or the base branch.
- **Hands off to** `/codeo:implement` when review asks for changes, the branch conflicts with
  the base branch, the base changed files QC graded, or local `codeo gate` failed on the current
  PR head — a send-back; otherwise nobody. The workflow ends when the merged branch is
  cleaned up and the lock released.
- **Spins out subagents** on the configured subagent model (`$SUBAGENT_MODEL`: `models.subagent`,
  sonnet when unset), passed explicitly on every dispatch, and prefers a direct `grep`/`Read` over
  an agent when the target is already known — see
  `${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Spinning out subagents`.

## Non-goals

- Doesn't merge, approve, review, or apply `gate.queueLabel` to the pull request, and doesn't answer review comments on the
  implementer's behalf beyond step 7's summary of what changed.
- Doesn't re-run the build, the suites or the acceptance criteria — that is `/codeo:qc`'s, and
  re-running them here for a friendlier answer would defeat the gate.
- Doesn't fix anything — not a problem found on the way past, not a review comment. Those are
  send-backs.
- Doesn't delete a branch without GitHub's merged state, a tip that matches the pull request's
  head and the engineer's yes — except on an abandon, when the engineer asks in so many words,
  after the same confirmation, and except the caller's own `codeo-live/<issue>/<login>/*` live-signal
  branches and its `codeo-claim/<N>` branch, which step 16's `live.sh sweep` and
  `claim.sh --release` delete without asking: they hold an empty signal commit, never work — and never deletes the base branch, force-pushes, or rewrites history.
- Doesn't edit documentation pages or the wiki's pages: agy writes them, the script mirrors them, and Claude edits nothing there.
- Doesn't commit to the base branch. Its last commit is on the branch, before the merge.
- Doesn't start the next workflow. Releasing the lock is the invitation; `/codeo:init` is still
  the engineer's to run.
- Doesn't remove the checkout it runs in: removing the environment the engineer is looking at is
  theirs to do, and step 17 relays how, from the project's host workflow.
- Doesn't dispatch a workflow (`github.sh workflow dispatch`) or make any write an overlay's text
  prints: what `close/ci-publish-check` and `close/host-workflow` print is relayed and reported,
  never executed.

## Tips

- The pull request body is the last thing most people read about the change, and it is already
  written: the dossiers' outcomes have been accumulating it for four steps. Quote them rather than
  paraphrase them.
- A pull request waiting on review is not a stuck workflow; it is Phase 2. Running this skill again
  to ask "is it merged yet?" is cheap, and exactly what it is for.
- Release the lock last, in every exit. Any other order leaves a failure in which the workflow is
  unreachable and nothing records why.
