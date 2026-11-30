# Issue #197 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/197 |
| Branch | `feat/197-claim-per-issue-make-shared` |
| Updated | 2026-11-30 |

## Where this stands

Round 3 finished: qc round 2's blocking finding F11 and the implement-owned non-blocking ones F13-F15 and F17-F19 are fixed, reviewed and pushed; F7, F9 and F12 are the plan's. The build step (`true`) passes. Next: `/codeo:qc`.

## Questions

None.

## Notes

- Deviations and rulings are listed in the Outcome below. No other workflow was in flight; the base was already merged (`sync-main.sh`: already contains origin/main); `overlap.sh 197` printed nothing.
- The lease `skill:cleanup` was taken by this workflow for the one out-of-footprint skill edit (`skills/cleanup/SKILL.md`); `/codeo:close` releases every lease.

## Outcome

**Built** (24 commits, `b5964bf`..`f8a32e0` after the plan commit `ad7c390`), per task:

1. `scripts/board.sh`: `set <N> <status> [--from <s>[,<s>...]]`, exit 4 and `board.sh: #<N> is <current>, not <list> — nothing moved` when the gate project's card is in none of the listed statuses (`none` and `unset` allowed; nothing is written on any project).
2. `skills/init`, `close`, `triage`: every card move but `close`'s Done passes `--from`; exit 4 is reported as `board: skipped — #<N> is <current>`, never as a failure.
3. `scripts/inflight.sh` and `scripts/overlap.sh` exit 1 with one stderr line when origin cannot be read (`inflight: cannot read origin — …`, `overlap: cannot list the workflows in flight — …`); `--live` unchanged.
4. `skills/init` stops on that line at step 3 and step 6, and on `board.sh status` = `unavailable` until the engineer confirms the card is Ready in so many words (rule `init-06`, inventory bullet and fixture updated); `skills/triage` reports it and skips in-flight classification.
5. `.devcontainer/codeo-track.sh` (and its `templates/containers/` copy): the tracker comment is matched by a marker at the start of the body and `author_association` OWNER/MEMBER/COLLABORATOR, the oldest wins; a creation race converges (merge into the oldest, delete the newer); a creation that cannot be verified is exit 3.
6. Tracker edits re-read before writing and retry up to 5 times (`kept changing`, exit 3), so simultaneous adds both survive.
7. `confirm` refuses (exit 1, `track: could not read the tracking comment for #<n>; not going on`) when the comment cannot be read, `--yes` included.
8. `codeo-container.sh`, `codeo`, `codeo-sandbox.sh` (+ templates) print `note: the tracking comment was not updated (track <subcommand> exited <rc>); see the track: line above`; the init and close overlays say to relay the `track:` line as `Tracking: not recorded — …; add the row by hand`.
9. `scripts/claim.sh`: one `git push --atomic` of the branch and the create-only `refs/heads/codeo-claim/<N>` (an empty-tree, deterministic claim commit naming claimant and branch); refusal is exit 2 naming the claimant, branch and date; `--claimed`; a rejection classifier that treats a server-side race as a refusal but a hook decline as exit 1.
10. `claim.sh --resume` creates a missing claim (refused when it names another branch) and `--release` deletes it; the issue number is validated numeric in every mode; the race wording is anchored to git's own output.
11. Wired into the skills: `init` checks `git ls-remote` for the claim before deriving a name, re-reads the assignees right before the push and passes the login; `close` releases the claim with the live-signal sweep (merge and abandon, never a stash; a failed release is reported like a failed sweep); `cleanup.sh` names `codeo-claim/<N>` leftovers; `triage` ignores the `codeo-claim/` family.
12. Documentation: `docs/handoff.md` (the claim with a Mermaid sequence, the board, who is in flight), `docs/skills.md`, `docs/home-checkout.md`, `.devcontainer/README.md`, `README.md` (init walk-through and the `unavailable` entry), and `changelog.d/197.md`.
Final-review fix wave: `skills/triage` re-checks in-flight state (`inflight.sh --tsv`) and assignee right before each card move (plan decision Q8); `skills/init`'s assignee re-read stops only on a login not in step 3's reading and on a failed read; `skills/cleanup/SKILL.md` names the claim branch.

**Build:** the configured suite's build command (`true`) exits 0. Every task's implementer ran its covering tests and the whole suite (`bash tests/run.sh` ends `all cases passed`); grading them is `/codeo:qc`'s.

