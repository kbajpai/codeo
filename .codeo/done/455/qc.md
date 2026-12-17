# Issue #455 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/455 |
| Branch | `feat/455-add-cross-cutting-agy-pr` |
| Updated | 2026-12-17 |

## Where this stands

Round 4 is clear: no blocking finding, and the engineer settled Q3 (criterion 1's `repo-files.txt` is the copy's size shown). Seven non-blocking findings are recorded in the round. Next: `/codeo:close`.

## Questions

### Q1 — #457 also changes `docs/configuration.md`: proceed beside it?

**Why it matters:** `overlap.sh 455` printed `457	docs/configuration.md` and `457	glob:docs/configuration.md`. #457 (`feat/457-add-codeo-gate-local-serialized`, assignee kbajpai, step `plan`, waiting for `/codeo:implement`) has `docs/configuration.md` in its footprint for the new `gate.*` rows. #455 changes one existing row (`review.agy.repoContext`). #457's own dossier already answered this from its side as `beside #455 — docs/configuration.md rows; review.sh pr is a contract only (Q12)`. The answer decides whether this pass goes on to a verdict now, or waits for #457, or narrows this change.
**Options:**
- **proceed and coordinate (recommended).** The two branches touch different rows of one table, and #457's plan already says it builds beside #455. Whichever merges second resolves a one-row conflict at most.
- **sequence after #457.** This pass stops until #457 merges. #457 is only at `plan`, so the wait could be long.
- **re-scope.** Drop the `repoContext` row change from #455. The page would then not say that `pr` sends the copy whatever the setting is (`docs/review-engine.md` still says it).

**Answer:**
proceed and coordinate (the engineer, in the conversation, 2026-12-17): #455 changes one row of `docs/configuration.md` (`review.agy.repoContext`) and #457 adds `gate.*` rows; each side's plan already says it builds beside the other.

### Q2 — #463 also changes `docs/configuration.md`: proceed beside it?

**Why it matters:** `overlap.sh 455` printed `463	docs/configuration.md` and `463	glob:docs/configuration.md`. #463 (`feat/463-make-clock-performance-token-output`, assignee kbajpai, step `plan`, waiting for `/codeo:implement`) has `docs/configuration.md` in its footprint for the new `clock.*` rows, which go after the `ci.requiredChecks` row. #455 changes the `review.agy.repoContext` row only. #463's dossier already answered this from its side as `beside #455 — docs/configuration.md; the clock.* rows go after the ci.requiredChecks row (Q4)`. The answer decides the same thing as Q1.
**Options:**
- **proceed and coordinate (recommended).** Different rows of the same table; #463's plan has already placed its rows.
- **sequence after #463.** This pass stops until #463 merges.
- **re-scope.** As in Q1.

**Answer:**
proceed and coordinate (the engineer, in the conversation, 2026-12-17): #463 adds `clock.*` rows after `ci.requiredChecks`; #455 changes the `review.agy.repoContext` row only.

### Q3 — does acceptance criterion 1's "repo-files.txt" mean `manifest pr` must write it?

**Why it matters:** criterion 1 says `manifest pr` "stages the PR diff, file status list, and committed repo copy (`repo-files.txt`)". `manifest` stages and measures the diff, `files.txt` and the repository copy and prints their file and byte counts, but only `run` writes `repo-files.txt`, as at `map`, and `docs/review-engine.md` says so. Read to the letter the criterion is *not met*; read as "the copy is staged and its size shown" it is *met*, and the verdict turns on it. It was put to the engineer in the conversation, with fixed options, because a question left open in this file fails the open-question check against rounds 1-3.
**Options:**
- **Read it as the copy's size shown.** No code change.
- **`manifest pr` also writes `repo-files.txt`.** A send-back to `/codeo:implement`.
- **Re-scope the criterion.** Reword the issue; no code change.

**Answer:**
Read it as the copy's size shown, no code change (the engineer, in the conversation, 2026-12-17).

## Notes

- Step 2 so far: `sync-main: the branch already contains origin/main`, exit 0; `git merge-base HEAD origin/main` is `f9532ee2e10b34de6b7c319687da61f07f1d9b47`. `overlap.sh 455` exit 0, printing the four lines quoted in Q1 and Q2.

