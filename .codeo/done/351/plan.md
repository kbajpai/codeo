# Issue #351 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/351 |
| Branch | `fix/351-fix-leftovers-clock-time-buckets` |
| Owner | kbajpai |
| Updated | 2026-12-11 |

## Where this stands

Planned and approved. The plan is `docs/plans/2026-12-11-clock-leftovers-351.md`, unstaged; the next step is `/codeo:implement`.

## Questions

None open. Three were put to the engineer in the session and answered (recorded under Outcome).

## Notes

- 2026-12-11 — agy not run: bad setting (`review.sh manifest` exit 2: cannot read review.agy settings from the config); nothing was sent.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-11-clock-leftovers-351.md` (unstaged, awaiting commit) |
| Shape | `$PLANS` implementation plan, 6 tasks, tests first; no reference doc |
| Documentation moved | `docs/clock.md`, `docs/benchmark-issue.md`, the table step of the five `skills/*/SKILL.md`, `changelog.d/351.md`; no wiki module |

**Decisions (engineer, in the session).** A Bash call with any network segment (`git`, `gh`, `curl`, `wget`, `github.sh`) counts whole as network, written down as an over-count limit; `mcp__*` and `WebFetch` calls count as network; the same-tag moved-machines gap is written down as a limit, not fixed, because it needs a host id in the Log line (out of scope).

**Rejected.** Network only when every segment is a network command; leaving MCP/WebFetch in tools; adding a host id to the Log line.

**Settled by the plan, not asked.** `compare` without `--file` outside a configured project dies with a line naming `.codeo/config.json` and `--file`; one snapshot rule (a stop that writes no Log line takes no snapshot) in all five skills and `docs/clock.md`.

**Intake questions resolved.** None; `init.md` recorded none open.

**Leases.** `skill:init`, `skill:plan`, `skill:implement`, `skill:qc`, `skill:close`, taken for #351. #336, #338 and #344 share none of the files; no overlap.

### Footprint

```
files:      lib/clock.jq, scripts/clock.sh, docs/clock.md, docs/benchmark-issue.md, skills/init/SKILL.md, skills/plan/SKILL.md, skills/implement/SKILL.md, skills/qc/SKILL.md, skills/close/SKILL.md, tests/clock.test.sh, tests/clock-skills.test.sh, tests/fixtures/clock/**, docs/plans/2026-12-11-clock-leftovers-351.md, changelog.d/351.md
wiki:       none
exclusive:  skill:init, skill:plan, skill:implement, skill:qc, skill:close
sequenced:  none
```

## Log

- 2026-12-11 — planned: docs/plans/2026-12-11-clock-leftovers-351.md · cost: codeo 1.1.1 · 4m · sonnet-5-5 62k in + 2M cached / 13k out · time: model 1m35s · tools 0m27s · network 0m00s · engineer 2m17s · idle 0m00s · wall 4m19s · on linux-x86_64
