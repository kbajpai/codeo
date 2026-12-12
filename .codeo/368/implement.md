# Issue #368 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/368 |
| Branch | `feat/368-replace-mktemp-u-wiki-sh` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Round 2 (send-back from qc.md round 1) is built and committed; the build passes. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-12 — the plan's "`shellcheck` prints nothing" cannot be met: `scripts/wiki.sh` and `tests/wiki.test.sh` carry 17 info/style findings on `main`. Read as "no new findings versus `main`, none new at warning level"; per-file counts are unchanged (wiki.sh 3/3, wiki.test.sh 14/14, run.sh 1/1, run.test.sh 1/1, codeo-command.test.sh 42/42, both `codeo` copies 20/20).
- 2026-12-12 — deferred minors: `index_shim` in `tests/wiki.test.sh` needs hand-escaped quoting; the `mktemp -u` source-text assertion is brittle; `t_codeo_has_no_readlink_f` matches the exact string only; `resolve_link`'s `readlink` has no `--` (inherited from `codeo-serve.sh`); `jobs_for` in `tests/run.test.sh` takes terse positional arguments; leading-zero and multi-line `sysctl` output are untested (both fall through safely).

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-12-private-index-portable-update-368.md` (committed `696ee5a`, unchanged) |
| Commits | `aee0307`, `2795028` (Task 1) · `3e72a38` (Task 2) · `900283b` (Task 3) · `1d76e5c` (Task 4) |
| Build | suite `shell`: build `true` — passes |

**Built.**
- Task 1: `clone_tree` in `scripts/wiki.sh` keeps its index in a `mktemp -d` directory, removed by an `EXIT` trap inside the capture subshell (`INT` exits 130, `TERM` 143); three new cases in `tests/wiki.test.sh`. A fix round removed a new SC2016 finding the first commit added.
- Task 2: `resolve_link` and `upd_self` in the template `codeo`, `cmd_update` uses `upd_self`; revision 88 → 89, `.devcontainer/codeo` and the manifest regenerated; four new cases in `tests/codeo-command.test.sh`. The copied `resolve_link` comment was re-wrapped to 120 columns, text unchanged.
- Task 3: `cpu_count` in `tests/run.sh` (`nproc`, then `sysctl -n hw.ncpu`, then `2`, positive integers only); five checks in `tests/run.test.sh`.
- Task 4: `changelog.d/368.md`.

**Documentation.** No page under `docs/` moves, as the plan says; only the changelog fragment.

**Checks run here.** `grep -c 'mktemp -u' scripts/wiki.sh` → 0; `bash scripts/containers.sh --check` → 18 `ok`; full `bash tests/run.sh` → `all cases passed` (reported by the Task 4 implementer; this skill does not grade it, `/codeo:qc` does). Whole-branch review: no Critical or Important findings.

**Deviations from the plan.** (1) The shellcheck reading above. (2) Task 4 had no separate task review; the whole-branch review covered it. (3) `index_shim`, a small helper in `tests/wiki.test.sh`, is not in the plan's text (Task 1 needed shims that run arbitrary lines). No deployment: no shared environment is configured.

### Round 2
2026-12-12
(send-back from qc.md round 1)

| | |
|---|---|
| Commit | `3cc2bc7` |
| Build | suite `shell`: build `true` — passes |

**Sync.** `sync-main.sh` merged `origin/main` (1 commit, `#355`: `review.sh`, `doctor.sh`, their tests and docs; no file shared with this branch); `overlap.sh 368` printed nothing.

**F1 (blocking) — held.** `upd_self` in the template `codeo` ran `cd -P` without shielding it from `CDPATH`; with `CDPATH=.:` exported and `bash dir/codeo`, the captured directory held two lines. Verified before touching code: the real `resolve_link` and `upd_self` bodies in a scratch directory printed `./dir` then the absolute path. Fixed: the `cd` now runs as `CDPATH='' cd -P -- … >/dev/null 2>&1`, so `|| return 1` still fires when the directory cannot be entered (`CDPATH=` alone would raise SC1007). One comment line added above `upd_self`. New case `t_update_with_cdpath_set` in `tests/codeo-command.test.sh` (runs update by the relative path `inst/codeo` with `CDPATH=.:` and a `readlink` that refuses `-f`; `cm_run` gains an optional `CM_CDPATH` pass-through). It fails against the old line (`mktemp: failed to create file via template $'./inst\n…'`, exit 1) and passes with the fix; `bash tests/run.sh codeo-command` → `all cases passed`; `containers.sh --check` → all ok.

**Template revision.** 89 → 90: the template, `.devcontainer/codeo` and the manifest line agree; `changelog.d/368.md` now says 90. No other template was re-stamped.

**Shellcheck.** No new finding: `tests/codeo-command.test.sh` 41 (unchanged), both `codeo` copies 19 total and 5 at warning (unchanged).

**Deviations from the plan.** The fix is not a plan task: it answers a QC finding, and the plan text is untouched. The round got no separate task-reviewer subagent; the controller read the whole fix diff, reproduced the defect, and ran the new case red and green, and `/codeo:qc` grades the round independently. F2 (the deferred minors) is unchanged.

## Log

- 2026-12-12 — implemented: 4 tasks, build ok · cost: codeo 1.1.1 · 82m · sonnet-5-5 622k in + 17.2M cached / 72k out · time: model 59m23s · tools 0m45s · network 0m00s · engineer 22m17s · idle 0m00s · wall 82m25s · on linux-x86_64
- 2026-12-12 — implemented (round 2): F1 fixed, build ok · cost: codeo 1.1.1 · 25m · sonnet-5-5 74k in + 3.3M cached / 13k out · time: model 17m37s · tools 7m44s · network 0m00s · engineer 0m00s · idle 0m00s · wall 25m21s · on linux-x86_64
