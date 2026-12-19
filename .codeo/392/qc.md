# Issue #392 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/392 |
| Branch | `feat/392-pin-verify-toolchain-downloads-c` |
| Updated | 2026-12-19 |

## Where this stands

Round 1 stopped at step 2: `overlap.sh 392` reported an overlap with #495 that this issue's dossiers had not raised. Q1 is open. No build, suite, criterion or review has run yet.

## Questions

### Q1 — #495 also changes `docs/release-checklist.md`

`bash scripts/overlap.sh 392` printed:

    495	docs/release-checklist.md
    495	glob:docs/release-checklist.md

#495 is on branch `fix/495-stop-doctor-skipping-base-branch`, assigned to kbajpai, at step `plan (working)`, waiting on `/codeo:implement`. Its footprint lists `docs/release-checklist.md`, and its `sequenced:` line already reads `beside #392 — docs/release-checklist.md (Q5, Q7)`. Its branch does not change the file yet: `git diff origin/main...origin/fix/495-stop-doctor-skipping-base-branch -- docs/release-checklist.md` is empty. This branch changes the refresh paragraph of step "Refresh the image pins" (around line 100).

Options:
- (a) **proceed and coordinate.** #392 goes on to grading as it is. #495, which already planned to sit beside #392 on this file, merges its own edit after #392, or reconciles it in its own sync.
- (b) **sequence after #495.** #392 waits for #495 to merge first.
- (c) **re-scope.** Drop the release-checklist change from #392.

**Recommendation:** (a). #495 already chose to sit beside #392 here. Its change to that file doesn't exist yet. The two edits are to one paragraph that #495 has not touched.

**Answer:** _open_

## Notes

Graded base: cdd3cd2e030be8611b3c62b6f3461114416f935e
Behind: merged 1 commit(s) from origin/main before grading

`bash scripts/sync-main.sh --abort-on-conflict` printed `sync-main: merged origin/main (1 commit(s))` and exited 0. The merge brought `tests/serve.test.sh` and the #428 plan; neither touches this branch's files.

`bash scripts/scope.sh origin/main HEAD`:

    scope: suite shell needed for unclassified paths:
      .codeo/392/implement.md
      .codeo/392/init.md
      .codeo/392/issue.md
      .codeo/392/plan.md
      changelog.d/392.md
      examples/csharp-angular/.devcontainer/Dockerfile
      templates/containers/.devcontainer/Dockerfile
      tools/pins.sh
    suite.shell=true

`bash scripts/overlap.sh --outside 392` printed `tests/image-verify.test.sh`. It will be classified at step 8 in this round, once Q1 is answered.

## Outcome

_Pending — written at the verdict._

## Log

- 2026-12-19 — Q1 raised · cost: codeo 1.4.0 · 1m · opus-5-5 209k in + 926k cached / 3k out · time: model 0m28s · tools 0m11s · network 0m13s · engineer 0m00s · idle 0m00s · wall 0m52s · on linux-x86_64
