# Issue #500 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/500 |
| Branch | `fix/500-codeo-go-aborts-before-starting` |
| Updated | 2026-12-19 |

## Where this stands

Round 2 is planned and approved: `docs/plans/2026-12-19-codeo-go-recovered-denial-500-round-2.md` (committed next by the engineer). Nothing is open. Next: `/codeo:implement` (tasks 1-2 of round 2, documentation only).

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

### Q3 — Overlap with #342 on glob:docs/troubleshooting.md

**Why it matters:** #342 (branch `feat/342-run-agy-throwaway-second-os`, assignee kbajpai, step `qc`, sent back to `plan`) changes `docs/troubleshooting.md` at lines 9, 257 and 283; this plan edits the entry at lines 168-172. The answer decides whether the documentation task runs now, waits for #342, or is dropped.
**Options:** proceed and coordinate · sequence after #342 · re-scope.

**Answer:**
Proceed and coordinate. (Given with the question tool, 2026-12-19.)

### Q4 — Overlap with #495 on glob:docs/troubleshooting.md

**Why it matters:** #495 (branch `fix/495-stop-doctor-skipping-base-branch`, assignee kbajpai, step `close`, pull request open) changes `docs/troubleshooting.md` at line 433; this plan edits the entry at lines 168-172. The answer decides whether the documentation task runs now, waits for #495's merge, or is dropped.
**Options:** proceed and coordinate · sequence after #495 · re-scope.

**Answer:**
Proceed and coordinate. (Given with the question tool, 2026-12-19.)

### Q5 — Overlap with #499 on .devcontainer/README.md

**Why it matters:** the round-2 plan must edit one sentence of `.devcontainer/README.md` (line 373, the "`codeo go` has eight steps" paragraph). #499 (branch `feat/499-enhance-codeo-list-codeo-ls`, assignee kbajpai, step `plan`, waiting for `/codeo:implement`) lists `.devcontainer/README.md` and `glob:.devcontainer/README.md` in its footprint, for its `codeo list` section. The answer decides whether the README task runs now, waits for #499, or is dropped with QC's blocking finding left standing.
**Options:** proceed and coordinate · sequence after #499 · re-scope.

**Answer:**
Proceed and coordinate. (Given with the question tool, 2026-12-19.)

### Q6 — Which of QC round 1's non-blocking findings does round 2 fix?

**Why it matters:** F2 (the phrase "the container started" in `docs/troubleshooting.md:170`) is a one-clause documentation change; F4 (an empty-string `tool_name` prints no note) is a code change with a test, a second template revision and another full suite run. The answer sets the round's tasks and whether it touches code.
**Options:** README and the troubleshooting wording · also the empty `tool_name` case · README only.

**Answer:**
README and the troubleshooting wording. (Given with the question tool, 2026-12-19.)

## Notes

- My calls, not the engineer's: the note reads `codeo: note: go: init: recovered from permission denial(s) (<tools>)` (the issue's example lacked the colon after `init`; the neighbouring notes are `codeo: note: go: <step>: …`); `codeo.1` is not changed; a failed branch lookup after a denied run is the `verify` lookup line.
- `engineering:system-design` and `engineering:architecture` were not used: no new component, boundary or technology choice.
- #362 is in flight too (`plan`); nothing overlaps with it.


## Outcome

