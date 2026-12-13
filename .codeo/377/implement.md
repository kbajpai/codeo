# Issue #377 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/377 |
| Branch | `feat/377-reduce-token-consumption-accumulated-codeo` |
| Plan | `docs/plans/2026-12-13-reduce-token-consumption-377.md` |
| Updated | 2026-12-13 |

## Where this stands

All tasks of both plan rounds (1-14) are done and committed on the branch; the build and the whole suite pass. The branch is ready for `/codeo:qc`. No shared environment is configured, so no lease or deployment applies; the `skill:triage` lease taken at plan time is still held.

## Questions

None.

## Notes

- Executed through `superpowers:subagent-driven-development`, one implementer per task and a task review after each, every subagent on `sonnet` (`models.subagent`). A final whole-branch review found no Critical or Important issue.
- Review fix rounds: Task 2 (a `head` under `pipefail` in the test, and a `--hidden` check), Task 4 (`comm` fed numerically sorted input, wrong across digit boundaries), Task 7 (plan links written as relative paths or bare names were missed; `prune.keep=08` read as octal; a failing `git grep` read as no links; fail-closed tests added).

## Outcome

**Built** (all on the branch, 12 commits after the plan commit, `cabf92f` to `7095884`):
- `scripts/github.sh`: `issue list [open|closed|all]` replaces `issue list-all` and prints `{number,title,state}` only.
- `.rgignore`: `.codeo/done/` and `docs/plans/`, with `tests/rgignore.test.sh` (the ripgrep part runs only where `rg` is installed; it is not installed in this container, so that part was checked by reading).
- `scripts/review.sh`: `export_copy` leaves the exported repository's own `plansDir` out of the `repoContext` and map copies, an unsafe value falling back to `docs/plans`; a plan passed as input is still sent.
- `scripts/triage-scan.sh` (`list`, `scanned`, `rows`) and the `/codeo:triage` text: only archived dossiers without a `scan:<N>` ledger row are read; the issue list is fetched once as titles and states, bodies only for candidates.
- `prune.keep` in `lib/env.sh` and `lib/config-keys.tsv`; `scripts/prune.sh` (list, and `--apply` staging deletions, never committing) with `tests/prune.test.sh`, including a proof that a deletion-only change passes `scripts/qc-verdict.sh`.

**Documentation pages changed:** `docs/dossier.md` (new Pruning section and diagram; the "never deleted" sentence replaced), `docs/release-checklist.md` (step appended at the end), `docs/skills.md` (triage and cleanup), `docs/configuration.md`, `docs/review-engine.md`, `docs/clock.md`, `docs/troubleshooting.md` (one block appended), and `changelog.d/377.md`.

**Build:** the `shell` suite's build command `true` exits 0. The implementers' focused tests passed per task; the whole `bash tests/run.sh` ran once and failed only `release.test.sh` and `gnu-free.test.sh` (which runs it), because the changelog fragment said `Config schema: additive (prune.keep)` against #371's `unchanged`; after the fix, `gnu-free` and `release.test` pass. Grading the full suite and shellcheck is `/codeo:qc`'s. Shellcheck at warning level shows nothing new in any touched file.