## Outcome

### Round 1 — 2026-12-17

Graded base: f9532ee2e10b34de6b7c319687da61f07f1d9b47

Scope: `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main`. `overlap.sh 455` printed only the two overlaps answered as Q1 and Q2 (proceed and coordinate), and nothing once they were recorded. `scope.sh origin/main HEAD` → `suite.shell=true` (`.codeo/455/*` and `changelog.d/455.md` are unclassified paths, which make the `shell` suite run). `overlap.sh --outside 455` printed nothing: no path outside the footprint. No shared environment is configured, so there is no environment step.

**Build.** The `shell` suite's `build` is `true`; it exits 0. `bash tools/shellcheck.sh` exits 0, no output.

**Suites.** `bash tests/run.sh` (the whole `shell` suite) exits 1:

```
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
failed: review.test.sh
```

That is the only failing file. The same case fails identically on the base commit `f9532ee` (run in a worktree of it in this pass: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `1 case(s) failed`), so this change does not cause it. Cause: the test builds an `rm` shim around `$(command -v rm)`, which in this container is the session's `rm-guard` wrapper (`/workspaces/.claude/rm-guard/…/rm`), not `/usr/bin/rm`, and the shim cannot exec it (127). It is environmental.

**Manual check** in a scratch repository with the stub agent (this pass): `review.sh manifest pr` → exit 0 and `review: sending to agy (pr):` listing `diff.patch  243 bytes`, `files.txt  24 bytes`, `repository copy: 2 files, 6 bytes`, `total 273 bytes`, `agy mode: plan`, with nothing left in `TMPDIR`; `run pr` → exit 0, findings JSON on stdout, one line in `<git common dir>/codeo/agy-runs.jsonl` with `"point":"pr"`; an empty diff → `review: nothing to send to agy (pr): no changes between origin/main and HEAD`, exit 0, and `{"summary": "No changes between origin/main and HEAD; agy was not called.", "findings": []}`; `--base nope` → `codeo: cannot diff against nope`, exit 1; the usage line names `pr`. The same scratch repository, with a branch that adds `docs/qc.md` (`# Issue #5 — qc` and `SECRET dossier body`) and `sub/.codeo/3/implement.md`: `manifest pr` exits 0, the repository copy is `3 files`, and the diff the script stages contains `+# Issue #5 — qc`, `+SECRET dossier body` and `+NESTED` (F1). A branch with a path long enough that `git diff --stat` abbreviates it: `diffstat` output contains `...` (F3).

| Criterion | Verdict | Settled by |
|---|---|---|
| `manifest pr` stages the PR diff, file status list and committed repo copy (`repo-files.txt`), enforces the input guard, cleans up scratch, and exits 0 without invoking `agy` | not met — it stages, cleans up and exits 0 without agy (`tests/review-pr.test.sh`, the manual run above), but the input guard is not enforced on the diff's content: dossier-named files, nested `.codeo` paths and added header lines go through (F1) | `scripts/review.sh:585-588`, `:846-848` |
| `run pr` runs agy with the cross-cutting prompt, returns findings JSON on stdout, logs usage via `lib/agy-runs.sh`, cleans up scratch | met | `tests/review-pr.test.sh` `pr_run_returns_the_findings_and_records_the_run`, `pr_keeps_the_agy_flags`, `pr_names_the_six_failures`; the manual run above (exit 0, one `"point":"pr"` record, empty `TMPDIR`) |
| `scripts/review.sh` usage/help text and `docs/review-engine.md` document the `pr` point accurately | not met — the usage line and header comment are accurate, but `docs/review-engine.md` says no dossier file or file with a dossier header is passed and that `diffstat.txt` lets agy see every changed file, and the code does not do either (F1, F3); the empty-diff exit 0 is stated without the not-installed exit 10 that precedes it (F5) | `docs/review-engine.md` Privacy and `## The PR review`; `scripts/review.sh:592`, `:823-827` |
| Tests cover `manifest pr`, `run pr` (stubbed), input-guard refusal, empty-diff handling and `repoContext` inclusion, and `bash tests/run.sh` + `tools/shellcheck.sh` pass | untestable here — coverage is there (`tests/review-pr.test.sh`: 25 cases, all passing; `tools/shellcheck.sh` exits 0), but `bash tests/run.sh` exits 1 on the one environmental case above, which fails the same way on the base commit; the input-guard test does not cover an added header line, a dossier-named file or a nested `.codeo` path (F1) | `bash tests/run.sh` output above |

