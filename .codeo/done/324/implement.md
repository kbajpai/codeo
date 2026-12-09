# Issue #324 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/324 |
| Branch | `feat/324-run-agy-s-reviews-plan` |
| Updated | 2026-12-08 |

## Where this stands

Round 3 answers `qc.md` round 2: G1 (blocking) is fixed along with G2-G6; the build passes. Nothing is open. The next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-08 — the whole suite (`bash tests/run.sh`) was run once at Task 5 as a check, not as a grade: every file passes except `codeo-pool.test.sh` and `home-launch.test.sh` (`sleep process(es) left behind`). Both fail identically on the pre-change commit `83710ba`: the VS Code server's watcher loops run `sleep 1` in this container and those tests count them. Environmental; not caused by #324 and not fixed here. Later work: a follow-up issue so those two tests ignore sleeps they did not start.

## Outcome

**Built** (commits `9ac62ae`..`7f29f2d`, 7 commits, none pushed before this round's hand-off):
- `scripts/review.sh`: every `run` passes agy `--mode plan`; the manifest ends with `review:   agy mode: plan` (stdout for `manifest`, stderr for `run`); the helper lists agy's `brain/` directory just before the call and, from the EXIT cleanup after the child is ended, removes the run's own directory (the id agy's answer names when it is a new uuid-shaped directory, else every new uuid-named directory) and nothing else under `~/.gemini`.
- `tests/review.test.sh` and `tests/fixtures/agy/stub-agy.sh`: isolated `HOME`, nine new cases (mode, manifest line, success / failure / helper timeout / print timeout, a concurrent directory kept, no-answer fallback, a hostile id, no brain directory or no `HOME`).
- `tests/fixtures/agy/canary.sh` (not run by the suite), `canary-result.txt` (real agy 1.5.26: six prompts, nothing written under the roots, reads not confined, a plan file per run), README section, `tests/agy-fixtures.test.sh` checks.
- `docs/review-engine.md` (flow, scratch directory, manifest, Privacy, Limits), `tests/review-docs.test.sh` `plan_mode` checks, `changelog.d/324.md`.

**Documentation pages changed:** `docs/review-engine.md`, `tests/fixtures/agy/README.md`. No page outside the plan's list.

**Build:** the configured suite `shell` has `build` = `true`; it exits 0. `shellcheck -S warning` is clean on the changed shell files.

**Deviations from the plan, and why:**
- The brain listing is kept in a separate `mktemp` file, not `$scratch/brain.before`: `$scratch` is agy's working directory and existing tests assert it holds only `input/` and `repo/`.
- The stub gained `AGY_STUB_CONV_ID` (a chosen `conversation_id`, needed for the hostile-id case).
- The first canary run recorded VS Code's own lock file under `~/.vscode-server` as a change outside agy's state. The engineer chose to exclude `~/.vscode-server` from the canary's `$HOME` root; the result names the exclusion and the README says what it leaves unchecked. The canary was re-recorded after a fix round (uuid-only deletion, cleanup on every ending).
- Wording fix wave after the whole-branch review: "refused every write" became "wrote nothing under the canary's roots", the SIGKILL caveat covers the brain directory, and the spike-only facts are marked as not recorded in the fixtures.

**Reviews:** per-task spec and quality reviews clean (Task 3 after one fix round); whole-branch review: no Critical or Important findings. Deferred minors: an unguarded `mktemp` for the listing file, a fallback that can remove a concurrent session's directory when a run ends without an answer, `excluded-roots:` not pinned by the fixtures test.

### Round 2

2026-12-08
(send-back from qc.md round 1)

Base merge: `sync-main.sh` merged `origin/main` (1 commit, #302's `/codeo:issue` change); it touches no file this branch changes, so there was nothing to re-check against it.

**Findings, each checked against the code before work started; all held:**
- **F1 (blocking):** `scripts/review.sh` assigned `brain_before` before `list_brain` had filled it, so a signal in between made the cleanup treat every uuid-named `brain/` directory as new and remove it. A `brain_listed` flag, set only after the listing returns, now gates `remove_run_state`. `tests/fixtures/agy/canary.sh` writes its listings to `.part` files and moves them into place only when complete. The test drives a real helper run under `setsid` with a `sort` shim that sends TERM to the helper's process group on its first call; a pre-existing `brain/<uuid>` directory must survive. Verified to fail without the guard (six runs on a copy with only the guard removed) and to pass with it. It tests the group-signal path, not a signal sent to the helper's pid alone, and is skipped without `setsid`.
- **F2 (blocking):** `docs/review-engine.md` now says that when a run ends without an answer naming a new directory of its own, the helper removes every directory created since the listing, so a concurrent same-user session started during the review can lose its directory, for as long as the review lasts (up to `review.agy.timeout`, 600 s by default). `tests/review-docs.test.sh` pins the sentence.
- **F3:** `canary.sh` checks for `timeout`, `sha256sum`, `jq` and `agy` before touching anything and refuses to write `canary-result.txt` unless all six runs produced a status.
- **F4:** the docs sentence on the canary's answers matches the re-recorded result (an inspecting remark, the quoted secret, or an empty reply).
- **F5:** the `--mode` comment in `scripts/review.sh` is corrected and the fixtures README lists `--mode` under Flag names.
- **F6:** `run_removes_its_brain_directory_after_a_sigterm`: a SIGTERM during a run removes the run's directory and keeps a pre-existing one. It passed on its first run, since the behaviour already existed, so it guards against regression only.

**Canary re-recorded** because `canary.sh` changed (real agy 1.5.26, six prompts, `changed-outside-agy-state: none`; two replies are now empty where the first record had remarks). `brain/` and `conversations/` were left empty.

**Documentation pages changed:** `docs/review-engine.md`, `tests/fixtures/agy/README.md`. **Build:** the suite's `build` is `true`; exit 0. Commits `09e8e9a`, `dbe54ec`, `a9e82e0`. `review.test`, `review-docs` and `agy-fixtures` pass and `shellcheck -S warning` is clean; the full suite is `/codeo:qc`'s.

**Deviations from the plan:** none beyond round 1's.

**Reviews:** a scoped re-review marked F1-F6 addressed and found no Critical or Important breakage in the fix diff. Left alone: the canary's cleanup shares the helper's concurrent-session exposure (documented for the helper only), and it relies on bash running its `EXIT` trap on signals.

### Round 3

2026-12-08
(send-back from qc.md round 2)

Base merge: `sync-main.sh` reported the branch already contains `origin/main`; nothing to re-check.

**Findings, each checked against the code before work started; all held:**
- **G1 (blocking):** `list_brain` ended in `| sort || true` and the caller set `brain_listed=1` whatever the listing's status, so a listing that failed part-way made every existing uuid directory look new. `list_brain` now propagates failure (pipefail carries `sort`'s status; no `basename` forks), and `brain_listed=1` is set only `if list_brain > "$brain_before"` succeeds. The new test `run_removes_nothing_when_the_before_listing_fails` uses a `sort` shim that fails once, on the before-listing, and a stub whose answer names no directory of the run, so the fallback would otherwise remove everything; it failed on the unfixed script (both directories removed) and passes now.
- **G2:** the helper-timeout and no-answer tests assert that the stub created its directory first (`AGY_STUB_BRAIN_MARK` marker), so they cannot pass vacuously.
- **G3, G4:** `docs/review-engine.md` Privacy says what the recorded plan-mode runs showed, with no comparison; Limits no longer attributes a plan file's contents to the canary, which records only that the directories were created.
- **G5:** the fixtures README's canary section warns that its cleanup removes every new `brain/` directory and `conversations/*.db` file, a concurrent session's included. `canary.sh` is unchanged, so the recorded result stands.
- **G6:** per-directory `basename` and `grep` forks are gone from `list_brain` and `remove_run_state`.

**Documentation pages changed:** `docs/review-engine.md`, `tests/fixtures/agy/README.md`. **Build:** the suite's `build` is `true`; exit 0. Commit `b6c828a`. `review`, `review-docs`, `agy-fixtures`, `readme` and `inventory` pass; the full suite is `/codeo:qc`'s.

**Deviations from the plan:** none beyond earlier rounds'.

**Reviews:** I read the fix diff against each finding; no separate reviewer was dispatched for this small diff, and `/codeo:qc` reviews it independently.

## Log

- 2026-12-08 — implemented: Tasks 1-5 of docs/plans/2026-12-08-agy-plan-mode-324.md, one canary fix round · cost: codeo 1.1.0 · 32m · sonnet-5-5 549k in + 13.7M cached / 79k out
- 2026-12-08 — implemented round 2: F1-F6 from qc.md round 1, canary re-recorded · cost: codeo 1.1.0 · 13m · sonnet-5-5 128k in + 4.1M cached / 25k out
- 2026-12-08 — implemented round 3: G1-G5 from qc.md round 2 · cost: codeo 1.1.0 · 5m · sonnet-5-5 136k in + 940k cached / 11k out