**Deviations from the plan, and rulings** (each with what it costs if wrong):
- Task 8 touched four test files outside the plan footprint (`tests/cmd-mode.test.sh`, `codeo-command.test.sh`, `sandbox.test.sh`, `close-removal.test.sh`), where the wrappers' tracker stubs live. A footprint miss is non-blocking at qc round 1.
- `skills/cleanup/SKILL.md` was edited although outside the footprint (lease `skill:cleanup` taken): `scripts/cleanup.sh` gained the claim branch and the skill still said live-signal only.
- Task 11: `init` checks the claim with `git ls-remote` first, then fetches (a fetch of an absent ref exits 128); and a failed `claim.sh --release` does not keep the lock, like a failed sweep (my task text was wrong; step 17 prints the by-hand delete). Cost if wrong: a stale claim ref until `/codeo:cleanup` prints its delete.
- Task 4's reviewer found `README.md` ~578 stale; ruled Task 12's file by the plan and fixed there.
- Task 12's reviewer's "cleanup does not print the claim delete" was a false positive (`scripts/cleanup.sh` does).
- Task 3 widened test setup with git isolation variables in two test files; Task 7 made a malformed table row refuse in `confirm` as well (judged defensible).
- Final-review ruling: a takeover (override under `## Notes`) is not stranded by `init`'s assignee re-read.
- **Parked, known defect:** `skills/triage`'s shared re-check makes the *resume* card move unreachable, because a resumable workflow is always listed by `inflight.sh --tsv`, so triage skips it as "started" every run (`skills/triage/SKILL.md` ~28-37 with ~350). Smallest fix: one sentence exempting a resume item's own in-flight row (check only the assignee). Cost: triage never moves a stashed workflow's card to Ready; `/codeo:init #<N>` still works.
- Residuals for the engineer: `docs/skills.md` ~261/263 still describe cleanup's leftover line as live-signal only; the atomic push through a hosted-session proxy could not be tested here (`init` fails closed on any push failure); other minor review notes (cosmetic wording, test polish) are deferred and listed in the review ledger of this session.

**Plan gaps:** the plan did not list `skills/cleanup/SKILL.md` or `docs/skills.md`'s cleanup lines (above); `skills/plan` step 8 and `skills/qc` call `inflight.sh` with no stop of their own on exit 1 (`plan` stops via `overlap.sh`).

### Round 2

2026-11-30
(send-back from qc.md round 1)

**Built** (commits `d669343`, `b90dccc`, `66d0f37`), answering qc round 1's findings — each checked against the code before work started; all held:

- **F1 (blocking):** `skills/triage` — the shared re-check exempts the *Resume* move from the "an in-flight row means started" test, because a stashed or abandoned workflow is always listed; Resume instead requires `inflight.sh --tsv` to exit 0 and `github.sh issue view` to show no assignee. Mark Ready and Leave-in-backlog keep the full re-check.
- **F2 (blocking):** `docs/home-checkout.md` and `.devcontainer/README.md` no longer say "two simultaneous adds both survive": they say each edit re-reads and re-merges when the comment changed, retried up to 5 times, that a write racing inside the last gap between re-read and write can still lose a row, and that a comment that keeps changing ends in exit 3 `kept changing`. No code change (see the ruling).
- **F3 (blocking):** `skills/close/SKILL.md` (Deletes, Non-goals), `docs/skills.md` (close Deletes, the one-exception sentence, the cleanup section) and `README.md` (the close walk-through) name the `codeo-claim/<N>` branch next to the `codeo-live/<issue>/*` ones.
- **F4:** `claim.sh --release <N> <repo> [<branch>]` — with a branch it leaves a claim naming another branch in place (exit 0, `claim: #<N> is claimed on <other>, not <branch>; left in place`), and it always deletes leased on the sha it read, treating a lost lease as `changed since it was read; left in place`; `skills/close` step 16 and the abandon path pass the lock's branch.
- **F5:** `skills/init` step 6 stops on a failed claim fetch and goes on to derive on `--claimed` exit 3.
- **F6:** the claim commit's subject is `codeo-claim #<N> [skip ci]` (older claim refs still parse; both pinned); `docs/handoff.md` documents the CI side effect and the unsuppressed `create` event.
- **F8:** the history-sounding sentence and the repeated caveat in `docs/handoff.md`, and the order of the assignee re-read and add in `README.md` and `docs/skills.md`.

**Build:** the configured suite's build command (`true`) exits 0. Each task's implementer ran its covering tests and the whole suite (`all cases passed`); grading is `/codeo:qc`'s.

