# Issue #364 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/364 |
| Branch | `fix/364-fix-github-workflows-qc-verdict` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

Branch `fix/364-fix-github-workflows-qc-verdict` cut off `main` at `56e65be26ae9b3493419c6466d3bc9bc7bec2b9b`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-13 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/364 — Fix .github/workflows/qc-verdict.yml pull_request_target startup failure and remove head-run qc-verdict from ci.yml |
| State | open · labels `bug`, `priority: high` |
| Branch | `fix/364-fix-github-workflows-qc-verdict` off `main` at `56e65be` |
| Board | Ready → In progress |

**Problem.** Every `pull_request_target` run of `qc-verdict.yml` since #282 fails at startup (86 of 87 runs), so the `qc-verdict` check passing on PRs comes only from the older head-run job in `ci.yml` (lines 28-40). While that job stays, a PR that edits `scripts/qc-verdict.sh` can satisfy its own required check, defeating the #201 backstop. `qc-verdict.yml` also lacks the `edited` trigger and fetches `refs/pull/<N>/head` instead of the event's head SHA. The cutover must be staged: prove `qc-verdict.yml` green on a live PR before removing the `ci.yml` job, because `main-checks` has no bypass actor and requires `qc-verdict`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] The root cause of the `pull_request_target` `startup_failure` on `.github/workflows/qc-verdict.yml` is identified and fixed.
- [ ] A live pull request shows `.github/workflows/qc-verdict.yml` succeeding and reporting the required `qc-verdict` check from the base branch.
- [ ] `.github/workflows/qc-verdict.yml` fetches the event's head SHA rather than `refs/pull/<N>/head`.
- [ ] The head-run `qc-verdict` job is removed from `.github/workflows/ci.yml` once the base-branch workflow is proven live, so a PR editing `scripts/qc-verdict.sh` cannot satisfy its own `qc-verdict` check.
- [ ] `bash tests/run.sh` passes and `shellcheck` is clean.

**Out of scope.**
- Running `tests` under `pull_request_target` (`tests` remains on `pull_request` behind `CODEOWNERS`).
- Changes to `scripts/qc-verdict.sh`'s verdict-parsing logic itself.

**Open at intake.** None. The issue was filed without `/codeo:issue`, so there is no `issue.md`. Its requirements also say to update docs that still mention the head-run job (`docs/handoff.md`, `docs/setting-up.md`, etc.), and the deferral is recorded in `.codeo/done/293/implement.md` (Q1, option A / Task 8).

## Log

- 2026-12-13 — initialized: branch fix/364-fix-github-workflows-qc-verdict off main at 56e65be26ae9b3493419c6466d3bc9bc7bec2b9b · cost: codeo 1.1.1 · 0m · sonnet-5-5 21k in + 263k cached / 2k out · time: model 0m13s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m19s · on linux-x86_64
