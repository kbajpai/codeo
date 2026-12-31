# Issue #747 — init

| | |
|---|---|
| Issue | [#747](https://github.com/kbajpai/codeo/issues/747) |
| Branch | `fix/747-fix-tests-gate-hangup-case` |
| Owner | `kbajpai` |
| Base | `main` at `f1520019aa7028f302dc3b5b5a9c04baf8bcfc5f` |
| Updated | 2026-12-30 |

## Where this stands

Branch `fix/747-fix-tests-gate-hangup-case` cut off `main` at `f1520019aa7028f302dc3b5b5a9c04baf8bcfc5f` and pushed. Handing off to `/codeo:plan`.

## Questions

None.

## Outcome

Fix `t_hangup_after_success_overwrites_it` in `tests/gate.test.sh` so it handles being launched from a parent shell where `SIGHUP` is ignored (resetting `SIGHUP` to its default disposition before invoking `gate.sh` when possible, or reporting an explicit skip when it cannot be reset), while keeping the exact exit-129 check under the default `SIGHUP` disposition.

**Acceptance criteria (verbatim from #747):**

- [ ] The command above passes, or the case reports that it was skipped and why.
- [ ] With the default `SIGHUP` disposition the case still runs and still checks exit 129.

**Out of scope:** Changing how `scripts/gate.sh` handles signals.

**Unresolved questions:** None.

**Board:** `Ready` → `In progress` on `#3 Codeo`.

## Log

- 2026-12-30 — initialized: branch fix/747-fix-tests-gate-hangup-case off main at f1520019aa7028f302dc3b5b5a9c04baf8bcfc5f · cost: codeo 1.14.1 · 116m · gemini-4-neon-high 45k in + 6.5M cached / 11k out · time: model 0m36s · tools 1m13s · network 0m12s · engineer 113m47s · idle 0m00s · wall 115m48s · on unrecorded
