# Issue #196 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/196 |
| Branch | `feat/196-own-expire-shared-environment-leases` |
| Updated | 2026-12-01 |

## Where this stands

Round 2 done. Build and the full suite pass, but four findings block the merge (F13-F16): two simultaneous owner steals both win, a degraded identity lookup publishes a phantom signal and adds a GitHub call to every beat, `--override` with a live session is documented wrongly in the skills, and a handoff sentence still calls the signal "information only". Sent back to `/codeo:implement`.

## Questions

### Q1 — #256 also changes `tests/live-signal.test.sh`: proceed, sequence, or re-scope?

**Why it matters:** `overlap.sh 196` printed `256	tests/live-signal.test.sh`. #256 (`fix/256-close-239-243-code-test`, kbajpai, step `qc`, round 2 clear) changes the same file; a trial merge is clean.

**Options:** A. proceed and coordinate · B. sequence after #256 · C. re-scope.

**Answer:**
A, proceed and coordinate (the engineer: "Go with your pick", 2026-12-01).

## Notes

- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `git merge-base HEAD origin/main` = f8d43bca4877d6a247bd33301b6171c367d140ac.
- Coordination with #256 (Q1, A): its edits to `tests/live-signal.test.sh` are on other lines than this branch's. Whichever merges second runs its tests again on the merged file.
- The review was run on `opus` (`models.reviewer`); the findings below are its report, checked against the code where marked.

## Outcome

### Round 1 — 2026-12-01

Graded base: f8d43bca4877d6a247bd33301b6171c367d140ac

**Scope.** `scope.sh origin/main HEAD` printed:

```
scope: suite shell needed for unclassified paths:
  .codeo/196/implement.md
  .codeo/196/init.md
  .codeo/196/issue.md
  .codeo/196/plan.md
  changelog.d/196.md
suite.shell=true
```

No `deploy=` line: no shared environment is configured (`.environment.resource` is absent), so nothing in this round concerns one.

**Build.** Suite `shell`, build command `true`: exit 0.

**Tests.** Suite `shell`, `bash tests/run.sh` (not parallel, run whole): `all cases passed`, exit 0, at head `63e35a1`.

**Criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| Releasing another login's lease is refused | `tests/intake-lease.test.sh` (release and release-all refusals of the wrong caller); `scripts/intake.sh` `same_holder` | met |
| A second checkout of the same issue is told who holds it and does not re-run the hooks | `scripts/intake.sh:989-991` dies naming holder, checkout and `since`, before any hook; `tests/intake-lease.test.sh` second-checkout cases | met |
| A stale holder can be stolen with a recorded entry; a live holder cannot | `lease steal` in `scripts/intake.sh`; steal and `leases/stolen/` record cases in `tests/intake-lease.test.sh` | met |
| Two simultaneous takers: one wins, the other runs no hooks | different issues: publish-first take, loser runs no hook (tests pass). Same login and checkout: the loser re-enters the holder's re-take path at `scripts/intake.sh:989-1002` and runs the hooks (F1, reproduced by the reviewer) | not met — same-identity takers both run the hooks |
| Tests cover each case (leases) | no test races two takers with one identity (F1) | not met — F1 has no test |
| Two logins on one issue publish two signals; neither overwrites the other | `two_logins_two_signals`, `two_web_sessions_on_one_issue_publish_two_branches` in `tests/live.test.sh` | met |
| `clear` and `sweep` leave the other login's signal | `clear_leaves_other_login`, `sweep_leaves_other_login`, `sweep_leaves_other_logins_old_layout_branch` in `tests/live.test.sh` | met |
| A second session sees the first and must confirm | `second_session_exit_3_names_it`, `confirm_live_passes_and_records_note`, `confirmed_session_not_asked_again` in `tests/lock-verify.test.sh` | met |
| Tests cover each case (signals) | the cases above | met |

**Footprint.** `overlap.sh --outside 196` printed `scripts/cleanup.sh`, `skills/init/SKILL.md`, `tests/live-signal.test.sh`. This is a first-round plan, so none blocks by rule. `scripts/cleanup.sh` is a comment-only change; `skills/init/SKILL.md` is the one-sentence sixth-column change the implement dossier discloses; `tests/live-signal.test.sh` is needed by the new signal ref path (F7).

**Documentation check.** `docs/handoff.md`, `docs/dossier.md`, `docs/skills.md` and `docs/skills-inventory.md` describe the new behaviour and diagrams were added; no added line talks about the issue. Defects found: `skills/close/SKILL.md` still gives the old web-branch shape (F2); `docs/handoff.md:286-289` and `:445-447` say a failed take leaves the net state unchanged (F4); `docs/handoff.md:399` says a clock that runs ahead gains nothing (F8); `README.md:464` and the hook-order text were not in the plan's footprint (F7). No wiki module and no overlay rules for this check.

