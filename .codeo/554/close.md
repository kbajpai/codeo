# Issue #554 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/554 |
| Branch | `fix/554-skip-host-only-gate-probes` |
| Updated | 2026-12-22 |

## Where this stands

Phase 1, before the archive. The verdict is clear (`qc.md` round 2), the tree is clean and pushed, the merge with `origin/main` is clean and `base-moved.sh` printed nothing. Stopped at the overlap check: two other workflows in flight touch pages this branch changes. The pull request is not opened and the dossier is not archived until Q1-Q2 are answered.

## Questions

### Q1 — #555 changes `docs/setting-up.md` and `docs/troubleshooting.md` too: proceed beside it, sequence after it, or re-scope?

`overlap.sh` printed, for #555 (branch `fix/555-only-require-unlocked-macos-login`, assignee kbajpai, step `init`): `docs/setting-up.md`, `docs/troubleshooting.md`, `glob:changelog.d/555.md`, `glob:docs/setting-up.md`, `glob:docs/troubleshooting.md`.

**Why it matters:** both pull requests edit the same long paragraphs in those two pages (this one the `/codeo:doctor` `gate` row, #555 the keychain text), so whichever merges second may conflict on those lines. #555's own footprint already records `beside #554 — docs/troubleshooting.md, docs/setting-up.md and changelog.d/** overlap, different passages (Q5)`. The changelog fragments are separate files (`changelog.d/554.md` and `changelog.d/555.md`), so they do not collide.

**Options:** proceed and coordinate (recommended: the passages differ, and the second to merge resolves any textual conflict through `/codeo:close`'s own conflict send-back) · sequence after #555 · re-scope.

**Answer:**

### Q2 — #556 changes `docs/troubleshooting.md` too: proceed beside it, sequence after it, or re-scope?

`overlap.sh` printed, for #556 (branch `feat/556-keep-codeo-progress-output-quiet`, assignee kbajpai, step `init`): `docs/troubleshooting.md`, `glob:changelog.d/556.md`, `glob:docs/troubleshooting.md`.

**Why it matters:** #556 appends a new section to `docs/troubleshooting.md` while this branch edits the existing **gate.** entry, so a textual conflict is possible but small. #556's footprint already records `beside #554 — docs/troubleshooting.md, appended as a new section (Q5)`.

**Options:** proceed and coordinate (recommended) · sequence after #556 · re-scope.

**Answer:**

## Notes

- `gate.mode` is `local` in this repository: after the pull request opens, queueing it for `codeo gate` is the engineer's (this skill never applies the `ready-to-merge` label).

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-22 — Q1-Q2 raised (overlap with #555, #556) · board: unchanged · cost: codeo 1.6.0 · 0m · sonnet-5-5 37k in + 963k cached / 2k out · time: model 0m24s · tools 0m04s · network 0m04s · engineer 0m00s · idle 0m00s · wall 0m32s · on macos-arm64
