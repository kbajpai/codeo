# Issue #196 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/196 |
| Branch | `feat/196-own-expire-shared-environment-leases` |
| Updated | 2026-12-01 |

## Where this stands

Round 1 done. All 11 tasks of `docs/plans/2026-12-01-own-expire-leases-and-signals-196.md` are built, reviewed and committed. Ready for `/codeo:qc`.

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

## Log

- 2026-12-01 — round 1: plan tasks 1-11 built and reviewed, final review fix wave applied · cost: codeo 1.0.14 · 149m · sonnet-5-5 2M in + 50.6M cached / 317k out
