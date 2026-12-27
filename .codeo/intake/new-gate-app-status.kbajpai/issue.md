# Issue draft gate-app-status — issue

## Where this stands

Problem checked against codeo 1.12.1. Waiting on Q1-Q3 before drafting.

## Questions

### Q1 — Which fix should the issue ask for?

**Why it matters:** decides the whole issue. Recommended in chat: the setting only, for a solo repository.
**Options:** gate and release post as a GitHub App · a setting that records unpinned as intentional.

**Answer:**

### Q2 — If App posting: must the App key be out of reach of host-runner suites in this issue?

**Why it matters:** an acceptance criterion requiring it adds user or permission separation on the gatekeeper.
**Options:** required here · documented as a limit, follow-up later.

**Answer:**

### Q3 — If App posting: do you run `codeo release` on a machine other than the gatekeeper?

**Why it matters:** release posts codeo/gate too, so that machine would need the key.
**Options:** gatekeeper only · other machines too.

**Answer:**

## Notes

- `scripts/gate.sh` posts codeo/gate with plain `gh api` (the user's login); `scripts/release.sh` posts it in two places the same way.
- `gate.appId` pinning exists since #616; nothing mints an App token.
- Duplicate search: none found (#616, #566, #579 closed; #682 is about the bypass check).

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-27 — Q1-Q3 raised · cost: codeo 1.12.1 · 0m · sonnet-5-6 18k in + 474k cached / 2k out
