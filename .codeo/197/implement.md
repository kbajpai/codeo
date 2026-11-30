# Issue #197 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/197 |
| Branch | `feat/197-claim-per-issue-make-shared` |
| Updated | 2026-11-30 |

## Where this stands

Round 1 finished: all twelve tasks of `docs/plans/2026-11-30-claim-per-issue-197.md` are built, reviewed task by task and as a whole branch, and pushed. The build step (`true`) passes. Next: `/codeo:qc`.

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

**Deployed revision:** none; the project has no shared environment.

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

## Log

- 2026-11-30 — implemented: 12 tasks, 7 fix rounds, one whole-branch review and one fix wave · cost: codeo 1.0.14 · 70m · sonnet-5-5 1.7M in + 54.2M cached / 311k out
