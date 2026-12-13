# Issue #372 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/372 |
| Branch | `fix/372-review-sh-tell-agy-staged` |
| Updated | 2026-12-13 |

## Where this stands

Round 1 is written: the build and the full `shell` suite pass, every acceptance criterion is met, the independent review found no blocking defect, and the verdict is clear. Q1-Q3 are answered. Next: `/codeo:close`.

## Questions

### Q1 — Overlap with #377: proceed and coordinate, sequence after #377, or re-scope?

`overlap.sh 372` printed for #377 (`feat/377-reduce-token-consumption-accumulated-codeo`, kbajpai, step `plan`, waits on `/codeo:implement`): `docs/review-engine.md`, `docs/troubleshooting.md`, `glob:docs/review-engine.md`, `glob:docs/troubleshooting.md`, `glob:scripts/review.sh`, `glob:tests/review.test.sh`, `scripts/review.sh`, `tests/review.test.sh`. No exclusive resource is shared. #377's own plan already records `beside #372 — scripts/review.sh, tests/review.test.sh, docs/review-engine.md, docs/troubleshooting.md (Q7)`.

**Why it matters:** #377 has not changed any of these files yet (its branch holds only its plan). *Proceed and coordinate* lets this pass go on and #372 merge first, so #377 rebuilds on it; *sequence after #377* parks this change until #377 merges and its edits to `scripts/review.sh` are merged in here; *re-scope* would drop part of this change. Recommended: proceed and coordinate — #372 is implemented and #377 has not started, so merging #372 first costs #377 one merge, and #377 already chose the same.
**Options:** proceed and coordinate · sequence after #377 · re-scope.

**Answer:**
Proceed and coordinate. (The engineer, in the conversation: "go with your picks"; the pick was proceed and coordinate. Recorded here by the skill on their word.)

### Q2 — Overlap with #364: proceed and coordinate, sequence after #364, or re-scope?

`overlap.sh 372` printed for #364 (`fix/364-fix-github-workflows-qc-verdict`, kbajpai, step `implement`, waits on `/codeo:qc`): `docs/troubleshooting.md`, `glob:docs/troubleshooting.md`. #364 has changed `docs/troubleshooting.md` on its branch; its plan records `beside #372 — docs/troubleshooting.md (Q4)`.

**Why it matters:** both change `docs/troubleshooting.md`, in different entries (this change only the unusable-output entry). *Proceed and coordinate* means whichever merges second resolves a small text merge; *sequence after #364* waits for it. Recommended: proceed and coordinate.
**Options:** proceed and coordinate · sequence after #364 · re-scope.

**Answer:**
Proceed and coordinate. (The engineer, in the conversation: "go with your picks"; the pick was proceed and coordinate. Recorded here by the skill on their word.)

### Q3 — Overlap with #382: proceed and coordinate, sequence after #382, or re-scope?

`overlap.sh 372` printed for #382 (`feat/382-enforce-single-controller-worker-only`, kbajpai, step `plan`, waits on `/codeo:implement`): `docs/troubleshooting.md`, `glob:docs/troubleshooting.md`. #382 has not changed it yet; its plan records `beside #372 — docs/troubleshooting.md (Q7)`.

**Why it matters:** as for Q2: a shared page, different entries. Recommended: proceed and coordinate.
**Options:** proceed and coordinate · sequence after #382 · re-scope.

**Answer:**
Proceed and coordinate. (The engineer, in the conversation: "go with your picks"; the pick was proceed and coordinate. Recorded here by the skill on their word.)

## Notes

- 2026-12-13 — no agy cue: the review at step 7 will be Claude's alone.
- 2026-12-13 — `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). Base for grading: `56e65be26ae9b3493419c6466d3bc9bc7bec2b9b`.
- 2026-12-13 — `overlap.sh --outside 372` printed nothing (exit 0).
- 2026-12-13 — `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossiers and `changelog.d/372.md`); no `deploy=` line (no environment configured).

## Outcome

### Round 1 — 2026-12-13

