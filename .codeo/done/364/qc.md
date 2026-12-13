# Issue #364 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/364 |
| Branch | `fix/364-fix-github-workflows-qc-verdict` |
| Updated | 2026-12-13 |

## Where this stands

Round 1 is written: no blocking finding, so the verdict is clear and the change goes to `/codeo:close`. One thing is still unproven and only the pull request can prove it: that `qc-verdict.yml` now starts under `pull_request_target` (criterion 2). `/codeo:close` must read that run before the pull request is merged.

## Questions

None.

## Notes

- 2026-12-13 — Follow-up to file, no issue number (`/codeo:issue` refuses in this checkout; file it in the home checkout): a `/codeo:doctor` row that checks the repository's Actions policy allows `pull_request_target` for the workflow that reports `qc-verdict`, so a deleted or disabled policy reads as a named failure instead of a missing check (F4). It is the same follow-up `plan.md` promises.
- 2026-12-13 — Follow-up to file, no issue number: a `concurrency` group on `.github/workflows/qc-verdict.yml`, keyed on the pull request number with `cancel-in-progress`, so the `edited` runs of one pull request cannot finish out of order (F2).
- 2026-12-13 — The first whole-suite run of this pass ended `1 case(s) failed` in `tests/wiki.test.sh` (`fingerprint_bounds_the_walk_of_ignored_ignore_files`, `fast: want [yes] got [no]`, a test that fails when its fingerprint step takes more than 8 seconds). It was run while the independent review and a shellcheck comparison shared the machine; the file passed twice alone and the whole suite passed on an otherwise idle machine. It touches nothing in this diff.

## Outcome

### Round 1 — 2026-12-13

Graded base: 56e65be26ae9b3493419c6466d3bc9bc7bec2b9b

Graded tree: `a461b86` (branch head), which contains `origin/main`: `sync-main` said "the branch already contains origin/main". `overlap.sh 364` printed nothing; `overlap.sh --outside 364` printed nothing.

#### Commands and output

- `scope.sh origin/main HEAD`: `suite.shell=true`; no `deploy=` line (no environment is configured).
- Build: the `shell` suite's `build` is `true`; exit 0.
- Suite: `bash tests/run.sh` — first run, `1 case(s) failed … failed: wiki.test.sh` under load (see Notes); second run on an idle machine, `all cases passed`, exit 0. `bash tests/run.sh wiki` twice alone: `all cases passed` both times. `tests/rulesets.test.sh` (the changed file): `all cases passed`.
- `bash scripts/containers.sh --check`: every line `ok`, exit 0.
- shellcheck 0.11.0, `-x -P SCRIPTDIR -e SC1091`, `tests/rulesets.test.sh` head against base, by code: head SC1010 2 / SC2012 1 / SC2016 6; base SC1010 2 / SC2012 1 / SC2016 5. The one extra is an info-level SC2016 in the new `grep` patterns, the form the file's neighbouring lines already use.

#### Acceptance criteria

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | The root cause of the `pull_request_target` `startup_failure` is identified and fixed | the run page's annotation "GitHub restricts `pull_request_target` on public repositories by default…" (run 49049645101); `actions/policies` listed none; the policy now exists (id 31039, active, scoped to `qc-verdict.yml`, allows only `pull_request_target`), its file `.github/actions-policies/qc-verdict.json`, and the case `actions_policy_file_allows_only_pull_request_target_for_the_qc_workflow` | met — cause identified; the fix is in force once a run starts (criterion 2) |
| 2 | A live pull request shows `qc-verdict.yml` succeeding and reporting the required `qc-verdict` check from the base branch | no pull request exists yet; the failed run cannot be re-run; the push probe run 49055617152 proved the fetch step only | not yet checkable — needs the pull request `/codeo:close` opens (see Routing) |
| 3 | `qc-verdict.yml` fetches the event's head SHA rather than `refs/pull/<N>/head` | `.github/workflows/qc-verdict.yml` lines 25-31 (`HEAD_SHA` in the step's env, `fetch --no-tags origin "$HEAD_SHA"`), the case `qc_workflow_fetch_step_gets_its_token_through_env`, and probe run 49055617152 (`Fetch the pull request head as data: success` on a commit reachable only through a pull ref) | met |
| 4 | The head-run `qc-verdict` job is removed from `ci.yml` once the base-branch workflow is proven live | `.github/workflows/ci.yml` has no `qc-verdict` job (`grep -c qc-verdict` prints 0), the case `ci_workflow_has_no_head_run_qc_verdict_job`; "proven live" is the pull request's own run, criterion 2 | met in the diff; the condition "once proven live" is settled by criterion 2 |
| 5 | `bash tests/run.sh` passes and `shellcheck` is clean | suite exit 0 on the idle run; shellcheck by code above | met, read as "no new warning-level findings against base" (the file already carried SC1010, SC2012 and SC2016 at base) — see F3 |

