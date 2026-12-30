# Issue #740 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/740 |
| Branch | `docs/740-docs-update-doctor-row-inventory` |
| Updated | 2026-12-30 |

## Where this stands

Planned and approved. Next: commit the plan file and run `/codeo:implement`.

## Questions

None.

## Notes

- No other workflow is in flight (`inflight.sh --except 740` returned none).
- Verified every distinct `report (ok|fail|unverified) <name>` row emitted by `scripts/doctor.sh`: 42 total (23 core checks + 19 conditional checks).

## Outcome

Plan: `docs/plans/2026-12-30-740-docs-doctor-inventory-plugin-sha-warnings.md` (one pull request, three tasks).
Shape: a plan under `docs/plans`, with no reference document.

**Decided.**
1. Sync `docs/troubleshooting.md`, `docs/skills.md`, and the `plugin-allow` header comment in `scripts/doctor.sh` so all describe `plugin.sha` as required whenever `plugin.ref` is set.
2. Update `docs/skills.md` `## doctor` to accurately count and describe all 42 checks emitted by `scripts/doctor.sh` (23 core + 19 conditional), including `commit-signing`, `secret-scanning`, `home-guard`, `qc-config`, `team-config`, `team-org-2fa`, `team-members`, `team-codeowners`, and `team-token-scopes`.
3. Add all missing ⚠️ (`unverified`) warning cases to `docs/troubleshooting.md` (`image`, `host-service`, `git-identity`, `commit-signing`) and the `host-service` paragraph of `docs/skills.md`.
4. Scope each condition in `docs/skills.md`'s `ruleset` ⚠️ summary entry to match `scripts/doctor.sh:1017-1079`.

**Rejected.**
- Touching any runtime logic in `scripts/doctor.sh` or `.devcontainer/scripts/plugins.sh` (explicitly out of scope).
- Regenerating the GitHub Wiki in this PR (handled separately by `/codeo:docs wiki`).

**Documentation.** Updates `docs/troubleshooting.md` and `docs/skills.md`; adds `changelog.d/740.md`.

### Footprint

```
files:      docs/troubleshooting.md, docs/skills.md, scripts/doctor.sh, changelog.d/740.md, docs/plans/2026-12-30-740-docs-doctor-inventory-plugin-sha-warnings.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-30 — planned: docs/plans/2026-12-30-740-docs-doctor-inventory-plugin-sha-warnings.md · cost: unavailable · time: unavailable
