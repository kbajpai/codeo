# Issue #427 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/427 |
| Branch | `fix/427-fix-red-macos-ci-job` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

All nine tasks of `docs/plans/2026-12-14-fix-red-macos-ci-job-427.md` are done and pushed to draft pull request #435. Its last CI run (head `f28b46c`) is green on every job; `macos` took 662 s. Next is `/codeo:qc`, which grades criteria 1 and 3 from the pull request's `macos` run.

## Questions

None.

## Notes

- Beside #405 (plan Q5, Q6): both edit `tests/cmd-mode.test.sh`; whichever merges second rebases.
- The `macos` job ran four times on the pull request: 1217 s (17 files, `gnu-free-<suite>` wrappers included, 3 workers), 1173 s (the same 17 files, my first trim did nothing because patterns are substrings), 341 s and then 662 s (12 files; 5 workers on one runner, 3 on the other). Runner speed and CPU count vary, so the figure is a range, not one number.
- One load-sensitive test failed once in a full local run and passed on re-run: `wiki-fingerprint.test.sh` case `fingerprint_bounds_the_walk_of_ignored_ignore_files` (a timing bound, not touched here).

## Outcome

**Built, by task.** 1: draft pull request #435 opened (approved at plan Q4). 2: `tests/run.sh` takes several patterns, a file matching any runs once, a pattern matching nothing exits 1 naming it. 3: `sha256_text` in `tests/portable-helpers.sh`. 4: `tests/gnu-free.test.sh` also scans `cmd-mode`, `serve` and `serve-portable` tests for `sed -i`, `date -d` and a piped `sha256sum`. 5: `tests/cmd-mode.test.sh` — `edit_in_place`, `sha256_of`/`sha256_text`, tool linking that tolerates a missing `sha256sum`, a `mktemp` stub that ignores `TMPDIR` like macOS (it reproduced the eight failing cases on Linux first), and a `cm_calls` that rewrites the export directory with BSD-safe `sed`. 6: `tests/serve.test.sh` — `edit_in_place` and `sha256_text`. 7: `tests/mac-check.sh` makes one `tests/run.sh` call over a `patterns` array; `tests/ci-workflow.test.sh` reads it. 8: read the pull request's `macos` runs and fixed what they showed (below). 9: `CONTRIBUTING.md` and `changelog.d/427.md`.

**Documentation pages changed:** `CONTRIBUTING.md` (`## Shellcheck and the macOS job` and the `tests/run.sh` usage line), `changelog.d/427.md` (new). The plan named no wiki pages.

**Build result:** the shell suite's `build` is `true`; `bash tools/shellcheck.sh` printed nothing and the whole `bash tests/run.sh` ended `all cases passed` on the second run (first run: the one `wiki-fingerprint` timing case above, which passes alone).

**Deviations from the plan, and why.**
- `tests/run.sh` gained a `^` anchor for a pattern and an opt-in `CODEO_TEST_TIMES=1` timing report, neither in the plan. The first green `macos` run took 1187 s against the 900 s bar; the timing report showed `gnu-free-<suite>` wrappers (each reruns a whole suite under Linux-side BSD stubs) were about 1500 of 3409 file-seconds, and substring patterns kept selecting them; `^inflight` and the like leave them out. The wrappers still run in the Linux shards; the static scan `gnu-free.test.sh` stays in the macOS list.
- A fix round on Task 5: `\|` in a basic regex in `cm_calls` is GNU-only; replaced by two plain expressions (found by the task review, fixed before the first `macos` run). A fix on Task 7: `tests/pipefail-safe.test.sh` rejected a `producer | grep -q` check in `tests/ci-workflow.test.sh` (found by CI shard 4).
- Task 1 and Task 8 were run by the controller (`gh`), not a subagent.
- `serve-portable` and `cmd-mode` both stay in the list and pass on the macOS runner; nothing left the list for a failing case.

