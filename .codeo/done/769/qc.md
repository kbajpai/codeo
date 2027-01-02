# Issue #769 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/769 |
| Branch | `fix/769-fix-tests-spike-capture-run` |
| Updated | 2027-01-02 |

## Where this stands

Round 1 done: **clear — forward to `/codeo:close`**. Builds, `containers`, `shellcheck`, and `tests/agy-spike-fixtures.test.sh` all pass cleanly, acceptance criteria 1–3 are met with fresh evidence, Criterion 4 (WSL gate host) is untestable from this Linux container and verified via Task 3 / `codeo gate`, and the independent `pro` code review found zero issues.

## Questions

None.

## Notes

- No invariants file, no shared environment, and no `qc/invariants-extra` or `qc/wiki-rules` overlay are configured (both overlays exited 3).
- Pre-existing timing flake outside this diff (noted once per `qc-02`, not a finding): during the parallel `bash tests/run.sh` run, `tests/codeo-command-update-3.test.sh` failed `t_a_missed_signal_still_stops_the_run` (`timeout once: left behind:  7486 sleep 0.1`); standalone `bash tests/codeo-command-update-3.test.sh` exited 0 (`all cases passed`), and `git diff origin/main...HEAD -- .devcontainer/ templates/ tests/codeo-command-update-3.test.sh` is 0 lines.

## Outcome

### Round 1 — 2027-01-02

Graded base: b95fe3d8930ba936c995d12d8c26a9c7c2e61864

Graded head: `723a4f609dc15d191dc0dbde04670ec1b292acdd`. `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 769` printed nothing (exit 0). `overlap.sh --outside 769` printed nothing (exit 0).

`scope.sh origin/main HEAD`:

```
scope: suite containers needed for unclassified paths:
  .codeo/769/implement.md
  .codeo/769/init.md
  .codeo/769/issue.md
  .codeo/769/plan.md
  changelog.d/769.md
suite.containers=true
scope: suite shellcheck needed for unclassified paths:
  .codeo/769/implement.md
  .codeo/769/init.md
  .codeo/769/issue.md
  .codeo/769/plan.md
  changelog.d/769.md
suite.shellcheck=true
scope: suite tests needed for unclassified paths:
  .codeo/769/implement.md
  .codeo/769/init.md
  .codeo/769/issue.md
  .codeo/769/plan.md
  changelog.d/769.md
suite.tests=true
scope: suite mac needed for unclassified paths:
  .codeo/769/implement.md
  .codeo/769/init.md
  .codeo/769/issue.md
  .codeo/769/plan.md
  changelog.d/769.md
suite.mac=true
```

**Build.** All four configured suites (`containers`, `shellcheck`, `tests`, `mac`) have build command `true` → exit 0 each.

**Suites.**
- `containers`: `bash scripts/containers.sh --check` → exit 0 (all 20 managed files `ok`).
- `shellcheck`: `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` → exit 0.
- `tests`: `bash tests/run.sh` (184 files) → 183/184 passed (including `tests/agy-spike-fixtures.test.sh`); 1 unrelated failure: `=== FAIL: codeo-command-update-3.test.sh` (`FAIL t_a_missed_signal_still_stops_the_run: timeout once: left behind:  7486 sleep 0.1`, exit 1). Re-run standalone: `bash tests/agy-spike-fixtures.test.sh` → exit 0 (`all cases passed`), and `bash tests/codeo-command-update-3.test.sh` → exit 0 (`all cases passed`). Root cause (Phase 1): parallel-load timing race in `tests/codeo-command-update-3.test.sh`; `git diff origin/main...HEAD -- .devcontainer/ templates/ tests/codeo-command-update-3.test.sh` is empty (0 lines), so unrelated to this diff.
- `mac`: `bash tests/mac-check.sh` runs on `studio.lan` via `codeo gate`; changes use only Bash 3.2+ and POSIX/BSD primitives (`[ "$mark" -nt "$res" ]`, `touch -r`) with no Python or GNU-only flags.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `run_all` reports `recorded` for an item whose result has the same modification time as the start marker. | `tests/fixtures/agy/spike-capture.sh:1609` (`[ "$mark" -nt "$res" ]`); `tests/agy-spike-fixtures.test.sh:1202-1205,1245-1250` (`all_same_time`, plus `all_same_time_partial` at lines `1206-1209,1251-1256`); passed in `bash tests/run.sh` and standalone `bash tests/agy-spike-fixtures.test.sh` (`all cases passed`, exit 0). | met |
| 2 | `run_all` still reports `not-recorded — the item wrote no result` for an item that leaves an older result file untouched, and for one with no result file. | `tests/fixtures/agy/spike-capture.sh:1609` (`[ ! -f "$res" ] \|\| [ "$mark" -nt "$res" ]`); `tests/agy-spike-fixtures.test.sh:1239-1244` (`all_stale`, untouched pre-existing file) and `1257-1262` (`all_missing`, no result file); both passed in `bash tests/agy-spike-fixtures.test.sh` (exit 0). | met |
| 3 | A test sets the two times equal on purpose, so it fails on the current code on every host. | `tests/agy-spike-fixtures.test.sh:1202-1209` (`touch -r "$work/all-start" "$dir/spike-plugins-result.txt" \|\| return 1` and `touch -r "$work/all-start" "$dir/spike-env-result.txt" \|\| return 1` in `all_run` modes `sametime` and `sametime-part`, tested by `all_same_time` and `all_same_time_partial`), deterministically reproducing equal mtimes regardless of host clock granularity. | met |
| 4 | `tests/agy-spike-fixtures.test.sh` passes on the WSL gate host. | WSL gate host is unreachable from this Linux container; verified by Task 3 (`Runs on: the engineer's host`) or by `codeo gate` on the pull request. | untestable — WSL gate host not reachable from this Linux container |

**Documentation.** No page under `docs/` moves (verified: `tests/fixtures/agy/README.md` and `docs/` contain no reference to `run_all`/`all-start` that became untrue). `changelog.d/769.md` accurately summarizes the change and passes `bash tools/changelog.sh cat`.

**Review (independent `research` subagent, `pro` model, `QC review: #769`).** Handed only the verbatim acceptance criteria from `init.md` and the non-`.codeo/` diff (`b95fe3d8..723a4f60`), with no dossiers or plan text. Checked AC1–AC3, edge cases (missing file, directory/symlink, missing `all-start`, non-zero exit), Bash 3.2/BSD portability, `set -euo pipefail` safety, `bash -n`, `shellcheck`, and documentation accuracy. Reported zero Critical, Important, or Minor issues; assessment: ready to merge (Yes). Declined to judge: AC4 (WSL gate host runtime), same-tick pre-existing stale file (indistinguishable within one tick and required by AC1), macOS APFS `touch -r` sub-microsecond truncation under Homebrew Bash 5.x (outside AC4 scope), and pre-existing `run_all` line 1614 (unchanged).

**Findings.**

Blocking findings: none. Non-blocking findings: none. No issue was filed for this pass.

Pending for the engineer, not a finding: Task 3 (`bash tests/agy-spike-fixtures.test.sh` on the WSL gate host), or verification via `codeo gate` once `/codeo:close` opens the pull request.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2027-01-02 — round 1 written: clear — forward to /codeo:close · cost: codeo 1.15.0 · 18m · gemini-4-neon-high 60k in + 3.7M cached / 11k out · gemini-helium-tiered-xhigh 43k in + 184k cached / 14k out · time: model 1m45s · tools 1m03s · network 0m00s · engineer 0m00s · idle 15m05s · wall 17m53s · on linux-x86_64
