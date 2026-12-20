# Issue #412 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/412 |
| Branch | `fix/412-close-triage-scan-prune-plansdir` |
| Owner | kbajpai |
| Updated | 2026-12-20 |

## Where this stands

Branch `fix/412-close-triage-scan-prune-plansdir` cut off `main` at `408712eb242449959c6a344776155dff91b38a4f`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-20 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/412 — Close the triage-scan, prune and plansDir leftovers from #377 |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/412-close-triage-scan-prune-plansdir` off `main` at `408712e` |
| Board | Ready → In progress |

**Problem.** #377's QC (round 3) and `implement.md` left eight non-blocking findings (F1–F8) and several deferred items, none filed. They cover `scripts/triage-scan.sh`, `scripts/prune.sh` and `scripts/review.sh` (a `|` in a ledger Decision read as firm, `grep -q` on the right of a pipe under `pipefail`, dossiers with deferred items re-read every run, first-run scan cost unstated, `settle` with no numbers, `prune.sh` plan handling and detached `HEAD`, the `plansDir` safety check and literal exclude), plus doc gaps in `docs/troubleshooting.md`, `docs/dossier.md` and `docs/review-engine.md`. Each is fixed, or stated in the docs as a known limit, with a test for each fix.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A ledger Decision containing `|` is not read as a firm decision, and a test shows it.
- [ ] No `grep -q` sits on the right of a pipe in `scripts/triage-scan.sh` or `scripts/prune.sh`.
- [ ] A dossier with a deferred or fix-named item is either not re-read each run or the docs clearly state that it is.
- [ ] The first-run scan cost is stated in `changelog.d/377.md` (if unreleased; else this issue's changelog fragment) and docs, and `skills/triage/SKILL.md` covers skipping `settle` when `Dossiers read:` is empty.
- [ ] `scripts/prune.sh` refuses a detached `HEAD`, never removes a plan still referenced by a kept dossier, handles multi-round plans (or documents single-plan scope consistently in `docs/dossier.md`), and has tests for each.
- [ ] `scripts/review.sh`'s `plansDir` check refuses `./`, `*` and `../x/..` and excludes `plansDir` literally (`:(exclude,literal)`), or each is a documented, tested limit.
- [ ] The doc gaps (F6 `git rm` error wording in `docs/troubleshooting.md` and `docs/dossier.md`, F8 `.rgignore` / Glob caveat, `close.md`-less dossier fallback, and unsafe-`plansDir` fallback in `docs/review-engine.md`) are resolved, and `bash tests/run.sh` passes.

**Out of scope.** Changing the pruning policy (`prune.keep`).

**Open at intake.** None. Related issues sharing the `scripts/review.sh` footprint: #373, #386, #411.

## Log

- 2026-12-20 — initialized: branch fix/412-close-triage-scan-prune-plansdir off main at 408712eb242449959c6a344776155dff91b38a4f · cost: codeo 1.4.0 · 1m · sonnet-5-5 61k in + 794k cached / 5k out · time: model 0m26s · tools 0m00s · network 0m08s · engineer 0m00s · idle 0m00s · wall 0m34s · on linux-x86_64