**Independent review** (`opus`, description `QC review: issue 196 diff`, given the acceptance criteria and the diff only). Its verdict: "With fixes" — no critical issue. It ran the intake-lease, live, live-signal, lock-verify, github, close-skill, implement-skill, qc-skill, plan-skill, cleanup, intake, lock, skills-doc and inventory-pin suites at head in a separate worktree, and all passed. Its Declined-to-judge list (sessions sharing a login and machine, one confirmation per session, a pass with a note when signals are unreadable, the owner's steal skipping the age bound, unverified web logins) was read, and each item is a documented limit or outside the criteria; none is raised.

**Findings**

- **F1 — blocking — `/codeo:implement`'s.** Two simultaneous takes with the same login and checkout: when the first push loses, the retry sees the issue as holder with `same_holder` true and enters the holder's re-take branch (`scripts/intake.sh:989-1002`), which runs `start`, `preflight` and `activate` while the winner's hooks run. The reviewer reproduced it with two clones of one issue and a slow `activate`: every round logged the hooks twice, and with the winner's `activate` failing the loser exited 0 "already holds" while origin held no lease and `revoke` had run. Cause (Phase 1): the loop cannot tell a holder from an earlier finished take from a racer with its own identity that has just published; the plan's Task 8 settled "a take that loses the push runs no hook" only for takers that fail `same_holder`. Breaks the fourth criterion and the missing test breaks the fifth. The plan said what to build and the code does not do it, so the fix is the implementer's.
- **F2 — blocking — `/codeo:implement`'s.** `skills/close/SKILL.md:591-594`, `:624-637`, `:833` and `:867` still say `sweep` deletes the issue's `codeo-live/<issue>/*` branches, still list only `codeo-live/<issue>/<machine>` names (a new `<login>/<machine>` name is "skipped" as unexpected), and still name `git push origin --delete codeo-live/<issue>/<machine>`. Every hosted-web close prints wrong cleanup. Checked against the file. The plan's Task 10 named this skill; the update was partial.
- **F3 — blocking — `/codeo:implement`'s.** `lease check` calls `lease_who`, which runs `me() || exit 1` (`scripts/intake.sh:745-748`, used at `:962-967`). The check's own contract (`:929`) is 0 holds, 1 does not, 2 cannot find out. A failing `/user` call now exits 1, which `skills/qc/SKILL.md` reads as "Lease not held" (a send-back) and, at the clear verdict, as "nothing to release" while the lease is still held. Checked against the code. Fix at the cause: an identity failure inside `check` exits 2, through a non-exiting variant of `lease_who`.
- **F4 — blocking — `/codeo:implement`'s.** `docs/handoff.md:286-289` and `:445-447` say a failed take leaves "the net state on origin unchanged", but the take commit also drops the issue's own wait and any expired waits and `abort_take` restores neither; and a failed environment steal moves the lease from #M to free in two pushes while `lease_changed` (`hooks.onLeaseChange`) fires for neither (`scripts/intake.sh:1136-1137`, `abort_take`), so a status reporter keeps showing #M. The false doc sentence is the blocking part; whether the hook should fire is for `/codeo:implement` to settle against the plan.
- **F5 — non-blocking — `/codeo:implement`'s.** `abort_take` removes any lease held by the issue (`scripts/intake.sh:380` compares the issue only): if the owner steals the lease from another checkout while the first take's hooks are failing, the abort removes the new holder's lease. Compare `same_holder`.
- **F6 — non-blocking — `/codeo:plan`'s.** A failing first take loses the issue's place in the queue; documented. Restoring the wait in the removal commit is a design choice.
- **F7 — non-blocking — `/codeo:plan`'s.** The plan's footprint left out `README.md` (about lines 460-466, hook order and `hooks.onLeaseChange` wording), `scripts/cleanup.sh` and `skills/cleanup/SKILL.md` (they recognise only the old `codeo-live/<N>/<machine>` shape, so per-login web leftovers are never listed or removed) and `tests/live-signal.test.sh`. Known gaps; `changelog.d/196.md` records the cleanup one.
- **F8 — non-blocking — `/codeo:implement`'s.** `docs/handoff.md:399` says "a clock that runs ahead gains nothing", but the header at `scripts/intake.sh:89-90` admits a future commit time still slides the start until that time passes.
- **F9 — non-blocking — `/codeo:implement`'s.** The text "whose `by:` is the committer's email" (`scripts/intake.sh:74-75`, `docs/handoff.md`, `changelog.d/196.md`) describes only the fallback; leases from 1.0.14 and earlier wrote the GitHub login and fell back to the email only on failure.
- **F10 — non-blocking — `/codeo:implement`'s.** `user_label` in `scripts/live.sh:121-127` falls back to `git config user.name` or the assignee while lease `by:` comes from `codeo_whoami`. One degraded beat publishes under another user: `holder_live` misses a live holder and `live.sh others` shows the caller as another session. Derive both from one identity.
- **F11 — non-blocking — `/codeo:implement`'s.** `clear` and `sweep` never delete the old-layout `refs/codeo/live/<N>/<machine>`; where the machine label equals the login label it collides with the directory of the new ref and every beat fails. `clear` should also delete the caller's own old-layout ref.
- **F12 — non-blocking — `/codeo:implement`'s.** The skills' exit-3 text does not say that a step 0 that needed `--override` must pass it again with `--confirm-live`.

No issue was filed from this pass; the non-blocking findings are recorded here for `/codeo:triage`.

Environment: none configured; nothing to release or check.

**Routing: back to `/codeo:implement`** — fix F1 (with a test for two takers sharing one identity: one wins, the other runs no hook), F2 (`skills/close/SKILL.md` to the `<login>/<machine>` shape), F3 (`lease check` exits 2 on an identity failure, with a test) and F4 (the two `docs/handoff.md` sentences, and `lease_changed` after a failed steal or take whose removal lands). The non-blocking findings may ride the same round.


### Round 2 — 2026-12-01

Graded base: a16c08f40cf2389f3f2c00d71484c7fefe290571

The branch already contained `origin/main` (`sync-main: the branch already contains origin/main`, exit 0), so no `Behind:` line. Round 1's sync had merged #256's change to `tests/live-signal.test.sh`; `overlap.sh 196` printed nothing.

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the `.codeo/196/*` dossiers and `changelog.d/196.md`). No `deploy=` line; no shared environment is configured, so nothing in this round concerns one.

**Build.** Suite `shell`, build command `true`: exit 0.

**Tests.** Suite `shell`, `bash tests/run.sh`, run whole at head `5e40d83`: `all cases passed`, exit 0.

**Criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| Releasing another login's lease is refused | `tests/intake-lease.test.sh` release and release-all refusals; `same_holder` | met |
| A second checkout of the same issue is told who holds it and does not re-run the hooks | `scripts/intake.sh` take dies naming holder and checkout before any hook; second-checkout cases | met |
| A stale holder can be stolen with a recorded entry; a live holder cannot | `lease steal`; steal, `leases/stolen/` and live-holder refusal cases | met |
| Two simultaneous takers: one wins, the other runs no hooks | `same_identity_racer` (ok, fail, same_second) and the different-issue race: met for takers. Two same-issue owner steals from different checkouts both succeed and both run the hooks (F13, reproduced by the reviewer in 3 of 3 rounds) | not met — simultaneous owner steals |
| Tests cover each case (leases) | `two_simultaneous_steals_one_wins` races stealers of different issues only; none races two owner steals (F13) | not met — F13 has no test |
| Two logins on one issue publish two signals; neither overwrites the other | `two_logins_two_signals`, `two_web_sessions_on_one_issue_publish_two_branches` in `tests/live.test.sh` | met |
| `clear` and `sweep` leave the other login's signal | `clear_leaves_other_login`, `sweep_leaves_other_login` in `tests/live.test.sh` | met |
| A second session sees the first and must confirm | `second_session_exit_3_names_it`, `confirm_live_passes_and_records_note` in `tests/lock-verify.test.sh` | met |
| Tests cover each case (signals) | the cases above | met |

**Footprint.** `overlap.sh --outside 196`: `scripts/cleanup.sh`, `skills/init/SKILL.md`, `tests/live-signal.test.sh`. `plan.md` has no `### Round 2` (the plan was not re-opened), so this stays non-blocking, as in round 1 (F7).

**Documentation check.** The fix commits' text now matches the code for the `lease check` exit codes, `onLeaseChange` after a failed take or steal, the sweep scope and the `<login>/<machine>` close text. No added line talks about the issue except the `(#196)` tags in `changelog.d/196.md`, which are that file's form. Defects found: `docs/handoff.md` and four skills on `--override` with a live session (F15); `docs/handoff.md:327-328` calls the signal "information only" (F16); the smaller text slips under F17-F23.

**Independent review** (`opus`, description `QC review: issue 196 round 2`, given the criteria and the diff only). Its verdict: "With fixes". It ran the intake-lease, live, live-signal, lock-verify, github, the four skill suites, intake, lock, cleanup and inventory suites in a separate worktree: all pass. It reproduced issues 1 and 2 by hand. Its Declined-to-judge list (per-login cleanup gap, leases not moving between checkouts, hooks' own behaviour after a steal, the owner's steal after the signal TTL, `verify` passing on unreadable signals, one confirmation per session, email-owned old leases, queue ordering) was read; each is a documented design limit or outside the criteria.

**Findings** (round 1's F1-F4 are fixed and confirmed: F1 (blocking in round 1) — fixed by `6f99035` and `1ead1b8`; F2 (blocking in round 1) — fixed by `becda2d` and `f71d102`; F3 (blocking in round 1) — fixed by `2740676`; F4 (blocking in round 1) — fixed by `c2854ef` and `3449b27`.)

- **F13 — blocking — `/codeo:implement`'s.** Two simultaneous steals by the same issue's owner both succeed (`scripts/intake.sh:1106-1164`). Issue 7 held by alice in box-a; alice's checkouts box-b and box-c both hold the lock and `verify` passes; both run `lease steal terraform 7`: in 3 of 3 rounds both exited 0, two `stolen/` records were written, and the lease ping-ponged. Cause (Phase 1): the loser retries and reads the winner as holder; the winner is another checkout, so `same_holder` fails; as owner the loser skips the staleness test, and `holder_live` is the only guard, which sees nothing because the winner has no signal for its new checkout yet. For the environment both run `start`, `preflight` and `activate`. This breaks the fourth criterion and the `docs/handoff.md` and `scripts/intake.sh` header claims that one of two simultaneous steals is refused; `two_simultaneous_steals_one_wins` covers only different issues. The plan's Task 9 said what to build, the code does not do it, so the fix is the implementer's: a loser of the push must not take a lease a steal or take wrote after its own attempt began (the way `lost` works for `take`), with a test.
- **F14 — blocking — `/codeo:implement`'s.** The signal ref's identity depends on a network call that can fall back to another name (`scripts/live.sh:122-128` `user_label`, called from `read_lock`). (a) `read_lock` runs before the 300 s throttle in `beat`, so every PostToolUse and UserPromptSubmit makes a `gh api user` call (3 beats, 1 publish, 3 calls; one call per publish before). (b) In a container or local session a failed `gh` falls back to `git config user.name`, and that name goes into the ref path: the reviewer reproduced `refs/codeo/live/5/Kunal-B/m1` published beside `refs/codeo/live/5/kb/m1`; `live.sh others` then lists the caller as another session, `lock.sh verify` exits 3 asking the engineer to confirm working beside themselves, `clear` leaves the phantom ref and `holder_live` ignores it; in web the fallback is the issue's assignee, so a branch can carry another login's label. (c) `clear` can make up to three bounded calls (24 s at the default) inside the 20 s SessionEnd hook; `docs/handoff.md:326-327` still says "the two bounds of a `clear`". Checked against `scripts/live.sh`. This is round 1's F10, now reproduced and blocking. Cause: identity is looked up on every call and degrades silently into the ref path. Fix at the cause: resolve the login once and reuse it, and publish no signal under a non-login fallback.
- **F15 — blocking — `/codeo:implement`'s.** `--override` with `--confirm-live` is documented wrongly and the skills lead into a refusal. `scripts/lock.sh:330-333` returns 3 before it records the override when another live session is pending and no `--confirm-live` was given; `docs/handoff.md:118` says "the override is applied and recorded first and the question follows", and the `lock.sh` header (line 39) says a foreign owner never reaches the live check. All four skills (`plan`, `implement`, `qc`, `close`) step 0 say to re-run `verify --confirm-live "<words>"` after exit 3 without keeping `--override`, which then hits the ownership refusal (exit 1). Checked in `lock.sh` and `docs/handoff.md`. (This widens round 1's F12.)
- **F16 — blocking — `/codeo:implement`'s.** `docs/handoff.md:327-328` says the live signal is "information only: no script refuses or waits because a workflow is live"; `lock.sh verify` now exits 3 on a live session and `lease steal` refuses a live holder. Checked in the file. A false documentation claim about a changed behaviour.
- **F17 — non-blocking — `/codeo:implement`'s.** `skills/qc/SKILL.md` (lease check, exit 1) says "this issue does not hold it"; exit 1 also means it holds it from another checkout, and the send-back then ends in `implement`'s take refusing.
- **F18 — non-blocking — `/codeo:implement`'s.** `docs/handoff.md` says a lease without `checkout:` is compared on the login for `lease check`; in `scripts/intake.sh` (~970) `check` returns 0 without a login comparison.
- **F19 — non-blocking — `/codeo:implement`'s.** `skills/implement/SKILL.md` ("A hook") says after a first-take hook failure "no lease is held and there is nothing to release"; when origin refuses the removal `abort_take` says to run `lease release` and the lease stays.
- **F20 — non-blocking — `/codeo:implement`'s.** `skills/qc/SKILL.md` names one line where two print when a holder's re-take hook fails (`refused — the <name> hook exited …` first, then `still holds … unchanged`).
- **F21 — non-blocking — `/codeo:implement`'s.** The take refusal prints "taken by X in  since …" with an empty checkout for an old lease without `checkout:` (`scripts/intake.sh` ~992).
- **F22 — non-blocking — `/codeo:implement`'s.** A take can print "took" for a lease it lost: the traps go up only inside `granted_hooks`, after `publish`; an interruption between the push and the trap leaves a published lease with no hooks run, and if the owner steals it while the hooks run the take still reports success.
- **F23 — non-blocking — `/codeo:implement`'s.** The `scripts/intake.sh` header's list of verbs that need a login leaves out `steal`.
- Carried from round 1, unchanged and non-blocking: F5-F12 as recorded there (F5, F8, F9 were fixed in the implement round; F6, F7, F11, F12 remain; F10 is now F14).