**Plan file:** `docs/plans/2026-12-19-codeo-go-recovered-denial-500.md` (unstaged, for the engineer's review).

**Shape:** a plan under `docs/plans/` (a scoped, executable body of work); no reference doc, since the change is one branch of one function.

**Decisions.**
- `cmd_go` keeps validating `permission_denials` but no longer stops on it; the existing `verify` lookup decides. One branch plus denials prints `codeo: note: go: init: recovered from permission denial(s) (<tools>)` and starts the container; no branch plus denials is `go: init: the run was denied permission (<tools>)`; several branches is the unchanged `verify` line (Q2).
- The sign-out hint is dropped for the denied-permission failure only and kept for every other `init` failure (Q1). Options rejected: leave it unchanged; show it only on a non-zero exit or non-JSON.
- The edit is made in `templates/containers/.devcontainer/codeo` and rendered with `containers.sh --stamp` and `--force`.
- Overlaps with #342 and #495 on `docs/troubleshooting.md` proceed beside them (Q3, Q4); options rejected: sequence after either, re-scope.

**Documentation pages the plan changes:** `docs/troubleshooting.md` (the entry on a `codeo go` whose headless init or verify failed) and `changelog.d/500.md`. `codeo.1` does not move. No wiki module.

**Intake question resolved:** the optional sign-out-hint polish, settled by Q1.

**Tasks:** 1 code and tests, 2 documentation, 3 the whole gate.


### Round 2

2026-12-19
(send-back from qc.md round 1)

**Plan file:** `docs/plans/2026-12-19-codeo-go-recovered-denial-500-round-2.md`, a plan under `docs/plans/` of two documentation tasks; round 1's plan is unchanged.

**Decisions.**
- F1 (blocking, `/codeo:plan`'s): `.devcontainer/README.md` line 373 said a run must report "no permission denial". Task 1 replaces that sentence and states the recovered-denial note and the denied-without-a-branch failure (Q5: proceed and coordinate with #499, which lists the same file for its `codeo list` section).
- F2: Task 2 changes "and the container started" in `docs/troubleshooting.md` to "and `go` went on to the `container` step" (Q6).
- Options rejected (Q6): the empty-`tool_name` code fix (F4), which needs a second template revision and another full suite run; README only.
- F3, F4 stay as non-blocking findings; F5 (`review.test.sh` in this container) is pre-existing and its follow-up is promised in the dossier Notes.

**Documentation pages the plan changes:** `.devcontainer/README.md`, `docs/troubleshooting.md`. No code, template, manifest or changelog change.

**Intake question resolved:** none.

### Footprint

```
files:      templates/containers/.devcontainer/codeo, .devcontainer/codeo, templates/containers.manifest, tests/codeo-command-go-done-serve.test.sh, docs/troubleshooting.md, changelog.d/500.md, .devcontainer/README.md, docs/plans/2026-12-19-codeo-go-recovered-denial-500.md, docs/plans/2026-12-19-codeo-go-recovered-denial-500-round-2.md
wiki:       none
exclusive:  none
sequenced:  beside #342 — docs/troubleshooting.md (Q3); beside #495 — docs/troubleshooting.md (Q4); beside #499 — templates/containers/.devcontainer/codeo, .devcontainer/codeo, templates/containers.manifest (qc Q1); beside #499 — .devcontainer/README.md (Q5)
```

## Log

- 2026-12-19 — Q1-Q4 raised and answered; draft presented for approval · cost: codeo 1.4.0 · 5m · fable-5-2 111k in + 1.4M cached / 19k out · time: model 3m18s · tools 0m07s · network 0m02s · engineer 1m40s · idle 0m00s · wall 5m07s · on linux-x86_64
- 2026-12-19 — planned: docs/plans/2026-12-19-codeo-go-recovered-denial-500.md · cost: codeo 1.4.0 · 8m · fable-5-2 122k in + 1.7M cached / 22k out · sonnet-5-5 120k in + 297k cached / 2k out · time: model 3m45s · tools 0m15s · network 0m04s · engineer 4m13s · idle 0m00s · wall 8m17s · on linux-x86_64
- 2026-12-19 — round 2: Q5-Q6 raised and answered; draft presented for approval · cost: codeo 1.4.0 · 2m · fable-5-2 276k in + 900k cached / 7k out · time: model 1m07s · tools 0m11s · network 0m01s · engineer 0m19s · idle 0m00s · wall 1m38s · on linux-x86_64
- 2026-12-19 — planned round 2: docs/plans/2026-12-19-codeo-go-recovered-denial-500-round-2.md · cost: codeo 1.4.0 · 6m · fable-5-2 281k in + 1.2M cached / 8k out · sonnet-5-5 26k in + 858k cached / 3k out · time: model 1m31s · tools 0m12s · network 0m16s · engineer 3m48s · idle 0m00s · wall 5m47s · on linux-x86_64