#### Documentation check

Every behaviour the diff changes has its page: `docs/handoff.md` (the `qc-verdict` bullet and a Mermaid flow, no mention left of a head-run job), `docs/troubleshooting.md` (the `startup_failure` entry; the entry count reads 41 and there are 41), `docs/release-checklist.md` (the policy and its command, `tools/rulesets.sh check` does not read it), `docs/setting-up.md` (one sentence), `changelog.d/364.md`. The pages are in the present tense with no issue numbers. The Settings path `Settings → Actions → Policies` is the one GitHub's own documentation gives. The one Mermaid block is fenced and opens `flowchart TD`; no render tool is named by the project.

#### Review

The independent reviewer (opus, `QC review:`) read the diff and the surrounding files and found no Critical issue. It confirmed that nothing from the head runs (the base is checked out, `persist-credentials: false`, every `${{ }}` value reaches the shell through `env`, `contents: read`), that fetching by SHA works for commits only a pull ref reaches, and that the removal fails closed: with no policy there is no `qc-verdict` check and no bypass actor, so the pull request cannot merge. Its Important finding is criterion 2's live proof; its Minor findings are F2, F3 and F4 below. Its fifth point (the Settings path unverified) is answered by GitHub's documentation, so it is not a finding. The reviewer's verdict "With fixes" is quoted in plain text; this round's decision follows the findings.

#### Findings

- **F1 — non-blocking — owned by neither skill.** Criterion 2 has no live proof yet. No pull request exists and the failed run could not be re-run. The `pull_request_target` runs of this repository carry the pull request's head branch and head SHA (`gh run list` showed `headBranch: fix/365-…` and the pull request's head SHA for earlier runs), so the check below filters correctly. `/codeo:close` reads, after opening the pull request, `gh run list --workflow qc-verdict.yml --event pull_request_target --branch fix/364-fix-github-workflows-qc-verdict -L 1 --json conclusion` and the pull request's checks. A `startup_failure`, or no `qc-verdict` check on the head commit, means the policy is not in force: the pull request is not merged, and the `ci.yml` removal (`2f75b95`) is reverted to unblock it.
- **F2 — non-blocking — `/codeo:plan`'s.** `qc-verdict.yml` has no `concurrency` group now that `edited` triggers it: two runs for one head SHA can finish out of order after a retarget, and the later finisher is the one the check keeps. The plan weighed `if:` skipping for `edited` and rejected it; it did not weigh concurrency. A group keyed on the pull request number with `cancel-in-progress: true` removes the race. Follow-up in Notes.
- **F3 — non-blocking — the issue's.** "`shellcheck` is clean" cannot be met as written: `tests/rulesets.test.sh` carried findings at base. This change adds one info-level SC2016 and no warning. Recorded as met under the reading "no new warning-level findings against base".
- **F4 — non-blocking — `/codeo:plan`'s (promised as a follow-up).** Nothing checks that the live policy matches the file: `tools/rulesets.sh check` does not read `.github/actions-policies/` (the release checklist says so) and `/codeo:doctor` has no row. If the policy is deleted or disabled, every pull request silently loses its `qc-verdict` check. The doctor row is the follow-up already promised, still to be filed in the home checkout.

#### Routing

No blocking finding, so the change goes forward. **Condition for `/codeo:close`:** do not merge until F1's run shows `success` and the `qc-verdict` check appears on the pull request's head commit.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-13 — round 1: clear; F1-F4 non-blocking; independent review by opus · cost: codeo 1.1.1 · 60m · opus-5-5 433k in + 3M cached / 15k out · sonnet-5-5 284k in + 2.7M cached / 8k out · time: model 58m42s · tools 1m17s · network 0m00s · engineer 0m00s · idle 0m00s · wall 59m59s · on linux-x86_64
