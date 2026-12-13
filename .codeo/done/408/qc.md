# Issue #408 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/408 |
| Branch | `feat/408-shard-ci-test-runs-schedule` |
| Updated | 2026-12-13 |

## Where this stands

Round 1 graded: clear. Next: `/codeo:close`.

## Questions

None.

## Notes

- Four non-blocking findings (F1-F4 in round 1), none filed as issues.
- The "under 8 minutes" criterion can only be read from the first CI run on the pull request, which does not exist yet. `/codeo:close` opens it; watch shards 1 and 2 there.

## Outcome

### Round 1 — 2026-12-13

Graded base: 56f0b673af3f541a1d3e60d1024fdaaf9c140e5f

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 408`: nothing printed (exit 0). `overlap.sh --outside 408`: nothing printed (exit 0), so no file lies outside the footprint.

`scope.sh origin/main HEAD` (exit 0):

```
scope: suite shell needed for unclassified paths:
  .codeo/408/implement.md  .codeo/408/init.md  .codeo/408/plan.md
  .github/workflows/ci.yml  CONTRIBUTING.md  changelog.d/408.md
suite.shell=true
```

No `deploy=` line: no environment is configured, so there is no environment evidence and step 9 does not apply.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suites.** `bash tests/run.sh` (the `shell` suite, whole, no `filter`): exit 0, `all cases passed`, 490 s on 8 cores.

**Extra evidence from this pass.** `bash tests/run.sh --shard k/6 --list` for k = 1..6 gave 18, 20, 21, 21, 21 and 22 files: 123 lines in all, no duplicate, and the sorted union equals `ls tests/*.test.sh` (123 files). `--list` starts with `codeo-command`, `release`, `doctor`, `wiki`, `intake-lease`. `--shard 0/6` exits 2 with `run.sh: --shard takes <k>/<N>, with 1 <= k <= N; got '0/6'`.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Shards partition `tests/*.test.sh` into disjoint subsets whose union is every file | met | `tests/run.test.sh` partition cases (n = 1, 2, 3, 4, 7, 10 on stubs, six shards on the real tree), passing in the full run; checked again by hand above (123 = 18+20+21+21+21+22, no duplicate, union equal) |
| 2 | Largest-first dispatch with and without `--shard`; `run.sh [pattern]` unchanged | met | `tests/run.test.sh` size-order, dispatch-order (`CODEO_TEST_JOBS=1`, log of what ran), table-override, pattern and pattern+shard cases; `run.sh --list` above. The pattern rule is a substring match as before; see F1 |
| 3 | `gnu-free.test.sh` keeps the static scan and BSD-stub run of all five suites, no >10-minute serial loop | met | `tests/gnu-free.test.sh` (`scan_for_gnu_forms`, `every_covered_suite_has_a_wrapper`) and the five `tests/gnu-free-<suite>.test.sh` files, all passing in the full run; the wrappers are separate scheduled files. The release wrapper drops the nested self-run, which the criterion's "without redundant duplicate runs" allows; see F2 |
| 4 | `ci.yml` runs shards in parallel and reports one required check `tests` that fails on any failed or cancelled shard or on `containers.sh --check` | met | `.github/workflows/ci.yml`: `containers`, `shard` matrix 1-6 (`fail-fast: false`), `tests` with `if: always()`, `needs: [containers, shard]`, passing only if both results are `success`; `tests/ci-workflow.test.sh` and `tests/rulesets.test.sh` pass; `main-checks.json` still requires `tests` |
| 5 | CI wall-clock under 8 minutes on `ubuntu-latest` | not yet checkable — no pull request and no CI run exist yet. Local evidence: full suite 8m10s here (490 s, 8 cores) against 11m18s before; the implement round measured shards at 4m08s, 4m28s and about 2m35s on 8 cores, 4m17s for shard 1 on 4 cores | the first CI run on the pull request |
| 6 | `bash tests/run.sh` passes locally and in CI | met locally — `all cases passed`, exit 0; the CI half is read from the first CI run | `bash tests/run.sh` above |

#### Documentation

`CONTRIBUTING.md` gained two paragraphs after the `tests/run.sh [pattern]` block describing `--shard`, `--list`, the weights table and the `gnu-free-<suite>` files. They describe what the system does, with no "now", "no longer" or issue number. `changelog.d/408.md` carries the required header lines and one entry ending `(#408)`. No page under `docs/` describes the CI layout or `tests/run.sh` flags (searched `docs/*.md`, `README.md`); `docs/handoff.md` mentions only that `ci.yml` has no `qc-verdict` job, which stays true. The project has no `wiki` module and no overlay documentation rules (`overlay.sh qc wiki-rules` exit 3). Nothing missing beyond F1.

#### Review

An independent Opus reviewer (dispatched `QC review:`, no cue, so unlabelled) read the diff against the acceptance criteria and found no Critical and no Important issue; it ran `run.test`, `ci-workflow`, `gnu-free`, `gnu-free-qc-verdict`, `rulesets` and `changelog`, all `all cases passed`, and judged the change ready to merge. Its verdict is quoted here in plain text. Its findings:

- F1 (non-blocking, `/codeo:implement`'s if anything) — `bash tests/run.sh <suite>` for `release`, `inflight`, `intake-lease`, `dossier-check` and `qc-verdict` now also matches each suite's `gnu-free-` wrapper, so `CONTRIBUTING.md:66` ("`bash tests/run.sh release` runs it") understates what runs (an extra ~2 minutes for release). The pattern rule itself is unchanged.
- F2 (non-blocking, a deliberate trade-off the criterion allows) — `tests/gnu-free-release.test.sh:10` sets `CODEO_RELEASE_TEST_NESTED=1`, so the nested self-run no longer runs under BSD stubs; the outer pass still runs under stubs and the comment in the wrapper says why.
- F3 (non-blocking, `/codeo:implement`'s) — no test shows that a failing file in shard k fails that shard while another stays green; the failing-file tests run without `--shard`. The code path is shared.
- F4 (non-blocking, `/codeo:implement`'s) — `tests/weights.tsv:3` says a line that is not `<name> TAB <integer>` is ignored, but a line with a third tab-separated field is accepted. Harmless.

The reviewer set aside, unjudged: the CI wall-clock figure (needs a real run), the accuracy of the measured weights, mixed units in the table, extra positional arguments, leftover stub dirs on interrupt, and a superseded run showing a failing `tests`. The reviewer's own estimate of shard time (about 6.5 minutes plus setup) is its reading of the weights, not a measurement.

Findings from this pass besides the review's: none. The parked minors in `implement.md` (fixed-string wrapper check, no upper bound on N, one reused loop variable) are non-blocking and unchanged.

Routing: no blocking finding. Criterion 5 is the one open item and only the pull request's first CI run can settle it.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-13 — qc round 1: clear · cost: codeo 1.1.1 · 9m · opus-5-5 200k in + 2.5M cached / 20k out · sonnet-5-5 127k in + 309k cached / 1k out · time: model 8m03s · tools 0m33s · network 0m00s · engineer 0m00s · idle 0m00s · wall 8m36s · on linux-x86_64
