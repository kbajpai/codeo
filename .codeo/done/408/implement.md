# Issue #408 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/408 |
| Branch | `feat/408-shard-ci-test-runs-schedule` |
| Updated | 2026-12-13 |

## Where this stands

Round 1, done. All eight plan tasks are built and committed, the build passes and the branch is current with `origin/main`. Next: `/codeo:qc`.

## Questions

None.

## Notes

- Two follow-ups from task reviews were folded into the Task 7-8 dispatch: the changelog entry ends with `(#408)` like its neighbours, and `tests/ci-workflow.test.sh` now requires both `$CONTAINERS` and `$SHARDS` to be compared to `success`.
- Parked minors, none blocking, all raised by reviewers: the wrapper check in `tests/gnu-free.test.sh` is a fixed-string match (`gnu_free_run inflight` would also match `inflight-x`); `--shard` has no upper bound on N and no test for an invalid `--shard=0/4`; one loop variable name is reused in `tests/run.sh`.
- No shared environment is configured, so no lease was taken and nothing was deployed.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-13-shard-ci-test-runs-408.md`, committed (`a7960bb`) |
| Build | the `shell` suite's `build` is `true`: exit 0 |
| Commits | `f824c29` largest-first and `--list`; `af6a5e2` `--shard`; `1754d45` `tests/weights.tsv`; `fbc22eb` the five `gnu-free-<suite>` wrappers; `839ed6d` the sharded `ci.yml`; `504035c` `CONTRIBUTING.md` and `changelog.d/408.md`; `d785b17`, `8d24360`, `371659c` follow-ups and re-measured weights |

**What was built.**
- `tests/run.sh`: `--shard <k>/<N>` and `--list`; files dispatch largest-first by weight (seconds in `tests/weights.tsv`, else size / 1000, stale or malformed table lines ignored); an invalid shard exits 2, an empty shard passes. `tests/run.test.sh` proves the order, the partition for several N and for the real tree, and the invalid forms.
- `tests/gnu-free.test.sh` keeps the static scan and checks that every covered suite has a wrapper; `tests/gnu-free-run.sh` and five `tests/gnu-free-<suite>.test.sh` run the suites under BSD stubs as scheduled files; the `release` one sets `CODEO_RELEASE_TEST_NESTED=1`.
- `.github/workflows/ci.yml`: `containers`, a six-way `shard` matrix (`fail-fast: false`) and `tests` (`if: always()`, `needs: [containers, shard]`, red unless both results are `success`); `tests/ci-workflow.test.sh` checks the structure, with eight temporary mutations each tripping the matching case.

**Documentation pages changed.** `CONTRIBUTING.md` (two new paragraphs after the `tests/run.sh [pattern]` block, no existing line touched) and `changelog.d/408.md`.

**Measured here** (8 cores): the full `bash tests/run.sh` took 8m41s, from 11m18s before; the six shards took 4m08s, 4m28s, 2m38s, 2m32s, 2m32s and 2m37s; `taskset -c 0-3` on shard 1 passed in 4m17s. Re-measured wrapper weights: inflight 47, intake-lease 124, qc-verdict 8, dossier-check 79, release 145 (three table lines updated). Shards 1 and 2 are bound by a single file each (`codeo-command`, `release`); the deal itself is balanced (about 675 weight per shard).

**Deviations from the plan.** None in design. The aggregator test was tightened and the changelog entry gained its reference (follow-ups above).

**For `/codeo:qc`.** Criterion 5 (under 8 minutes on `ubuntu-latest`) is read from the first CI run on the pull request; watch shards 1 and 2 on a 4-vCPU runner. A reviewer suggested adding measured weights for the larger unlisted files (`cmd-mode`, `owner`, `close-skill`, `github`, `track`) if those shards run long. #409 (at `plan`) also edits `CONTRIBUTING.md` and splits `codeo-command.test.sh`: whoever lands second rebases and refreshes the weights table.

## Log

- 2026-12-13 — implemented: 8 tasks, build rc=0, whole-branch review clean · cost: codeo 1.1.1 · 55m · sonnet-5-5 626k in + 15.1M cached / 90k out · time: model 54m05s · tools 0m18s · network 0m00s · engineer 0m17s · idle 0m00s · wall 54m40s · on linux-x86_64
