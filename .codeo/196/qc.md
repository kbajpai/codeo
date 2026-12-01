# Issue #196 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/196 |
| Branch | `feat/196-own-expire-shared-environment-leases` |
| Updated | 2026-12-01 |

## Where this stands

Round 1 done. The build and the full suite pass, but four findings block the merge (F1-F4): a same-identity take race that runs the loser's hooks, wrong hosted-web cleanup text in `skills/close/SKILL.md`, `lease check` exiting 1 when the caller's identity cannot be resolved, and a failed steal that never fires `hooks.onLeaseChange` while `docs/handoff.md` calls the net state unchanged. Sent back to `/codeo:implement`.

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

## Log

- 2026-12-01 — round 1 stopped at step 2: Q1 raised (overlap with #256 on `tests/live-signal.test.sh`) · cost: codeo 1.0.14 · 0m · opus-5-5 90k in + 574k cached / 2k out
- 2026-12-01 — round 1: Q1 answered (A), build, suite, criteria and review run; back to `/codeo:implement` on F1-F4 · cost: codeo 1.0.14 · 21m · opus-5-5 268k in + 5.2M cached / 36k out · sonnet-5-5 116k in + 1.3M cached / 10k out
