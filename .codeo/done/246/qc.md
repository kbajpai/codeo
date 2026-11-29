# Issue #246 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/246 |
| Branch | `feat/246-move-ci-s-actions-checkout` |
| Updated | 2026-11-29 |

## Where this stands

Round 1 written: the build and the full suite pass, the independent review found no defect, and the one open item (criterion 1 needs a pull request's CI run) is non-blocking and is read at `/codeo:close`. Verdict: clear.

## Questions

None.

## Notes

## Outcome

### Round 1 — 2026-11-29

Graded base: 851014499c4cd85a136546e2ba37b0a2edb78e26

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0), so no `also changed on main:` lines and no `Behind:` line. `overlap.sh 246` printed nothing (exit 0), and so did `overlap.sh --outside 246`: the branch stays inside its footprint, and the only other workflow in flight, #239, shares no file.

**Scope.** `git diff origin/main...HEAD --stat`: 7 files, 353 insertions, 2 deletions; the product change is `.github/workflows/ci.yml` (2 lines) and `changelog.d/246.md` (new). `scope.sh origin/main HEAD` printed `suite.shell=true`, because the paths are unclassified (`scope: suite shell needed for unclassified paths`). No environment is configured, so there is no `deploy=` line and step 9 does not apply.

**Build.** The `shell` suite's build is `true`: exit 0.

**Suite.** `bash tests/run.sh`: exit 0 in 71 s, last line `all cases passed`.

**Checks beside the suite.**
- `grep -n 'uses:' .github/workflows/ci.yml` shows exactly two lines, both `actions/checkout@v7` (21 and 30); `fetch-depth: 0` is still under the second.
- `gh api "repos/actions/checkout/contents/action.yml?ref=v7"` prints `using: node24`.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| A CI run on a pull request shows no Node.js 20 deprecation annotation | not yet checkable — a pull request's CI run does not exist before `/codeo:close` opens the pull request (`ci.yml` runs only on `pull_request` and pushes to `main`); statically, both pins are `@v7` and that tag's `action.yml` says `using: node24`, the field the annotation comes from | `.github/workflows/ci.yml:21`, `:30`; `gh api` on `v7`'s `action.yml` |
| `tests` and `qc-verdict` still pass | not yet checkable — the job names are unchanged and `bash tests/run.sh` passes here, but the two checks themselves run on the pull request | `bash tests/run.sh`; `ci.yml` job names |

Both are read from the pull request's run at close, as the plan's *Evidence at close* says:
`gh api "repos/kbajpai/codeo/commits/<sha>/check-runs" --jq '.check_runs[] | [.name, .conclusion, .output.annotations_count] | @tsv'` must show `tests` and `qc-verdict`, each `success` and `0`.

**Documentation.** The diff changes no behaviour a page describes. `grep -rn 'checkout@' --include=*.md` finds no page outside the plan and the dossiers, so the plan's claim that no page moves holds. The overlay defines no `invariants-extra` or `wiki-rules`; no invariants file is configured.

**Independent review** (opus, given the acceptance criteria and the diff only). It confirmed with `gh api` that `v7` resolves to `3d3c42e5` (release v7.0.1) with `using: node24`, and that `v4` and `v4.4.0` still say `node20`, so a major bump was needed. It judged the v5-v7 behaviour changes against this workflow and found none that touches it: the Node 24 runtime needs runner 2.327.1, which `ubuntu-latest` meets; the credential file (v6) is unused because `scripts/qc-verdict.sh` and `scripts/overlap.sh` run only local git (`merge-base`, `diff`, `show`, `ls-tree`, `cat-file`) with no fetch, push or `gh` call; the fork-PR block (v7) applies to `pull_request_target` and `workflow_run`, which `ci.yml` does not use; and `fetch-depth: 0` keeps `origin/<base>` for `qc-verdict`. It found the changelog fragment correct in format and true in content. Its assessment was ready to merge: Critical none, Important none, one Minor, the open criterion above.

#### Findings

- **F1 (non-blocking) — criteria 1 and 2 are not yet shown by a run.** No CI run exists for the branch (`push` triggers only on `main`), so the annotation count and the two checks' conclusions can be read only on the pull request. Whose it is: neither skill's; the plan already routes it to `/codeo:close` (*Evidence at close*). If a count there is not `0`, or a message names Node.js 20, the change comes back to `/codeo:implement`.

Declined by the reviewer, noted for the record: pinning a full commit SHA and `persist-credentials: false` are separate hardening decisions the issue does not ask for.

Nothing was filed with `/codeo:issue`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-11-29 — round 1: build and suite pass, review clean, criteria 1-2 left to the pull request run (F1, non-blocking); verdict clear · cost: 3m · opus-5-5 181k in + 1.2M cached / 8k out
