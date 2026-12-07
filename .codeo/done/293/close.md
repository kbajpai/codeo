# Issue #293 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/293 |
| Branch | `fix/293-fix-open-doctor-ruleset-documentation` |
| Updated | 2026-12-07 |

## Where this stands

The pull request #316 is open and waiting for review. QC round 4 cleared the CI fix. Merging is the engineer's. Run `/codeo:close` again after it merges.

## Questions

## Notes

- 2026-12-07 — acceptance criterion 1 is not met (QC round 3, F1): the follow-up issue for the `qc-verdict.yml` fix and the `ci.yml` job removal is not filed yet (the role check refuses `/codeo:issue` in this container). The pull request body says so.

## Outcome

### Round 1 — pull request opened
2026-12-07

#316 https://github.com/kbajpai/codeo/pull/316

Opened on `qc.md` round 3, whose verdict is clear. No override.

### Round 2 — review feedback
2026-12-07

The engineer reported the merge failed ("Merged Failed"). On #316 the required check `tests` failed (CI run https://github.com/kbajpai/codeo/actions/runs/47916186995, `tests` job, `bash tests/run.sh`, head `e1efd70`); `qc-verdict` passed. The failing case is `init.test.sh`, `an_unattended_run_adopts_another_project`:

> FAIL: doctor's fail lines are not just the ruleset rows, plugin-pin and plugin-allow: fail plugin-pin: … fail plugin-allow: cannot read origin/main:.codeo/config.json fail ruleset: could not read rules for acme-co/shop@main: fail ruleset-base: … fail ruleset-review: … fail ruleset-bypass: no active ruleset targets main fail ruleset-branches: no active ruleset blocks deletion and force-push on: chore/** docs/** feat/** fix/**

Cause, read from the CI log and `tests/init.test.sh:79`: the assertion expects exactly 8 `fail ` lines. In CI doctor prints 7: five ruleset rows, `plugin-pin` and `plugin-allow`. Before this change `ruleset-tags` was the eighth; it is now `ok … not checked` for a project whose `plugin.repo` is another repository (this change). On the author's machine the count is 8 only because a dev container also prints `fail image: the image was built from a different Dockerfile`, a host-dependent row, so the test passed there and failed in CI. The test needs to count only the rows it names (the ruleset rows, `plugin-pin`, `plugin-allow`) and ignore `image`; #307 (`fix/307-make-tests-init-test-sh`, at `init`) is about the same host-state dependence in this file.

Base moved under graded files:
- tests/init.test.sh

qc round at review: 3

### Round 3 — pull request updated
2026-12-07
(send-back from close.md round 2)

#316 https://github.com/kbajpai/codeo/pull/316

Answers review round 2 (CI `tests` failed at `init.test.sh`; base moved under that file): `implement.md` round 4 merged `origin/main` and fixed the case (`a6e9d14`), and `qc.md` round 4, newer than `qc round at review: 3`, cleared it with a clear verdict. The dossier is archived again, so the `qc-verdict` check can pass. No override.

## Log

- 2026-12-07 — opened the pull request #316; board: board.sh: #293 In progress → In review on #3 Codeo  · cost: codeo 1.1.0 · 1m · sonnet-5-5 32k in + 1.6M cached / 4k out
- 2026-12-07 — review feedback from the engineer (CI `tests` failed, base moved under tests/init.test.sh): un-archived, sent back to /codeo:implement; board: board.sh: #293 In review → In progress on #3 Codeo · cost: codeo 1.1.0 · 22m · sonnet-5-5 45k in + 5.4M cached / 10k out
- 2026-12-07 — return from review: archived again, recorded round 3 on #316; board: #293 In progress → In review · cost: codeo 1.1.0 · 1m · sonnet-5-5 31k in + 643k cached / 4k out
