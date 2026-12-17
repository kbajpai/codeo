# Issue #455 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/455 |
| Branch | `feat/455-add-cross-cutting-agy-pr` |
| Updated | 2026-12-17 |

## Where this stands

Round 4 answers qc.md round 3 (F1-F4 fixed, `39f5ffe` and `eaf5d2e`; F5 is a wording question for the criterion's author, not code); the build passes. Nothing is open. Next: `/codeo:qc`.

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

### Round 2 — 2026-12-17

(send-back from qc.md round 1)

Each finding was checked against the code before work began; all five held, none went to a question. The base branch was already merged (`sync-main: the branch already contains origin/main`) and `overlap.sh 455` printed nothing.

**Fixed** (`0462655`, `47834c2`):
- **F1 (blocking), F2.** `stage_pr` lists the changed paths (`git diff --name-only -z --no-renames`) and drops, from all three outputs, every path the repository copy would drop: a `.codeo` component at any depth, a dossier file name, or a dossier header line in the blob at the merge-base or at `HEAD`. A path whose blob cannot be read is dropped (fail closed). `guard_header` stays on the staged files as a backstop. A header file near an edit is left out whole, so it no longer makes `pr` exit 15.
- **F3.** `diffstat.txt` is written with `--stat=1000,900`, so paths are not abbreviated.
- **F4.** `--base ""` exits 2 with `codeo: --base needs a ref`.
- **F5.** The usage header comment and `docs/review-engine.md` say the empty-diff exit 0 applies once agy is installed and the settings are valid. The docs also say what the diff leaves out and that `diffstat.txt` has full paths.
- Tests in `tests/review-pr.test.sh`: `pr_diff_leaves_out_dossier_shaped_paths`, `pr_leaves_a_header_file_out_of_the_diff` (replaces the old context-line refusal), `pr_refuses_a_dossier_header_in_an_extra_input`, `pr_diffstat_keeps_full_paths`, `pr_base_needs_a_ref_not_empty`. They failed before the fix.

**Check by hand** in a scratch repository: a branch adding `qc.md` with a header and `SECRET`, `sub/.codeo/3/i.md` and `n.md` with a header line, plus one ordinary edit: `manifest pr` exits 0 with `diff.patch  125 bytes` (the ordinary edit only), and nothing is left in `TMPDIR`.

**Build:** the `shell` suite's `build` is `true`; exit 0. `tools/shellcheck.sh` exit 0. `review-pr`, `review-docs` and `review-wiki` pass; `review.test.sh` fails only the baseline case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127, the same on the base commit). The full suite is `/codeo:qc`'s.

**Deviations from the plan:** none. No documentation page beyond `docs/review-engine.md` changed; `changelog.d/455.md` stays true. No shared environment. A submodule path (a gitlink) cannot be read with `git show`, so it is left out of the diff: fail closed, as intended.

### Round 3 — 2026-12-17

(send-back from qc.md round 2)

Each finding was checked against the code before work began; all six held, none went to a question. The base branch was already merged (`sync-main: the branch already contains origin/main`) and `overlap.sh 455` printed nothing.

**Fixed** (`fa14494`):
- **F1 (blocking), F4.** `stage_pr` passes `--submodule=short` and reads each changed path's mode with `git ls-tree` at the merge-base and at `HEAD`: an absent side is skipped, and any mode but `100644` or `100755` (a submodule, a symbolic link, a directory) or an `ls-tree` or `git show` failure drops the path from all three outputs, as the repository copy holds only regular files. A symlink's target text and a submodule's contents no longer reach the diff, whatever `diff.submodule` says.
- **F2.** The empty-diff note reads `no reviewable changes between <base> and HEAD` and the JSON summary `No reviewable changes between <base> and HEAD; agy was not called.`, so a branch whose every change is left out is described truthfully; the usage comment, the docs paragraph and the diagram node match.
- **F3.** The docs say an unresolved base is reported first (exit 1), before the extra inputs are checked.
- **F5.** `diffstat.txt` is written with `--no-renames`, so a rename lists both full paths; the docs say paths show in full up to 900 characters.
- **F6.** The scratch-directory and manifest sections of `docs/review-engine.md` name `map` and `pr` as forcing the repository copy.
- Tests in `tests/review-pr.test.sh`: `pr_diff_leaves_out_a_changed_submodule` (a real submodule bumped with `diff.submodule=diff`, with a premise check that plain `git diff` prints the secret), `pr_diff_leaves_out_a_symlink`, `pr_diff_handles_odd_path_names`, `pr_diffstat_shows_a_rename_in_full`, `pr_bad_base_is_reported_before_the_extra_inputs`, and the empty-diff assertions for the new wording. The submodule, symlink, rename and wording tests failed before the fix.

**Build:** the `shell` suite's `build` is `true`; exit 0. `tools/shellcheck.sh` exit 0. `review-pr`, `review-docs` and `review-wiki` pass; `review.test.sh` fails only the baseline case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127, as on the base commit). The full suite is `/codeo:qc`'s.

**Deviations from the plan:** none. `docs/plans/` still holds the plan's earlier empty-diff wording, which this skill does not edit. No other page changed; no shared environment.

### Round 4 — 2026-12-17

(send-back from qc.md round 3)

Each finding was checked against the code before work began; F1-F4 held, none went to a question. F5 (`manifest pr` does not write `repo-files.txt`) is a wording mismatch with the first acceptance criterion, not a defect: `manifest` prints the copy's file and byte count and only `run` writes the listing, as at `map`, and the docs say so. It changes nothing here and is for the engineer to settle with the criterion's author. The base branch was already merged and `overlap.sh 455` printed nothing.

**Fixed** (`39f5ffe`, `eaf5d2e`):
- **F1 (blocking).** The per-path mode read (`git ls-tree`) runs with `GIT_LITERAL_PATHSPECS=1`, so a changed file named like pathspec magic (`:foo`, `:(top)bar`) is read as itself, its header is found and it is left out; a `:x` symlink with no `x` is left out too. The exclusions were already literal.
- **F3.** A directory (`040000`) on one side of a path is skipped on that side and the other side is judged, so replacing a file with a directory (or the reverse) keeps the regular files the repository copy holds in the diff.
- **F2.** `docs/review-engine.md` and its flowchart give the real order: name and `.codeo` refusals (exit 15) and unreadable files (exit 2) while the arguments are read, then settings, the agy-installed check (exit 10), the base check (exit 1), header refusals (exit 15) and the empty-diff answer. A test pins both halves: a bad `--base` with a header-carrying extra input exits 1, with a dossier-named extra input exits 15.
- **F4.** The docs say the diff leaves out what the copy leaves out for dossier reasons, and that a path the copy omits through `.gitattributes` `export-ignore` still appears in the diff.
- Tests in `tests/review-pr.test.sh`: `pr_diff_takes_magic_looking_paths_literally`, `pr_diff_keeps_the_files_of_a_file_directory_swap`, and the reworked `pr_bad_base_is_reported_before_the_extra_inputs`. The header, symlink and name assertions failed before the fix.

**Build:** the `shell` suite's `build` is `true`; exit 0. `tools/shellcheck.sh` exit 0. `review-pr`, `review-docs` and `review-wiki` pass; `review.test.sh` fails only the baseline case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127, as on the base commit). The full suite is `/codeo:qc`'s.

**Deviations from the plan:** none. The code and the F1/F3 tests landed in different commits (`39f5ffe` holds `scripts/review.sh`, `eaf5d2e` the tests and docs). No shared environment.

## Log

- 2026-12-17 — implemented: docs/plans/2026-12-17-agy-pr-review-point-455.md, 6 tasks · cost: codeo 1.2.0 · 61m · sonnet-5-5 902k in + 19.7M cached / 120k out · time: model 58m17s · tools 2m12s · network 0m03s · engineer 0m19s · idle 0m00s · wall 60m51s · on linux-x86_64
- 2026-12-17 — round 2: qc round 1 findings F1-F5 fixed · cost: codeo 1.2.0 · 9m · sonnet-5-5 252k in + 2.8M cached / 18k out · time: model 6m42s · tools 1m59s · network 0m01s · engineer 0m00s · idle 0m00s · wall 8m42s · on linux-x86_64
- 2026-12-17 — round 3: qc round 2 findings F1-F6 fixed · cost: codeo 1.2.0 · 9m · sonnet-5-5 97k in + 2.4M cached / 18k out · time: model 7m34s · tools 1m51s · network 0m00s · engineer 0m00s · idle 0m00s · wall 9m25s · on linux-x86_64
- 2026-12-17 — round 4: qc round 3 findings F1-F4 fixed · cost: codeo 1.2.0 · 12m · sonnet-5-5 79k in + 2.5M cached / 16k out · time: model 9m32s · tools 2m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 11m39s · on linux-x86_64
