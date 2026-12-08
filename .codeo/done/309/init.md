# Issue #309 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/309 |
| Branch | `docs/309-tighten-wording-notes-left-over` |
| Owner | kbajpai |
| Updated | 2026-12-08 |

## Where this stands

Branch `docs/309-tighten-wording-notes-left-over` cut off `main` at `0cded90d491a89efcf5a0f5d62c68726da52443b`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-08 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/309 — Tighten the wording notes left over from the #298 doc corrections |
| State | open · labels `documentation`, `priority: low` |
| Branch | `docs/309-tighten-wording-notes-left-over` off `main` at `0cded90` |
| Board | Ready → In progress |

**Problem.** #298's QC recorded non-blocking wording notes (F13, F16–F21) that the round fixes did not take. Each is a doc sentence that is incomplete or slightly wrong against the code: the message prefixes in `docs/troubleshooting.md:58`, the `issue` qualifier about `codeo default sandbox`, the race Fix bullet and the `--claimed` bullet, `serve check`'s login line in `docs/setting-up.md`, and what `serve uninstall` leaves behind in the README and `docs/quickstart.md`. None changes behaviour.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Each sentence named above reads correctly against the code it describes, with the code location checked.
- [ ] No behaviour changes; only docs, the man page template if it carries the sentence, and any test that pins a changed sentence.
- [ ] `bash tests/run.sh` passes apart from failures that exist on the base commit.

**Out of scope.** Changing how `pool_holder` or the `die` prefixes behave. The `init.test.sh` host-image failure (F4 of #298). The #298 items already fixed.

**Open at intake.** F17 allows either making the `issue` qualifier exact or recording that the looseness is accepted; the issue leaves the choice to the work.

**Adopted.** `.codeo/309/issue.md`, from `codeo/intake`.

**Footprint note (for `/codeo:plan`).** Sources: `.codeo/done/298/{qc,implement,close}.md`. Files named: `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/quickstart.md`, README, the man page template, `codeo-pool.sh`, `.devcontainer/codeo`, `codeo-serve.sh` (read only). #291 is in flight and may touch the README, `docs/updating.md` and `codeo-serve.sh`; check with `overlap.sh` at plan.

## Log

- 2026-12-08 — initialized: branch docs/309-tighten-wording-notes-left-over off main at 0cded90 · cost: codeo 1.1.0 · 0m · sonnet-5-5 18k in + 180k cached / 622 out
