# Issue #314 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/314 |
| Branch | `fix/314-remove-empty-pp-codeo-man` |
| Updated | 2026-12-08 |

## Where this stands

Round 1 done. All four tasks of `docs/plans/2026-12-08-empty-pp-man-page-314.md` are committed and the full suite ends `all cases passed`. Nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-08 — `sync-main.sh` and `overlap.sh 314` ran at the start of the round: the branch already contained `origin/main` and no overlap was left unraised (#291 and #309 are Q2 and Q3 of `plan.md`, answered beside).

## Outcome

| Task | Commit | What |
|---|---|---|
| 1 | `90c4806` | `tests/manpage.test.sh`: `empty_paragraphs`, `case_no_empty_paragraph_macro` (both copies, plus four synthetic self-tests) and `case_renders_when_a_renderer_exists` extended to the template with placeholders filled. Seen failing first: both copies at `:196: empty .PP before .TP`, and the render case naming both. |
| 2 | `cae91a4` | The empty `.PP` removed from the template `codeo.1`; `tools/man-embed.sh`, `containers.sh --stamp` (`codeo.1` 27 to 28, `codeo` 55 to 56) and `containers.sh --force` regenerated the embedded copy, the manifest and this repository's `.devcontainer/codeo` and `codeo.1`. |
| 3 | `f3166c6` | `changelog.d/314.md`. |
| 4 | none | `bash tests/run.sh` ends `all cases passed`. |

**Build.** The shell suite's `build` is `true`; it passed.

**Documentation pages changed.** None, as planned. The rendered man page is unchanged (`cmp` of the mandoc render before and after printed nothing).

**Checks run here.** `bash tests/run.sh manpage`, `man-embed`, `template-manifest`, `containers` and `pipefail`: each `all cases passed`. `scripts/containers.sh --check` and `tools/man-embed.sh --check` exit 0. `mandoc -T utf8 -W warning` prints nothing for `.devcontainer/codeo.1` and for the template rendered with `acme`, `acme/shop`, `trunk`. With mandoc, man and nroff off `PATH`, `manpage.test.sh` prints `skip: no man renderer` and passes. `shellcheck tests/manpage.test.sh` reports 6 findings before and after (no new ones). The render and mutation proofs ran with mandoc installed, as it is in this container.

**Deviations from the plan.**
- Task 2 step 5 says to insert the test `.PP` before the `.B CODEO_HOME` line. That gives `.TP`, `.PP`, `.B`, which is not an empty paragraph before a block macro, so only the mandoc render case fails there. The mutation was made right after "The build says which source it used." instead, directly before `.TP`, and each copy then failed with `<file>:196: empty .PP before .TP` from both cases. Step 5 also says to restore with `git checkout --`, which would have discarded the uncommitted regenerated files; the files were restored from copies instead. The tree was clean after.
- Each task was reviewed by me against the diff and by re-running its proof; Task 1 also had a separate reviewer (spec pass, no Critical or Important findings; a minor note that the self-tests assert line counts only, not the message text). No whole-branch review was run here: grading is `/codeo:qc`'s.

## Log

- 2026-12-08 — implemented: tasks 1-4 of docs/plans/2026-12-08-empty-pp-man-page-314.md, no environment, no lease · cost: codeo 1.1.0 · 18m · sonnet-5-5 171k in + 4M cached / 23k out