**Deviations from the plan, with reasons:**
- `tests/readme.test.sh` is edited (outside the plan's file list): its hand-kept `known_keys` list must match the Configuration table, so `prune.keep` is added there with the `docs/configuration.md` row.
- `changelog.d/377.md` says `Config schema: unchanged`, not `additive (prune.keep)`: `tools/changelog.sh` refuses fragments that disagree on that line, and an optional key does not change the schema number. The bullet says the key is added.
- `lib/config-keys.tsv` lists the parent key `prune` as well as `prune.keep`, as it does for `triage`.
- The troubleshooting block quotes the messages `prune.sh` really prints (`… is not tracked here; nothing removed`), not the plan's paraphrase.
- Task 3's unsafe-`plansDir` rule: the plan's test name said "excludes nothing" while its code fell back to the default; the code's fallback was kept.

**Deferred, for `/codeo:triage`:** `review.sh`'s unsafe-`plansDir` check misses `./`, `*` and `../x/..` (the export then fails loudly) and the exclude pathspec is glob-interpreted (`:(exclude,literal)` would be exact); `prune.sh` can stage a plan shared by a kept and a pruned issue, and accepts a detached HEAD; the dossier page omits the fallback for a `close.md`-less dossier and `docs/review-engine.md` omits the unsafe-`plansDir` fallback; triage step 6 does not say what a run abandoned before step 6 leaves (safe: the dossiers are read again).

### Round 2 — 2026-12-13
(send-back from qc.md round 1)

QC round 1 stopped at the sync: #372 merged to `main` first and conflicted with this branch. Both findings were checked against the code and held.

- **F1, conflict with `main` (merge `c1d74f7`).** `sync-main.sh` merged `origin/main`; two files conflicted and were resolved against both changes' intent:
  - `docs/review-engine.md`: the `repoContext` paragraph keeps #372's `repo-files.txt` text and this branch's two additions, the copy leaving out the exported repository's own `plansDir` and an input file being sent whether or not it sits under `plansDir`.
  - `tests/review.test.sh`: this branch's `plans_repo` helper and five cases kept beside #372's cases, and the `for c in` list is #372's list with the five `plansDir` cases in front.
- **F2, files outside the footprint** (`tests/doctor.test.sh`, `tests/readme.test.sh`): both are the recorded deviations of round 1 (the `prune.keep` doctor case and the `known_keys` entry), kept. The plan has one round, so this does not block. `/codeo:plan` owns the footprint text; nothing was edited here.
- **Also changed on `main`**, re-checked against this branch's work: `changelog.d/372.md`, `docs/review-engine.md`, `docs/troubleshooting.md`, `lib/review/prompt-*.txt` (six files), `scripts/review.sh`, `tests/agy-fixtures.test.sh`, `tests/fixtures/agy/*`, `tests/review-docs.test.sh`, `tests/review.test.sh`. `scripts/review.sh` merged without a conflict; this branch's change stays inside `export_copy`, #372's in the prompt and listing code. `docs/troubleshooting.md` merged without a conflict (this branch's block is appended at the end).
- **Checks after the merge:** `bash tests/run.sh review.test`, `review-docs`, `links`, `readme` and `changelog` each print `all cases passed`. `overlap.sh 377` prints nothing. The `shell` suite's build command `true` exits 0. The full suite is `/codeo:qc`'s.

### Round 3 — 2026-12-13
(after plan.md round 2)

Plan round 2 answered QC round 2 (F1: a `scan:<N>` row was written for every dossier read, so a deferred finding never came back and `prune.sh` could delete its dossier; F2: a run that found nothing new wrote no rows). Tasks 10-14 were built through `superpowers:subagent-driven-development`, every subagent on `sonnet`.

- **Task 10, `scripts/triage-scan.sh`:** `settle <N>…` replaces `rows` and prints a `scan:<N>` row only for a dossier with no open item; a number with an open item prints no row and a stderr line. New `open` lists the issues with an open `qc:<N>:…` or `implement:<N>:…` item. `scanned` and `open` read the pushed ledger only; `list` and `settle` read it together with the local copy. Rows are read from the end, as `intake.sh merge_ledger` does, so a `|` inside a cell cannot make a deferred row look decided (a review finding, fixed in `4c50ea0`).
- **Task 11, `skills/triage/SKILL.md`:** a scan row only when every item of the dossier has a firm decision; step 1.1 notes the dossiers read; a run that finds nothing new asks nothing and goes to step 6; step 6 calls `settle` for the dossiers whose items all have a firm row, after the run's decision rows are in the local ledger.
- **Task 12, `scripts/prune.sh`:** an issue `open` lists is held back as `undecided triage item (run /codeo:triage)`; the removal-record hint reads `no removal record (run /codeo:cleanup, or cleanup.sh record <N> then intake.sh commit cleanup)`; no plan is guessed from a file name ending `-<N>.md`; a failing `open` stops the run with `prune: could not read the triage ledger`. The case "no codeo/intake branch on origin" now expects `no scan row` for every candidate, because a scan row exists only on the pushed ledger.
- **Task 13, documentation:** `docs/dossier.md` (Pruning, the flowchart, the plan rule), `docs/skills.md` (triage), `docs/release-checklist.md` (step 9), `docs/troubleshooting.md` (`prune:`), `changelog.d/377.md` (one sentence; its three header lines are unchanged).
- **Task 14, whole-range checks:** the `shell` suite's build command `true` exits 0; the whole `bash tests/run.sh` prints `all cases passed` (exit 0); `shellcheck -S warning` is clean on the five changed scripts and tests; `triage-scan.sh open` on this repository lists 8 issues and `prune.sh` reports `25 newest kept, 0 to prune, 119 held back`, so nothing is pruned.
- **Final whole-range review (sonnet)** found three gaps and all three were fixed in one wave: `list` hid a dossier that has a scan row but an open item, so `prune.sh`'s "run /codeo:triage" hint led nowhere (`eda0553`, and the line in `docs/skills.md`, `a116843`); an item collected from a dossier could carry a fingerprint `settle` does not see, so the skill now records every dossier item as `qc:<N>:<slug>` or `implement:<N>:<slug>` and notes each dossier's fingerprints as `Dossiers read: <N> (<fingerprint>, …)`, and `settle` is called only for dossiers whose listed fingerprints all have a firm row (`8a6812e`); the order of writing the ledger rows before `settle` is stated.
- **Also changed on `main`** (merge `bfbc93f`, one commit, #364): `.github/actions-policies/qc-verdict.json`, `.github/workflows/ci.yml`, `.github/workflows/qc-verdict.yml`, `changelog.d/364.md`, `docs/handoff.md`, `docs/release-checklist.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, `tests/rulesets.test.sh`, a plan and the archived `.codeo/done/364/` dossier. Re-checked against this branch's work: `docs/release-checklist.md` and `docs/troubleshooting.md` keep #364's text beside this issue's step 9 and `prune:` block (diffed against `origin/main`, only this issue's lines differ); the rest touch nothing this branch changed. `shellcheck` warnings in `tests/rulesets.test.sh` come from that merge, not from this branch.
- **Deviations from the plan:** the three final-review fixes above go beyond Tasks 10-12 as written (a `list` change, per-dossier fingerprints on the `Dossiers read:` line, and the fingerprint form for dossier items); each has tests. No `Ruling:` lines were needed.
- **Deferred minors** (non-blocking, not fixed): a `|` inside the decision cell of a ledger row still misreads it, as in `intake.sh merge_ledger` (only `fix named` rows of the `board:`/`parked:` kind are affected, which `open` ignores); `settle 007` does not match issue 7; the wording tests pin phrases, not the order of steps; `docs/troubleshooting.md` puts the `keep` reasons under the "`prune:` lines" entry and omits `no scan row`; scan rows written under round 1's rule are not migrated, and `list` now shows such a dossier again only when it has an open item.

## Log

- 2026-12-13 — implemented plan docs/plans/2026-12-13-reduce-token-consumption-377.md (9 tasks, 12 commits) · cost: codeo 1.1.1 · 107m · sonnet-5-5 1.1M in + 34.3M cached / 161k out · time: model 101m46s · tools 5m09s · network 0m00s · engineer 0m00s · idle 0m00s · wall 106m55s · on linux-x86_64
- 2026-12-13 — round 2: merged origin/main (#372), resolved docs/review-engine.md and tests/review.test.sh · cost: codeo 1.1.1 · 2m · sonnet-5-5 166k in + 1.3M cached / 4k out · time: model 0m33s · tools 1m16s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m49s · on linux-x86_64
- 2026-12-13 — round 3: plan round 2, tasks 10-14 (settle, undecided hold-back, docs, final-review fixes) · cost: codeo 1.1.1 · 32m · sonnet-5-5 763k in + 18.2M cached / 92k out · time: model 27m09s · tools 1m08s · network 0m00s · engineer 3m57s · idle 0m00s · wall 32m14s · on linux-x86_64
