# Issue #734 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/734 |
| Branch | `fix/734-fix-doctor-plugin-allow-lookup` |
| Updated | 2026-12-30 |

## Where this stands

Planned and handed off. Next: review and commit `docs/plans/2026-12-30-734-doctor-plugin-allow-core-sshcommand.md`, then `/codeo:implement`.

## Questions

### Q1 — How should this plan sit beside #733, which also claims `glob:changelog.d/**`?

**Why it matters:** it sets the footprint's `sequenced:` line, and whether this work waits for #733.
#733 is on `fix/733-fix-ui-ui-spin-stop`, assignee `kbajpai`, step `init (working)`, with a plan footprint pushed.
The overlap is `glob:changelog.d/**`. This plan only creates `changelog.d/734.md`; #733's other files (`lib/ui.sh`, `tests/ui.test.sh`, its plan doc) do not touch this plan's.
**Options:** proceed and coordinate (recommended: each issue adds its own changelog file, so they merge cleanly) · sequence after #733 · re-scope (drop the changelog entry).

**Answer:**
Proceed and Coordinate
(given in the conversation, 2026-12-30)

## Notes

- 2026-12-30 — approach chosen in the draft: treat `core.sshCommand` like `GIT_SSH`/`GIT_SSH_COMMAND` (doctor adds no `GIT_SSH_COMMAND` when it is set). Rejected: appending `-o BatchMode=yes -o ConnectTimeout=10` to the configured command (a wrapper may not accept `-o`); dropping doctor's default `ssh` altogether (out of scope, undoes #725).
- 2026-12-30 — other workflows in flight: #733 and #735 are both at `init` with no footprint and no changed files, so there is nothing to compare yet. #735 (`docs/735-docs-complete-doctor-warning-rows`) may later touch `docs/troubleshooting.md`, which this plan also edits.
- 2026-12-30 — `engineering:system-design` and `engineering:architecture` were not pulled in: no new component or boundary; the options table is in the plan itself.

## Outcome

**Plan:** `docs/plans/2026-12-30-734-doctor-plugin-allow-core-sshcommand.md` — a scoped, executable plan of two tasks (no reference doc), approved by the engineer on 2026-12-30.

**Decisions.** `doctor.sh` adds its batch-mode `GIT_SSH_COMMAND` for the `plugin-allow` lookup only when `GIT_SSH`, `GIT_SSH_COMMAND` and `core.sshCommand` are all unset. The bound from #725 is unchanged.

**Rejected.** Appending `-o BatchMode=yes -o ConnectTimeout=10` to the configured command (a wrapper may not accept `-o`); dropping doctor's default `ssh` (out of scope, undoes #725).

**Accepted consequence.** With a configured command doctor no longer forces batch mode; on a host without `setsid` a command that prompts is ended at the lookup's limit and reported as not verified.

**Documentation.** `docs/troubleshooting.md`, the **plugin-allow** paragraph; `changelog.d/734.md` is new. No wiki page.

**Overlap.** #733 also claims `glob:changelog.d/**`: proceed and coordinate (Q1).

### Footprint

```
files:      scripts/doctor.sh, tests/doctor-3.test.sh, docs/troubleshooting.md, changelog.d/734.md
wiki:       none
exclusive:  none
sequenced:  beside #733 — glob:changelog.d/** (Q1)
```

## Log

- 2026-12-30 — draft approved, footprint written, Q1 raised · cost: codeo 1.14.0 · 33m · fable-5-2 125k in + 1.3M cached / 19k out · sonnet-5-6 118k in + 441k cached / 2k out · time: model 4m24s · tools 0m12s · network 0m04s · engineer 28m50s · idle 0m00s · wall 33m30s · on linux-aarch64
- 2026-12-30 — planned: docs/plans/2026-12-30-734-doctor-plugin-allow-core-sshcommand.md · cost: codeo 1.14.0 · 61m · fable-5-2 125k in + 1.3M cached / 19k out · sonnet-5-6 122k in + 1M cached / 6k out · time: model 4m40s · tools 0m12s · network 0m20s · engineer 56m10s · idle 0m00s · wall 61m22s · on linux-aarch64
