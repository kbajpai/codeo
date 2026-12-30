# Issue #734 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/734 |
| Branch | `fix/734-fix-doctor-plugin-allow-lookup` |
| Updated | 2026-12-30 |

## Where this stands

The engineer approved the draft. The plan is at `docs/plans/2026-12-30-734-doctor-plugin-allow-core-sshcommand.md`, unstaged for review.

## Questions

None.

## Notes

- 2026-12-30 — approach chosen in the draft: treat `core.sshCommand` like `GIT_SSH`/`GIT_SSH_COMMAND` (doctor adds no `GIT_SSH_COMMAND` when it is set). Rejected: appending `-o BatchMode=yes -o ConnectTimeout=10` to the configured command (a wrapper may not accept `-o`); dropping doctor's default `ssh` altogether (out of scope, undoes #725).
- 2026-12-30 — other workflows in flight: #733 and #735 are both at `init` with no footprint and no changed files, so there is nothing to compare yet. #735 (`docs/735-docs-complete-doctor-warning-rows`) may later touch `docs/troubleshooting.md`, which this plan also edits.
- 2026-12-30 — `engineering:system-design` and `engineering:architecture` were not pulled in: no new component or boundary; the options table is in the plan itself.

### Footprint

```
files:      scripts/doctor.sh, tests/doctor-3.test.sh, docs/troubleshooting.md, changelog.d/734.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Outcome

_Pending — written at the hand-off._

## Log
