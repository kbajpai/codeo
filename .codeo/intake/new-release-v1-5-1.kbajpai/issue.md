# Issue (draft) — issue

| | |
|---|---|
| Issue | _not filed yet_ |
| Branch | _none — `/codeo:init` cuts it_ |
| Updated | 2026-12-21 |

## Where this stands

Round 1. Request: "create a new release from the current branch & do all the updates, etc."
Modelled on the `v1.5.0` release issue (#516). `main` is at `e4779b4`, 4 commits past `v1.5.0`
(tagged 2026-12-20): #475 (PR #530), #529, #519 (PR #528), #476 (PR #527). Fragments are
queued for #475, #476 and #519. #529 (`gate.macMode` requires Mac checks, `First run` status)
has no fragment. Every fragment is a fix, so the default proposal is a patch bump to `v1.5.1`.

## Questions

### Q1 — Version: `v1.5.1` (patch)?

**Why it matters:** all queued fragments are fixes and hardening, with no new feature or config
key, which points to a patch. A minor bump changes the title, the branch name and the criteria.
**Options:** `v1.5.1` · `v1.6.0` · other.

**Answer:**
Yes, `v1.5.1` (engineer said "Yes, go ahead" to the proposed defaults).

### Q2 — #529 has no `changelog.d/` fragment. Does the release add one?

**Why it matters:** #529 changes `scripts/gate.sh` behaviour under `gate.macMode` and the
project's own `.codeo/config.json`. Without a fragment it is missing from the `v1.5.1`
CHANGELOG section.
**Options:** add a fragment in the release PR · leave it out (internal chore) · you pick.

**Answer:**
Add a fragment in the release PR (the proposed default, accepted).

### Q3 — Same shape as #516 otherwise?

That means: start from current `main` without waiting for any open issue. Use `tools/pins.sh`, then
`tools/release.sh prepare` on `release/v1.5.1`, and check the README and `docs/` for drift. Move
this project's `plugin.ref` to `v1.5.1`. `publish` and the tag push stay the engineer's
actions. Post-release triage/prune is out of scope.
**Why it matters:** each item becomes a requirement or an out-of-scope line.
**Options:** yes · changes (say which).

**Answer:**
Yes.

## Notes

Draft for review: title `Release v1.5.1 from main, check the README, and pin codeo to it`; no Issue Type (`issue-types` printed nothing); labels `enhancement`, proposed `priority: medium`. Body drafted in the conversation.

## Outcome

_Pending — written at the hand-off._
