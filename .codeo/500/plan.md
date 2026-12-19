# Issue #500 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/500 |
| Branch | `fix/500-codeo-go-aborts-before-starting` |
| Updated | 2026-12-19 |

## Where this stands

Q1-Q4 were asked with the question tool and are answered. The draft plan is at `.codeo/500/plan-draft.md` (uncommitted, by rule) and waits for the engineer's approval; nothing is open. After approval: the plan is written to `docs/plans/2026-12-19-codeo-go-recovered-denial-500.md`, the footprint below is committed and checked with `overlap.sh`, and the outcome is written.

## Questions

### Q1 — Should the denied-permission failure still print the `if claude is signed out` hint?

**Why it matters:** the issue left this to planning (requirement 3). Dropping it on denials means that failure goes through `go_fail` instead of `go_init_fail` and gets a test that the hint is absent; leaving it means no change to the hint at all.
**Options:** drop it on denials only · leave the hint unchanged · print it only on a non-zero exit or non-JSON output.

**Answer:**
Drop it on denials only. (Given with the question tool, 2026-12-19.)

### Q2 — With denials and several branches holding `.codeo/<N>/init.md`, which failure line is printed?

**Why it matters:** the acceptance criteria cover one branch and no branch. This decides whether the lookup runs before the denial is judged in every case, and what the test for the several-branches case asserts.
**Options:** the `verify` line alone · the denied-permission line · the `verify` line plus a denial note.

**Answer:**
The `verify` line alone. (Given with the question tool, 2026-12-19.)

### Q3 — Overlap with #342 on docs/troubleshooting.md

**Why it matters:** #342 (branch `feat/342-run-agy-throwaway-second-os`, assignee kbajpai, step `qc`, sent back to `plan`) changes `docs/troubleshooting.md` at lines 9, 257 and 283; this plan edits the entry at lines 168-172. The answer decides whether the documentation task runs now, waits for #342, or is dropped.
**Options:** proceed and coordinate · sequence after #342 · re-scope.

**Answer:**
Proceed and coordinate. (Given with the question tool, 2026-12-19.)

### Q4 — Overlap with #495 on docs/troubleshooting.md

**Why it matters:** #495 (branch `fix/495-stop-doctor-skipping-base-branch`, assignee kbajpai, step `close`, pull request open) changes `docs/troubleshooting.md` at line 433; this plan edits the entry at lines 168-172. The answer decides whether the documentation task runs now, waits for #495's merge, or is dropped.
**Options:** proceed and coordinate · sequence after #495 · re-scope.

**Answer:**
Proceed and coordinate. (Given with the question tool, 2026-12-19.)

## Notes

- My calls, not the engineer's: the note reads `codeo: note: go: init: recovered from permission denial(s) (<tools>)` (the issue's example lacked the colon after `init`; the neighbouring notes are `codeo: note: go: <step>: …`); `codeo.1` is not changed; a failed branch lookup after a denied run is the `verify` lookup line.
- `engineering:system-design` and `engineering:architecture` were not used: no new component, boundary or technology choice.
- #362 is in flight too (`plan`); nothing overlaps with it.

### Footprint

```
files:      templates/containers/.devcontainer/codeo, .devcontainer/codeo, templates/containers.manifest, tests/codeo-command-go-done-serve.test.sh, docs/troubleshooting.md, changelog.d/500.md, docs/plans/2026-12-19-codeo-go-recovered-denial-500.md
wiki:       none
exclusive:  none
sequenced:  beside #342 — docs/troubleshooting.md (Q3); beside #495 — docs/troubleshooting.md (Q4)
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-19 — Q1-Q4 raised and answered; draft presented for approval · cost: codeo 1.4.0 · 5m · fable-5-2 111k in + 1.4M cached / 19k out · time: model 3m18s · tools 0m07s · network 0m02s · engineer 1m40s · idle 0m00s · wall 5m07s · on linux-x86_64
