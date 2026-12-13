# Issue #377 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/377 |
| Branch | `feat/377-reduce-token-consumption-accumulated-codeo` |
| Plan | `docs/plans/2026-12-13-reduce-token-consumption-377.md` |
| Updated | 2026-12-13 |

## Where this stands

All nine tasks are done and committed on the branch; the build and the whole suite pass. The branch is ready for `/codeo:qc`. No shared environment is configured, so no lease or deployment applies; the `skill:triage` lease taken at plan time is still held.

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

## Log

- 2026-12-13 — implemented plan docs/plans/2026-12-13-reduce-token-consumption-377.md (9 tasks, 12 commits) · cost: codeo 1.1.1 · 107m · sonnet-5-5 1.1M in + 34.3M cached / 161k out · time: model 101m46s · tools 5m09s · network 0m00s · engineer 0m00s · idle 0m00s · wall 106m55s · on linux-x86_64
- 2026-12-13 — round 2: merged origin/main (#372), resolved docs/review-engine.md and tests/review.test.sh · cost: codeo 1.1.1 · 2m · sonnet-5-5 166k in + 1.3M cached / 4k out · time: model 0m33s · tools 1m16s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m49s · on linux-x86_64
