# Issue #314 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/314 |
| Branch | `fix/314-remove-empty-pp-codeo-man` |
| Updated | 2026-12-08 |

## Where this stands

Round 1. Q1 is answered and the plan is approved and written (unstaged) at `docs/plans/2026-12-08-empty-pp-man-page-314.md`. `overlap.sh` found overlaps with #291 and #309 (Q2, Q3); `## Outcome` stays pending until they are answered. Everything else is decided by the issue or by the repository's own conventions, listed under `### Q2 — Overlap with #291 on the man page, the `codeo` script, the manifest and `tests/manpage.test.sh`: proceed, sequence or re-scope?

**Why it matters:** #291 (`fix/291-fix-open-findings-host-launch`, assignee kbajpai, step plan) has a footprint that shares `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1`, `glob:tests/manpage.test.sh` with this plan. It plans the `codeo serve` help sentence in the man page and edits `tests/manpage.test.sh`'s `cases` array, where this plan also adds a case. Two branches stamping the same template and rewriting `templates/containers.manifest` both bump the same revision numbers (`codeo.1` 27 to 28, `codeo` 55 to 56), so whichever merges second must re-derive them with `tools/man-embed.sh`, `containers.sh --stamp` and `containers.sh --force`, not resolve the conflict by hand. This plan's edits are small: one deleted line in the page, a new case and a changed render case in `tests/manpage.test.sh`. No `exclusive` resource is involved.
**Options:** proceed and coordinate (recommended: the hunks are far apart, and the second to merge re-derives the stamps and the manifest) · sequence after #291 · re-scope.

**Answer:**
Proceed and coordinate (engineer, in the conversation, 2026-12-08: "Proceed & Coordinate").

### Q3 — Overlap with #309 on the man page, the `codeo` script, the manifest and `tests/manpage.test.sh`: proceed, sequence or re-scope?

**Why it matters:** #309 (`docs/309-tighten-wording-notes-left-over`, assignee kbajpai, step init) has a footprint that shares `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1`, `glob:tests/manpage.test.sh` with this plan. It rewords documentation and the man page's wording and edits `tests/manpage.test.sh`. Two branches stamping the same template and rewriting `templates/containers.manifest` both bump the same revision numbers (`codeo.1` 27 to 28, `codeo` 55 to 56), so whichever merges second must re-derive them with `tools/man-embed.sh`, `containers.sh --stamp` and `containers.sh --force`, not resolve the conflict by hand. This plan's edits are small: one deleted line in the page, a new case and a changed render case in `tests/manpage.test.sh`. No `exclusive` resource is involved.
**Options:** proceed and coordinate (recommended: the hunks are far apart, and the second to merge re-derives the stamps and the manifest) · sequence after #309 · re-scope.

**Answer:**
Proceed and coordinate (engineer, in the conversation, 2026-12-08: "Proceed & Coordinate").

## Notes`.

## Questions

### Q1 — Where should "re-adding an empty `.PP` fails the test" hold: only where mandoc is installed, or everywhere?

**Why it matters:** the only check that sees an empty `.PP` today is the mandoc render. CI (`.github/workflows/ci.yml`, `ubuntu-latest`) installs nothing, so there the render case takes the `man -l` route, which does not flag an empty `.PP`, or skips. With the render check alone, criterion 3 holds in the dev container and not on the pull request's required `tests` check, which is how the defect sat unnoticed from #273 to #292. The answer decides whether the plan adds a test case, changes `ci.yml`, or neither.
**Options:**
- **Add a text check that needs no renderer (recommended).** A new case in `tests/manpage.test.sh` reads both copies as text and fails when a paragraph macro (`.PP`, `.LP`, `.P`) is directly followed by another macro line or the end of the file, naming the file and line. It runs everywhere, CI included, beside the render case, which is extended to both copies as the issue requires. Cost: one small case; it knows one mandoc warning, not all of them.
- **Render check only.** The render case covers both copies and nothing else is added. Criterion 3 then holds only where mandoc is on `PATH`; CI stays blind to it. Smallest diff.
- **Install mandoc in CI.** `ci.yml` gains an `apt-get install mandoc` step, so every mandoc warning fails the required check, not only this one. Strictest, but it edits the workflow file and adds a network step to every CI run; I would file it as its own issue instead of widening this one.

**Answer:**
Go with your picks (engineer, in the conversation, 2026-12-08: "Go with your picks"): add the renderer-free text check, and extend the render case to both copies.

## Notes

- 2026-12-08 — the line is now `196` in both copies, not `191` as the issue says: `main` moved since it was filed. It is the same empty `.PP`, directly before the `.TP` that opens `CODEO_HOME` in `ENVIRONMENT`.
- 2026-12-08 — confirmed in a scratch copy, with mandoc in this container: deleting that line makes `mandoc -T utf8 -W warning` print nothing for `.devcontainer/codeo.1` and for the template rendered with `acme` / `acme/shop` / `trunk`, and the rendered text is byte-identical before and after (mandoc was already skipping the macro). It is the only warning on the page.
- 2026-12-08 — decided by convention, not asked: the template `templates/containers/.devcontainer/codeo.1` is the source; the edit is followed by `bash tools/man-embed.sh` (the template `codeo` embeds the page, with the same `.PP` at its line 3026), `bash scripts/containers.sh --stamp` (`codeo.1` 27 to 28, `codeo` 55 to 56, `templates/containers.manifest` rewritten) and `bash scripts/containers.sh --force` (this repository's `.devcontainer/codeo` and `codeo.1`), as `CONTRIBUTING.md` says. A `changelog.d/314.md` fragment goes with it. One pull request.
- 2026-12-08 — decided by the issue (its Q1, answered): the render case checks both copies, the template one rendered with its placeholders filled the way `case_no_placeholder_survives_a_render` already fills them.
- 2026-12-08 — other workflows in flight (`inflight.sh --except 314`): #291, #309 and #310 are all at `init` with no footprint and `changed: none`, so there is nothing to compare yet and no overlap question to raise now. `init.md` expects #291 and perhaps #309 to edit the man page; `overlap.sh` is run again once this plan's footprint is committed.
- 2026-12-08 — no project overlay for `plan-shape`, `proof-of-done` or `wiki-rules` (exit 3 each); no invariants document, shared environment or wiki module is configured. The `engineering` plugin's skills are not needed: there is no new component or technology choice here.

- 2026-12-08 — footprint, with Q2 and Q3 answered:

### Footprint

```
files:      .devcontainer/codeo.1, .devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/codeo, templates/containers.manifest, tests/manpage.test.sh, changelog.d/314.md, docs/plans/2026-12-08-empty-pp-man-page-314.md
wiki:       none
exclusive:  none
sequenced:  beside #291 — both stamp the man page and the codeo template, rewrite templates/containers.manifest and edit tests/manpage.test.sh (Q2); beside #309 — same paths (Q3)
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-08 — Q1 raised · cost: codeo 1.1.0 · 2m · fable-5-2 84k in + 631k cached / 7k out
- 2026-12-08 — footprint committed, overlap with #291 and #309 raised as Q2-Q3 · cost: codeo 1.1.0 · 9m · fable-5-2 86k in + 735k cached / 8k out · sonnet-5-5 95k in + 575k cached / 9k out
