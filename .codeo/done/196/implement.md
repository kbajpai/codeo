# Issue #196 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/196 |
| Branch | `feat/196-own-expire-shared-environment-leases` |
| Updated | 2026-12-01 |

## Where this stands

Round 3 done (the answer to `qc.md` round 2): F13-F16 and the cheap non-blocking items F17-F21 and F23 are fixed, and the full suite passes. Ready for `/codeo:qc`.

## Questions

None. The plan settled the design; no question was raised in this step.

## Notes

- Work was dispatched through `superpowers:subagent-driven-development`, every dispatch on the configured subagent model (`sonnet`), never escalated. Each task had one implementer and one reviewer; five tasks (6, 7, 9, 10, 11) needed one fix round each, and one final whole-branch fix wave followed.
- No shared environment is configured, so no lease was taken or deployed here and there is no `Deployed revision`.

## Outcome

### Round 1

**Built** (17 code and documentation commits, `4f72a02`..`995e84e`):

1. `lib/machine.sh`: the machine label (`codeo_machine_label`, `codeo_ref_label`, `codeo_lock_field`) and `codeo_effective_host`, shared by signals and leases.
2. `scripts/github.sh`: `ref put|delete` accepts `refs/codeo/live/<issue>/<login>/<machine>`.
3. `scripts/live.sh`: one signal per login and machine; `clear` removes only the caller's own.
4. `live.sh sweep`: removes only the caller's own web branches, plus older-layout branches naming the caller.
5. `live.sh others` and `lock.sh verify`: exit 3 naming another live session, `--confirm-live`, `--no-live`; an unreadable signal passes with a note.
6. `intake.sh` leases record `by:` and `checkout:`; `take`, `release`, `release-all` and `check` refuse the wrong caller; `release-all` exits 1 when it leaves a foreign lease; `lease list --tsv` has a sixth column. An old lease with no `checkout:` still matches its own caller by login or `git config user.email`.
7. Queue order is the order origin accepted the waits; durations are clamped; renewal keeps a wait's position and a removed-and-recorded wait goes last.
8. `take` publishes the lease first, then runs the hooks; a failing hook on a first take removes the lease and runs `revoke`; a holder's re-take keeps its lease; a take that loses the push runs no hook and no `revoke`.
9. `intake.sh lease steal <resource> <N> "<reason>"`: refusals (not held, caller holds, queue, live or unreadable signal, unreadable branch, stale bound with the owner path), one audited commit with a `leases/stolen/` record and `stolen-from:`.
10. Skill text for `plan`, `implement`, `qc` and `close`: the exit-3 confirmation, steal only on the engineer's words, the `release-all` exit 1, and the corrected hook-refusal wording; `skills/init/SKILL.md` lists the sixth column. Pins and `docs/skills-inventory.md` updated.
11. Documentation: `docs/handoff.md`, `docs/dossier.md`, `docs/skills.md`, `docs/skills-inventory.md`, `changelog.d/196.md`.

**Documentation pages changed:** `docs/handoff.md`, `docs/dossier.md`, `docs/skills.md`, `docs/skills-inventory.md`, plus `changelog.d/196.md`.

**Build result:** the configured suite `shell` has build command `true`, which exits 0. Grading the full test suite belongs to `/codeo:qc`; each task's own suite and the full `bash tests/run.sh` passed at every commit.

**Deviations from the plan, and why:**