No issue was filed from this pass; the non-blocking findings are recorded here for `/codeo:triage`.

Environment: none configured; nothing to release or check.

**Routing: back to `/codeo:implement`** — fix F13 (an owner-steal race: the loser of a lost push must not take what another steal or take wrote after its attempt began, with a test racing two owner steals from different checkouts), F14 (resolve the signal's login once, publish under no non-login fallback, no `gh` call on a throttled beat, and a `clear` that fits the SessionEnd hook), F15 (the override and confirm-live order in `docs/handoff.md`, the `lock.sh` header and the four skills' step 0) and F16 (the "information only" sentences). The non-blocking findings may ride the same round.

### Round 3 — 2026-12-01

Graded base: a16c08f40cf2389f3f2c00d71484c7fefe290571

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0, so no `Behind:` line. `overlap.sh 196` printed nothing.

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the `.codeo/196/*` dossiers and `changelog.d/196.md`). No `deploy=` line; no shared environment is configured.

**Build.** Suite `shell`, build command `true`: exit 0.

**Tests.** Suite `shell`, `bash tests/run.sh`, run whole at head `deb4590`: `all cases passed`, exit 0.

**Criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| Releasing another login's lease is refused | `tests/intake-lease.test.sh` release and release-all refusals; `same_holder` | met |
| A second checkout of the same issue is told who holds it and does not re-run the hooks | `scripts/intake.sh` take refusal names holder and checkout before any hook; second-checkout cases | met |
| A stale holder can be stolen with a recorded entry; a live holder cannot | `lease steal`; steal, `leases/stolen/` and live-holder refusal cases | met |
| Two simultaneous takers: one wins, the other runs no hooks | `same_identity_racer` (ok, fail, same_second), the different-issue race, and `steal_owner_racer` (two owner steals, with an unrelated-commit case) | met |
| Tests cover each case (leases) | the cases above | met |
| Two logins on one issue publish two signals; neither overwrites the other | `two_logins_two_signals`, `two_web_sessions_on_one_issue_publish_two_branches` in `tests/live.test.sh` | met |
| `clear` and `sweep` leave the other login's signal | `clear_leaves_other_login`, `sweep_leaves_other_login` in `tests/live.test.sh` | met |
| A second session sees the first and must confirm | `second_session_exit_3_names_it`, `confirm_live_passes_and_records_note` in `tests/lock-verify.test.sh` | met |
| Tests cover each case (signals) | the cases above | met |

**Footprint.** `overlap.sh --outside 196`: `docs/home-checkout.md`, `scripts/cleanup.sh`, `skills/init/SKILL.md`, `tests/live-signal.test.sh`. `plan.md` has no `### Round 2`, so this stays non-blocking (as F7).

**Round 2's blocking findings** — F13 (blocking in round 2) — fixed by `7ab5f37` and `11890d4`; F14 (blocking in round 2) — fixed by `ff98b91`; F15 (blocking in round 2) — fixed by `63ebebb`; F16 (blocking in round 2) — fixed by `3f8d2e7`. F17-F21 and F23 are fixed (`7d0cdeb`, `673503d`, `6805551`, `1a299d5`, `1f60b9e`, `e045429`). Checked in the code and the docs; the F13 and F14 tests exist and pass.