**Documentation check.** `docs/review-engine.md` (`## The PR review`, the receives table, the manifest section, Privacy, the record, Settings) and the `review.agy.repoContext` row of `docs/configuration.md` were written for the change and read against the code; the contradictions are F1, F3 and F5. No page talks about the issue ("now", "no longer", an issue number). No diagram needed rendering beyond `docs/review-engine.md`'s Mermaid flowchart, which was not rendered here (syntax read only).

#### Review

Reviewer: opus, independent, given the acceptance criteria verbatim and the diff range, never the plan or `implement.md`. Verdict: needs fixes. Its findings are F1-F5 below, each checked against the code in this pass.

**Findings**

- **F1 (blocking) — implement's.** The diff `stage_pr` writes is filtered only by the top-level `.codeo` and the plans directory (`scripts/review.sh:585-588`) and then checked by `guard_header` (`:846-848`), which cannot see an added or removed header line, because the `+` or `-` prefix does not match `^[[:space:]]*# Issue …`. The repository copy gets `strip_dossiers` (nested `.codeo`, dossier-named files, header files); the diff gets none of it. Reproduced above: a branch adding `docs/qc.md`, a file with a header line and `sub/.codeo/3/implement.md` sends all their lines to agy and Google while the copy is stripped. The plan's Global Constraints say "Nothing is sent that `map` would not send", and the docs say no dossier file or header file is passed; the code does neither. No test covers an added header line, a dossier-named file or a nested `.codeo` path (`pr_refuses_a_dossier_header_in_the_diff` covers only a context line). The cause is the diff's pathspec, so the fix belongs in `stage_pr`: exclude, per path, what the copy's rules remove (a `.codeo` path component, a dossier file name, a path whose blob at the base or at `HEAD` has a header line), or refuse the run when one is in `files.txt`, and add the test. Which of the two the project prefers is a small design choice the plan leaves to the implementer; excluding is the one that matches "same as `map`".
- **F2 (non-blocking) — implement's.** `guard_header` on the whole `diff.patch` refuses (exit 15) when an unchanged header line within three lines of an edit shows up as a context line (` # Issue #12 — qc`), so `pr` works or not depending on how close an edit is to such a line; in this repository that is any edit near `docs/dossier.md:239` or lines 2-4 of any `tests/fixtures/dossiers/*/*.md`. The per-path filter in F1 removes it. `scripts/review.sh:848`.
- **F3 (non-blocking) — implement's.** `git diff --stat` abbreviates long paths to 80 columns when it is not writing to a terminal (`.../cccc/dddd.txt`, reproduced), so `diffstat.txt` does not give the paths that `lib/review/prompt-pr.txt` and the docs tell agy to read under `repo/`. Use `--stat=<wide>` or `--stat-name-width`, or have the prompt point at `files.txt`. `scripts/review.sh:592`.
- **F4 (non-blocking) — implement's.** `--base ""` is accepted (`scripts/review.sh:689-690`) and then replaced by the default (`:578`), so a caller passing an unset variable gets a review against another base without an error. Refuse an empty value with exit 2.
- **F5 (non-blocking) — implement's.** The not-installed check (`scripts/review.sh:823-827`) runs before staging, so on an empty diff `manifest pr` and `run pr` exit 10 when agy is absent, and a bad `CODEO_REVIEW_PR_DIFF_MAX` reports exit 10 before exit 2; the header comment (`:22-26`) and the docs state the empty-diff exit 0 without that. This matches how `manifest` behaves at the other points, so the wording, not the order, is what to correct.

Recapped, not raised again: the implementation round's deferred minors (the `plansDir` glob pathspec, `git diff` stderr dropped, base error before extra-file refusal, a UTF-8 cut) stay as `implement.md` recorded them.

Filed as issues: none.

**Routing.** F1 is blocking and the code, not the plan, is what falls short of the plan's own constraint. Nothing is owned by `/codeo:plan`. The lease question does not apply (no shared environment).

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-17

