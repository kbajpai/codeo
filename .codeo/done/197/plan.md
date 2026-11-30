# Issue #197 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/197 |
| Branch | `feat/197-claim-per-issue-make-shared` |
| Updated | 2026-11-30 |

## Where this stands

Round 1 finished: the plan is approved and saved at `docs/plans/2026-11-30-claim-per-issue-197.md` (unstaged). Next: review and commit it, then `/codeo:implement`.
tracker `.devcontainer/codeo-track.sh`, every skill and overlay that calls them, and the tests and
docs that pin them). Ten questions are open; no draft is written until they are answered.

What the exploration found that shapes the questions:

- A web session's proxy refuses pushes to `refs/codeo/*` (this is why `live.sh` keeps a second
  mechanism under `refs/heads/codeo-live/`), so the per-issue claim ref the issue suggests cannot
  live there if `init` is to keep working in a web session (Q1).
- `overlap.sh` runs `inflight.sh` as `2>/dev/null || true`, and `inflight.sh`'s fetch failure only
  prints a note (`scripts/inflight.sh:86`), so both fail open exactly as the issue says (Q3).
- The tracker is `.devcontainer/codeo-track.sh`, shipped to adopting projects, with a copy under
  `templates/containers/`, bash 3.2 and no `jq`. Its callers are overlays and host scripts that
  discard the exit status on purpose (`|| true`); no skill calls it (Q4-Q6).
- `board.sh set` is called by `init`, `close` (five moves), `triage` (two) and `issue`; every skill
  says a failed move "never gates" its step (Q7-Q9).

## Questions

### Q1 — Where does the per-issue claim live?

**Why it matters:** decides the push in `claim.sh` and whether `init` keeps working in a hosted web
session. The issue offers a create-only per-issue ref pushed in the same atomic push as the branch
(so the second claim of the issue fails whatever the branch is called). `refs/codeo/*` pushes are
refused by a web session's proxy, which `live.sh` already works around with a `refs/heads/` twin.
A claim has to be seen by container and web sessions alike, so one namespace has to serve both.
**Options:**
- **A.** `refs/codeo/claim/<N>`: tidy, invisible in branch lists, but a web session cannot claim at
  all (init would refuse there, or claim without the guard).
- **B.** `refs/heads/codeo-claim/<N>` everywhere: one mechanism, works in a web session; it shows up
  in branch lists, so `inflight.sh`, `cleanup` and `triage` must be taught to ignore it, and a web
  session cannot delete it (the leftover sweep at `close` does, as for live signals). *My
  recommendation.* The ref points at the init commit, so it carries the claimant as its author.
- **C.** A in a container, B in a web session: each side must then check both namespaces.
Whichever you pick, I will verify the atomic two-ref push works through the proxy before relying on it.

**Answer:**
B — `refs/heads/codeo-claim/<N>` everywhere, as recommended. (The engineer, in the conversation: "go with your picks".)

### Q2 — When is the claim released, and what happens to workflows already in flight?