**Independent review** (`opus`, description `QC review: issue #196 round 3`, given the criteria and the diff only). Its verdict: "With fixes", no Critical issue. It ran the intake-lease, live, lock-verify, live-signal and github suites at head: all pass. It reproduced issue 1 by hand (`scratchpad/repro1.sh`). Its Declined-to-judge list (a second session of the same login on the same machine label, one confirmation per checkout, `verify` passing with a note on unreadable signals, the owner's steal skipping the age bound, a release with no lock, old email-owned leases, hooks' behaviour after a steal, an owner's steal racing a `--override` re-take) was read; each is a documented design limit or outside the criteria.

**Documentation check.** The round 2 fixes read true. Defects found: three pages still describe the old sweep and cleanup (F24); the `live.sh` header (F26); `docs/home-checkout.md` (F29).

**Findings**

- **F24 — blocking — `/codeo:implement`'s.** The per-login web branch `codeo-live/<N>/<login>/<machine>` is invisible to `/codeo:cleanup`, and three pages still say the old thing. (a) `scripts/cleanup.sh:195` `leftover_proof` matches only `codeo-live/<N>/<one segment>`, so a `<login>/<machine>` branch (every branch written from now on) is never listed, though `sweep` deletes only the caller's own: another login's branches, and any branch from a close run inside a web session, stay on origin with nothing to find them. This was recorded as a follow-up in round 2 (F6 family), but the pages now claim the opposite. (b) `README.md:397` says close "deletes the issue's `codeo-live/<issue>/*` branches on origin" and `docs/skills.md:214` says its exception covers "the issue's own `codeo-live/<issue>/*` live-signal branches", both untrue after this change (it deletes the caller's own). (c) `skills/close/SKILL.md:642` says "`/codeo:cleanup` prints it with the branch's exact name once the issue is finished", false for every per-login branch. Checked in the files. Cause (Phase 1): the change moved the branch shape and updated the sweep, the close skill's step text and the handoff pages, but left `cleanup.sh`'s name pattern and these three sentences on the old shape. Fix: either teach `leftover_proof` the `<login>/<machine>` shape (with the other login's branch printed for that login to run, as step 17 does) and its skill text and docs, or correct the three sentences to say the caller's own branches and that another login's stay, and file the gap; the engineer chooses. A false documentation claim about a changed behaviour is blocking under the rule that decided F16.
- **F25 — non-blocking — `/codeo:implement`'s.** A second take in the same checkout, arriving while a first take's hooks run, takes the holder's re-take branch (it lost no push, so `lost` is empty), runs the hooks beside the first, and exits 0 "already holds" even if the first's failing hook then removes the lease (`scripts/intake.sh:999-1048` with `abort_take`). Reproduced by the reviewer: A (activate fails) and B 1.5 s later; B exit 0, origin holds no lease. Not blocking: it is one login running two takes in one checkout, a holder's re-take is by design, and the criterion's "two simultaneous takers" is met for takers that race the push; a local in-progress marker would close it.
- **F26 — non-blocking — `/codeo:implement`'s.** The `scripts/live.sh` header (lines 22-26) describes `sweep` as a bounded `git ls-remote` then one `git push --delete`; the code fetches the `codeo-live/*` heads and reads commit messages for old-layout branches.
- **F27 — non-blocking — `/codeo:implement`'s.** `lease steal` by an issue's owner moving the lease between its own checkouts is refused by another issue's recent wait (`scripts/intake.sh:1126-1129`), though the issue already holds the lease and a holder's re-take is exempt from the queue.
- **F28 — non-blocking — `/codeo:implement`'s.** `sweep` trusts the `user:` line of an old-layout branch; a branch written before the upgrade by a web session whose login lookup failed carries the assignee's name there, so the assignee's sweep can delete another engineer's old-layout branch (`scripts/live.sh:247-251`). Affects only pre-upgrade branches.
- **F29 — non-blocking — `/codeo:implement`'s.** `docs/home-checkout.md:9` says `live.sh` "publishes the signal without `jq`" and, later in the same sentence, that with no cached login it publishes nothing; the first clause is wrong when no login is cached.
- Carried, unchanged and non-blocking: F22 (a take interrupted between the push and the trap), F6, F7, F11, F12 as recorded earlier.

No issue was filed from this pass; the non-blocking findings are recorded here for `/codeo:triage`.

Environment: none configured; nothing to release or check.

**Routing: back to `/codeo:implement`** — fix F24 only: choose between teaching `cleanup.sh` (and its skill text and docs) the `<login>/<machine>` shape, and correcting `README.md:397`, `docs/skills.md:214` and `skills/close/SKILL.md:642` and filing the gap. F25-F29 may ride the same round, and none sends the change back on its own.

### Round 4 — 2026-12-01

Graded base: a16c08f40cf2389f3f2c00d71484c7fefe290571

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0, so no `Behind:` line. `overlap.sh 196` printed nothing.

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true`. No `deploy=` line; no shared environment is configured.

**Build.** Suite `shell`, build command `true`: exit 0.

**Tests.** Suite `shell`, `bash tests/run.sh`, run whole at head `715237f`: `all cases passed`, exit 0.

**Criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| Releasing another login's lease is refused | `tests/intake-lease.test.sh` release and release-all refusals; `same_holder` | met |
| A second checkout of the same issue is told who holds it and does not re-run the hooks | take refusal naming holder and checkout before any hook; second-checkout cases (checkouts with different labels; see F31 for two local checkouts on one host) | met |
| A stale holder can be stolen with a recorded entry; a live holder cannot | `lease steal`; steal, `leases/stolen/` and live-holder refusal cases | met |
| Two simultaneous takers: one wins, the other runs no hooks | `same_identity_racer`, the different-issue race, `steal_owner_racer` | met |
| Tests cover each case (leases) | the cases above | met |
| Two logins on one issue publish two signals; neither overwrites the other | `two_logins_two_signals`, `two_web_sessions_on_one_issue_publish_two_branches` in `tests/live.test.sh` | met |
| `clear` and `sweep` leave the other login's signal | `clear_leaves_other_login`, `sweep_leaves_other_login` in `tests/live.test.sh` | met |
| A second session sees the first and must confirm | `second_session_exit_3_names_it`, `confirm_live_passes_and_records_note` in `tests/lock-verify.test.sh` | met |
| Tests cover each case (signals) | the cases above | met |

**Footprint.** `overlap.sh --outside 196`: `README.md`, `docs/home-checkout.md`, `scripts/cleanup.sh`, `skills/cleanup/SKILL.md`, `skills/init/SKILL.md`, `tests/cleanup-skill.test.sh`, `tests/cleanup.test.sh`, `tests/live-signal.test.sh`, `tests/readme.test.sh`. `plan.md` has no `### Round 2`, so this stays non-blocking (as F7); round 3's F24 fix is the reason for the cleanup and README entries.

**Round 3's finding** — F24 (blocking in round 3) — fixed by `1024471`, `a8a5687`, `326fb43` and `3be64bc`; F26 fixed by `678f245`; F29 fixed by `df86c45`. Checked in `scripts/cleanup.sh:195` (every segment `[A-Za-z0-9._-]+`, at most two after `<N>/`, so no metacharacter reaches the printed command) and the three pages.

**Independent review** (`opus`, description `QC review: issue #196 round 4`, given the criteria and the diff only). Its verdict: "With fixes", no Critical issue. It ran the cleanup, live, intake-lease, lock-verify, readme, live-signal and github suites: all pass. It reproduced issues 1 and 2 by hand; this pass re-ran `repro3.sh` and `repro1.sh` and got the same output. Its Declined-to-judge list (hooks run after the lease is published, a failed first take not restoring dropped waits, `sweep` removing the caller's own branch from another machine of the same login, confirmations kept per issue, login and machine, a transitional older-layout signal, the close skill's web step reading a commit message) was read; each is documented, transitional or outside the criteria.

**Documentation check.** The round 3 fixes read true. Defects found: a queue sentence that the steal does not honour (F30), the local-host checkout label (F31), and two summaries of close's sweep (F32).

**Findings**

- **F30 — blocking — `/codeo:implement`'s.** A steal jumps a waiter that queued during the stale hold. `scripts/intake.sh:1125-1128` (`lease steal`) refuses a steal ahead of the queue's head, but `queue_head` and `queue_rows` (`:787-831`) start a waiter's right of way at the latest of its `since` and the moment the lease last freed, and a held lease freed before the hold began. A steal needs `CODEO_LEASE_STALE_SECONDS` (default 24 h) of quiet and the grace is `CODEO_LEASE_GRACE_SECONDS` (1 h), so the grace of a wait recorded behind a stale holder has already run out when the steal happens. Reproduced (`repro3.sh`, `CODEO_LEASE_GRACE_SECONDS=2`, `CODEO_LEASE_STALE_SECONDS=0`): #1 takes `dev`, #2 waits, after 4 s #3, which never queued, steals `dev` with exit 0, then #2 steals it back. This contradicts the refusal's own text ("a steal does not jump the queue") and `docs/handoff.md` ("the clock never runs while the lease is held"; `docs/skills.md:192`). Cause (Phase 1): while the lease is held, the "freed" time the clock starts from is in the past, so the held period counts toward the waiter's grace. The plan's Task 9 said what to build; the code does not hold it, so the fix is the implementer's: while a lease is held, no waiter's right of way has begun (treat it as freeing now), with a test that steals behind a queued wait after the grace has elapsed.
- **F31 — non-blocking — `/codeo:implement`'s (a documentation gap, or `/codeo:plan`'s if the label is to change).** Two checkouts of one issue on one `host: local` machine, with one login, get the same label (`lib/machine.sh:51-67` `codeo_machine_label` falls back to the hostname). The second checkout then reads as the holder: its take prints "already holds", runs the hooks, and can release the first's lease (`repro1.sh`), and the two write one signal ref so `live.sh others` hides each from the other (`repro2.sh`). `docs/handoff.md` names `CODEO_MACHINE` only for containers that share a volume name. Not blocking: leases are taken by the container and web hosts, whose labels differ, and the home (local) checkout does not take one; the criterion is met wherever labels differ. A line on the lease and verify pages naming `CODEO_MACHINE` for this case closes it; a per-checkout hash in the local label is the larger option.
- **F32 — non-blocking — `/codeo:implement`'s.** `docs/skills.md:192` and the `description:` of `skills/close/SKILL.md:3` still say close sweeps "the issue's leftover live-signal branches"; `sweep` deletes only the caller's own, as the pages' other passages say.
- **F33 — non-blocking — `/codeo:implement`'s.** When a push reports failure but origin accepted it (a timeout after the server took it), a take's retry finds its own lease, exits 1 "a concurrent take … won", and leaves the lease published with no hook run (`scripts/intake.sh:1006-1011`). The message says to take again, which runs the hooks.
- Carried, unchanged and non-blocking: F22, F25, F27, F28, F6, F7, F11, F12 as recorded.

