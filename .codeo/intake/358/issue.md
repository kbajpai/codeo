# Issue #358 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/358 |
| Branch | none |
| Updated | 2026-12-11 |

## Where this stands

Third of five issues from the reviewed agy dossier. Persist ~/.gemini on a volume, dev containers only. Draft below awaits the review gate.

## Questions

### Q1 — Does this cover .sbx sandboxes?

**Why it matters:** .sbx has no agy support today; covering it widens the issue.
**Options:** dev containers only · both.

**Answer:**
Dev containers only.

### Q2 — Is the ~/.gemini volume shared or per container?

**Why it matters:** decides whether signing in once covers every container, and whether containers share agy's brain/ state.
**Options:** shared per owner like gh and git · per container.

**Answer:**
Shared per owner, as gh and git are. The dossier said per project slug; the repo's slug is the owner's.

## Notes

Proposed: no Issue Type, labels enhancement, agy, priority: medium (a workaround exists: sign in again). No agy review requested.

## Outcome

Filed as #358 with labels enhancement, agy, priority: medium. No agy review requested. Engineer kept the shared per-owner volume after comparing it with per-container (under /workspaces).