**Why it matters:** a claim that is never released refuses an abandoned issue's fresh start for
ever; one released too early lets a second `init` in. It also decides whether `--resume` creates
the ref for branches pushed before this change.
**Options (my proposal, correct what is wrong):** the claim is kept through a stash (the branch
and its dossier are kept too, and `--resume` continues on them); released when `close` deletes the
branch after the merge, when `close` abandons, and by the leftover sweep. `--resume` on a branch
with no claim ref creates it create-only, and is refused when the ref already names a different
branch, quoting that branch and its owner. A refused claim always names the existing branch and
owner (the issue's requirement), read from the ref's commit and the branch's `init.md`.
Alternative: never auto-release, and have `/codeo:cleanup` print the deletion.

**Answer:**
As proposed: kept through a stash; released at close after the merge, at abandon, and by the leftover sweep; `--resume` creates the ref create-only for older branches and is refused when it names another branch. (The engineer: "go with your picks".)

### Q3 — What does a failed or stale fetch do in `inflight.sh`, and who must refuse?

**Why it matters:** the issue wants `inflight.sh` and `overlap.sh` to exit non-zero and the callers
to refuse or ask. Today `init` step 3, the `plan`, `implement`, `qc` and `close` overlap checks,
and `triage` all read `inflight.sh`; making it exit 1 changes what each does offline.
**Options:** (a) `inflight.sh` exits 1 with one line (`inflight: cannot read origin — <reason>`)
whenever the fetch fails, in every mode; `overlap.sh` passes it through as its own exit 1; `init`
stops, the overlap callers already say "a non-zero exit is a stop to report"; `triage` reports it
once and skips its in-flight classification rather than ending the run. *My recommendation.*
(b) Same, but `triage` also stops. (c) An `--offline` flag for callers that knowingly accept stale
refs; I see no caller that needs it. The `live:` signal fetch is separate and keeps its
`live: unknown` reading.

**Answer:**
(a), as recommended. (The engineer: "go with your picks".)

### Q4 — Which comments count as "the tracker"?

**Why it matters:** the issue says the tracking comment is matched by author and marker, but the
tracker is written by every engineer under their own login, so "the author" is not one login.
**Options:** (a) the marker must start the body and the comment's `author_association` must be
`OWNER`, `MEMBER` or `COLLABORATOR` (anyone who can write to the repo; a drive-by commenter on a
public repo cannot plant a marker). *My recommendation.* (b) the marker starts the body and the
author is whoever wrote the oldest such comment (first one wins). (c) the comment's author must be
the issue's own author or an assignee.
Either way the lookup takes the oldest matching comment, which also settles the "two first
creations" race documented in `docs/home-checkout.md`.

**Answer:**
(a), as recommended. (The engineer: "go with your picks".)

### Q5 — How are two simultaneous tracker `add`s both kept?

**Why it matters:** GitHub's comment API has no compare-and-swap, so the choice sets how strong
"both survive" can be, and whether the row format changes (the format is read by tools projects
already have installed).
**Options:**
- **A.** Read, merge, then re-read just before the `PATCH` and retry the merge when the comment's
  `updated_at` or body changed (bounded retries, then fail loudly). Narrows the window to
  milliseconds but cannot close it. Testable against the stub `gh` by changing the body between the
  two reads. *My recommendation.*
- **B.** One comment per row: no lost update is possible. Changes the format and the `confirm` and
  `mark` logic, and old comments need migrating.
- **C.** A global lock through a git ref (as the leases do). Closes the race but makes a comment
  edit depend on a push, and the tracker has no git dependency today.

**Answer:**
A, as recommended. (The engineer: "go with your picks".)

### Q6 — Do tracker failures block, or only get louder; and does `--yes` pass an unreadable comment?

**Why it matters:** every `add` and `mark` caller deliberately ends in `|| true`, because a failed
record "never fails a creation or a removal" (docs and README say so). The issue says failures
should surface, and `confirm` should refuse when the comment cannot be read; today `--yes` and a
failed read both let it proceed.
**Options:** (a) `add` and `mark` keep exit 3 and never block, but every caller prints the `track:`
line on its own line in its closing message and the overlay text stops saying "carry on whatever
its exit status" without reporting; `confirm` refuses (exit 1) when the comment cannot be read,
and `--yes` does not override that, only a readable comment does. *My recommendation.*
(b) As (a), but `--yes` does override an unreadable comment, because it is the script's caller
saying go ahead. (c) A failed `add` blocks the creation it records.

**Answer:**
(a), as recommended: `--yes` does not override an unreadable comment. (The engineer: "go with your picks".)

### Q7 — What does `board.sh set --from` accept, and which moves carry it?

**Why it matters:** decides the flag's grammar and how many skill texts (and their pinned wording)
change. `status` can be a column name, `unset` or `none`, and `set` writes several synced projects.
**Proposal (correct what is wrong):** `--from <s>[,<s>…]` takes column names or logical keys plus
`unset` and `none`; it is compared with the gate project's current status (what `init` gates on),
and a mismatch refuses the whole `set` with one line, `board.sh: #<N> is <current>, not <from> —
nothing moved`, writing nothing on any project. It stays optional, so `issue` filing is unchanged.
Moves that get it: `init` (from Ready, `none`, `unset` or Backlog only on a resume: In progress),
`close` stash (from In progress, In review), abandon (from In progress, In review), send-back
(from In review), In review (from In progress), triage Ready and Backlog (from Backlog, `unset`,
`none`). `close`'s Done after a verified merge stays unconditional, since the merge is the truth.
The check and the write stay two calls on a board with no lock (Locking the board is out of scope).
**Options:** this proposal; or leave `close`'s moves unconditional and add `--from` to triage and
stash only, as the issue lists.

**Answer:**
The proposal, with `close`'s Done left unconditional. (The engineer: "go with your picks".)

### Q8 — How much does triage re-check before it moves a card?

**Why it matters:** the issue says triage and stash re-check status, assignee and in-flight state
immediately before writing. The status part is `--from`; the others need extra calls in the skill
text.
**Options:** (a) `--from` plus `inflight.sh --tsv` and `github.sh issue view` (assignee) run right
before `set`; if the issue has a branch in flight or an assignee other than nobody, the move is
skipped and the item is reported as "started since the run file was written". *My recommendation.*
(b) `--from` alone: a started card has left Backlog, so the status check already catches it;
simpler, but a stale `unset` card that was started without a board move is missed.

**Answer:**
(a), as recommended. (The engineer: "go with your picks".)

### Q9 — What must `init` do when the board status is `unavailable` in a web session?

**Why it matters:** `init-06` today says to note it in `init.md` and continue as if the check
passed. The issue asks for it to be reported, not silently treated as passing. Changing the rule
changes the inventory pin and the `init` skill text.
**Options:** (a) stop and ask the engineer: continue only on an explicit "yes, the card is Ready"
in so many words, recorded under `## Notes` like an override. *My recommendation.* (b) continue as
today, but put one `Board | unavailable — Ready not verified` row in the Outcome and a line in the
closing block (louder, no stop). (c) Refuse in a web session when a board is configured.

**Answer:**
(a), as recommended. (The engineer: "go with your picks".)

### Q10 — One plan and one pull request, or split?

**Why it matters:** this is a single issue with three parts (claim; fail-closed checks and
tracker; board moves). One footprint touches `skill:init`, `skill:close`, `skill:triage`,
`skill:plan`, `skill:implement`, `skill:qc` and `skill:issue`, whose leases other issues may hold,
and the parts are independent enough to merge separately.
**Options:** (a) one plan, three parts in dependency order (board, then fail-closed, then claim),
one pull request. *My recommendation:* the issue's criteria are one body of work and `/codeo:close`
works per issue. (b) one plan, but the parts land as separate commits grouped for review. (c) split
into follow-up issues now through `/codeo:issue`, with this issue covering the claim only.

**Answer:**
(a), one plan and one pull request, as recommended. (The engineer: "go with your picks".)

## Notes

- My calls, not questions: the assignee is re-read from GitHub immediately before the claim push (not
  taken from step 3's reading) and added right after it, because GitHub cannot add an assignee
  atomically with a push; a failed add keeps its existing `assignee-add failed` note. The
  per-checkout `.codeo/active` gap (C6 in the issue's motivation) is covered by the claim ref, not
  by anything new. Changing the branch naming scheme, a status service and locking the board stay
  out of scope.
- The tracker and its `templates/containers/` copy change together; a changelog fragment
  `changelog.d/197.md` with a `Shared state:` header is a documentation task (new refs).

## Outcome

**Plan:** `docs/plans/2026-11-30-claim-per-issue-197.md` — the engineer approved it in the conversation; the file is left unstaged. Shape: an executable plan under `$PLANS` (twelve tasks, each test-first with its own proof command), with its decisions table in the plan itself and no separate reference doc. Order: board `--from` (Tasks 1-2), fail-closed reads (3-4), tracker (5-8), claim (9-11), documentation (12).

**Decisions** (Q1-Q10, all answered "go with your picks"):
- Claim: an atomic push of the branch and a create-only `refs/heads/codeo-claim/<N>` (an empty-tree commit whose message names the branch and claimant); rejected `refs/codeo/claim/<N>` (a web session's proxy refuses it) and checking both namespaces. Kept through a stash; released at close after the merge and at abandon; `--resume` creates it for older branches; cleanup prints the delete command when a hosted session could not.
- Fail closed: `inflight.sh` exits 1 on a failed fetch in every mode but `--live`, `overlap.sh` passes it through, `init` stops, `triage` reports it and skips in-flight classification; rejected an `--offline` flag and making `triage` stop.
- Tracker: matched by marker at the start of the body plus `OWNER`/`MEMBER`/`COLLABORATOR`, oldest wins; re-read and retry for concurrent edits (rejected one comment per row and a git-ref lock); `confirm` refuses an unreadable comment even with `--yes`; callers report a failed record but it never blocks a creation.
- Board: `set --from <statuses>` (exit 4, gate project's status, `none` and `unset` allowed) on every move but `close`'s Done; triage passes the status it classified with, plus an in-flight and assignee check; `unavailable` in a web session stops `init` until the engineer confirms the card is Ready.
- One plan, one pull request. My calls: a deterministic claim commit, so a re-run of the same claim is still exit 0; `init` re-reads the assignees right before the claim push; `init` never falls back to an unguarded claim when the atomic push fails (untestable here through a hosted-session proxy).

**Documentation the plan will change:** `docs/handoff.md` (the claim, the board, who else is in flight), `docs/home-checkout.md` and `.devcontainer/README.md` (the tracking comment), `README.md` (init walk-through, the card troubleshooting entry), `docs/skills.md`, `docs/skills-inventory.md`, and `changelog.d/197.md`.

**Intake questions resolved here:** none; `init.md` left nothing open.

**Overlap:** no other workflow was in flight, `overlap.sh 197` printed nothing, and the leases `skill:init`, `skill:close` and `skill:triage` are taken.

### Footprint

```
files:      scripts/board.sh, scripts/inflight.sh, scripts/overlap.sh, scripts/claim.sh, scripts/cleanup.sh, .devcontainer/codeo-track.sh, .devcontainer/codeo-container.sh, .devcontainer/codeo, .devcontainer/README.md, .sbx/codeo-sandbox.sh, templates/containers/**, .codeo/overlays/init.md, .codeo/overlays/close.md, skills/init/**, skills/close/**, skills/triage/**, tests/board.test.sh, tests/inflight.test.sh, tests/overlap.test.sh, tests/claim.test.sh, tests/track.test.sh, tests/cleanup.test.sh, tests/script-help.test.sh, tests/init-overlay.test.sh, tests/init-skill.test.sh, tests/close-skill.test.sh, tests/triage-skill.test.sh, tests/fixtures/skills-inventory.rules.sha256, docs/handoff.md, docs/skills.md, docs/skills-inventory.md, docs/home-checkout.md, README.md, changelog.d/**
wiki:       none
exclusive:  skill:init, skill:close, skill:triage
sequenced:  none
```

## Log

- 2026-11-30 — Q1-Q10 raised · cost: codeo 1.0.14 · 5m · fable-5-2 87k in + 597k cached / 4k out · sonnet-5-5 164k in + 3.1M cached / 30k out
- 2026-11-30 — planned: docs/plans/2026-11-30-claim-per-issue-197.md · optional skills engineering:system-design and engineering:architecture unavailable, their structure applied directly · cost: codeo 1.0.14 · 21m · fable-5-2 87k in + 597k cached / 4k out · sonnet-5-5 348k in + 5.7M cached / 81k out
