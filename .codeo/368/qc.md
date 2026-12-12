# Issue #368 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/368 |
| Branch | `feat/368-replace-mktemp-u-wiki-sh` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Round 1 found one blocking defect: `upd_self` returns a corrupted path when `CDPATH` is exported and `codeo` is run by a relative path. Sent back to `/codeo:implement`.

## Questions

None.

## Notes

- 2026-12-12 — shellcheck read as "no new findings versus the base, none new at warning level" (implement.md, Notes). Re-measured here against `eb0775a`: counts are identical for all seven touched files (wiki.sh 3/3, wiki.test.sh 14/14, run.sh 1/1, run.test.sh 1/1, codeo-command.test.sh 41/41 (28 at warning, unchanged), both `codeo` copies 19/19 (5 at warning, unchanged)).

## Outcome

### Round 1 — 2026-12-12

Graded base: eb0775a78ac36bc462d1cd7d3f5199e358516e0f
Behind: merged 1 commit(s) from origin/main before grading

**Sync and scope.** `sync-main.sh --abort-on-conflict` → `sync-main: merged origin/main (1 commit(s))` (`#334`'s files; none shared with this branch); `overlap.sh 368` printed nothing; `overlap.sh --outside 368` printed nothing. `scope.sh origin/main HEAD` → `suite.shell=true` (unclassified paths: the dossier files, `changelog.d/368.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`). No shared environment is configured: no environment block, no lease.

**Build.** Suite `shell`, build `true` → exit 0.

**Tests.** `bash tests/run.sh` (the whole `shell` suite, on the merged tree) → `all cases passed`, exit 0. Also: `grep -c 'mktemp -u' scripts/wiki.sh` → `0`; `grep -vE '^[[:space:]]*#' <codeo> | grep -cF 'readlink -f'` → `0` for `.devcontainer/codeo` and for the template; `bash scripts/containers.sh --check` → 18 lines `containers: ok`, exit 0.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | `wiki.sh` has no `mktemp -u`, keeps its index in a private `mktemp -d` directory, cleans up on success and failure | met | `grep -c` → 0; `scripts/wiki.sh` `clone_tree`; `tests/wiki.test.sh` `diff_keeps_its_index_in_a_private_directory`, `diff_removes_its_index_when_git_fails`, `diff_removes_its_index_when_interrupted` (suite green) |
| 2 | `.devcontainer/codeo` resolves symlinks in `cmd_update` without `readlink -f`; `codeo-command.test.sh` passes | met, with F1 | no `readlink -f` in either file (grep → 0); `t_update_through_symlink_without_readlink_f`, `t_update_through_relative_symlink_chain`, `t_update_run_by_bare_name`, `t_codeo_has_no_readlink_f` pass; the resolution is wrong in one environment, see F1 |
| 3 | `tests/run.sh` uses `sysctl -n hw.ncpu` when `nproc` is unavailable and `CODEO_TEST_JOBS` is unset, else `2` | met | `cpu_count` in `tests/run.sh`; the five checks in `tests/run.test.sh` (suite green) |
| 4 | `containers.sh --check` and `bash tests/run.sh` pass, `shellcheck` is clean | met | outputs above; shellcheck: no new finding in any touched file, pre-existing ones unchanged (Notes) |

**Documentation check.** The change moves no page: nothing under `docs/`, `README.md`, `.devcontainer/README.md` or the man page mentions the temporary index, `readlink -f` in `codeo update`, or the worker fallback (searched); `CONTRIBUTING.md:47` (`CODEO_TEST_JOBS=8`) stays true. The plan's "no page moves" claim holds. `changelog.d/368.md` is accurate; its `readlink -f` bullet becomes true only in the `CDPATH`-unset case until F1 is fixed. No diagram applies.

#### Review

The independent review (opus) ran on the merged tree `5a2a224`. It reported one Important finding and nothing else; its other observations were set aside with reasons (symlink loops after 40 hops, the TERM shim signalling its parent, the `readlink -f` calls inside the container, behaviour on a real Mac, a non-numeric `CODEO_TEST_JOBS`), none of which is a finding on a line this change touched.

#### Findings

- **F1 — blocking, `/codeo:implement`'s.** `templates/containers/.devcontainer/codeo:2568` (and the generated `.devcontainer/codeo:2568`): `d=$(cd -P -- "$(dirname -- "$p")" 2>/dev/null && pwd -P)`. With `CDPATH` exported (for example `CDPATH=.:`) and a relative script path that does not start with `.`, bash's `cd` prints the directory it moved to on stdout, so `d` captures two lines. Reproduced here with the real `resolve_link` and `upd_self` bodies in a scratch directory: `CDPATH=.: bash dir/codeo` printed `./dir` and then the absolute path; without `CDPATH`, and from inside `dir`, only the absolute path. `readlink -f` had no such failure, so this is a regression in `cmd_update` for anyone who exports `CDPATH` and runs `bash .devcontainer/codeo update` or `bash sub/codeo update`: `self` and `self_dir` hold an embedded newline. Cause (root cause only, no patch applied): the `cd` inside the command substitution is not shielded from `CDPATH`. Whose: the plan's requirement (the constraint "absolute, symlink-free path, as `readlink -f` did") is unmet; the plan's step-3 body was a design sketch, so the fix is the code's. Fix direction: make that `cd` ignore `CDPATH` (the fixed template, re-stamped and regenerated by `containers.sh`), and add a case that runs update by a relative script path with `CDPATH=.` exported.
- **F2 — non-blocking, `/codeo:implement`'s.** Deferred minors already recorded in `implement.md` (`index_shim` hand-escaped quoting; `t_codeo_has_no_readlink_f` exact-string match; `resolve_link`'s `readlink` without `--`, inherited; `jobs_for` positional arguments; leading-zero and multi-line `sysctl` output untested). Recorded, not sent back.

No `/codeo:issue` filed.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-12 — round 1: build ok, suite green, 4/4 criteria met, 1 blocking finding · cost: codeo 1.1.1 · 15m · opus-5-5 327k in + 2.7M cached / 15k out · sonnet-5-5 296k in + 2M cached / 6k out · time: model 11m30s · tools 3m34s · network 0m00s · engineer 0m00s · idle 0m00s · wall 15m04s · on linux-x86_64
