# Issue #368 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/368 |
| Branch | `feat/368-replace-mktemp-u-wiki-sh` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

All four plan tasks are built, reviewed and committed. Nothing is open; the next step is `/codeo:qc`.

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

## Log

- 2026-12-12 — implemented: 4 tasks, build ok · cost: codeo 1.1.1 · 82m · sonnet-5-5 622k in + 17.2M cached / 72k out · time: model 59m23s · tools 0m45s · network 0m00s · engineer 22m17s · idle 0m00s · wall 82m25s · on linux-x86_64