Graded base: f9532ee2e10b34de6b7c319687da61f07f1d9b47

Scope: `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main`. `overlap.sh 455` printed nothing (Q1 and Q2 stand answered: proceed and coordinate). `scope.sh origin/main HEAD` → `suite.shell=true` (unclassified: `.codeo/455/*.md`, `changelog.d/455.md`). `overlap.sh --outside 455` printed nothing. Diff: 14 files, +1331 / −24. No shared environment.

**Build.** The `shell` suite's `build` is `true`; exit 0. `bash tools/shellcheck.sh` exit 0.

**Suites.** `bash tests/run.sh` exits 1 with `failed: doctor.test.sh review.test.sh`:
- `review.test.sh`: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `1 case(s) failed`. Same as round 1 and on the base commit `f9532ee`: the test's `rm` shim wraps the session's `rm-guard`. Environmental.
- `doctor.test.sh`: `FAIL: expected exit 0, got 1`, with the one failing row `fail git-identity: user.name is not set …`. `scripts/doctor.sh` and `tests/doctor.test.sh` are not in the diff, and the file passed in round 1's full run. Run alone in this pass it prints `all cases passed` (exit 0). The failure is the container's git identity going missing during the full run, not this change.

**Manual check** in a scratch repository (implement round 2, repeated by the reviewer with a fake agy that copies its `input/` directory): a dossier-named file with a header, `sub/.codeo/…` and a header-bearing file no longer reach `diff.patch`; paths with spaces, newlines and glob characters behave.

| Criterion | Verdict | Settled by |
|---|---|---|
| `manifest pr` stages the PR diff, file status list and committed repo copy, enforces the input guard, cleans up scratch, exits 0 without `agy` | not met — with `diff.submodule=diff` in git config, a changed submodule's file contents, including its `.codeo/`, are in `diff.patch` while the repository copy holds none (F1) | `scripts/review.sh:590-627`; reviewer's reproduction |
| `run pr` runs agy with the cross-cutting prompt, returns findings JSON, logs usage via `lib/agy-runs.sh`, cleans up scratch | met | `tests/review-pr.test.sh` `pr_run_returns_the_findings_and_records_the_run`, `pr_keeps_the_agy_flags`, `pr_names_the_six_failures`, `pr_scratch_is_removed` (all pass) |
| usage/help text and `docs/review-engine.md` document `pr` accurately | not met — the empty-diff wording and two sections still contradict the code (F2, F5, F6) | `docs/review-engine.md` lines 146-148, 179, 183; `scripts/review.sh:893-900` |
| tests cover the five areas and `bash tests/run.sh` + `tools/shellcheck.sh` pass | untestable here — coverage is there (`tests/review-pr.test.sh` passes; shellcheck exit 0), but `bash tests/run.sh` exits 1 on the baseline case and the flaky identity row above, neither caused by this change | suite output above |

**Documentation check.** `docs/review-engine.md` was re-read against the round-2 code. Contradictions: F2, F5, F6. No page talks about the issue.

#### Review

Reviewer: opus, independent, given the criteria verbatim and the diff range only. Verdict: needs fixes. F1 was reproduced by it; F2-F6 were checked against the code here.

**Findings**

