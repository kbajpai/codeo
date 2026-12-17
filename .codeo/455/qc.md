# Issue #455 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/455 |
| Branch | `feat/455-add-cross-cutting-agy-pr` |
| Updated | 2026-12-17 |

## Where this stands

Round 1 is written and the change goes back to `/codeo:implement`: F1 (blocking) — the staged diff sends dossier-shaped content the repository copy strips; F2-F5 non-blocking. Q1 and Q2 are answered; nothing is open.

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

## Log

- 2026-12-17 — Q1-Q2 raised (overlaps with #457 and #463 on docs/configuration.md) · cost: codeo 1.2.0 · 1m · opus-5-5 304k in + 662k cached / 3k out · time: model 0m27s · tools 0m21s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m48s · on linux-x86_64
- 2026-12-17 — round 1: back to /codeo:implement (F1 blocking) · cost: codeo 1.2.0 · 20m · opus-5-5 115k in + 1.2M cached / 17k out · sonnet-5-5 45k in + 6M cached / 14k out · time: model 15m31s · tools 3m54s · network 0m27s · engineer 0m00s · idle 0m00s · wall 19m52s · on linux-x86_64
