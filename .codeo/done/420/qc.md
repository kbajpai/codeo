# Issue #420 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/420 |
| Branch | `fix/420-fix-flaky-8-second-timing` |
| Owner | kbajpai |
| Updated | 2026-12-15 |

## Where this stands

Round 1 is clear: build and the whole `shell` suite pass, every criterion is met, and the independent review found only non-blocking items. Nothing is open; the next step is `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-15 — No shared environment, no invariants file, no wiki module, no overlay rules (`invariants-extra` and `wiki-rules` exit 3). Step 9 does not apply.

## Outcome

### Round 1 — 2026-12-15

Graded base: e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (no `Behind:` line). `overlap.sh 420`: nothing new (#359's overlap on `tests/wiki-fingerprint.test.sh` was answered at implement Q1, proceed and coordinate). `overlap.sh --outside 420`: nothing, so the branch stays inside its footprint.

**Scope.** `git diff origin/main...HEAD --stat`: `tests/wiki-fingerprint.test.sh` (+50, -7), `changelog.d/420.md`, the plan file and the three dossiers. `scope.sh origin/main HEAD`: `suite.shell=true` (paths with no suite glob: the dossiers and `changelog.d/420.md`). No `deploy=` line: no environment is configured.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suites.** `bash tests/run.sh` (the `shell` suite's `test`, whole): exit 0, last line `all cases passed`, no `FAIL` line. Load run of this pass: eight concurrent copies of `bash tests/wiki-fingerprint.test.sh`, all eight ended `all cases passed`, no `FAIL` line.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | The case still verifies the walk is bounded and fails if `wiki.sh` regresses to hashing every ignored file's contents | met | `calls-bounded` (at most 4000 tool runs; 1021 measured) and `hashed-ignored` (0), `tests/wiki-fingerprint.test.sh:572-579`. The reviewer's mutations in a temporary worktree: per-file `file_hash` gave 17624 runs (fails `calls-bounded`), batched hashing of absolute paths gave 8000 hashed paths (fails `hashed-ignored`); in all four mutations that fold ignored content into the fingerprint, the unchanged `content-exit` also failed (got 22). The plan's own task runs saw the same. |
| 2 | `fingerprint-exit`, `content-exit`, `named-exit`, `ignorefile-exit` remain covered and passing | met | The four `assert_eq` lines are unchanged in the diff (`tests/wiki-fingerprint.test.sh:571,583,589,594`) and the case passes in the whole-suite run. |
| 3 | Repeated runs under heavy parallel load pass with zero `fast: want [yes] got [no]` | met | The label no longer exists: `grep -n 'fast\|SECONDS' tests/wiki-fingerprint.test.sh` finds only the sibling case's name (line 516, `…_is_fast_and_blind_to_them`) and the case list. The counts depend on the fixture alone, not on time. Eight concurrent copies of the file all passed in this pass. |
| 4 | `bash tests/run.sh` passes cleanly | met | exit 0, `all cases passed`, above. |

**Documentation.** The change moves no behaviour of the application. `grep` over `docs/*.md` and `CONTRIBUTING.md` for the test's timing, thousands of ignored files and ignored ignore files finds no page that states one, and the plan's claim that no page moves holds. The fragment `changelog.d/420.md` has the three header lines and one bullet, and `bash tools/changelog.sh cat` prints it.

#### Review

Independent review on `opus` (the config's reviewer model), given the criteria and the diff range and no dossier text. It found no Critical or Important defect and approved. Its mutation results are in the criteria table. Its findings:

- F1 — non-blocking, implement's. `hashed-ignored` (`tests/wiki-fingerprint.test.sh:579`) counts only arguments spelled as absolute `$repo` paths given to the two wrapped hash tools, so a regression that hashes through relative paths, `cat` into a hasher or an unwrapped tool passes it and `calls-bounded`; the unchanged `content-exit` still fails for every such regression the reviewer tried (got 22), so criterion 1 holds. Pre-existing weakness of any timing check too: the old 8-second bound missed batched hashing as well.
- F2 — non-blocking, implement's. On macOS `mktemp -d` returns `/var/folders/…`, a symlink of `/private/var/…`, while `CODEO_PROJECT_ROOT` comes from `git rev-parse --show-toplevel`, which is resolved, so the `^$repo/` regex would never match and `hashed-ignored` would pass vacuously there; `calls-bounded` and `content-exit` still work. `wiki-fingerprint` is not in the macOS job's list, so no CI run is affected today. Same item as the Task 1 reviewer's third minor. Suggested follow-up: build the regex from `$(cd "$repo" && pwd -P)`, or match the path suffix only.
- F3 — non-blocking, pre-existing, not this change's. In the plugin-as-project case `tree_hash` (`scripts/wiki.sh`) hashes the ignored `.log` files in one batch and drops their lines afterwards, so its comment "the cost does not grow with the number of ignored files" is not accurate. That is why the second case asserts no hashed-path count. Out of scope here (the issue forbids changing what `wiki.sh fingerprint` does).
- The Task 1 reviewer's minors (wrapper `echo` and quoting of `$scratch`) are theoretical on these paths and are recorded only.

Issues filed by this pass: none (F2 and F3 are the engineer's to file with `/codeo:issue` if wanted; they are listed so `/codeo:triage` can find them).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-15 — round 1: clear · cost: codeo 1.1.1 · 18m · opus-5-5 282k in + 2.7M cached / 14k out · sonnet-5-5 35k in + 1.3M cached / 4k out · time: model 14m03s · tools 3m43s · network 0m00s · engineer 0m00s · idle 0m00s · wall 17m46s · on linux-x86_64