- **F1 (blocking) — implement's.** `stage_pr` (`scripts/review.sh:590-627`) passes `--no-ext-diff --no-textconv --no-color` only. A user or system git config with `diff.submodule=diff` makes `git diff <base>...HEAD` print the content diff of every file inside a changed submodule. The path list shows only the gitlink; `git cat-file -e "$rev:$path"` fails for a gitlink, the loop `continue`s, and the path is never checked or dropped. So a submodule's `.codeo/`, dossier-named files and header files reach agy and Google (reproduced: `diff --git a/sm/.codeo/1/notes.txt` with `+subsecret`, exit 0), while the repository copy has no submodule contents. It also contradicts the docs' "a path that cannot be checked is left out too". Pass `--submodule=short` (and `--ignore-submodules` as needed) and treat a listed path whose blob cannot be read as dropped, not skipped; test it with `diff.submodule=diff` set.
- **F2 (non-blocking) — implement's.** The empty-diff short circuit fires when `files.txt` is empty, which also happens when every changed path was dropped (`.codeo`, plansDir, dossier names, header files). The note and the JSON summary then say "No changes between <base> and HEAD", and `docs/review-engine.md:148` says it fires "when no file changed"; `pr_empty_diff_is_exit_0_and_calls_nothing` asserts that wording for a branch that changed `.codeo/9/plan.md` and `docs/plans/x.md`. Neither is true there; say "nothing to review after exclusions" or keep the two cases apart.
- **F3 (non-blocking) — implement's.** `stage_pr` runs (`scripts/review.sh:868`) before the extra inputs are copied and header-checked, so `run pr --base nope hdr.md` exits 1, not 15. Nothing leaks; the docs list exit 15 without saying a bad base takes precedence.
- **F4 (non-blocking) — implement's.** The repository copy deletes symlinks, but the diff shows a symlink's target as `+<target>`: `lnk -> .codeo/1/qc.md` puts `.codeo/1/qc.md` into `diff.patch` (path text only, no contents). It contradicts "the same paths the repository copy leaves out".
- **F5 (non-blocking) — implement's.** `docs/review-engine.md:146` says `diffstat.txt` shows full paths, never shortened. `--stat=1000,900` caps the name width at 900, and a rename prints in compressed form (`aa/bb/{f.txt => g.txt}`). `scripts/review.sh:617`.
- **F6 (non-blocking) — implement's.** `docs/review-engine.md:179` (`## The scratch directory and repoContext`) says only `map` ignores the setting and always sends the copy, and line 183 (`## The manifest`) says the copy is listed "when `repoContext` is on"; `pr` also forces it.

Recapped, not raised again: round 1's F1 (blocking in round 1) — fixed by `0462655`; F2 (blocking in round 1's guard overreach) fixed with it; F3 (diffstat abbreviation) fixed by `0462655` but see F5; F4 (empty `--base`) fixed by `0462655`; F5 (empty-diff wording) fixed by `47834c2` but see F2. The implementation round's deferred minors stand as `implement.md` recorded them.

Filed as issues: none.

**Routing.** F1 is blocking: the code lets content through that the plan's own constraint ("nothing is sent that `map` would not send") forbids. It is the code's, not the plan's; nothing is owned by `/codeo:plan`.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-17

Graded base: f9532ee2e10b34de6b7c319687da61f07f1d9b47

Scope: `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main`. `overlap.sh 455` printed nothing (Q1 and Q2 stand answered). `scope.sh origin/main HEAD` → `suite.shell=true` (unclassified: `.codeo/455/*.md`, `changelog.d/455.md`). `overlap.sh --outside 455` printed nothing. Diff: 14 files, +1497 / −26. No shared environment.

**Build.** The `shell` suite's `build` is `true`; exit 0. `bash tools/shellcheck.sh` exit 0.

**Suites.** `bash tests/run.sh` exits 1 with only `failed: review.test.sh`:

```
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
```

The same case fails identically on the base commit `f9532ee` (round 1); its `rm` shim wraps the session's `rm-guard`. Environmental. `doctor.test.sh`, which failed once on a missing git identity in round 2, passes in this run. `tests/review-pr.test.sh`, `review-docs.test.sh` and `review-wiki.test.sh` pass.

**Manual check** in a scratch repository with the stub agent: a branch adding a file named `:foo` that holds `# Issue #12 — secret` and `SECRET`, plus one ordinary edit, then `manifest pr`: exit 0, `diff.patch  243 bytes` (the `:foo` content is in it; the ordinary edit alone is about 40 bytes) while `repository copy: 1 files, 4 bytes` (F1). `manifest pr --base nope <dossier-named file>` exits 15 with `refused input … its name is a workflow dossier file's`, not 1 (F2).

