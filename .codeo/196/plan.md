# Issue #196 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/196 |
| Branch | `feat/196-own-expire-shared-environment-leases` |
| Updated | 2026-11-30 |

## Where this stands

Plan approved and written to `docs/plans/2026-12-01-own-expire-leases-and-signals-196.md`; hand-off to `/codeo:implement`.

## Questions

### Q1 — When is a lease holder "stale" enough to be stolen from?

**Why it matters:** the issue says a steal is allowed "only when the holder's live signal is stale". Today a signal stops reading as live 15 minutes after the last prompt or tool call (`CODEO_LIVE_TTL_SECONDS`, 900), and a session that ends cleanly deletes its signal at once. A lease is meant to outlive a session: `skill:<name>` is held from `plan` to `close`, and the environment from the first environment task to qc's clear verdict. So under the plain reading, every holder who closes a laptop or goes to lunch is stealable 15 minutes later. The answer decides whether the steal test reads the signal alone or also an age, and whether `beat` has to renew anything on the lease.
**Options:**
- **A. Signal only.** No signal from the holder's login and checkout within the live TTL means stale. Simplest, and the steal is audited with a reason; but any idle holder can be stolen from.
- **B. Signal and a minimum age (my pick).** Stale means no live signal *and* the holder's last sign of life (the lease's `since:`, or the newest beat seen for it) is older than a separate bound, `CODEO_LEASE_STALE_SECONDS`, default 24 hours. A crashed holder is recoverable the next day; an idle one is not robbed over lunch. Costs one more setting.
- **C. As B, with a different default** (say which: 1 hour, 4 hours, …).

**Answer:**
B, my pick (the engineer: "Go with your picks", in the conversation, 2026-11-30). Stale means no live signal and no sign of life within `CODEO_LEASE_STALE_SECONDS`, default 24 hours.

### Q2 — Same issue, different checkout or different login: what may it do with the issue's lease?

**Why it matters:** the criteria say releasing another login's lease is refused, and a second checkout of the same issue "is told who holds it and does not re-run the hooks". Two legitimate cases cross that line: the same engineer moves the workflow to a new container (same login, new checkout), and a workflow is taken over through `/codeo:init`'s resume (new owner, old `by:`). Under the strict reading both are locked out of their own issue's lease, `/codeo:close`'s `release-all` included, until the old holder counts as stale under Q1. The answer decides whether `release` and `take` have a third path between "holder" and "steal".
**Options:**
- **A. Strict.** Only the lease's own login and checkout release or re-take it. Everyone else, same issue or not, waits for staleness and uses `steal`. One rule; a moved or taken-over workflow may wait up to the Q1 bound.
- **B. The issue's recorded owner may take its own issue's lease over, audited (my pick).** When the caller passes `lock.sh verify` as owner of the lease's issue, `lease steal` is allowed without the staleness test, with the same recorded entry and reason. A second checkout that is not the recorded owner still gets the strict rule. A plain `take` or `release` from another checkout is refused either way and names the holder and the `steal` command.
- **C. Same login is enough.** Any checkout of the lease's login may release or re-take, with no entry. Cheapest, but it drops the "(and checkout)" half of the requirement and the hooks would run in a second checkout.

**Answer:**
B, my pick (the engineer: "Go with your picks"). The issue's recorded owner may steal its own issue's lease from another checkout, audited.

### Q3 — May issue #M steal a stale lease held by a different issue #N, and does the queue still bind?

**Why it matters:** decides the shape of the command and its refusals. A steal that ignores the queue lets the stealer jump waiters who hold right of way; a steal that only frees the lease leaves the stealer to race for it.
**Options:**
- **A. One verb, queue respected (my pick).** `lease steal <resource> <N> "<reason>"` moves the lease to #N in one commit, from any stale holder (another issue's or its own issue's other checkout). It is refused when another waiter has right of way, naming whose turn it is, exactly as `take` is today.
- **B. Steal only frees.** `steal` removes the stale lease with its recorded entry and grants nothing; `take` follows as usual. Two commands and a window between them.
- **C. Same issue only.** A stale lease of another issue cannot be stolen at all; only a second checkout or login of the *same* issue may steal. Then a crashed holder on #N blocks #M until someone on #N acts.

**Answer:**
A, my pick (the engineer: "Go with your picks"). One verb, `lease steal`, queue respected.

### Q4 — Where is a second session shown the first one's signal, how often is it asked, and does the same login on another machine count?

**Why it matters:** the criterion is "a second session sees the first and must confirm", and a hard refusal is out of scope. Signals are published by hooks that must stay silent, so the asking has to live in a step the engineer is already in. This decides which script and which skills change, and what gets recorded.
**Options:**
- **A. At every pipeline step, once per other session (my pick).** `lock.sh verify` (step 0 of `plan`, `implement`, `qc`, `close`) fetches the signals and, when another session is live on this issue, exits with a new status and one line naming login, machine, host and age. The skill asks the engineer; on a yes it re-runs with `--confirm-live "<their words>"`, which appends one line under `init.md`'s `## Notes` (like the override line) and remembers that login and machine in this checkout, so the same session is not asked about again.
- **B. At every step, every time.** As A without the memory: asked at each step while the other session is live. Nothing local to keep; more prompts.
- **C. Only at `/codeo:init` (start and resume).** One place to change; a session that appears mid-workflow is never shown.