No issue was filed from this pass; the non-blocking findings are recorded here for `/codeo:triage`.

Environment: none configured; nothing to release or check.

**Routing: back to `/codeo:implement`** — fix F30 only: while a lease is held, no waiter's right of way has begun, so a steal by anyone but the head of the queue is refused, with a test that races a queued wait against a steal after the grace has elapsed. F31-F33 may ride the same round, and none sends the change back on its own.

### Round 5 — 2026-12-01

Graded base: a16c08f40cf2389f3f2c00d71484c7fefe290571

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0, so no `Behind:` line. `overlap.sh 196` printed nothing.

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true`. No `deploy=` line; no shared environment is configured.

**Build.** Suite `shell`, build command `true`: exit 0.

**Tests.** Suite `shell`, `bash tests/run.sh`, run whole at head `33e7067`: `all cases passed`, exit 0.

**Criteria.** All nine rows of round 4's table are unchanged by the round 5 diff (`scripts/intake.sh` +3 lines, one test case, two summaries of close's sweep) and were re-read against the tests that settle them, which pass in the full run above.

| Criterion | Settled by | Verdict |
|---|---|---|
| Releasing another login's lease is refused | release and release-all refusals in `tests/intake-lease.test.sh` | met |
| A second checkout of the same issue is told who holds it and does not re-run the hooks | take refusal naming holder and checkout before any hook (see F31) | met |
| A stale holder can be stolen with a recorded entry; a live holder cannot | `lease steal` cases and `leases/stolen/`; see F34 for the owner's steal while someone waits | met |
| Two simultaneous takers: one wins, the other runs no hooks | `same_identity_racer`, the different-issue race, `steal_owner_racer` | met |
| Tests cover each case (leases) | the cases above | met |
| Two logins on one issue publish two signals; neither overwrites the other | `tests/live.test.sh` | met |
| `clear` and `sweep` leave the other login's signal | `tests/live.test.sh` | met |
| A second session sees the first and must confirm | `tests/lock-verify.test.sh` | met |
| Tests cover each case (signals) | the cases above | met |

**Footprint.** `overlap.sh --outside 196` prints the same nine paths as round 4, non-blocking while `plan.md` has no `### Round 2` (as F7).

