# Issue #772 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/772 |
| Branch | `fix/772-fix-update-failed-removal-ends` |
| Updated | 2027-01-02 |

## Where this stands

Round 1 done: **clear — forward to `/codeo:close`**. `containers`, `shellcheck`, `codeo-command-update-3`, `codeo-command-cases`, `gate.test.sh`, `run.test.sh`, and all portability guards pass; all 6 acceptance criteria are met with fresh evidence; the independent `pro` code review found zero Critical or Important issues (Ready to merge: Yes).

## Questions

None.

## Notes

- No invariants document, no shared environment, and no `qc/invariants-extra` or `qc/wiki-rules` overlay are configured.
- Pre-existing WSL host issues outside this diff (noted once per `qc-02`, not findings): during the 20-worker full `tests/run.sh` run on this WSL host, 4 unrelated slow test files (`doctor-3.test.sh`, `review.test.sh`, `serve-portable.test.sh`, `serve.test.sh`) hit the 600s per-file timeout under host CPU contention, and `pool-scheduling.test.sh` failed because `agy` is on `PATH` without `claude` on this host (`--engine agy` vs expected `--engine claude`); none of those files or paths are touched by `#772`. `gate.test.sh` and `run.test.sh` initially failed only because `CODEO_TEST_TIMES=1` was set in the environment and passed (`all cases passed`) when re-run without `CODEO_TEST_TIMES=1`.

## Outcome

### Round 1 — 2027-01-02

Graded base: bb9bea9af60d9bb54737bc5a01d6864e6884cc22

Graded head: `08482ccae1daa1b61610518eb85f93b70eb40b24`. `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 772` and `overlap.sh --outside 772` printed nothing (exit 0).

`scope.sh origin/main HEAD`: `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true` (each triggered by unclassified `.codeo/772/*` and `changelog.d/772.md`, plus `.devcontainer/codeo` and `tests/codeo-command-update-3.test.sh`).

**Build.** All four suites (`containers`, `shellcheck`, `tests`, `mac`) have build command `true` → exit 0 each.

**Suites.**
- `containers`: `bash scripts/containers.sh --check` → exit 0 (all 22 managed files `ok`).
- `shellcheck`: `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` → exit 0.
- `tests`: `bash tests/codeo-command-update-3.test.sh` → exit 0 (`all cases passed`); `bash tests/run.sh codeo-command-cases pipefail-safe system-path gnu-free.test template-manifest containers.test` → exit 0 (`all cases passed`); `bash tests/run.sh '^gate.test' '^run.test'` → exit 0 (`all cases passed`); full `CODEO_TEST_TIMES=1 bash tests/run.sh` passed 177/184 (all touched/related suites passed; 7 failures were the `CODEO_TEST_TIMES` env leak verified clean above, 4 WSL 20-worker timeouts on unrelated files, and host-`agy` `pool-scheduling.test.sh`, all outside this diff; full container Linux + macOS suites run in `codeo gate`).
- `mac`: `bash tests/mac-check.sh` runs on `studio.lan` via `codeo gate`; `upd_cleanup` and the new test use only POSIX/Bash 4.3+ and BSD-portable constructs (`gnu-free.test.sh` passed).

**Acceptance criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| With a failing first removal, the second removal still runs. | met | `templates/containers/.devcontainer/codeo:5326-5333` (`rm -rf "$upd_tmp" \|\| true` followed by `rm -f "$upd_new" \|\| true`); `tests/codeo-command-update-3.test.sh` `t_cleanup_failure_runs_all_removals_and_keeps_exit_status` (`[[ ! -e "$cm_dir/second-new" ]]` across `ok`, `int`, `term`, `other`). |
| A run interrupted by SIGINT exits 130, and by SIGTERM 143, when a removal fails. | met | `local status=$?` + `return "$status"` in `upd_cleanup`; `t_cleanup_failure_runs_all_removals_and_keeps_exit_status` `int` (`want=130`) and `term` (`want=143`) cases. |
| A successful run exits 0 when a removal fails. | met | `t_cleanup_failure_runs_all_removals_and_keeps_exit_status` `ok` (`want=0`) and end-to-end `cm_run update` (`cm_status -eq 0`). |
| A run that fails for another reason keeps that exit status. | met | `t_cleanup_failure_runs_all_removals_and_keeps_exit_status` `other` (`want=7`) and end-to-end `cm_run update --check` (`cm_status -eq 100`). |
| The failed removal's error appears on stderr. | met | Neither `rm` suppresses stderr; verified strictly on `$cm_err` in both end-to-end cases and captured output in direct cases. |
| A test with a removal that fails covers these cases. | met | `t_cleanup_failure_runs_all_removals_and_keeps_exit_status` registered in `cases=( ... )` in `tests/codeo-command-update-3.test.sh` (verified RED then GREEN; `codeo-command-cases` passed). |

**Documentation.** No page under `docs/` moves; `changelog.d/772.md` accurately records the fix and passes `bash tools/changelog.sh cat`.

**Review (independent `research` subagent, `pro` model, `QC review: #772`).** Handed only the verbatim acceptance criteria and non-`.codeo/` diff (`bb9bea9a..08482cca`). Checked `containers.sh --check`, `bash -n`, `shellcheck.sh`, `set -euo pipefail` safety, `exec 2>&"$upd_err_fd" || true` bad-fd behavior, BSD portability, and changelog accuracy. Verdict: Ready to merge: Yes, 0 Critical, 0 Important, 4 Minor notes.

**Findings.**

Blocking findings: none.
- **F1** — non-blocking, `/codeo:implement` (Minor). Direct sub-tests in `t_cleanup_failure_runs_all_removals_and_keeps_exit_status` merge stderr into stdout (`2>&1`); both end-to-end cases verify `$cm_err` strictly.
- **F2** — non-blocking, `/codeo:implement` (Minor). The `SIGINT` ignored guard (`trap -p INT`) skips silently without printing a skip note.
- **F3** — non-blocking, `/codeo:implement` (Minor). `cm_tmp` setup in `e2e-ok` is redundant (harmless and cleared).
- **F4** — non-blocking, `/codeo:implement` (Minor). Secondary guard branches (`exec` failure, `prog_spin_stop` failure, second `rm` failure) are not separately fault-injected in the direct test.

No issue was filed for this pass.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2027-01-02 — qc round 1: clear — forward to /codeo:close · cost: codeo 1.15.0 · 107m · gemini-4-neon-high 1.1M in + 18.5M cached / 45k out · gemini-helium-tiered-xhigh 83k in + 753k cached / 18k out · time: model 7m55s · tools 3m28s · network 2m35s · engineer 65m14s · idle 28m07s · wall 107m19s · on unrecorded