- Task 3 widened `sweep`'s regex first and Task 4 tightened it; no residue.
- Task 8 required a published lease that a failing hook removes in a second commit; `hooks.onLeaseChange` does not fire for that pair (net state unchanged), and `docs/handoff.md` says so.
- Task 9: the steal on an environment resource also requires the branch to contain `origin/<base>` (as `take` does); the owner path also requires the lock's issue to equal the lease's issue; an unreadable lease branch refuses a non-owner (fail closed, after a `git ls-remote` probe).
- The final review found that the lease's checkout label and the signal's machine label differed in a hosted web session with a `host: local` lock, which would have let a steal miss a live holder. Both now call `codeo_effective_host`, with tests on the real label path.
- Task 10 also corrected the `implement` and `qc` text that said a refused hook meant "nothing was published", and `skills/init/SKILL.md` (outside the plan's file list, one sentence).

**Plan gaps and follow-ups, not done here (each belongs to `/codeo:issue`):**

- `scripts/cleanup.sh` (the leftover-branch regex), `skills/cleanup/SKILL.md:60` and the `/codeo:cleanup` text in `docs/skills.md` recognise only the older `codeo-live/<N>/<machine>` shape, so a leftover per-login web branch is not listed. `changelog.d/196.md` says so.
- `README.md` around lines 460-466 still describes the hook order before the lease is published and says `hooks.onLeaseChange` runs "after every lease change that reaches origin". `README.md` was not in the plan's footprint.
- In `/codeo:close`'s stash path, after `release-all` exits 1 the assignee is still removed and the board card is still moved to Ready, as for any failed release, so the card can read Ready while another checkout still holds a lease.
- A lease released from a checkout with no lock gets a different checkout label (hostname) than the one it was taken under; the issue's owner recovers it with `lease steal`. Documented in `docs/handoff.md`.
- Deferred minors from the reviews (none blocks): a few tests depend on state left by an earlier case; no test for an owner takeover on an unreadable branch, for an email-owned lease steal, or for an environment steal that loses the race; SIGKILL and SIGHUP between publish and the end of the hooks leave the lease for a manual `release`.


### Round 2 — 2026-12-01
(send-back from qc.md round 1)

**Base sync.** `sync-main.sh` merged `origin/main` (1 commit, `f203df8`); `also changed on main: tests/live-signal.test.sh` (#256's `run_settings` status file). Re-checked against this branch's per-login ref edits to the same file: the merge was clean and `bash tests/live-signal.test.sh` prints `all cases passed`. `overlap.sh 196`: no overlap.

**Findings checked against the code before work** (`superpowers:receiving-code-review`): F1-F4 each held; F2 and F3 were read in the code and the other two reproduced by the reviewer. All four became work.

**Built** (commits `6f99035`..`88bde93`, subagent model `sonnet`, one implementer for the code and one for the text, each with a scoped re-review):

1. F1 `6f99035`, `1ead1b8`: a take whose push was lost never re-runs the environment hooks or `revoke` for a same-login, same-checkout racer; it exits 1 saying a concurrent take won. Every lease commit carries a per-process nonce, so two such takers in one second cannot push identical commits (the first fix alone left that open). Tests `same_identity_racer` (ok, fail, same_second).
2. F3 `2740676`: `lease check` exits 2 when it cannot tell who is asking; the write verbs still exit 1. Test `check_exits_2_when_identity_cannot_be_resolved`.
3. F4 `c2854ef`: `abort_take` fires `hooks.onLeaseChange` for its removal when the removal lands and the net state changed: always after a failed steal, after a failed take only when it dropped waits. Three tests.
4. F5 `ba31e63`: `abort_take` removes only the lease this login and checkout holds. Test `abort_take_leaves_a_lease_another_checkout_now_holds`.
5. F2 `becda2d`, `f71d102`: `skills/close/SKILL.md` steps 16 and 17 and the two "Deletes" bullets name the caller's own `<login>/<machine>` web branches; another login's is never given a delete command; the login keeps its case. Close-skill pins updated.
6. F4 text, F8, F9 `3449b27`: `docs/handoff.md` and `changelog.d/196.md` say what a failed take or steal leaves and what `onLeaseChange` fires; the right-of-way clock wording and the `by:` fallback wording match the code.
7. Review follow-ups `47fd4ea`, `88bde93`: the `lease check` exit-2 contract in the `scripts/intake.sh` header, `docs/handoff.md` and `skills/qc/SKILL.md`; the `scripts/live.sh` sweep header.

**Documentation pages changed:** `docs/handoff.md`, `skills/close/SKILL.md`, `skills/qc/SKILL.md`, `changelog.d/196.md`.

**Build result:** suite `shell`, build command `true`: exit 0. Full `bash tests/run.sh` at head: `all cases passed`. No shared environment is configured, so no lease or deploy applies.

**Deviations and follow-ups, none blocking:**

- The `lost` guard in `lease take` also applies to resources with no hooks, and its message says "runs its own hooks"; for such a resource a lost-then-identical-holder race now exits 1 where it used to say "already holds". Matches F1's requirement; the wording is not tuned for hook-less resources.
- The nonce uses `date +%s%N`; on BSD `%N` is literal, leaving pid and `$RANDOM`, which still separate same-machine racers.
- Not done (qc F6, F7, F10, F11, F12): the queue place a failed first take loses; `README.md`, `scripts/cleanup.sh` and `skills/cleanup/SKILL.md` for per-login web branches; the signal user and lease `by:` coming from different sources; old-layout signal refs that `clear` never deletes; the `--override` re-run wording in the exit-3 skill text. Each belongs to `/codeo:issue`; none was filed.


### Round 3 — 2026-12-01
(send-back from qc.md round 2)

**Base sync.** `sync-main.sh`: the branch already contains `origin/main`; `overlap.sh 196` printed nothing.

**Findings checked against the code before work** (`superpowers:receiving-code-review`): F14, F15 and F16 were read in `scripts/live.sh`, `scripts/lock.sh` and `docs/handoff.md` and held; F13 was reproduced by the reviewer in 3 of 3 rounds. All four became work.

**Built** (commits `e045429`..`2590f79`, subagent model `sonnet`, one implementer for the code and one for the text, each with a scoped re-review that found one further defect in the first fix, noted below):

1. F13 `7ab5f37`, `11890d4`: a steal that lost its push to a concurrent steal or take by the same issue changes nothing, runs no hook and exits 1. The refusal fires only when the lease file differs from this invocation's first read, so a push lost to an unrelated commit on the intake branch retries as before (the first version refused on any lost push; the re-review caught it). Tests `steal_owner_racer` (distinct and same-second) and the unrelated-commit case.
2. F14 `ff98b91`: the signal's user is a login resolved through `github.sh user login`, cached in the git directory (`codeo-live-login`); `beat` checks its throttle before calling out; `clear` uses the cache first; with no login nothing is published and `others` prints nothing. The `git config user.name` and issue-assignee fallbacks are gone from the ref path. Six new or reworked cases; the tests that pinned the old fallbacks now pin the new rule.
3. F21 `e045429`: a take refusal names `in <checkout>` only when the lease records one.
4. F15 `63ebebb`: `scripts/lock.sh` header, `docs/handoff.md` and the four skills' step 0 say that `--override` with a live session exits 3 before recording, and that the re-run passes the same `--override` beside `--confirm-live`.
5. F16 `3f8d2e7`: the "information only" sentences say that `lock.sh verify` asks and `lease steal` refuses on a live signal, which never decides ownership.
6. F17, F20, F18, F19, F23 `7d0cdeb`, `673503d`, `6805551`, `1a299d5`, `a1c6989`, `1f60b9e`: the QC lease-check exit-1 text, the holder's re-take two output lines, the checkout-less lease's `lease check`, the stuck lease after a refused removal, and the `intake.sh` header's verb list.
7. `dfb1037`, `b68d695`, `2590f79`: `docs/handoff.md`, `docs/home-checkout.md` and `changelog.d/196.md` describe the resolved-login signal, the `clear` bounds, "once per throttle window" and the steal-race refusal; the web-signal docs pin names the login cache.

**Documentation pages changed:** `docs/handoff.md`, `docs/home-checkout.md`, `skills/plan`, `implement`, `qc` and `close` `SKILL.md`, `changelog.d/196.md`.

**Build result:** suite `shell`, build command `true`: exit 0. Full `bash tests/run.sh` at head: `all cases passed`. No shared environment is configured, so no lease or deploy applies.

**Deviations and follow-ups, none blocking** (all from the re-review, left as they are):

- With no resolvable login `live.sh others` prints nothing and exits 0, so `lock.sh verify` skips the live-session question silently rather than noting unreadable signals. The docs state it; making `others` exit 1 would have `verify` print the note.
- `clear` with no cached login makes one bounded lookup and up to two deletes (24 s at the default timeout against a 20 s hook); with a cached login it makes at most the two deletes.
- A cached login from another account is used first by `clear` and when a lookup fails; negligible.
- The `STUB_ASSIGNEE` handling in the `tests/live.test.sh` stub stays: the web no-login test uses it to prove an assignee never names a signal.
- Not done (qc F6, F7, F11, F12, F22): the queue place a failed first take loses; `README.md`, `scripts/cleanup.sh` and `skills/cleanup/SKILL.md` for per-login web branches; old-layout signal refs that `clear` never deletes; a take that reports success after an interruption between the push and the trap. Each belongs to `/codeo:issue`; none was filed.

### Round 4 — 2026-12-01
(send-back from qc.md round 3)

**Base sync.** `sync-main.sh`: the branch already contains `origin/main`; `overlap.sh 196` printed nothing.

**Findings checked against the code before work** (`superpowers:receiving-code-review`): F24 was read in `scripts/cleanup.sh:195`, `README.md:397`, `docs/skills.md:214` and `skills/close/SKILL.md:642` and held. F26 and F29 were read and held. F25, F27 and F28 are behaviour changes outside the blocking fix and were left.

**Ruling.** F24 offered two fixes (teach `cleanup.sh` the `<login>/<machine>` shape, or correct the three sentences and file the gap). The first was chosen, because the second leaves another login's web branches with nothing to find them. It costs one regular expression, its tests and the pages that describe it; if the engineer prefers the other route it is a revert of `1024471` and `a8a5687` plus three corrected sentences.

**Built** (commits `1024471`..`3be64bc`, subagent model `sonnet`, one implementer; this skill read the diff and ran the full suite itself):

1. F24 `1024471`: `leftover_proof` accepts `codeo-live/<N>/<segment>` and `codeo-live/<N>/<segment>/<segment>`, every login's, each segment only letters, digits, `.`, `_`, `-`; a third segment, an empty one or metacharacters are skipped as before. New cases in `tests/cleanup.test.sh` failed first.
2. F24 `a8a5687`, `326fb43`, `3be64bc`: `skills/cleanup/SKILL.md`, `docs/skills.md`, `README.md` and `changelog.d/196.md` name the per-login branch and say close deletes the caller's own; the skill and readme pins follow (`326fb43` had a shell syntax error in a pin, `3be64bc` fixed it).
3. F26 `678f245`: the `scripts/live.sh` sweep header says what sweep reads and deletes.
4. F29 `df86c45`: `docs/home-checkout.md` says `live.sh` publishes only when a login is cached or resolvable.

**Documentation pages changed:** `README.md`, `docs/skills.md`, `docs/home-checkout.md`, `skills/cleanup/SKILL.md`, `changelog.d/196.md`.

**Build result:** suite `shell`, build command `true`: exit 0. Full `bash tests/run.sh` at head `3be64bc`: `all cases passed`. No shared environment is configured.

**Deviations and follow-ups, none blocking:** F25 (a second take in one checkout during a first take's hooks), F27 (an owner's steal between its checkouts meets another issue's wait), F28 (`sweep` trusting an old-layout branch's `user:`), F22 and the items listed in round 3 are not done and none was filed; each belongs to `/codeo:issue`. The history carries a broken commit `326fb43` followed by its fix `3be64bc`; history on a pushed branch is only added to.

### Round 5 — 2026-12-01
(send-back from qc.md round 4)

**Base sync.** `sync-main.sh`: the branch already contains `origin/main`; `overlap.sh 196` printed nothing.

**Built.**
- F30 (blocking in round 4), `9d4fde9`: `queue_rows` treats a held lease as freeing now, so no waiter's right of way has begun while the lease is held and a steal by anyone but the head of the queue is refused. Test `steal_respects_queue_after_grace` waits past the grace behind a stale holder, shows a non-waiter's steal refused, and the head's steal succeeds.
- F32 (non-blocking), `7ae6d41`: `docs/skills.md` and the `skills/close/SKILL.md` description say close sweeps the caller's own leftover signal branches; the pin in `tests/live-signal.test.sh` follows.

**Build result:** suite `shell`, build command `true`: exit 0. Full `bash tests/run.sh` at `7ae6d41`: `all cases passed`. No shared environment is configured.

**Deferred, non-blocking:** F31 (two local checkouts on one host share a label), F33 (a push that failed after origin accepted it), and F22, F25, F27, F28, unchanged.


### Round 6 — 2026-12-01
(send-back from qc.md round 5)

**Base sync.** `sync-main.sh`: the branch already contains `origin/main`; `overlap.sh 196` printed nothing.

**Built.**
- F34 (blocking in round 5), `b524412`: `lease steal` computes whether the caller is the lease issue's own owner (the lock names the issue and `lock.sh verify --no-live` passes) before the queue check, and skips the queue for that caller; every other steal still meets it. Tests `steal_by_owner_is_not_held_by_the_queue` (the owner steals from a second checkout while #5 waits past the grace) and `steal_by_same_issue_non_owner_meets_the_queue` (the same issue without a verified owner is refused). `docs/handoff.md` (the steal paragraph and its flowchart) says the owner's takeover is exempt from the queue.

**Build result:** suite `shell`, build command `true`: exit 0. Full `bash tests/run.sh` at `b524412`: `all cases passed`. No shared environment is configured.

**Deferred, non-blocking:** F35 (a held lease starts no wait's lapse, so an abandoned head blocks other steals and the refusal's "until" moves), F36 (`release-all` drops any login's wait), F37 (a renewed wait pushes back those behind it), F38 (a future-stamped release delays the first waiter's start), F31, F33, F22, F25, F27 and F28, unchanged.


## Log

- 2026-12-01 — round 1: plan tasks 1-11 built and reviewed, final review fix wave applied · cost: codeo 1.0.14 · 149m · sonnet-5-5 2M in + 50.6M cached / 317k out
- 2026-12-01 — round 2: qc round 1 sent back F1-F4; fixed with F5, F8, F9 · cost: codeo 1.0.14 · 44m · sonnet-5-5 288k in + 11.8M cached / 63k out
- 2026-12-01 — round 3: qc round 2 sent back F13-F16; fixed with F17-F21, F23 · cost: codeo 1.0.14 · 40m · sonnet-5-5 417k in + 11.2M cached / 61k out
- 2026-12-01 — round 4: qc round 3 sent back F24; fixed with F26, F29 · cost: codeo 1.0.14 · 14m · sonnet-5-5 102k in + 3.1M cached / 17k out
- 2026-12-01 — round 5: qc round 4 sent back F30; fixed with F32 · cost: codeo 1.0.14 · 10m · sonnet-5-5 88k in + 1.2M cached / 4k out
- 2026-12-01 — round 6: qc round 5 sent back F34; fixed · cost: codeo 1.0.14 · 10m · sonnet-5-5 19k in + 1.8M cached / 5k out
