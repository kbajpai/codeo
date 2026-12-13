# Issue #377 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/377 |
| Branch | `feat/377-reduce-token-consumption-accumulated-codeo` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

Branch `feat/377-reduce-token-consumption-accumulated-codeo` cut off `main` at `56e65be26ae9b3493419c6466d3bc9bc7bec2b9b`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-13 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/377 — Reduce token consumption from accumulated `.codeo/done/` dossiers, `docs/plans/` and full-body issue listings |
| State | open · labels `enhancement`, `priority: low` |
| Branch | `feat/377-reduce-token-consumption-accumulated-codeo` off `main` at `56e65be` |
| Board | Ready → In progress |

**Problem.** Finished workflow artifacts (`.codeo/done/`, 43% of the repo; `docs/plans/`, 21%) and unfiltered issue lookups use a growing share of LLM context in `/codeo:triage`, `plan`, `implement`, `qc` and `review.sh` runs. Five leaks: triage re-scans every done dossier with no watermark; `github.sh issue list-all` returns every issue body (~200k tokens per call, called twice by triage); no search-ignore file, so broad Grep/Glob walk the history; `review.sh`'s `export_copy` excludes only `.codeo`, shipping all of `docs/plans/`; and nothing prunes long-done dossiers or implemented plans from `main`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A repeat `/codeo:triage` run with no newly merged issues reads none of the `.codeo/done/<N>/` dossiers it scanned before, and a run after one new merge scans only the new dossier(s).
- [ ] `/codeo:triage`'s open-issue lookup and duplicate check no longer load the full bodies of all closed issues in one call; the payload is the titles and states of the issues plus only the candidates inspected.
- [ ] Broad ripgrep and glob searches from the repository root skip `.codeo/done/` and `docs/plans/`, while direct file reads and the existing scripts (`lock.sh`, `cleanup.sh`, `clock.sh`, `close`) work as before.
- [ ] `scripts/review.sh manifest` and `run` for `map` and `repoContext` leave `docs/plans/` (or the configured `plansDir`) out of the exported copy, and a plan file passed in `input/` is still sent.
- [ ] A documented and tested pruning workflow removes `.codeo/done/<N>/` directories that meet the age or count rule, without a `qc-verdict.sh` failure and without losing an issue that is not yet triaged or cleanup-recorded.
- [ ] `bash tests/run.sh` passes and `shellcheck` is clean.

**Out of scope.**
- Rewriting git history, or removing dossiers or plans from commits or release tags.
- Changing the dossier format for in-flight issues under `.codeo/<N>/`.
- Changing `scripts/clock.sh`'s five-bucket time model or the historical benchmark calculations.
- Adding the search-ignore file to projects that adopt codeo through `/codeo:setup`: a follow-up issue.

**Open at intake.**
- Whether `docs/plans/` is pruned from `main` too, or only excluded from search and exports: left for `/codeo:plan`.
- The exact age or count threshold for pruning, and whether it runs at a release boundary or through a dedicated command: left for `/codeo:plan`.

## Log

- 2026-12-13 — initialized: branch feat/377-reduce-token-consumption-accumulated-codeo off main at 56e65be26ae9b3493419c6466d3bc9bc7bec2b9b · cost: codeo 1.1.1 · 0m · sonnet-5-5 58k in + 405k cached / 3k out ·  · time: model 0m22s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m28s · on linux-x86_64
