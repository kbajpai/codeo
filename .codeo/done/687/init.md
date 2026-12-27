# Issue #687 — init

| | |
|---|---|
| Issue | [#687](https://github.com/kbajpai/codeo/issues/687) — Release should pin plugin.sha itself after publishing |
| Step | init |
| Branch | `feat/687-release-should-pin-plugin-sha` |
| Owner | `kbajpai` |
| Base | `main` at `4079ccfe0034b82c8db844e9093425edd1dccf13` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `feat/687-release-should-pin-plugin-sha` off `main` at `4079ccfe0034b82c8db844e9093425edd1dccf13`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** `tools/release.sh prepare` removes `plugin.sha`, because a release commit cannot contain its own SHA. Restoring it (`tools/release.sh pin-sha <tag>`) is a manual step that `scripts/release.sh` never runs, and the reminder `publish` prints goes to a log shown only when publishing fails. It was missed for v1.12.0 and v1.12.1.
- **Acceptance Criteria:**
  - [ ] After a successful release, `plugin.sha` on `main` equals the tag's commit, with no manual step.
  - [ ] A release whose pin did not merge exits non-zero and names the way to finish.
  - [ ] Running it again completes the pin without republishing.
  - [ ] `/codeo:doctor` passes `plugin-allow` on `main` after a release.
- **Out of Scope:** - Moving tags, or dropping the `plugin.sha` requirement.
- **Unresolved Questions:** None.
- **Branch:** `feat/687-release-should-pin-plugin-sha` off `origin/main` (`4079ccfe0034b82c8db844e9093425edd1dccf13`).
- **Adopted Intake Dossier:** `.codeo/687/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch feat/687-release-should-pin-plugin-sha off main at 4079ccfe0034b82c8db844e9093425edd1dccf13 · cost: unavailable · time: unavailable