Graded base: 56e65be26ae9b3493419c6466d3bc9bc7bec2b9b

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. Graded head: `2e23e3c`. `overlap.sh --outside 372`: nothing printed (every changed file is in the footprint). `overlap.sh 372` after Q1-Q3 were answered (proceed and coordinate, the engineer's pick): nothing printed. `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossiers and `changelog.d/372.md`); no `deploy=` line, no shared environment configured, so there is no `#### Environment` block and nothing to release.

**Build.** The `shell` suite's build is `true`: exit 0.

**Suites.** `bash tests/run.sh` (the whole `shell` suite, about 25 minutes): final lines `all cases passed`, `suite-exit=0`. Re-run on its own after the review, `bash tests/run.sh review` and `bash tests/run.sh agy-fixtures`: `all cases passed` each.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Every `lib/review/prompt-*.txt` tells agy to use its file-reading tool and run no shell commands | met | all six files contain `file-reading tool` and `do not run shell commands` once each (grep this round); `every_review_prompt_forbids_shell_commands` (`tests/review.test.sh:820`) |
| 2 | `review.sh run` supplies the exact relative paths of all staged files in `input/` (and under `repo/`, `repos/<name>/` when exported) without leaking host or repository absolute paths | met | `compose_prompt` prints `input/<base>` only; `write_listing` runs `find repo repos` from inside the scratch directory, so every line is relative; `run_names_the_input_files_in_the_prompt` asserts no absolute path in the prompt at all seven points, `run_repo_context_lists_the_copy_in_repo_files` and `map_lists_the_repository_and_each_extra_one` assert none in `repo-files.txt`. A file with a control character in its name is left out of the list by design (documented, `docs/review-engine.md`) |
| 3 | Stub tests verify the listing for `input/`, `repoContext` and `map` (incl. `mapRepos`), and that stripped/refused files are absent | met | `run_names_the_input_files_in_the_prompt` (`input/`), `run_repo_context_lists_the_copy_in_repo_files` (repoContext; `plan.md`, a dossier-header file, `.codeo`, a symlink and a line-break name absent), `map_lists_the_repository_and_each_extra_one` (map with `mapRepos`; a dossier-named file absent), `run_sends_no_path_when_an_input_is_refused` (exit 15, agy never called), `run_without_a_copy_writes_no_list` |
| 4 | A real signed-in agy run through `review.sh run plan`, and a `repoContext`/`map` run, succeeds with exit 0, valid `structured_output`, no `denied_actions` | met | `tests/fixtures/agy/paths-result.txt` (recorded by `paths.sh`, agy 1.5.30): `plan-exit: 0`, `repocontext-exit: 0`, `map-exit: 0`, all `-structured-output: yes`, all `-denied-actions: 0`, `map-cites-extra-repository: yes`; pinned by `tests/agy-fixtures.test.sh` (`all cases passed`). Not re-run this round: the recorded result is the criterion's evidence, and the review confirmed `paths.sh` sends only invented content |

Requirements beyond the criteria: the listing scales (`run_lists_a_large_repository_outside_the_prompt`: more than 131072 bytes of paths, prompt under 4096 bytes, exit 0); guards, scratch isolation, manifest lines and totals, and dossier stripping are untouched (the existing cases are green; one existing listing expectation gained `./repo-files.txt`).

**Documentation.** `docs/review-engine.md` (What agy receives, the scratch directory, the manifest, the flow diagram) and `docs/troubleshooting.md` (unusable output) describe the new behaviour in present tense, with no issue numbers; `tests/review-docs.test.sh` pins them (`all cases passed`). The plan names no other page; `changelog.d/372.md` carries the entry. No wiki module.

**Findings** (no invariants file; no overlay rules). The review was dispatched on opus with the criteria only (no cue, so Claude's review alone, unlabelled). It reported no Critical and no Important defect; its ten minor points are classified below, none blocking.

- F1 — non-blocking, `/codeo:implement`'s. `scripts/review.sh:540`: input base names are refused only for whitespace, so an input whose name holds another control character (a line break, ESC) is printed as-is into the `input/<name>` prompt line. Skills choose these names; agy can already read the file. (Already parked in `implement.md`.)
- F2 — non-blocking, `/codeo:implement`'s. `scripts/review.sh:708`: the comment says agy's working directory "holds only the input"; it also holds the repository copies and `repo-files.txt`. Stale wording.
- F3 — non-blocking, `/codeo:implement`'s. `docs/review-engine.md:135`: "Every prompt tells agy to read files with its file-reading tool", but `lib/wiki/prompt.txt` says "file-viewing tool" (substance the same); and "agy cannot list a directory" is stated as fact though only `read_file`'s rejection of directories is recorded.
- F4 — non-blocking, `/codeo:plan`'s. `docs/review-engine.md:158`: `repo-files.txt` and the appended input paths are not counted in the manifest total (the plan chose this: the list holds only paths of files already counted). The extra bytes are small against the tree sent.
- F5 — non-blocking, `/codeo:implement`'s. Test gaps: no case makes `find` fail inside `write_listing` (exit 1, `codeo: cannot list the repository copy`, agy not called), none covers a listed path with leading or trailing spaces, and `write_listing`'s fail-closed branches are untested. (Already parked in `implement.md`.)
- F6 — non-blocking, `/codeo:implement`'s. A repository file whose name contains a control character is copied and counted in the manifest but left out of `repo-files.txt`, so agy cannot be pointed at it; documented as a limit, not hidden.
- F7 — non-blocking, `/codeo:implement`'s. `write_listing`'s `printf` into `$kept` is not checked on its own; under `set -e` a failed write exits 1 without a `codeo:` line, so it still fails closed.
- F8 — non-blocking, `/codeo:implement`'s. `tests/fixtures/agy/paths.sh` uses `declare -A` (bash 4, like `review.sh`'s own `local -A`), and its brain cleanup removes every new uuid-named directory, as the existing `shapes.sh` and `review.sh` do; neither is stated in its header.

No issue was filed; F1, F5 and F7 are the loose ends `/codeo:triage` collects from the dossiers.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-13 — Q1-Q3 raised (overlap) · cost: codeo 1.1.1 · 1m · opus-5-5 274k in + 893k cached / 4k out · time: model 0m30s · tools 0m18s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m48s · on linux-x86_64
- 2026-12-13 — round 1: clear, 8 non-blocking findings · cost: codeo 1.1.1 · 37m · opus-5-5 93k in + 2M cached / 17k out · sonnet-5-5 43k in + 4.8M cached / 9k out · time: model 34m49s · tools 2m22s · network 0m00s · engineer 0m00s · idle 0m00s · wall 37m11s · on linux-x86_64