| Criterion | Verdict | Settled by |
|---|---|---|
| `manifest pr` stages the PR diff, file status list and committed repo copy (`repo-files.txt`), enforces the input guard, cleans up scratch, exits 0 without `agy` | not met — a changed path that starts with `:` skips the per-path check, so a dossier-header file reaches `diff.patch` while the copy strips it (F1). Also: `manifest` prints the copy's file and byte count but never writes `repo-files.txt` (only `run` does, as at `map`), which the criterion's wording names (F5) | `scripts/review.sh:603`, `:927`; the manual check above |
| `run pr` runs agy with the cross-cutting prompt, returns findings JSON, logs usage via `lib/agy-runs.sh`, cleans up scratch | met | `tests/review-pr.test.sh` `pr_run_returns_the_findings_and_records_the_run`, `pr_keeps_the_agy_flags`, `pr_names_the_six_failures`, `pr_scratch_is_removed` |
| usage/help text and `docs/review-engine.md` document `pr` accurately | not met — the exit-order claim for a bad `--base` with a refused input is wrong for name and path refusals (F2), and two sentences claim more than the code does (F3, F4) | `docs/review-engine.md:128-146`; `scripts/review.sh:749-771`, `:872` |
| tests cover the five areas and `bash tests/run.sh` + `tools/shellcheck.sh` pass | untestable here — coverage is there and `tools/shellcheck.sh` exits 0, but `bash tests/run.sh` exits 1 on the one environmental baseline case | suite output above |

**Documentation check.** `docs/review-engine.md` and the `review.agy.repoContext` row were re-read against the round-3 code; the contradictions are F2, F3 and F4. No page talks about the issue.

#### Review

Reviewer: opus, independent, given the criteria verbatim and the diff range only. Verdict: needs fixes. F1 and F2 were reproduced here; F3-F5 were checked against the code.

**Findings**

- **F1 (blocking) — implement's.** `stage_pr` reads a path's mode with `git ls-tree -z "$rev" -- "$path"` (`scripts/review.sh:603`), and `ls-tree` takes its argument as a pathspec. A changed file named `:foo` is read as the pathspec `foo`; with no `foo` at that revision the output is empty, the loop `continue`s, `git show` and `has_header` never run, and the path is not excluded. Reproduced above: its header and secret lines reach `diff.patch`, plus `A :foo` in `files.txt`, while the repository copy strips it. A `:x` symlink sends its target the same way. `guard_header` cannot catch it, since added lines start with `+`. Read the mode with the path taken literally (`ls-tree` with `:(literal)<path>`, or `GIT_LITERAL_PATHSPECS=1` for that call) and test it with a `:`-prefixed header file; `pr_diff_handles_odd_path_names` covers space, dash and glob characters only.
- **F2 (non-blocking) — implement's.** `docs/review-engine.md:128` and the flowchart say an unresolved base is reported first, so a bad `--base` with a refused input exits 1. The code refuses by name or path (a `.codeo` path, a dossier name) and fails on an unreadable file (exit 15, exit 2) in the argument loop, before the agy-installed check and `stage_pr`; only a header refusal comes after the base check. Reproduced: `manifest pr --base nope qc.md` exits 15. `tests/review-pr.test.sh:486` uses a header-carrying input, so it passes while the general claim is wrong. Reword the doc and the diagram to the real order (name and path refusals, then settings and the installed check, then the base, then header refusals).
- **F3 (non-blocking) — implement's.** A path that is a regular file at the merge-base and a directory at `HEAD` is dropped with `:(exclude,literal)swap`, which also removes the regular files under `swap/` that are in the repository copy; if that is the branch's only change, `files.txt` is empty and the run answers "no reviewable changes" with exit 0. `docs/review-engine.md:146` says only that path is left out.
- **F4 (non-blocking) — implement's.** The docs say the diff drops "the same paths the repository copy leaves out", but a path marked `export-ignore` in `.gitattributes` is in the diff and not in the copy (reproduced by the reviewer: `+private export-ignore` in `diff.patch`, absent from `repo-files.txt`). Not a dossier leak; qualify the sentence or apply the attribute.
- **F5 (non-blocking) — implement's.** `manifest pr` never writes `repo-files.txt` (`scripts/review.sh:927`), as at `map`; the docs say so ("not a manifest line"), but the first acceptance criterion names it. A wording mismatch with the criterion's author, not a defect to code around.

Recapped, not raised again: round 2's F1 (blocking in round 2, a submodule's contents) — fixed by `fa14494`; F2 (empty-diff wording), F3 (bad-base ordering note), F4 (symlink target), F5 (rename in the diffstat), F6 (`map` and `pr` named in two sections) are fixed by `fa14494`, with F2 here a new aspect of the same ordering claim. The implementation round's deferred minors stand as `implement.md` recorded them.

