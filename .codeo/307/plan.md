# Issue #307 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/307 |
| Branch | `fix/307-make-tests-init-test-sh` |
| Updated | 2026-12-07 |

## Where this stands

Round 1 done. Q1-Q4 answered, the plan is written (unstaged) at `docs/plans/2026-12-07-init-test-host-state-307.md`, and `## Outcome` is written. Next: review and commit the plan, then `/codeo:implement`. The `manpage.test.sh` issue (Q2) is still to be filed through `/codeo:issue`.

## Questions

### Q1 — How should the case stop depending on the container it runs in?

**Why it matters:** decides what the one task changes in `tests/init.test.sh`, and how strict the case stays (criterion 3).
**Options:**
- **Mask the container markers for the whole file (recommended).** Near the top, as `tests/doctor.test.sh:101-102` already does: `export CODEO_DOCKERENV="$work/no-dockerenv" CODEO_CONTAINERENV="$work/no-containerenv" CODEO_SANDBOX_MARK="$work/no-sandbox-mark"`. Doctor then prints no `image` row anywhere the file runs; the case keeps its exact count of 8, and gains an assertion that no `image` row appears, so the masking itself is tested. The `image` row keeps its own coverage in `tests/doctor.test.sh` (seven cases) and `tests/image-check.test.sh`.
- **Tolerate the row.** Leave the environment alone and accept 8 or 9 fail lines when the ninth is `image`. Smaller diff, but the case's result still varies by host, and a real `image` regression in the wizard's doctor run would pass.
- **Mask for the one case only.** The same variables on the one `bash "$init"` call. Other cases in the file that run doctor would still see the host.

**Answer:**
Go with your picks (engineer, in the conversation, 2026-12-07: "Go with your picks then /codeo:plan"): mask the container markers for the whole file.

### Q2 — `tests/manpage.test.sh` also fails at base: fix it here, or file it?

**Why it matters:** criterion 4 allows either ("ends `all cases passed` in the dev container, or any remaining failure is listed in the issue"). Fixing here adds a task and `.devcontainer/codeo.1` (and whatever generates it) to this branch's footprint; filing keeps #307 to `tests/init.test.sh`, leaves the suite red until the new issue lands, and I list it in #307 through `/codeo:issue`.
**Options:**
- **File it as its own issue (recommended)** — #307 is titled and scoped to `init.test.sh`, and the manpage fault is in a shipped file, not a test's expectation.
- **Fix it here** — the suite goes green in one pull request; the fix looks like dropping one `.PP` line, to be confirmed against how `codeo.1` is produced.

**Answer:**
Go with your picks (engineer, in the conversation, 2026-12-07: "Go with your picks then /codeo:plan"): file the manpage failure as its own issue.

### Q3 — #293 also edits `tests/init.test.sh`: proceed beside it, sequence after it, or re-scope?

**Why it matters:** two branches changing one file merge cleanly only if their hunks do not touch. This plan edits `tests/init.test.sh` in two places: a masking `export` line after the `export PATH=` line (about line 29) and one assertion in `an_unattended_run_adopts_another_project` (line 79). #293 (`fix/293-fix-open-doctor-ruleset-documentation`, assignee kbajpai, at qc, waiting on `/codeo:implement` after a round-2 send-back) adds a case `init_pins_plugin_sha_beside_the_ref` near line 292, edits the fork-ref assertion near line 330, and extends the case list near line 452. Its hunks are far from both of mine, so a textual merge is clean, and `tests/init.test.sh` is the only path shared (`exclusive:` is none: no configured resource covers it). One real interaction: #293's `plugin.sha` change sits in the same doctor run my assertion constrains, so if it adds a doctor fail line to that case, the "exactly 8" count moves, whichever merges second adjusts it.
**Options:** proceed and coordinate (recommended: the hunks do not touch; whichever merges second rebases and re-counts the fail lines) · sequence after #293 · re-scope.

**Answer:**
Go with your picks (engineer, in the conversation, 2026-12-07: "Go with your picks then /codeo:plan"): proceed and coordinate.

### Q4 — Overlap with #293 on `glob:tests/init.test.sh`: confirm Q3's answer

