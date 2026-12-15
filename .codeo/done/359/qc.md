# Issue #359 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/359 |
| Branch | `feat/359-record-agy-tokens-duration-review` |
| Updated | 2026-12-15 |

## Where this stands

Round 1 done: the build and every acceptance criterion check out, no blocking finding. Next: `/codeo:close`.

## Questions

None.

## Notes

- Non-blocking, `/codeo:implement`'s, parked: a non-ISO `--since`, or a record line whose `ts` has a `+HH:MM` offset, makes `usage.sh` (and so `clock.sh snap`) abort when a record file exists, because `usage.sh` keeps its own narrower `epoch` beside `lib/epoch.jq` and `codeo_agy_rows` is not guarded with `|| agy_rows='[]'`. Later work, no issue number yet.
- Non-blocking, `/codeo:implement`'s: `tests/fixtures/agy/cached-sample.json` holds a `/home/dev/.gemini/...` path and a conversation id; keeping only `usage`, `duration_seconds` and `num_turns` would match the sibling fixture's no-`/home/` rule.
- Non-blocking, `/codeo:plan`'s: `docs/handoff.md:543` still says "tokens per model, subagents included", which omits agy rows; the plan named no task for that page.
- Non-blocking, wording: the comment in `lib/agy-runs.sh` claims one `printf` stops concurrent appends interleaving; that holds only while a line fits one write.
- Not this change's: `fingerprint_bounds_the_walk_of_ignored_ignore_files` in `tests/wiki-fingerprint.test.sh` (an 8 s bound) fails in a full parallel run on this machine (load average 19 to 40 on 8 CPUs), and fails the same way on the base commit `e10ce4b`; it passes alone here (three runs) and on the base (two runs).

## Outcome

### Round 1 — 2026-12-15

Graded base: e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad

`sync-main.sh`: `sync-main: the branch already contains origin/main`. `overlap.sh 359`: nothing printed (the #420 overlap on `tests/wiki-fingerprint.test.sh` was raised and answered at plan Q4). `overlap.sh --outside 359`: nothing printed.

#### Scope

`scope.sh origin/main HEAD` printed `suite.shell=true` (unclassified paths: the four `.codeo/359` dossiers and `changelog.d/359.md`). No environment is configured, so there is no environment block. No invariants file and no further QC rules (`overlay.sh qc invariants-extra` and `wiki-rules` both exit 3). The diff is 22 files, 1256 insertions, 48 deletions, outside `.codeo`.

#### Build and tests

- Build (`shell`, `true`): exit 0.
- `bash tests/run.sh`, first run: one case failed, `wiki-fingerprint.test.sh`: `fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`; every other file passed. A second full run failed on the same one case. Cause (Phase 1): the case asserts that a walk of 5000 ignored files finishes within 8 s, a wall-clock bound, and the suite runs its files in parallel on a machine at load average 19 to 40 (8 CPUs). The branch changes no wiki script (`git log e10ce4b..HEAD` touches only the end of that test file, where `fingerprint_survives_agy_run` was added). The same full run on the base commit `e10ce4b`, in a temporary worktree, fails on the same case with the same message, and `bash tests/run.sh wiki-fingerprint` printed `all cases passed` three times on the branch and twice on the base. So the failure is the machine's load on a pre-existing timing assertion, not this diff's.
- `bash tools/shellcheck.sh`: exit 0.
- The reviewer ran `bash tests/run.sh agy-usage` and `bash tests/run.sh clock`: both pass.

#### Acceptance criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | `review.sh run` stdout and exit codes unchanged | met | `stdout_unchanged`, `failure_records_nothing`, `unwritable_record_warns`, `outside_repo_warns` in `tests/agy-usage.test.sh`; `review.sh` calls `codeo_agy_record … \|\| true` |
| 2 | Model label with and without `.model`; `thinking_tokens` not double-counted | met | `model_precedence`, `thinking_not_added`, `label_sanitised`, `cached_split`; formula checked against the live sample in `tests/fixtures/agy/cached-sample.json` (14842 + 4902 = 19744) |
| 3 | `wiki.sh fingerprint-check` passes after `review.sh run wiki`; a worktree `run map` is visible to `usage.sh init` in the main checkout | met | `fingerprint_survives_agy_run` (`tests/wiki-fingerprint.test.sh`), `no_writes_in_tree`, `runs_file_in_worktree`, `worktree_run_visible_in_main` |
| 4 | `usage.sh <skill>` prints an `agy` row after a stubbed run in the window, and the same line as before with none | met | `usage_adds_agy_row`, `usage_no_agy_run_identical`, `usage_two_runs_two_labels`, `agy_only_*` |
| 5 | `clock.sh snap` and `table` show an `agy` row with figures and duration; the five buckets still sum to wall | met | `clock_snap_agy_row`, `clock_snap_agy_buckets_still_sum_to_wall`, `clock_table_agy_row`, `clock_snap_no_agy_identical` |
| 6 | `clock.sh run` takes mixed old and new Log lines, counts agy tokens (with `init`'s post-snapshot map line handled and tested), and `compare` accepts the `run --comment` records | met | `clock_run_mixed_old_and_new_lines`, `clock_run_init_map_line_counted`, `clock_run_spec_tests_line_still_excluded`, `run_unstamped_cost_segment_counted`, `clock_run_comment_then_compare`; `tests/init-skill.test.sh` checks the map line uses `--agy-only` |
| 7 | A run outside the window, from another session or another repository is not counted | met | `window_bounds`, `other_session_and_other_repo_not_counted`, `clock_snap_agy_window_excludes_run_after_end_and_other_session` |
| 8 | `bash tests/run.sh` passes with a stub agy and no live calls, and shellcheck is clean | met | shellcheck exit 0; the suite fails only the pre-existing load-sensitive case above, which fails identically on the base; no test calls agy (`cache.sh` is only syntax-checked) |

#### Documentation

`docs/clock.md`, `docs/review-engine.md` (new "What is recorded of a run" section) and `docs/dossier.md` describe the present behaviour; a search of the added lines for issue numbers and history words ("now", "no longer", "previously") found none, and the reviewer checked every statement in those pages and `changelog.d/359.md` against the code and found no false one. One gap: `docs/handoff.md:543` is listed as a non-blocking note above.

#### Review

The reviewer (opus, `QC review:`) found no Critical and no Important issue, and its verdict was ready to merge. Its three minors are the first, second and fourth notes above, all non-blocking and `/codeo:implement`'s. It set aside, as outside the criteria, jq 1.6 and macOS runs (only jq 1.8.1 is installed, the code reads as 1.6-safe), whether subagents see the parent session id, and a same-second window edge.

#### Findings

- F1 — non-blocking, `/codeo:implement`'s: `usage.sh` aborts on a non-ISO `--since` or an offset `ts` when a record file exists (`scripts/usage.sh:59`, `:64`).
- F2 — non-blocking, `/codeo:implement`'s: `cached-sample.json` carries a local path and ids.
- F3 — non-blocking, `/codeo:plan`'s: `docs/handoff.md:543` omits agy rows.
- F4 — non-blocking, `/codeo:implement`'s: the "one printf" comment in `lib/agy-runs.sh` overstates the guarantee.

No issue was filed for this pass.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-15 — qc round 1: clear, no blocking finding · cost: codeo 1.1.1 · 87m · opus-5-5 450k in + 3.9M cached / 27k out · sonnet-5-5 163k in + 3.1M cached / 9k out · time: model 75m27s · tools 11m20s · network 0m00s · engineer 0m00s · idle 0m00s · wall 86m47s · on linux-x86_64
