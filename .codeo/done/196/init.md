# Issue #196 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/196 |
| Branch | `feat/196-own-expire-shared-environment-leases` |
| Owner | kbajpai |
| Updated | 2026-11-30 |

## Where this stands

Branch `feat/196-own-expire-shared-environment-leases` cut off `main` at f8d43bc and pushed. Nothing is open. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2026-11-30 — started by the engineer's `/codeo:init` command after the card was marked Ready by `/codeo:triage`; nothing in this file is open.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/196 — Own and expire shared-environment leases and live signals, with an audited takeover |
| State | open · labels `enhancement`, `priority: high` |
| Branch | `feat/196-own-expire-shared-environment-leases` off `main` at f8d43bc |
| Board | Ready → In progress |

**Problem.** Leases and live signals are not owned: anyone naming `#N` can release or re-take a lease and fire its hooks, a crashed holder keeps a lease forever, two takers can both run the hooks before the compare-and-swap, queue order trusts each writer's clock, and two engineers share one live-signal ref that `beat`, `clear` and `sweep` overwrite or delete without checking who wrote it. Make leases and signals owned, expirable and safe to take, with an audited steal of a stale holder.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Releasing another login's lease is refused.
- [ ] A second checkout of the same issue is told who holds it and does not re-run the hooks.
- [ ] A stale holder can be stolen with a recorded entry; a live holder cannot.
- [ ] Two simultaneous takers: one wins, the other runs no hooks.
- [ ] Tests cover each case.
- [ ] Two logins on one issue publish two signals; neither overwrites the other.
- [ ] `clear` and `sweep` leave the other login's signal.
- [ ] A second session sees the first and must confirm.
- [ ] Tests cover each case.

**Out of scope.** Changing what the hooks do. Hard-refusing a second session.

**Open at intake.** Nothing in the issue is left unresolved. Parent is #194.

## Log

- 2026-11-30 — initialized: branch feat/196-own-expire-shared-environment-leases off main at f8d43bc · cost: unavailable
