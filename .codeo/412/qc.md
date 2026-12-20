# Issue #412 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/412 |
| Branch | `fix/412-close-triage-scan-prune-plansdir` |
| Updated | 2026-12-20 |

## Where this stands

Stopped at step 10 with a question open. Q1-Q3 are answered. Steps 2-7 have run (build, the whole suite, the footprint, the documentation check and agy's review); Q4 is open and no verdict is written. Answer it and re-run `/codeo:qc agy`: the next pass takes the answers and writes the round.

## Questions

Each question quotes one page's two lines from `overlap.sh 412`. #491 is on branch `fix/491-check-ruleset-claims-under-gate`, assignee `kbajpai`, step `implement (working)`, live in container `codeo-kbajpai-491`. Its footprint already records `sequenced: beside #412 — docs/configuration.md, docs/skills.md, docs/troubleshooting.md, different sections of each (Q4, Q5, Q6)`. When this issue planned, #491 was still at `init` with no footprint. `git merge-tree --write-tree HEAD origin/fix/491-check-ruleset-claims-under-gate` exits 0, so the two branches merge without a conflict today.

### Q1 — #491 overlaps `docs/configuration.md` (`glob:docs/configuration.md`)

**Why it matters:** both branches change one row of the configuration table. #412 changes the `plansDir` row (line 42) and #491 a row at line 102. These are different rows, and the two merge cleanly. Whichever branch merges second only has to sync with `main`.
**Options:** proceed and coordinate (my pick: different rows, a clean merge, and #491 already records `beside #412`) · sequence after #491 · re-scope.

**Answer:**
proceed and coordinate (engineer, 2026-12-20: "Q1-Q3 - Proceed & Coordinate"). #491 already records `beside #412` for this page.
### Q2 — #491 overlaps `docs/skills.md` (`glob:docs/skills.md`)

**Why it matters:** #412 changes the `/codeo:triage` entry (lines 271-272). #491 changes the `/codeo:doctor` entry (lines 377 and 381). They are different entries and merge cleanly.
**Options:** proceed and coordinate (my pick) · sequence after #491 · re-scope.

**Answer:**
proceed and coordinate (engineer, 2026-12-20: "Q1-Q3 - Proceed & Coordinate"). #491 already records `beside #412` for this page.
### Q3 — #491 overlaps `docs/troubleshooting.md` (`glob:docs/troubleshooting.md`)

**Why it matters:** #412 changes the `prune:` entry (lines 520-528). #491 changes the `doctor` `fail schema` and `fail ruleset-*` entries (lines 354, 436 and 442). They are different entries and merge cleanly.
**Options:** proceed and coordinate (my pick) · sequence after #491 · re-scope.

**Answer:**
proceed and coordinate (engineer, 2026-12-20: "Q1-Q3 - Proceed & Coordinate"). #491 already records `beside #412` for this page.
### Q4 — does "`bash tests/run.sh` passes" hold when one case fails only because of this container's `rm` guard?

**Why it matters:** the last acceptance criterion says `bash tests/run.sh` passes. In this pass the whole suite exits 1: 150 of 151 test files pass, and `tests/review.test.sh` fails one case, `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (`exit: want [15] got [127]`). The same case fails the same way at `origin/main` (`408712e`) in a throwaway worktree, so this change did not cause it, and this branch does not touch the case body (its diff only adds names to the file's case list). The case builds an `rm` shim that ends in `exec "$(command -v rm)"`, and in this container `command -v rm` is the `rm` guard's stand-in, which the shim then cannot hand on to. A container without that guard would not hit it, but this pass cannot show that. Whether the criterion is met or not met turns on how you read "passes", which the diff does not show.
**Options:** treat the criterion as met and the failure as environmental, a non-blocking finding that stays visible for CI to confirm (my pick) · treat it as not met, so the round is back to `/codeo:implement` for a fix to the test's shim (`tests/review.test.sh` is in this plan's footprint, but the case predates this change) · stop and re-run `/codeo:qc` in a container without the guard.

**Answer:**

## Notes

Step 0-2 output, this pass:
- `role.sh --check qc`: exit 0. `lock.sh verify`: `lock: verified #412 as kbajpai`, exit 0.
- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0. The base is `408712eb242449959c6a344776155dff91b38a4f`. That becomes the `Graded base:` once a round is written.
- `overlap.sh 412`, exit 0:
  ```
  491	docs/configuration.md
  491	docs/skills.md
  491	docs/troubleshooting.md
  491	glob:docs/configuration.md
  491	glob:docs/skills.md
  491	glob:docs/troubleshooting.md
  ```
- `scope.sh origin/main HEAD`, exit 0: `suite.shell=true`. Unclassified paths: `.codeo/412/implement.md`, `.codeo/412/init.md`, `.codeo/412/plan.md` and `changelog.d/412.md`. It printed no `deploy=` line, and no environment is configured.
- Config: no environment resource, no invariants file, no `wiki` module. The reviewer model is `opus`, the subagent model `sonnet`. Engine cue: `agy` alone, so agy reviews and no Claude reviewer is dispatched.

Pass 2 (after Q1-Q3), evidence for the round the next invocation writes:
- `sync-main.sh --abort-on-conflict`: the branch already contains `origin/main`; `git merge-base HEAD origin/main` is `408712eb242449959c6a344776155dff91b38a4f`. `overlap.sh 412` and `overlap.sh --outside 412` print nothing now that Q1-Q3 name each pair; exit 0 both.
- Build: the `shell` suite's `build` is `true`, exit 0.
- Suite: `bash tests/run.sh` exit 1. Output: `=== FAIL: review.test.sh`, `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `1 case(s) failed`, `failed: review.test.sh`. Every other file passes. The same file at `origin/main` (`git worktree` at `408712e`, removed afterwards) prints the same case and `exit=1`. Cause (Phase 1 only): the case's shim runs `exec "$(command -v rm)"`, and `command -v rm` here is `/workspaces/.claude/rm-guard/…/rm`, a stand-in for `rm` that the shim cannot hand on to; `git diff origin/main...HEAD -- tests/review.test.sh` does not touch the case body. This is Q4.
- No `grep -q` on the right of a pipe: `awk -v only=hard -f tests/fixtures/pipefail-safe/hits.awk scripts/triage-scan.sh scripts/prune.sh` prints nothing (exit 0); the one pipe the diff removed is `triage-scan.sh` `printf … | grep -qx` → `grep -qx -- "$n" <<<"$open_now"`.
- Footprint: `overlap.sh --outside 412` prints nothing, so every changed path is in the plan's footprint.
- Documentation check so far: the new text in `docs/dossier.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/review-engine.md`, `docs/configuration.md` and `skills/triage/SKILL.md` has no issue number and no "now". Three phrases say "no longer" about a state (`no longer needed`, `can no longer list it`), not about history. Every behaviour the diff changes has a page: `prune.sh` (dossier.md, troubleshooting.md), the `|` rule (dossier.md, skills.md, SKILL.md), `plansDir` (review-engine.md, configuration.md).
- agy review (`source: agy`, `agy` alone, so no Claude reviewer; 69041 bytes sent: `criteria.md` 1216 from the issue body, `diff.patch` 67751 without `.codeo` or `docs/plans`, `description.txt` 74; `repoContext` false). Summary: all acceptance criteria met, two non-blocking findings:
  - non-blocking, `scripts/prune.sh:164,172,194`: `for p in ${cand_plans[$n]}` is unquoted, so a plan path with a space or a glob character splits or expands (for example a `plansDir` of `docs/my plans`); store the paths newline-delimited and read them with `while IFS= read -r`.
  - non-blocking, `docs/dossier.md:176-178` and `changelog.d/412.md:7`: the local-changes refusal prints the `prune: N newest kept…` summary first, so stderr has two `prune:` lines, not "one"; word it "one `prune:` error line" or print the summary after the pre-checks.
  Both are `/codeo:implement`'s if they are fixed at all, and neither blocks a merge. They match two of the minors `implement.md` already lists.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-20 — Q1-Q3 raised (overlap with #491 at step 2) · cost: codeo 1.4.0 · 1m · opus-5-5 175k in + 975k cached / 4k out · time: model 0m36s · tools 0m16s · network 0m02s · engineer 0m00s · idle 0m00s · wall 0m54s · on linux-x86_64
- 2026-12-20 — Q4 raised (steps 2-7 run; suite exit 1 on one environmental case; agy reviewed, 2 non-blocking) · cost: codeo 1.4.0 · 34m · opus-5-5 177k in + 1.2M cached / 5k out · sonnet-5-5 204k in + 3.9M cached / 12k out · agy 34k in + 38k cached / 38k out (37k thinking, 4m08s, 1 run) · time: model 2m15s · tools 29m52s · network 0m10s · engineer 2m05s · idle 0m00s · wall 34m22s · on linux-x86_64