**Deviations and rulings** (each with what it costs if wrong):
- F2: no verify-after-write in the tracker. Plan decision Q5-A accepted a narrowed window, GitHub's comment API has no compare-and-swap, and the only complete fix (one comment per row) was rejected at Q5. Cost: a lost row in a race inside the last gap stays possible and is now documented.
- F7 (`skills/plan` step 8 has no stop of its own on `inflight.sh` exit 1) and F9 (six files outside the plan's footprint) are `/codeo:plan`'s by qc's classification, non-blocking, and were not touched. A later plan round has to list the F9 files, or `qc-verdict` fails the archiving pull request.
- The two reviewers' "Resume skipped when the stash left an assignee" (stash assignee removal failed, or a legacy stash under an override) is conservative, not unsafe; left as is. Cost: such a workflow's card is not moved by triage until the assignee is removed by hand.
- Review minors deferred: the `--release` classifier is narrower than the file's other one (a server-side compare-and-swap loss ends as exit 1, never a deletion); no test pins a bare `[remote rejected]` on the leased delete; the fetch leaves `refs/remotes/origin/codeo-claim/<N>` behind; the Resume skip does not repeat "leave the item unrecorded"; `tests/triage-skill.test.sh` guards Mark Ready but not Leave-in-backlog against a Resume exception; a loose `is left in place` pin in `tests/readme.test.sh`.


### Round 3

2026-11-30
(send-back from qc.md round 2)

**Built** (commits `0338978`, `2f43a81`), answering qc round 2's findings — each checked against the code before work started; all held:

- **F11 (blocking in round 2):** `.devcontainer/codeo-track.sh` and its `templates/containers/` copy read the comment again after every write, ordinary and duplicate-merge, and check this writer's effect is present (`add`: an active row of the same kind, name and host; `mark`: no active matching row remains). When another writer erased it, the caller's loop re-loads, re-applies and writes again within the same 5 attempts, ending in exit 3 `kept changing`; a failing post-write read is exit 3 `could not verify`. A `mark` retry after the process's own earlier write is silent. `docs/home-checkout.md`, `.devcontainer/README.md` and the changelog bullet say exactly this, including that a row erased by a write landing after this writer's last check cannot be ruled out.
- **F12 tidy:** an unrecognised just-created comment is deleted (a failed delete is reported in the same `track:` line).
- **F13:** `skills/init` step 6 treats `couldn't find remote ref` on the claim fetch as a released claim and derives; any other fetch failure stops.
- **F14, F17:** `skills/close` step 16 says a failed `--release` prints git's message (lock still goes); the stash path has its own command without `claim.sh --release` and a pin that it never releases.
- **F15:** `claim.sh --release <N> <repo> <branch>` compares the claim's branch before the hosted-session exit, so a hosted close never names another branch's claim for deletion.
- **F18:** `docs/handoff.md` and `changelog.d/197.md` say what the assignee re-read and the unreadable-origin stops really do (`/codeo:init` stops; implement, qc, close and plan stop through their `overlap.sh` runs).
- **F19:** `read_claim` requires the commit's `Issue:` line to equal the issue number the ref is for; one earlier test fixture that built claim #8 with `Issue: 7` was corrected.

**Build:** the configured suite's build command (`true`) exits 0. Each task's implementer ran its covering tests and the whole suite (`all cases passed`); grading is `/codeo:qc`'s.

**Deviations and rulings** (each with what it costs if wrong):
- F11: verify-after-write narrows the window and makes a lost row visible when the erased writer checks afterwards, but it cannot close it: a row erased by another writer's write that lands after this writer's last check stays undetectable, because GitHub's comment API has no compare-and-swap. Criterion "two simultaneous tracker adds both survive" is therefore met as far as the API allows, not absolutely. The only complete answer is one comment per row (rejected at Q5); if the engineer wants the strict guarantee that is a `/codeo:plan` decision. Cost: a row can be missing from the tracking comment after a rare race; the only tracker reader that acts on the rows is `confirm`, so the effect is a missing "already on record" warning.
- F12's login-matching rule (accept the current `gh` login as well as an association) changes plan decision Q4 and stays `/codeo:plan`'s; only the delete-the-unrecognised-comment tidy was done.
- F7 and F9 (`/codeo:plan`'s, non-blocking, carried from round 1): `skills/plan` step 8 has no stop of its own on an unreadable origin, and seven files sit outside the plan's footprint (`skills/cleanup/SKILL.md`, `tests/cleanup-skill.test.sh`, `tests/close-removal.test.sh`, `tests/cmd-mode.test.sh`, `tests/codeo-command.test.sh`, `tests/readme.test.sh`, `tests/sandbox.test.sh`). A later plan round must list them or `qc-verdict` fails the archiving pull request.
- F16 accepted as documented behaviour (a resume leaves the claim naming the original claimant; "since" is the branch tip's date).
- Review minors deferred: `mark` verify treats a row erased entirely as success and matches any active row of that kind, name and host; no `mark` exhaustion test; a long header comment line in `claim.sh`; "the release" in the stash paragraph can read as the claim release; step 6's "Then `claim.sh --claimed`" lacks "otherwise" after the derive case; no hosted fetch-failure test for `--release`.


## Log

- 2026-11-30 — implemented: 12 tasks, 7 fix rounds, one whole-branch review and one fix wave · cost: codeo 1.0.14 · 70m · sonnet-5-5 1.7M in + 54.2M cached / 311k out
- 2026-11-30 — round 2: send-back from qc.md round 1, F1-F6 and F8 fixed in 3 tasks · cost: codeo 1.0.14 · 14m · sonnet-5-5 311k in + 12.6M cached / 60k out
- 2026-11-30 — round 3: send-back from qc.md round 2, F11-F15 and F17-F19 fixed in 2 tasks · cost: codeo 1.0.14 · 14m · sonnet-5-5 280k in + 11.1M cached / 54k out