**Why it matters:** `overlap.sh` lists a pair as raised only when a question names both `#293` and its printed token, `glob:tests/init.test.sh`; Q3 named the path but not the token, so the check still prints it and the outcome cannot be written. This is the overlap Q3 already decided, with the same facts: #293 (`fix/293-fix-open-doctor-ruleset-documentation`, assignee kbajpai, step qc, waiting on `/codeo:implement`) edits `tests/init.test.sh` near lines 292, 330 and 452; this plan edits near lines 29 and 79; no `exclusive` resource is involved. If your answer differs from Q3's, the plan changes accordingly.
**Options:** proceed and coordinate (recommended, as Q3 answered) · sequence after #293 · re-scope.

**Answer:**
Q4: proceed and coordinate (engineer, in the conversation, 2026-12-07).

## Notes

- 2026-12-07 — later work, no issue yet: `tests/manpage.test.sh` fails at base (`mandoc: .devcontainer/codeo.1:191:2: WARNING: skipping paragraph macro: PP empty`; the `.PP` before a `.TP` in the ENVIRONMENT section, from #292; the template `templates/containers/.devcontainer/codeo.1` has the same text). `/codeo:issue` refused in this checkout (role issue:307: it runs in a home checkout); file it there. Plan Task 3 needs its number.

## Outcome` is written. Next: review and commit the plan, then `/codeo:implement`. The `manpage.test.sh` issue (Q2) is still to be filed through `/codeo:issue`.

## Questions

### Q1 — How should the case stop depending on the container it runs in?

**Why it matters:** decides what the one task changes in `tests/init.test.sh`, and how strict the case stays (criterion 3).
**Options:**
- **Mask the container markers for the whole file (recommended).** Near the top, as `tests/doctor.test.sh:101-102` already does: `export CODEO_DOCKERENV="$work/no-dockerenv" CODEO_CONTAINERENV="$work/no-containerenv" CODEO_SANDBOX_MARK="$work/no-sandbox-mark"`. Doctor then prints no `image` row anywhere the file runs; the case keeps its exact count of 8, and gains an assertion that no `image` row appears, so the masking itself is tested. The `image` row keeps its own coverage in `tests/doctor.test.sh` (seven cases) and `tests/image-check.test.sh`.
- **Tolerate the row.** Leave the environment alone and accept 8 or 9 fail lines when the ninth is `image`. Smaller diff, but the case's result still varies by host, and a real `image` regression in the wizard's doctor run would pass.
- **Mask for the one case only.** The same variables on the one `bash "$init"` call. Other cases in the file that run doctor would still see the host.

**Answer:**
Go with your picks (engineer, in the conversation, 2026-12-07: "Go with your picks then /codeo:plan"): mask the container markers for the whole file.

### Q2 — `tests/manpage.test.sh` also fails at base: fix it here, or file it?

**Why it matters:** criterion 4 allows either ("ends `all cases passed` in the dev container, or any remaining failure is listed in the issue"). Fixing here adds a task and `.devcontainer/codeo.1` (and whatever generates it) to this branch's footprint; filing keeps #307 to `tests/init.test.sh`, leaves the suite red until the new issue lands, and I list it in #307 through `/codeo:issue`.
**Options:**
- **File it as its own issue (recommended)** — #307 is titled and scoped to `init.test.sh`, and the manpage fault is in a shipped file, not a test's expectation.
- **Fix it here** — the suite goes green in one pull request; the fix looks like dropping one `.PP` line, to be confirmed against how `codeo.1` is produced.

**Answer:**
Go with your picks (engineer, in the conversation, 2026-12-07: "Go with your picks then /codeo:plan"): file the manpage failure as its own issue.

### Q3 — #293 also edits `tests/init.test.sh`: proceed beside it, sequence after it, or re-scope?

**Why it matters:** two branches changing one file merge cleanly only if their hunks do not touch. This plan edits `tests/init.test.sh` in two places: a masking `export` line after the `export PATH=` line (about line 29) and one assertion in `an_unattended_run_adopts_another_project` (line 79). #293 (`fix/293-fix-open-doctor-ruleset-documentation`, assignee kbajpai, at qc, waiting on `/codeo:implement` after a round-2 send-back) adds a case `init_pins_plugin_sha_beside_the_ref` near line 292, edits the fork-ref assertion near line 330, and extends the case list near line 452. Its hunks are far from both of mine, so a textual merge is clean, and `tests/init.test.sh` is the only path shared (`exclusive:` is none: no configured resource covers it). One real interaction: #293's `plugin.sha` change sits in the same doctor run my assertion constrains, so if it adds a doctor fail line to that case, the "exactly 8" count moves, whichever merges second adjusts it.
**Options:** proceed and coordinate (recommended: the hunks do not touch; whichever merges second rebases and re-counts the fail lines) · sequence after #293 · re-scope.

**Answer:**
Go with your picks (engineer, in the conversation, 2026-12-07: "Go with your picks then /codeo:plan"): proceed and coordinate.

### Q4 — Overlap with #293 on `glob:tests/init.test.sh`: confirm Q3's answer

**Why it matters:** `overlap.sh` lists a pair as raised only when a question names both `#293` and its printed token, `glob:tests/init.test.sh`; Q3 named the path but not the token, so the check still prints it and the outcome cannot be written. This is the overlap Q3 already decided, with the same facts: #293 (`fix/293-fix-open-doctor-ruleset-documentation`, assignee kbajpai, step qc, waiting on `/codeo:implement`) edits `tests/init.test.sh` near lines 292, 330 and 452; this plan edits near lines 29 and 79; no `exclusive` resource is involved. If your answer differs from Q3's, the plan changes accordingly.
**Options:** proceed and coordinate (recommended, as Q3 answered) · sequence after #293 · re-scope.

**Answer:**
Q4: proceed and coordinate (engineer, in the conversation, 2026-12-07).

## Notes

- The issue's description says the row appears "on a host whose image was built from a different Dockerfile than the clone's". Finding 1 above is the precise cause; the fix under Q1's recommended option satisfies all four criteria as written either way.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-07-init-test-host-state-307.md` (unstaged, awaiting the engineer's commit) |
| Shape | plan under `docs/plans/`; no reference doc, no ADR (one small decision, recorded here) |

**Cause.** Doctor prints its `image` row only inside a container, and compares the container's recorded Dockerfile hash with the Dockerfile in the clone it runs in. In `tests/init.test.sh` that clone is the scratch project, whose rendered Dockerfile never matches the container's image, so the case fails in every codeo container, rebuilt or not. Outside a container the row is absent and the case passes.

**Decisions.**
- Q1: mask `CODEO_DOCKERENV`, `CODEO_CONTAINERENV` and `CODEO_SANDBOX_MARK` for the whole file (as `tests/doctor.test.sh:101-102` does); keep the exact count of 8; add an assertion that no `image` row is printed. Rejected: tolerating a ninth `image` line (the result would still vary by host and hide an `image` regression); masking for the one case only (other doctor-running cases would still see the host).
- Q2: `tests/manpage.test.sh` (`mandoc` warning at `.devcontainer/codeo.1:191`, an empty `.PP`) also fails at base. Filed as its own issue and listed in #307 (plan Task 3), which criterion 4 allows. Rejected: fixing it on this branch (widens #307 past `init.test.sh`).
- Q3, Q4: overlap with #293 on `tests/init.test.sh`: proceed and coordinate. The hunks do not touch; whichever branch merges second re-counts the case's fail lines.
- A `changelog.d/307.md` fragment is written, as every fix since #292 has.

**Documentation.** No page under `docs/` moves; no wiki module. The one documentation task is the changelog fragment.

**Intake questions resolved here.** None; `init.md` listed none open.

### Footprint

```
files:      tests/init.test.sh, changelog.d/307.md, docs/plans/2026-12-07-init-test-host-state-307.md
wiki:       none
exclusive:  none
sequenced:  beside #293 — tests/init.test.sh (Q4)
```

## Log

- 2026-12-07 — Q1-Q2 raised · cost: codeo 1.1.0 · 11m · fable-5-2 65k in + 560k cached / 4k out
- 2026-12-07 — Q1-Q2 answered; Q3 raised (overlap with #293 on tests/init.test.sh) · cost: codeo 1.1.0 · 1m · sonnet-5-5 78k in + 208k cached / 2k out
- 2026-12-07 — plan approved and written; Q4 raised (overlap.sh token `glob:tests/init.test.sh` for #293) · cost: codeo 1.1.0 · 12m · sonnet-5-5 95k in + 1.1M cached / 12k out
- 2026-12-07 — planned: docs/plans/2026-12-07-init-test-host-state-307.md · cost: codeo 1.1.0 · 16m · sonnet-5-5 104k in + 2.3M cached / 18k out