**Round 4's finding** — F30 (blocking in round 4) — fixed by `9d4fde9`: `queue_rows` treats a held lease as freeing now, and `steal_respects_queue_after_grace` shows a non-waiter's steal refused after the grace. F32 fixed by `7ae6d41`. Re-run here: a steal by #9 behind #5's wait is refused.

**Independent review** (`opus`, description `QC review: issue #196 round 5`, given the criteria and the diff only). Its verdict: not ready to merge. It ran the intake-lease, live, live-signal, lock-verify and close-skill suites: all pass. It wrote `qc5-queue.sh` and `qc5-dropwait.sh` in the scratchpad; this pass re-ran `qc5-queue.sh` and got the same output for Q1, Q2 and Q3.

**Documentation check.** `docs/handoff.md:402` says the issue's own owner steals "from another checkout" and needs no wait; the code refuses it while another issue waits (F34). Otherwise the queue pages read true after the fix.

**Findings**

- **F34 — blocking — `/codeo:implement`'s.** The owner of a held lease cannot take it over from another checkout while any other issue waits. In `lease steal` the queue check (`scripts/intake.sh:1129-1132`) runs before the owner check (`:1143-1146`), and since `9d4fde9` a wait is live for as long as the lease is held, so the refusal lasts as long as anyone waits and not just for the grace. `lease take`'s own refusal tells the owner to run `lease steal` (`:1005`), and that steal is refused. Reproduced (`qc5-queue.sh`, Q1): #7's owner steals from a second checkout with `LOCK_VERIFY_RC=0`, three seconds after #5 waits, grace 1 s: exit 1, "#5's turn … a steal does not jump the queue". `docs/handoff.md:402` and its flowchart say the owner is exempt from the stale wait and the queue check comes first; they disagree with each other and with the owner's case. Cause (Phase 1): round 5 made every wait binding while held, and the queue guard does not distinguish the issue taking over its own lease (which jumps nobody: it already held the place) from another issue's steal. Required: the owner's takeover of its own lease is not refused by the queue (the same issue stays at the front), a non-owner's steal still is, and the page and flowchart say so; a test for each, the owner's included.
- **F35 — non-blocking — `/codeo:implement`'s.** While a lease is held no wait ever lapses, so a stale holder with an abandoned wait ahead can be stolen only by that waiter, and the refusal's "keeps right of way until <time>" is always now plus the grace (Q2: both dated 2000-01-01, still "until 2026-12-01T19:19:57Z"), so a watch built on it never resolves. The way out is `release-all` for the abandoned wait. Not blocking: `/codeo:close` runs `release-all` for the issue it closes, and a waiter that abandons without closing is a rarer case; the refusal text could say "while it is held" instead of a time.
- **F36 — non-blocking — `/codeo:implement`'s (pre-existing, carried).** `release-all <M>` removes `waiting/*-<M>.md` without checking the login or checkout (`scripts/intake.sh:1263-1280`), so another login can drop a wait and then steal past it with a recorded steal but no record of the dropped wait (Q4, `qc5-dropwait.sh`). Leases are owner-checked; waits are not.
- **F37 — non-blocking — `/codeo:implement`'s (pre-existing, carried).** A lapsed waiter renewing its wait (`:1190-1195`) keeps its place and gets a new start of now, which pushes back every waiter behind it, including one whose turn has begun (Q3). `docs/handoff.md:398` states the rule, not the effect.
- **F38 — non-blocking — `/codeo:implement`'s.** A release commit stamped in the future starts the first waiter's right of way later than now (`:830`: the freed time is applied after the clamp to now), against `docs/handoff.md:398` ("never later than now"). A releaser whose clock runs ahead gives the grace plus the skew.
- Carried, unchanged and non-blocking: F22, F25, F27, F28, F31, F33, F6, F7, F11, F12 as recorded.

No issue was filed from this pass; the non-blocking findings are recorded here for `/codeo:triage`.

Environment: none configured; nothing to release or check.

**Routing: back to `/codeo:implement`** — fix F34 only: the owner's takeover of its own lease is exempt from the queue check, a non-owner's steal still is not, with a test for each and `docs/handoff.md:402` and its flowchart saying so. F35-F38 may ride the same round; none sends the change back on its own.


### Round 6 — 2026-12-01

