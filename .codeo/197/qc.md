# Issue #197 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/197 |
| Branch | `feat/197-claim-per-issue-make-shared` |
| Updated | 2026-11-30 |

## Where this stands

Round 1 graded `1d5bbda` and sent the change back to `/codeo:implement`: build and the whole suite pass, ten of the eleven criterion rows are met, but triage's resume card move can no longer run, two docs claim more than the tracker can promise, and several pages and skill sections still describe the old claim/cleanup behaviour.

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

## Log

- 2026-11-30 — Round 1: build and suite pass; 3 blocking findings (F1-F3), 6 non-blocking · cost: codeo 1.0.14 · 6m · opus-5-5 604k in + 6.2M cached / 29k out · sonnet-5-5 33k in + 1.4M cached / 2k out