Filed as issues: none.

**Routing.** F1 is blocking: a dossier-header file still reaches agy through a path the per-path check does not read literally. It is the code's, not the plan's; nothing is owned by `/codeo:plan`.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-17

Graded base: f9532ee2e10b34de6b7c319687da61f07f1d9b47

Scope: `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main`. `overlap.sh 455` and `overlap.sh --outside 455` printed nothing. `scope.sh origin/main HEAD` → `suite.shell=true` (unclassified: `.codeo/455/*.md`, `changelog.d/455.md`). Diff: 14 files, +1626 / −26. No shared environment.

**Build.** The `shell` suite's `build` is `true`; exit 0. `bash tools/shellcheck.sh` exit 0.

**Suites.** `bash tests/run.sh` exits 1 with `failed: doctor.test.sh review.test.sh`:
- `review.test.sh`: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`. The same case fails on the base commit `f9532ee` and in every earlier round; its `rm` shim wraps the session's `rm-guard`. Environmental.
- `doctor.test.sh`: `FAIL: doctor failed: 1`, from `fail git-identity: user.email is not set`. `scripts/doctor.sh` and `tests/doctor.test.sh` are not in the diff. Run alone in this pass it prints `all cases passed` (exit 0), as after round 2's same failure: the container's git identity going missing during the full run. Environmental.
- `tests/review-pr.test.sh`, `review-docs.test.sh` and `review-wiki.test.sh` pass.

| Criterion | Verdict | Settled by |
|---|---|---|
| `manifest pr` stages the PR diff, file status list and committed repo copy (`repo-files.txt`), enforces the input guard, cleans up scratch, exits 0 without `agy` | met — read as the engineer decided at Q3: the copy is staged and its file and byte count shown, and `repo-files.txt` is written by `run` only, as at `map`; the guard holds (no leak found across odd names, type changes, submodules and diff config) | `tests/review-pr.test.sh` `manifest_pr_stages_the_diff_and_the_status_list`, `pr_diff_leaves_out_dossier_shaped_paths`, `pr_diff_takes_magic_looking_paths_literally`, `pr_diff_leaves_out_a_changed_submodule`, `pr_diff_leaves_out_a_symlink`, `pr_scratch_is_removed` (all pass); the reviewer's scratch-repo runs |
| `run pr` runs agy with the cross-cutting prompt, returns findings JSON, logs usage via `lib/agy-runs.sh`, cleans up scratch | met | `pr_run_returns_the_findings_and_records_the_run`, `pr_keeps_the_agy_flags`, `pr_names_the_six_failures`, `pr_scratch_is_removed` |
| usage/help text and `docs/review-engine.md` document `pr` accurately | met, with one non-blocking inaccuracy (F2) | usage line and header comment in `scripts/review.sh`; `docs/review-engine.md` `## The PR review`, Privacy, manifest and scratch sections |
| tests cover the five areas and `bash tests/run.sh` + `tools/shellcheck.sh` pass | untestable here — coverage is there (`manifest pr`, `run pr` with a stub, input-guard refusal, empty diff, `repoContext` inclusion) and `tools/shellcheck.sh` exits 0, but `bash tests/run.sh` exits 1 on the two environmental cases above, neither caused by this change | suite output above |

**Documentation check.** `docs/review-engine.md` and the `review.agy.repoContext` row of `docs/configuration.md` were re-read against the round-4 code. One sentence is wrong (F2). No page talks about the issue.

#### Review

Reviewer: opus, independent, given the criteria verbatim and the diff range only. It found no leak: nothing reaches agy that the repository copy's dossier stripping would remove, across odd names (newline, leading dash, `:foo`, `:(top)x`), type changes, submodules with `diff.submodule=diff`, diff drivers and config, and criss-cross merge bases. Verdict: needs fixes, on one finding that under-sends. Classified here:

