# Issue #455 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/455 |
| Branch | `feat/455-add-cross-cutting-agy-pr` |
| Updated | 2026-12-17 |

## Where this stands

All six plan tasks are built, reviewed and committed; the build passes. Nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Notes

- `tests/review.test.sh` case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails here with exit 127 (want 15), on the base commit `ca56bb7` as well as on this branch; it is environmental and not caused by this change. `bash tests/run.sh` fails on that one case only.
- Minors noted by task reviews and not fixed (all in `scripts/review.sh` `stage_pr`, none blocking): the `plansDir` exclusion is a git glob pathspec, as `export_copy` already treats it; stderr of `git diff` is dropped, so only `cannot diff against <base>` shows; `stage_pr` runs before the extra-file guard, so an unresolved base (exit 1) wins over a refused extra file (exit 15) when both apply; `head -c` can cut inside a UTF-8 sequence.

## Outcome

**Built** (8 commits, `ca56bb7..c31c51b`, one per plan task plus fix rounds), as the plan said:
- `lib/review/prompt-pr.txt` (new): the cross-cutting prompt with the four lenses.
- `scripts/review.sh`: the `pr` point. `manifest|run pr [--base <ref>] [<file>...]` stages `diff.patch`, `files.txt` and, above 400000 bytes (`CODEO_REVIEW_PR_DIFF_MAX`, test-only), `diffstat.txt` from `git diff --no-ext-diff <base>...HEAD`, leaving out `.codeo/` and the plans directory; `<base>` defaults to `origin/<baseBranch>`; the repository copy is always sent, `mapRepos` is not read; an empty diff exits 0 with empty findings, no agy call and no record, after every input guard; `plans_dir_at` is shared with `export_copy`.
- `tests/review-pr.test.sh` (new), and updates to `tests/review.test.sh`, `tests/review-wiki.test.sh` (usage and unknown-point text, prompt count) and `tests/review-docs.test.sh` (a `pr` case).
- Documentation: `docs/review-engine.md` (`## The PR review` and the sections that list points or the repository copy) and the `review.agy.repoContext` row of `docs/configuration.md`. `changelog.d/455.md` (new).

**Build:** the `shell` suite's `build` is `true`; it exits 0. `tools/shellcheck.sh` exits 0. The graded test files (`review-pr`, `review-docs`, `review-wiki`, changelog, links, readme) pass; the full suite's only failure is the baseline case in Notes. Full grading is `/codeo:qc`'s.

**Deviations from the plan:** none in behaviour. Two wording rulings: the plan's "the prompt names `repo-files.txt` once" is met as one mention in `prompt-pr.txt` plus the one listing sentence the helper appends (an existing test requires exactly one mention per prompt file); the leftover-directory tests count scratch and brain directories, not all of `TMPDIR`, because the exit-14 diagnostic log is kept by design. Task 6's own task review was folded into the final whole-branch review (one new file, no code). Task 5 took one fix round (a Privacy sentence that said nothing is sent without a cue); the final whole-branch review found no Critical or Important issue, and its three test-hardening minors were fixed in `c31c51b`.

**Documentation pages changed:** `docs/review-engine.md`, `docs/configuration.md`. No shared environment, so no lease and no deployment.

## Log

- 2026-12-17 — implemented: docs/plans/2026-12-17-agy-pr-review-point-455.md, 6 tasks · cost: codeo 1.2.0 · 61m · sonnet-5-5 902k in + 19.7M cached / 120k out · time: model 58m17s · tools 2m12s · network 0m03s · engineer 0m19s · idle 0m00s · wall 60m51s · on linux-x86_64
