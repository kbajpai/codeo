# Issue #487 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/487 |
| Branch | `docs/487-close-documentation-leftovers-483-release` |
| Updated | 2026-12-18 |

## Where this stands

The plan is approved and saved as `docs/plans/2026-12-18-close-documentation-leftovers-487.md` (unstaged). No question is open, no overlap with another workflow, no lease needed. Next is `/codeo:implement`.

## Questions

None.

## Notes

- 2026-12-18 — **Shape:** a plan under `docs/plans/` (a scoped body of work, no standing decision), one pull request, eight tasks. No overlay section exists for `plan-shape`, `proof-of-done` or `wiki-rules` (exit 3 each), so the generic shape and the conventions of the existing plans apply. No invariants document, no shared environment, no `wiki` module. `inflight.sh --except 487`: no other workflow in flight.
- 2026-12-18 — **What Part 2 of #483 ran**, checked before `docs/gate.md` is edited (the proof comment on #483, 2026-12-18T20:53Z, point 8): `--dry-run` and `--no-merge` with its proof comment, on the Linux gatekeeper and the Mac, with the Mac host read from `gate.macHost` in the config. Not run: a pull request merged through the gate (the throwaway pull request was closed unmerged) and `codeo gate watch`. This matches the issue's third criterion.
- 2026-12-18 — **Calls the draft makes, none asked as a question:**
  - A `changelog.d/487.md` fragment is written, as `CONTRIBUTING.md` ("Changelog entries") says and as the earlier documentation-only issues did (#298, #309).
  - The `usage.sh` agy-runs line goes in `docs/clock.md` → "The Log time part", beside the paragraph on the agy groups: no page lists `usage.sh`'s stderr lines, and that paragraph is where the page describes what `usage.sh` prints about agy.
  - `CODEO_CLOCK_NOW` is also described as "ISO-8601 UTC" (`scripts/clock.sh` header, `docs/clock.md` "Environment variables"); it goes through the same `epoch` as `--since`, so both lines are corrected with the `--since` ones, under the fifth criterion.
  - The home-sync pointer names `init` beside `triage`, `cleanup` and `issue`, as `docs/home-checkout.md` does: `init`'s overlay carries the sentence too, and the existing step only tells the reader to copy another paragraph of it.
  - Engineer's adjustments at approval: Task 6 also edits `docs/handoff.md:544-545` (`±HHMM`); Task 2 says a missing `ssh` fails the `gate` row only under `macMode: required` and is `unverified` under `advisory`.
  - `docs/release-checklist.md` step 5 keeps `bash scripts/doctor.sh` (for `board`, `gh-scopes` and `gate`) and says to run it on the Linux gatekeeper or in a dev container, which is how it stays consistent with F7.
- 2026-12-18 — Under `gate.mode: local` nothing runs the `ruleset-claims` check (`doctor` skips it, `tools/rulesets.sh check` does not do it). The plan only documents this. A way to run that check under `local` is later work, to be filed with `/codeo:issue` from a home checkout (the role check refuses `/codeo:issue` in this container).
- 2026-12-18 — `doctor`'s `plugin-pin` row compares the *running* plugin with `plugin.ref`. Run directly as `bash scripts/doctor.sh` from a checkout of `codeo`, the running plugin is that checkout, so the row cannot tell that the installed plugin is older than the pin (how #483's first gatekeeper dry-run ran the 1.3.0 gate). Run through `/codeo:doctor`, the running plugin is the installed one and the row does catch it. Not this issue's. A direct-run check of the installed plugin's version is later work, to be filed with `/codeo:issue` from a home checkout.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-18-close-documentation-leftovers-487.md` (approved, left unstaged) |
| Shape | A plan under `docs/plans/`: eight tasks, one pull request, text-only edits (Markdown pages and comment lines). No reference doc: nothing here is a standing decision. |

**Decisions.** One commit per task, each proved by a `grep` that fails before the edit and passes after, plus the page guards and the sub-suite for the page. `changelog.d/487.md` is written. The `usage.sh` agy-runs line goes in `docs/clock.md`. `CODEO_CLOCK_NOW` is corrected with `--since`. The home-sync pointer names `init` too. Release-checklist step 5 keeps `doctor` for its other rows and says to run it on the Linux gatekeeper or in a dev container. The engineer's two adjustments at approval: Task 6 also edits `docs/handoff.md:544-545`; Task 2 says a missing `ssh` fails the `gate` row only under `macMode: required` (`unverified` under `advisory`).

**Rejected.** A reference doc or ADR (no real architectural choice); fixing `ruleset-claims` under `local` or `plugin-pin`'s direct-run blind spot in this issue (behaviour changes, out of scope: promised in Notes for `/codeo:issue`).

**Documentation pages the plan changes:** `docs/release-checklist.md`, `CONTRIBUTING.md`, `docs/gate.md`, `docs/installing.md`, `docs/setting-up.md`, `.devcontainer/README.md`, `docs/clock.md`, `docs/handoff.md`; comments in `scripts/clock.sh`, `scripts/usage.sh`, `lib/epoch.jq`, `lib/clock.jq`. No wiki module.

**Intake questions resolved here:** the one `init.md` left open (what #483 Part 2 ran) is answered in Notes: `--dry-run` and `--no-merge` with its proof comment ran; a merge through the gate and `codeo gate watch` did not.

### Footprint

```
files:      docs/plans/2026-12-18-close-documentation-leftovers-487.md, docs/release-checklist.md, CONTRIBUTING.md, docs/gate.md, docs/installing.md, docs/setting-up.md, .devcontainer/README.md, docs/clock.md, docs/handoff.md, scripts/clock.sh, scripts/usage.sh, lib/epoch.jq, lib/clock.jq, changelog.d/487.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-18 — planned: docs/plans/2026-12-18-close-documentation-leftovers-487.md · cost: codeo 1.4.0 · 10m · fable-5-2 144k in + 2.1M cached / 26k out · sonnet-5-5 143k in + 658k cached / 5k out · time: model 4m35s · tools 0m08s · network 0m08s · engineer 4m52s · idle 0m00s · wall 9m43s · on linux-x86_64