**Rulings made, and what each costs if wrong.**
- Left the `gnu-free-<suite>` wrappers out of the macOS list (above) — the Mac no longer reruns the suites with `sed` and `date` stubs that refuse the GNU flags; real BSD tools already refuse them, and Linux CI still runs the wrappers.
- Accepted Task 5's one-line fix to `cm_calls` without a separate re-reviewer (the diff was the reviewer's own prescribed form).

**Deferred minors** (the final whole-branch review approved with none required): the broader `sha_pipe_re` (`sha256sum "$f"` and `sha256sum <f` are not flagged by the scan); `gnu_re` does not match `sed -e … -i f` or a tab after `sed`; a redundant ordering assertion and a shard-weight comment in `tests/run.test.sh`; an inline `rm` instead of a trap in the `sha256_text` case; possible scan false positives on message strings; the `patterns=(` parse assumes one line.

**Not proved here.** The `shasum` branch of the helpers and BSD `mktemp`/`sed` behaviour are proved only by the pull request's `macos` runs. The runner image has a `sha256sum`, so a green job does not alone prove stock macOS; the scan holds criterion 4.

Deployed revision: none (no shared environment).

### Round 2 — 2026-12-15
(send-back from qc.md round 1)

**Findings checked against the code.** F1 held (read the stub, the `cm_mkroot` probe and the five `ls -A "$cm_dir/tmp"` assertions; a mutation run showed it). F2, F3 and F5 held. F4 and F6 were not acted on (below).

**Built.** F1: the stub `mktemp` logs each path it makes to `$cm_dir/mktemp-made`; a new `cm_export_gone` helper replaces the five vacuous assertions in `tests/cmd-mode.test.sh`, requires at least one logged path and that none still exists, and removes leftovers. Checked by mutation (I removed the `rm -rf` from `cleanup_export()` in a scratch worktree): all five cases now FAIL (`remote_build_exports_then_builds_from_the_export`, `failed_export_builds_from_the_remote_with_the_ref_label_only`, `an_interrupted_build_leaves_no_export_directory` twice (TERM, INT), `a_failed_final_build_keeps_its_status_and_cleans_up`, `an_export_without_a_dockerfile_builds_from_the_remote`); before, they passed. F2/F3: `CONTRIBUTING.md` gives the measured range as 341 s to 679 s over three runs, says the timing block comes before the success line, and `--shard`/`--list` take `[pattern...]`. F5: `tests/run.sh` timing loop uses `if [[ -n "$name" ]]; then …; fi`.

**Documentation pages changed:** `CONTRIBUTING.md`.

**Build result:** the shell suite's `build` is `true`: exit 0. No environment, so no redeploy check.

**Not done, and why.**
- F4 (extend the GNU-form scan to the whole macOS list and mark `tests/intake.test.sh:851`): `tests/intake.test.sh` is outside the plan's footprint and the line has a fallback; widening criterion 4's scan is a plan change, left to `/codeo:qc` to rule on or to a new issue.
- F6 (`cm_calls` cannot show the export destination and the build context are the same directory): the old rule had the same blind spot; recorded, no work.

**Deferred minors** (unchanged from round 1, plus F4, F6): the broader `sha_pipe_re` and `gnu_re` gaps; a redundant ordering assertion and a shard-weight comment in `tests/run.test.sh`; an inline `rm` instead of a trap in the `sha256_text` case; the single-line `patterns=(` parse.

Commits: `7d2face`, `7342611`, `d863883`. Not proved here: bash 4.3 behaviour of F5's loop.

## Log

- 2026-12-14 — implemented docs/plans/2026-12-14-fix-red-macos-ci-job-427.md, 9 tasks, draft PR #435 · cost: codeo 1.1.1 · 155m · sonnet-5-5 1M in + 30.2M cached / 106k out · time: model 153m01s · tools 1m43s · network 0m00s · engineer 0m00s · idle 0m00s · wall 154m44s · on linux-x86_64
- 2026-12-15 — round 2: fixed qc round 1 F1, F2, F3, F5 (F4, F6 not acted on) · cost: codeo 1.1.1 · 4m · sonnet-5-5 82k in + 1.9M cached / 12k out · time: model 3m00s · tools 0m32s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m32s · on linux-x86_64
