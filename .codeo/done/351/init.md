# Issue #351 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/351 |
| Branch | `fix/351-fix-leftovers-clock-time-buckets` |
| Owner | kbajpai |
| Updated | 2026-12-11 |

## Where this stands

Branch `fix/351-fix-leftovers-clock-time-buckets` cut off `main` at `b575258f2d26c7b917a772490edf713eea5436e9`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-11 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/351 — Fix the leftovers from the clock time-buckets work (#244) |
| State | open · labels `bug`, `documentation`, `priority: medium` |
| Branch | `fix/351-fix-leftovers-clock-time-buckets` off `main` at `b575258` |
| Board | Ready → In progress |

**Problem.** The clock from #244 reports a network bucket that is always zero: a call counts as network only when the whole command is one, so chained or piped commands (`git fetch && …`, `gh … | jq`) land in tools, and MCP and WebFetch calls do too (on #244 all 8 Log lines read `0m00s` network while 34 of 165 Bash calls ran `git push`, `git fetch` or `gh`). Several statements also say more than the code does: `docs/clock.md:180` ("Only the stops that do no work…"), each `SKILL.md` table step (snapshot rule contradicts itself for role-guard and lock stops), and `docs/clock.md:176` / `docs/benchmark-issue.md:29` ("from anywhere"; `compare` without `--file` needs `.codeo/config.json` and `clock.sh` hides the failure by sending stderr to `/dev/null`). The moved-machines check compares only `<os>-<arch>`, so same-tag hosts are not told apart and hostless runs fall into one `unrecorded` column.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A chained command with a `git`, `gh` or `curl` segment adds that segment's time to the network bucket; a test covers it.
- [ ] `docs/clock.md` and the five `SKILL.md` table steps agree on which exits take a snapshot, with no sentence contradicting another.
- [ ] `compare` run without `--file` outside a configured project prints why it cannot read the issue.
- [ ] `docs/clock.md` and `docs/benchmark-issue.md` no longer say `compare` works from anywhere.
- [ ] The moved-machines behaviour for same-tag hosts is either fixed with a test or written down as a limit.
- [ ] `bash tests/run.sh` passes.

**Out of scope.** Pricing, money cost or any new bucket; changing how the Log line is written.

**Open at intake.** None. Reference: `.codeo/done/244/qc.md` round 5, findings K1-K4 and K6 (non-blocking); the pull request for #244; `docs/clock.md` (Limits).

## Log

- 2026-12-11 — initialized: branch fix/351-fix-leftovers-clock-time-buckets off main at b575258f2d26c7b917a772490edf713eea5436e9 · cost: codeo 1.1.1 · 0m · sonnet-5-5 21k in + 422k cached / 2k out · time:  · time: model 0m11s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m19s · on linux-x86_64
