# Issue #412 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/412 |
| Branch | `fix/412-close-triage-scan-prune-plansdir` |
| Updated | 2026-12-20 |

## Where this stands

Tasks 1-12 of `docs/plans/2026-12-20-close-377-leftovers-412.md` are built and reviewed; Task 13's whole-suite run is left to `/codeo:qc` (see `## Outcome`). The build (`true`, the `shell` suite) exits 0. Nothing is open. Next is `/codeo:qc`.

## Questions

None.

## Notes

- No shared environment is configured: no lease on an environment, no deployment. The `skill:triage` lease taken at plan time is still held, for `/codeo:qc` to release at its clear verdict.
- Deferred minors for `/codeo:triage` (non-blocking, from task and final reviews, not fixed): the `n == 5` ledger row has no test and its loop start has no why-comment (`triage-scan.sh`); the comment above `merge_ledger` (`scripts/intake.sh`) does not mention the `|` fragment reading; the `--apply` header line of `scripts/prune.sh` still says "plan file" in the singular; `prune.sh`'s `for p in ${cand_plans[$n]}` relies on word splitting and `prune.sh` does not validate `plansDir` the way `review.sh` now does (not a regression); there is no `linked_from` test for a page that names only a second plan, and no test pins that `.hidden/plans` or `my.plans` is kept as written for `plansDir`; the has-local-changes tests assert only the last stderr line; the `docs/skills.md` Writes parenthetical is one long semicolon chain; `tests/prune.test.sh` writes the `p*` config without committing it.

## Outcome

**Built** (16 commits `ee88207`..`d8ae607`, each task test-first, every task reviewed by a separate reviewer on `sonnet`, then one whole-branch review: ready to merge, no Critical or Important finding):
- `scripts/triage-scan.sh`: `open_numbers` reads a `|` inside a ledger cell conservatively (a row is weak when any fragment after the first Item fragment, up to the last Decision fragment, begins `deferred` or `fix named`); `settle` no longer pipes into `grep -q`. Tests in `tests/triage-scan.test.sh`, including a source check with the pipefail-safe awk.
- `scripts/intake.sh`: `merge_ledger` uses the same rule; test `deferred_with_a_pipe_cannot_replace_filed` in `tests/intake.test.sh`.
- `scripts/prune.sh`: no `grep -q` pipe; `--apply` refuses a detached `HEAD` and a path with local changes (`prune: <path> has local changes; nothing removed`); the plans pathspec is `:(exclude,literal)`; `plans_of` replaces `plan_of`, so every plan a pruned dossier names that exists on `origin/<base>` is listed (space-separated) and removed, except one a dossier not pruned in the run also names; a shared plan is removed once. Tests in `tests/prune.test.sh` (new `setup_repo` codes `m` and `s`).
- `scripts/review.sh`: `plans_dir_at` collapses `//`, strips a leading `./` and a trailing `/`, and falls back to `docs/plans` for an empty value, `.`/`..`, an absolute path, a `.`/`..` component, `*`, `?`, `[`, a backslash or a leading `:`; both pathspecs are `:(exclude,literal)`. Tests in `tests/review.test.sh`.
- `skills/triage/SKILL.md` step 6: skip `settle` when `Dossiers read:` names no dossier, write no `|` in a cell, a run abandoned before step 6 writes no `scan:<N>` row. Three wording assertions in `tests/triage-skill.test.sh`.

**Documentation pages changed:** `docs/dossier.md` (Pruning section and its flowchart), `docs/troubleshooting.md` (the `prune:` entry), `docs/skills.md` (the triage entry), `docs/review-engine.md` (the diff and `repoContext` paragraphs), `docs/configuration.md` (the `plansDir` row), and `changelog.d/412.md`. No wiki page (no `wiki` module). No behaviour the code gained lacks a documentation task.

**Build result:** the `shell` suite's build command `true` exits 0. `overlap.sh --outside 412` prints nothing: every changed path is in the plan's footprint. The base branch was already merged in (`sync-main.sh`: nothing to merge), so there are no `also changed on <base>` lines.

**Deviations from the plan, and why:**
- Task 13 Step 1 (`bash tests/run.sh`, the whole suite) is not run here: this skill never runs the full suites (they are `/codeo:qc`'s). Step 3 (the pipefail hit check on the two scripts) was run and printed nothing. Each task's narrower proof (`bash tests/run.sh <patterns>`) did pass at its own commit, except as noted next.
- `tests/review.test.sh` case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails (exit 127, want 15) in this container, and fails the same way on the base commit `be5a167` (checked in a throwaway worktree). Cause: the case's `rm` shim runs `exec $(command -v rm)` and this container's `rm` is a guard wrapper. Environmental and not caused by this change; Task 5's proof `bash tests/run.sh review shellcheck` therefore cannot exit 0 here, and every other case in it passes. `/codeo:qc` should expect that one failure here.
- Task 2's implementer wrote the `merge_ledger` change before running the new test, then showed the test failing by stashing the script change; the RED evidence is in `.superpowers`-side reports, not a commit.
- Task 3's `has local changes` line comes after the `prune: N newest kept…` summary line (as the existing `not tracked here` refusal does), so the tests assert the last stderr line, not the whole stderr.
- Task 5 needed one fix round: `.//plans` had `./` stripped before `//` was collapsed, so it fell back to `docs/plans`; the order was reversed and `.//plans` and `././plans` were added to the normalisation test, `a\b` to the refusal test.
- Task 7 needed one fix round (stale singular "its plan" wording, and seven accuracy points) and Tasks 8-12 two rounds (the shared-plan rule overstated in `docs/troubleshooting.md`, then a `docs/configuration.md` anchor). Tasks 8-12 were dispatched as one batch (five commits) because each is a small independent page edit.
- The `qc.md` finding F8 (whether Claude Code's Glob tool honours `.rgignore`) is not tested; `docs/dossier.md` says it has not been tested and to assume it does not.

## Log

- 2026-12-20 — implemented: tasks 1-12 of docs/plans/2026-12-20-close-377-leftovers-412.md, build passes · cost: codeo 1.4.0 · 37m · sonnet-5-5 1.1M in + 28.9M cached / 142k out · time: model 33m38s · tools 3m34s · network 0m00s · engineer 0m00s · idle 0m00s · wall 37m12s · on linux-x86_64
