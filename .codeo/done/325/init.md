# Issue #325 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/325 |
| Branch | `feat/325-decide-prove-real-read-only` |
| Owner | kbajpai |
| Updated | 2026-12-09 |

## Where this stands

Initialized: branch `feat/325-decide-prove-real-read-only` cut off `origin/main` at `7e94a82b6d38c81766338967be84df17273f55de` and pushed. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2026-12-09 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/325 — Decide and prove a real read-only boundary for agy, so it can read the live checkout and, later, write only to a scratch area |
| State | open · labels `enhancement`, `priority: medium`, `agy` |
| Branch | `feat/325-decide-prove-real-read-only` off `main` at `7e94a82` |
| Board | Ready → In progress |

**Problem.** agy is not read-only and codeo's hooks do not enforce under it: plan mode is a model-level mode, and `--sandbox` did not confine writes in a spike (agy reads anywhere the user can and, in `--mode auto`, writes anywhere the user can). Two wanted roles (#326) need read access to the live checkout and generated tests landing in a scratch area. The issue compares candidate boundaries (container with read-only bind mount, separate OS user, a hook adapter, the CLI's own sandbox), proves each that exists with canary tests, records network egress and costs, and recommends one or concludes none holds and agy stays copy-only. Building the mechanism is not part of it.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A findings note under `docs/plans/` compares the candidate mechanisms and holds the canary results for every one that exists in the current agy.
- [ ] The note covers shell writes, secret reads, scratch-writable and checkout-unreadable profiles, network egress, and the cost items above.
- [ ] The note recommends one mechanism, or states that none holds and agy stays copy-only.
- [ ] When one holds, a follow-up issue to build it exists and is linked from this issue and from #326; the build is not part of this issue.
- [ ] `docs/review-engine.md` Limits matches the findings.

**Out of scope.** Building the mechanism. Running whole skills on agy. Building the new roles. Changing `hooks/subagent-model.sh`.

**Open at intake.** Whether any boundary short of a container or a separate OS user exists for agy 1.5.x; the CLI's documentation has to be checked.

## Log

- 2026-12-09 — initialized: branch feat/325-decide-prove-real-read-only off main at 7e94a82 · cost: codeo 1.1.0 · 0m · sonnet-5-5 15k in + 128k cached / 458 out
