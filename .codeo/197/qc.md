# Issue #197 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/197 |
| Branch | `feat/197-claim-per-issue-make-shared` |
| Updated | 2026-11-30 |

## Where this stands

Round 2 graded `1a9ede3` and sent the change back to `/codeo:implement`: round 1's three blocking findings are fixed and the build and whole suite pass, but a tracker row can still be lost silently when two adds really are simultaneous (acceptance criterion 6), and its docs promise a recovery nobody is told to do.

## Questions

None.

## Notes

- The independent review ran on opus (`QC review:`), given the acceptance criteria and the diff range only; it also ran `claim`, `board` and `track` tests itself (all pass).
- The review's "Declined to judge" list is accepted without a question: hosted-session proxy behaviour of the atomic push (untestable here; `init` fails closed), `confirm` refusing with `--yes` (plan Q6), conditional close moves skipping rather than correcting, the unlocked board (out of scope), the 5-retry limit and oldest-wins (documented design).

## Outcome

### Round 1 — 2026-11-30

Graded base: 6a00a37ae60bb4cbec254a78010881364d1ad504

**Commands and output**

- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 197`: nothing printed (exit 0).
- `scope.sh origin/main HEAD`: `suite.shell=true` (exit 0; the unclassified paths it listed were `.codeo/197/*`, `README.md`, `changelog.d/197.md` and the five `templates/containers/` copies).
- Build, suite `shell`: `true` → exit 0.
- Test, suite `shell`: `bash tests/run.sh` → `all cases passed` (about 70 s, exit 0).
- `overlap.sh --outside 197` printed six paths outside the plan's footprint: `skills/cleanup/SKILL.md`, `tests/cleanup-skill.test.sh`, `tests/close-removal.test.sh`, `tests/cmd-mode.test.sh`, `tests/codeo-command.test.sh`, `tests/sandbox.test.sh` (exit 0). First-round plan: not blocking by rule; see F9.
- No invariants file, no overlay rules (`qc invariants-extra`: exit 3), no shared environment, so step 9 does not apply.

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| Retitling an issue between two `init`s leaves the second refused | `claim.test.sh` `retitle_second_refused`; `scripts/claim.sh` atomic push of branch + `codeo-claim/<N>`; `init` claim check before deriving a name | met |
| Two concurrent `init`s of one issue: exactly one succeeds | `concurrent_one_wins` (two real background pushes), `server_race_names_the_winner` (pre-receive hook) | met |
| `--resume` still works on the claimed branch | `resume_with_matching_claim`, `resume_creates_missing_claim`, `resume_race_still_one_winner` | met |
| Tests cover each case (claim) | the cases above | met |
| With the remote unreachable, overlap and start refuse with one line | `inflight.test.sh` `fetch_fails_is_exit_1_and_one_stderr_line_in_every_dossier_mode`, `overlap.test.sh` `inflight_unreadable`; `init` stop pinned in `init-skill.test.sh` | met |
| Two simultaneous tracker adds both survive | `track.test.sh` `simultaneous_adds`, `simultaneous_mark_and_add` — a change landing before the re-read is merged; a change landing between the re-read and the PATCH is still lost (F2) | met — narrowed, not closed, as plan decision Q5-A accepted; the docs overclaim (F2) |
| A foreign comment containing the marker is not treated as the tracker | `foreign_marker_ignored`, `marker_not_at_start_ignored` | met |
| Tests cover each case (tracker) | the cases above | met |
| A move whose `--from` no longer matches is refused with the current status shown | `board.test.sh` `from_mismatch`, `from_list_and_keys`, `from_none_unset` | met |
| Triage does not move a card that has since been started | `skills/triage/SKILL.md` re-check and quoted `--from`, pinned by `triage-skill.test.sh`; script side `from_mismatch` — but the re-check also blocks the resume move (F1) | met — for the Ready and Backlog moves; the Resume move is unreachable (F1) |
| Tests cover each case (board and triage) | board cases above; the triage pins are string checks of the skill text | met |

**Documentation check**

- `docs/handoff.md` (claim, lifetime, board, in-flight), `docs/skills.md` init/close/triage, the tracker pages, `README.md` init and `unavailable`, and `changelog.d/197.md` (headers and `(#197).` bullets) match the code, except as listed in F2, F3 and F8. No page names the issue number or says "now" except where quoting a rule.
- `docs/handoff.md`'s transition table still lists a triage *resume* move to Ready that F1 makes unreachable.

**Findings**

- **F1 — blocking — `/codeo:implement`'s.** Triage's *Resume* card move can never happen. `skills/triage/SKILL.md:28-37` says an `inflight.sh --tsv` row for the issue means the move is skipped as `board: skipped — #<N> is started`; lines ~349-350 apply that re-check to *Resume*, which is offered only for a workflow whose `waits:` starts `resume — ` — a workflow `inflight.sh` always lists. Cause: the re-check's in-flight half was applied to every move; plan decision Q8 meant to guard "not started", which a parked workflow is not. Fix shape: for *Resume*, check that the row's `waits:` is still `resume — …` and that nobody is assigned, instead of "not in flight". (Also found by the whole-branch review in implement; parked there without a fix.)
- **F2 — blocking — `/codeo:implement`'s.** `.devcontainer/README.md`, `README.md` (and the templates/docs that repeat it) say "two simultaneous adds both survive". `.devcontainer/codeo-track.sh` re-reads and compares just before the PATCH (~262-266), so a writer whose re-read lands between the other's re-read and PATCH still drops a row; the create-race merge PATCH (~247-252) has no re-read guard. GitHub's comment API has no compare-and-swap, so "both survive" can only be narrowed (Q5-A, accepted). Fix: soften the wording to what the code does (re-read before writing, retried up to 5 times, a lost update is possible only inside the last gap); optionally verify after the PATCH that the row is present and retry.
- **F3 — blocking — `/codeo:implement`'s.** Pages still say the live-signal branches are the only thing deleted without asking, or that cleanup deletes only them: `skills/close/SKILL.md:822-826` (Deletes) and `:853-857` (Non-goals), `docs/skills.md:214`, and `docs/skills.md:~261-269` (cleanup: "the command, `git push origin --delete codeo-live/<N>/<machine>`"). Close now also deletes `codeo-claim/<N>` and `cleanup.sh` names it. Fix: name the claim branch alongside the live-signal ones in each.
- **F4 — non-blocking — `/codeo:implement`'s.** `claim.sh --release` (`scripts/claim.sh:348-366`) deletes whatever `codeo-claim/<N>` is there without checking its `Branch:` is this workflow's or leasing the delete on the sha it read; a close re-run after someone re-claimed would delete their claim. Fix: `read_claim`, compare, then `push --delete --force-with-lease=refs/heads/codeo-claim/<N>:<sha>`.
- **F5 — non-blocking — `/codeo:implement`'s.** `skills/init/SKILL.md:194-200` handles `--claimed` exits 0 and 1 only; exit 3 (a release landed between the `ls-remote` and the fetch) and a failed fetch are unaddressed. The agent stops anyway (fails safe); the right answer for exit 3 is to go on and derive.
- **F6 — non-blocking — `/codeo:implement`'s.** The claim commit message has no `[skip ci]`, unlike the live signals, and `docs/handoff.md` documents the CI side effect for `codeo-live/**` only; in a project whose CI runs on every branch push a claim triggers a run on an empty tree.
- **F7 — non-blocking — `/codeo:plan`'s.** `skills/plan/SKILL.md:264` (`inflight.sh --except <N>`) states no stop on exit 1; `docs/handoff.md:~276` says plan stops on an unreadable origin, true only through step 10's `overlap.sh`. `skills/plan` was outside the plan's footprint.
- **F8 — non-blocking — `/codeo:implement`'s.** History-sounding or vague wording in `docs/handoff.md` (~162 "when a workflow started before claim refs has none", ~202-203 the caveat that repeats itself) and `README.md:~66` (the re-read comes before the push and the add after it, which the sentence leaves ambiguous).
- **F9 — non-blocking — `/codeo:plan`'s.** The branch changed six files outside the plan's footprint (listed above): `skills/cleanup/SKILL.md` and `tests/cleanup-skill.test.sh` because `cleanup.sh` now names the claim branch, and four wrapper tests whose tracker stubs the plan did not list. The work needs them and the footprint left them out; on a first-round plan this does not block, and the implementer already recorded the deviation. A later plan round must list them or `qc-verdict` fails the archiving pull request.
- **F10 — non-blocking — pre-existing / accepted.** Items the review set aside and the plan accepted are not findings (see Notes).

No issue was filed by this pass.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-11-30

Graded base: 6a00a37ae60bb4cbec254a78010881364d1ad504

Graded `1a9ede3` (round 2 of implement, answering round 1). Round 1's blocking findings are recapped, not raised again:

- F1 (blocking in round 1) — fixed by `b90dccc`: triage's *Resume* move is exempt from the in-flight-row test and checks origin readability and no assignee instead.
- F2 (blocking in round 1) — wording fixed by `b90dccc` (the pages no longer say "both survive" unqualified), but the underlying row loss it described remains and is re-raised below as F11.
- F3 (blocking in round 1) — fixed by `b90dccc` and `66d0f37`: close, `docs/skills.md` and `README.md` name `codeo-claim/<N>`.
- F4, F5, F6 and F8 (non-blocking in round 1) — fixed by `d669343` and `b90dccc`; F7 and F9 stay `/codeo:plan`'s (now with `tests/readme.test.sh` added to the six files outside the footprint).

**Commands and output**

- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 197`: nothing printed (exit 0).
- `scope.sh origin/main HEAD`: `suite.shell=true` (exit 0).
- Build, suite `shell`: `true` → exit 0.
- Test, suite `shell`: `bash tests/run.sh` → `all cases passed` (about 70 s, exit 0).
- `overlap.sh --outside 197` printed seven paths outside the footprint: `skills/cleanup/SKILL.md`, `tests/cleanup-skill.test.sh`, `tests/close-removal.test.sh`, `tests/cmd-mode.test.sh`, `tests/codeo-command.test.sh`, `tests/readme.test.sh`, `tests/sandbox.test.sh` (exit 0). `plan.md` has no `### Round 2`, so this is not blocking by rule (F9).
- No invariants file, no overlay rules, no shared environment: step 9 does not apply.
- The independent review ran on opus (`QC review:`) with the criteria and the diff range only; it also ran `track` and `claim` tests (pass).

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| Retitling an issue between two `init`s leaves the second refused | `claim.test.sh` `retitle_second_refused`; `init-skill.test.sh` step 6 claim check | met |
| Two concurrent `init`s of one issue: exactly one succeeds | `concurrent_one_wins` (5 real parallel rounds), `server_race_names_the_winner` | met |
| `--resume` still works on the claimed branch | `resume_with_matching_claim`, `resume_creates_missing_claim`, `resume_race_still_one_winner` | met |
| Tests cover each case (claim) | the cases above | met |
| With the remote unreachable, overlap and start refuse with one line | `inflight.test.sh` `fetch_fails_is_exit_1_and_one_stderr_line_in_every_dossier_mode`, `overlap.test.sh` `inflight_unreadable`, `init-skill.test.sh` stop pins | met |
| Two simultaneous tracker adds both survive | `track.test.sh` `simultaneous_adds` fakes only a write landing BEFORE the re-read; `.devcontainer/codeo-track.sh:261-264` re-reads and PATCHes in two calls, so two writers whose re-reads both precede either PATCH still lose a row, silently (F11) | not met — in full; narrowed only |
| A foreign comment containing the marker is not treated as the tracker | `foreign_marker_ignored`, `marker_not_at_start_ignored` | met |
| Tests cover each case (tracker) | the cases above; the real simultaneous case is not reached | not met — the remaining gap has no test (F11) |
| A move whose `--from` no longer matches is refused with the current status shown | `board.test.sh` `from_mismatch`, `from_list_and_keys`, `from_none_unset` | met |
| Triage does not move a card that has since been started | `skills/triage/SKILL.md` shared re-check (`inflight.sh --tsv`, assignee) with the Resume exemption; `--from "<status>"`; script side `from_mismatch` | met — as skill text pinned by `triage-skill.test.sh` |
| Tests cover each case (board and triage) | board cases above; triage pins are wording checks | met |

**Documentation check**

- `docs/handoff.md`, `docs/skills.md`, `README.md`, the tracker pages and `changelog.d/197.md` now describe the claim, the board, the Resume exemption and the tracker as the code does, except F11's recovery sentence ("the record is then added by hand": no one is told a row was lost) and F18's two overstatements. No page names the issue number or uses "now"/"no longer" about the change.

**Findings**

- **F11 — blocking — `/codeo:implement`'s.** A tracker row can still be lost silently. `.devcontainer/codeo-track.sh:261-264` (and `templates/containers/.devcontainer/codeo-track.sh`): `save` re-reads and PATCHes only if the body is unchanged, but the check and the PATCH are two calls; two adds whose re-reads both precede either PATCH both write, the second erasing the first's row, and the loser exits 0 printing nothing. The duplicate-merge PATCH after a creation race (~245-249) has no re-read at all. `docs/home-checkout.md` and `.devcontainer/README.md` say the row is then "added by hand", but no one is told it was lost. Root cause: Q5-A's narrowing was implemented without a check that the writer's own row survived. Required: after each PATCH, read the comment again and check that this writer's row (or mark) is there, retrying within the same 5-attempt limit when it is not, so a writer whose row was erased finds out and writes again; the same check on the merge PATCH; a test where both writers' re-reads precede either PATCH; both pages' sentences corrected to match. This stays inside plan decision Q5-A (re-read, re-merge, retry): the plan chose it knowing it cannot close the gap, and verifying after the write is what makes the retry converge.
- **F12 — non-blocking — `/codeo:plan`'s.** The tracker recognises its comment only by author association (plan decision Q4-a). When the posting login's association is not OWNER/MEMBER/COLLABORATOR (verify for a private-org CONTRIBUTOR), each `add` POSTs a comment it then does not recognise, exits 3 `not recognised` (reported, not silent) and leaves the comment behind; `confirm` then sees nothing on record. Also accepting the current `gh` login is a change to decision Q4. Implement-side tidy that stays inside the decision: delete the just-POSTed comment when it is not recognised, and mention the marker-at-start change in the changelog.
- **F13 — non-blocking — `/codeo:implement`'s.** `skills/init/SKILL.md` step 6: the `--claimed` exit 3 branch ("a release landed between the listing and the fetch, go on and derive") is unreachable, because the preceding `git fetch` of `codeo-claim/<N>` fails with "couldn't find remote ref" and the text says to stop on a failed fetch. It fails closed with a confusing stop. Treat a missing remote ref as no claim, or list again.
- **F14 — non-blocking — `/codeo:implement`'s.** `skills/close/SKILL.md` step 16 says a failed `--release` "prints one `claim:` line"; `scripts/claim.sh:366,378,395` print git's raw stderr, possibly several lines without the prefix.
- **F15 — non-blocking — `/codeo:implement`'s.** `scripts/claim.sh:~371`: the hosted-session early exit comes before the `<branch>` comparison, so close's step 17 can tell the engineer to delete a claim that names another branch. Fetching works in a hosted session: compare before the hosted exit.
- **F16 — non-blocking — accepted.** A resume by a different engineer leaves the claim untouched, so a later refusal names the original claimant, and "since <date>" is the branch tip's committer date, not the claim time (weeks old for a claim created on resume). Documented behaviour of the design; no change asked.
- **F17 — non-blocking — `/codeo:implement`'s.** `skills/close/SKILL.md` stash path says "Delete `.codeo/active` last, as step 16 does", and step 16's single command now includes `claim.sh --release`; the next sentence forbids releasing on a stash, but an agent copying the command literally would. Give the stash its own command without `--release`.
- **F18 — non-blocking — `/codeo:implement`'s.** Two statements go beyond the code: `docs/handoff.md` says the assignee re-read refuses an issue "already started on a pushed branch unless the engineer says otherwise" (the re-read stops only on a login not in step 3's reading and has no override of its own), and `changelog.d/197.md` and `docs/handoff.md` say `init` and `plan` stop on an unreadable origin (`skills/plan` step 8's `inflight.sh --except` has no stop; only plan's later `overlap.sh` run stops — F7).
- **F19 — non-blocking — `/codeo:implement`'s.** `scripts/claim.sh:252-259`: `read_claim` does not check that the `Issue:` line equals `<N>`.
- **F7, F9 (round 1, `/codeo:plan`'s, non-blocking)** stand as recorded in round 1.

No issue was filed by this pass.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-11-30 — Round 1: build and suite pass; 3 blocking findings (F1-F3), 6 non-blocking · cost: codeo 1.0.14 · 6m · opus-5-5 604k in + 6.2M cached / 29k out · sonnet-5-5 33k in + 1.4M cached / 2k out
- 2026-11-30 — Round 2: build and suite pass; round 1's F1-F3 fixed; 1 blocking finding (F11), 8 non-blocking · cost: codeo 1.0.14 · 5m · opus-5-5 708k in + 5.8M cached / 29k out · sonnet-5-5 24k in + 1.7M cached / 485 out