**Findings** (all implement's, all non-blocking: each under-sends or misreports, none lets anything through that the copy would strip, and none breaks a criterion)

- **F1 (non-blocking).** `:(exclude,literal)<path>` (`scripts/review.sh:596-614`) also matches everything below a directory of that name, so when a dropped path (a symlink, submodule or header file) is a directory on the other side, the files under it are dropped from the diff although each was judged on its own. Reproduced by the reviewer: a symlink replaced by a directory of regular files, as the only change, gives "no reviewable changes" and no agy call. Rare (a submodule vendored in, a symlinked directory made real). `pr_diff_keeps_the_files_of_a_file_directory_swap` covers only swaps where the file side is kept.
- **F2 (non-blocking).** `docs/review-engine.md:148` says the diff leaves out "a symbolic link, a submodule or a directory at either side"; the code skips only the directory side and judges the file side (`scripts/review.sh:606`), and a test asserts that.
- **F3 (non-blocking).** `pr_defaults_to_origin_baseBranch_and_honours_base` (`tests/review-pr.test.sh:202-216`) points `origin/trunk` at the same commit as `origin/main`, so it passes even if `baseBranch` were ignored.
- **F4 (non-blocking).** The header guard runs on the cut `diff.patch`; a context line ` # Issue #5 — foo.bar` cut right after `foo` matches the header pattern and refuses the run with exit 15 and no clear cause. Unlikely.
- **F5 (non-blocking).** Any `git diff` failure after the base resolved (for example "Argument list too long" from thousands of exclude arguments) is reported as `cannot diff against <base>`, exit 1; each changed path costs several processes.
- **F6 (non-blocking).** `CODEO_REVIEW_PR_DIFF_MAX` with 20 or more digits passes `^[1-9][0-9]*$` and overflows the `-gt` comparison; it should exit 2. A test seam only.
- **F7 (non-blocking).** `run pr -- <file>` exits 2 (`unknown option for pr: --`); the usage text does not promise `--`.

Recapped, not raised again: round 3's F1 (blocking in round 3) — fixed by `39f5ffe`; F2 (exit order), F3 (file↔directory swap) and F4 (`export-ignore`) — fixed by `39f5ffe` and `eaf5d2e`; F5 was settled at Q3. The implementation round's deferred minors stand as `implement.md` recorded them.

Filed as issues: none. F1-F7 are small and carry no number here; `/codeo:triage` collects non-blocking findings from this dossier once it is archived.

**Routing.** No blocking finding. The change does what the acceptance criteria ask, and nothing reaches agy that the repository copy would strip.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-17 — Q1-Q2 raised (overlaps with #457 and #463 on docs/configuration.md) · cost: codeo 1.2.0 · 1m · opus-5-5 304k in + 662k cached / 3k out · time: model 0m27s · tools 0m21s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m48s · on linux-x86_64
- 2026-12-17 — round 1: back to /codeo:implement (F1 blocking) · cost: codeo 1.2.0 · 20m · opus-5-5 115k in + 1.2M cached / 17k out · sonnet-5-5 45k in + 6M cached / 14k out · time: model 15m31s · tools 3m54s · network 0m27s · engineer 0m00s · idle 0m00s · wall 19m52s · on linux-x86_64
- 2026-12-17 — round 2: back to /codeo:implement (F1 blocking) · cost: codeo 1.2.0 · 28m · opus-5-5 305k in + 2.4M cached / 24k out · sonnet-5-5 37k in + 2.2M cached / 6k out · time: model 13m08s · tools 15m10s · network 0m00s · engineer 0m00s · idle 0m00s · wall 28m18s · on linux-x86_64
- 2026-12-17 — round 3: back to /codeo:implement (F1 blocking) · cost: codeo 1.2.0 · 16m · opus-5-5 394k in + 2.5M cached / 30k out · sonnet-5-5 31k in + 846k cached / 5k out · time: model 7m11s · tools 9m00s · network 0m01s · engineer 0m00s · idle 0m00s · wall 16m12s · on linux-x86_64
- 2026-12-17 — round 4: clear, forward to /codeo:close (Q3 answered; F1-F7 non-blocking) · cost: codeo 1.2.0 · 40m · opus-5-5 459k in + 2.6M cached / 36k out · sonnet-5-5 40k in + 4.6M cached / 10k out · time: model 18m05s · tools 16m03s · network 0m04s · engineer 5m48s · idle 0m00s · wall 40m00s · on linux-x86_64