Also say whether **the same login on a different machine** counts as "another session" (my pick: yes, it is how one engineer's two containers find each other) or only a different login.

**Answer:**
A, my pick (the engineer: "Go with your picks"): at every pipeline step through `lock.sh verify`, once per other session. The same login on another machine counts as another session.

### Q5 — One plan and one pull request, or leases and live signals split?

**Why it matters:** the two halves are coupled one way only: the steal test (leases) reads owned signals (live). One plan orders signals first, then leases, in a single review of roughly 12-14 tasks. Two plans mean a second issue, filed through `/codeo:issue`, and this one shrinking to the signals half, with the lease criteria moved there.
**Options:** one plan, one pull request, signals before leases (my pick; #197 was handled this way) · split into two issues · no preference, you pick.

**Answer:**
One plan, one pull request, signals before leases (the engineer: "Go with your picks").

## Notes

Calls I intend to make without asking; say so in any answer if one is wrong.

- **Owned signals: the login goes in the ref path**, `refs/codeo/live/<N>/<login>/<machine>` and `refs/heads/codeo-live/<N>/<login>/<machine>`, not `--force-with-lease` on the shared ref. Only separate refs satisfy "two logins publish two signals". `list` and `fetch` keep reading the old two-level refs that codeo 1.0.14 and earlier publish; `clear` and `sweep` delete only refs under the caller's login, plus an old-layout ref whose message names the caller as `user:`.
- **Every lease is owned, not only the environment's.** This project configures no environment; its only resource is the parameterised `skill`. The `by:` and checkout checks, the steal and the queue change apply to all leases; only the hook ordering is environment-specific.
- **The lease records `checkout:`**, the same machine label the live signal uses, next to `by:`. A lease verb that cannot resolve a login (`codeo_whoami`, the unverified web login included) is refused rather than falling back to `git config user.email`. An old lease with no `checkout:` line is compared on login alone, and said so.
- **Take first, then hooks.** `take` publishes the lease (the compare-and-swap), then runs `start`, `preflight`, `activate`. A taker who loses the push has run no hook and runs no `revoke`. A winner whose hook fails removes its own lease in a second commit and runs `revoke`; so does an interrupted one.
- **The recorded steal entry** is one file per steal on the intake branch, `leases/stolen/<resource>-<N>-<n>.md` (who, from whom, when, the holder's last beat, the reason), never deleted, plus a `stolen-from:` line on the new lease. One file per steal, so two steals never write the same file.
- **Queue order comes from the intake branch's history**: the order in which origin accepted the commits that wrote each wait, not the `since:` each writer stamped. The right-of-way *duration* still compares commit times with the reader's clock; that limit is documented, since git has no server clock.
- **Overlap check at the draft:** `inflight.sh --except 196` shows one other workflow, #256 (`fix/256-close-239-243-code-test`, kbajpai, at `init`, no footprint yet, nothing changed). Nothing to compare until it has a plan; `overlap.sh` runs again at step 10.

### Footprint

```
files:      lib/machine.sh, scripts/live.sh, scripts/github.sh, scripts/lock.sh, scripts/intake.sh, skills/plan/SKILL.md, skills/implement/SKILL.md, skills/qc/SKILL.md, skills/close/SKILL.md, tests/live.test.sh, tests/github.test.sh, tests/lock-verify.test.sh, tests/intake-lease.test.sh, tests/plan-skill.test.sh, tests/implement-skill.test.sh, tests/qc-skill.test.sh, tests/close-skill.test.sh, tests/fixtures/skills-inventory.rules.sha256, docs/handoff.md, docs/dossier.md, docs/skills.md, docs/skills-inventory.md, changelog.d/196.md
wiki:       none
exclusive:  skill:plan, skill:implement, skill:qc, skill:close
sequenced:  none
```

## Outcome

- **Plan:** `docs/plans/2026-12-01-own-expire-leases-and-signals-196.md` (11 tasks, unstaged for review). Shape: an executable plan under `docs/plans`, no separate reference doc.
- **Decisions:** stale means no live signal and no sign of life within `CODEO_LEASE_STALE_SECONDS` (default 86400); the issue's recorded owner may steal its own issue's lease without the age bound, a live signal still refuses; one verb, `lease steal`, queue respected; `lock.sh verify` exits 3 once per other live session until `--confirm-live`, the same login on another machine counts; one plan, one pull request, signals before leases; the login goes in the signal ref path; queue order is origin's acceptance order.
- **Rejected:** signal-only staleness; strict ownership with no third path; a steal that only frees the lease; asking at `init` only or at every step every time; two issues; `--force-with-lease` on a shared signal ref; trusting `since:` for queue order.
- **Documentation:** `docs/handoff.md`, `docs/dossier.md`, `docs/skills.md`, `docs/skills-inventory.md`, plus `changelog.d/196.md` (Task 11).
- **Footprint:** under `## Notes`; exclusive `skill:plan`, `skill:implement`, `skill:qc`, `skill:close`, all four leased to #196. No overlap with #256.

## Log

- 2026-11-30 — Q1-Q5 raised · cost: codeo 1.0.14 · 2m · fable-5-2 127k in + 739k cached / 3k out
- 2026-11-30 — Q1-Q5 answered, plan drafted for review · cost: codeo 1.0.14 · 20m · fable-5-2 141k in + 1.2M cached / 12k out · sonnet-5-5 176k in + 1.1M cached / 30k out
- 2026-12-01 — plan approved and written, footprint checked, four skill leases taken · cost: codeo 1.0.14 · 122m total · fable-5-2 141k in + 1.2M cached / 12k out · sonnet-5-5 242k in + 1.8M cached / 33k out