Graded base: a16c08f40cf2389f3f2c00d71484c7fefe290571

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0, so no `Behind:` line. `overlap.sh 196` printed nothing.

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true`. No `deploy=` line; no shared environment is configured.

**Build.** Suite `shell`, build command `true`: exit 0.

**Tests.** Suite `shell`, `bash tests/run.sh`, run whole at head `6c9466b`: `all cases passed`, exit 0.

**Criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| Releasing another login's lease is refused | release and release-all refusals in `tests/intake-lease.test.sh`; `same_holder` | met |
| A second checkout of the same issue is told who holds it and does not re-run the hooks | take refusal naming holder and checkout before any hook (see F31) | met |
| A stale holder can be stolen with a recorded entry; a live holder cannot | `lease steal`; `leases/stolen/` cases, live-holder refusal, `steal_by_owner_is_not_held_by_the_queue`, `steal_by_same_issue_non_owner_meets_the_queue` | met |
| Two simultaneous takers: one wins, the other runs no hooks | `same_identity_racer`, the different-issue race, `steal_owner_racer` | met |
| Tests cover each case (leases) | the cases above | met |
| Two logins on one issue publish two signals; neither overwrites the other | `tests/live.test.sh` | met |
| `clear` and `sweep` leave the other login's signal | `tests/live.test.sh` | met |
| A second session sees the first and must confirm | `tests/lock-verify.test.sh` | met |
| Tests cover each case (signals) | the cases above | met |

**Footprint.** `overlap.sh --outside 196` prints the same nine paths as rounds 4 and 5, non-blocking while `plan.md` has no `### Round 2` (as F7).

**Round 5's finding** — F34 (blocking in round 5) — fixed by `b524412`: `lease steal` works out whether the caller is the lease issue's own owner before the queue check and skips the queue for that caller only. Checked in `scripts/intake.sh:1129-1138` and by the two new cases; the steal paragraph and flowchart in `docs/handoff.md` say the same. F30 and F32 stay fixed.

**Independent review** (`opus`, description `QC review: issue #196 round 6`, given the criteria and the diff only). Its verdict: "with fixes", no Critical issue. It judged the round 6 change correct, documented accurately and tested (the owner check ahead of the queue; the live-signal and branch-readable checks still apply after it), and ran the intake-lease, live and lock-verify suites: all pass. Its two Important findings repeat F35, and its Minor is F39 below.

**Documentation check.** The steal paragraph and flowchart in `docs/handoff.md` match the code in what is checked and in what order; no defect found in the pages the diff touches.

**Findings**

- **F35 — non-blocking — `/codeo:implement`'s (carried from round 5, restated).** While a lease is held no wait lapses (`scripts/intake.sh:805`, `:830-832`), so a stale holder with a departed waiter ahead can be stolen only by that waiter, and the refusal's "keeps right of way until <time>" is always now plus the grace (`:848`), so it moves on every call. The reviewer reproduced it (`qc6-repro.sh`, case B) and called it a deadlock with no command to clear it; that part is wrong: `lease release-all <M>` removes `#M`'s wait (F36), and `/codeo:close` runs it for the issue it closes. It stays non-blocking for the round 5 reasons: it needs a waiter that left without closing, the criterion holds for every holder with no stale waiter ahead, the behaviour was chosen to close F30 and is pinned by `steal_respects_queue_after_grace`, and a fix is a design choice (when does a held-lease wait lapse) the plan did not settle. The refusal could name `release-all` and say "while the lease is held" instead of a time.
- **F39 — non-blocking — `/codeo:implement`'s.** An owner's steal is guarded by the live signal only, not by the lease's age, so a second checkout of the same owner can steal the lease seconds after the first steal, while the first is still inside its hooks (`:1131-1155`; `qc6-repro.sh`, case A: box-c exits 0 with `stolen-from: #7 by alice in box-b`). `hooks/live-signal.sh` beats on every prompt, so the first checkout normally has a fresh signal; it shows when the script is run by hand or a beat fails.
- Carried, unchanged and non-blocking: F22, F25, F27, F28, F31, F33, F36, F37, F38, F6, F7, F11, F12 as recorded.

No issue was filed from this pass; the non-blocking findings are recorded here for `/codeo:triage`.

Environment: none configured; nothing to release or check.

**Verdict: clear — forward to `/codeo:close`.**


## Log

- 2026-12-01 — round 1 stopped at step 2: Q1 raised (overlap with #256 on `tests/live-signal.test.sh`) · cost: codeo 1.0.14 · 0m · opus-5-5 90k in + 574k cached / 2k out
- 2026-12-01 — round 1: Q1 answered (A), build, suite, criteria and review run; back to `/codeo:implement` on F1-F4 · cost: codeo 1.0.14 · 21m · opus-5-5 268k in + 5.2M cached / 36k out · sonnet-5-5 116k in + 1.3M cached / 10k out
- 2026-12-01 — round 2: build, suite, criteria and review run; back to `/codeo:implement` on F13-F16 · cost: codeo 1.0.14 · 6m · opus-5-5 359k in + 5M cached / 33k out · sonnet-5-5 27k in + 1.2M cached / 6k out
- 2026-12-01 — round 3: build, suite, criteria and review run; back to `/codeo:implement` on F24 · cost: codeo 1.0.14 · 8m · opus-5-5 257k in + 4.3M cached / 31k out · sonnet-5-5 109k in + 554k cached / 2k out
- 2026-12-01 — round 4: build, suite, criteria and review run; back to `/codeo:implement` on F30 · cost: codeo 1.0.14 · 8m · opus-5-5 326k in + 4M cached / 26k out · sonnet-5-5 174k in + 609k cached / 2k out
- 2026-12-01 — round 5: build, suite, criteria and review run; back to `/codeo:implement` on F34 · cost: codeo 1.0.14 · 6m · opus-5-5 204k in + 1.9M cached / 13k out · sonnet-5-5 26k in + 527k cached / 2k out
- 2026-12-01 — round 6: build, suite, criteria and review run; clear, forward to `/codeo:close` · cost: codeo 1.0.14 · 5m · opus-5-5 255k in + 1.8M cached / 13k out · sonnet-5-5 167k in + 405k cached / 3k out
