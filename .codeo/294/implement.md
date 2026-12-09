# Issue #294 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/294 |
| Branch | `feat/294-run-live-checks-post-merge` |
| Updated | 2026-12-09 |

## Where this stands

Round 1. Plan `docs/plans/2026-12-09-live-checks-post-merge-294.md` is committed (`037a15c`); the branch already contained `origin/main` and `overlap.sh` printed nothing. **Task 1 is done** (below). Tasks 2-6 are marked `Runs on: the engineer's host`, so they cannot run in this container; they wait on Q1. Tasks 7-10 depend on their output and on Q2. No code is written: the plan changes none, and the build (`true`) is the configured suite's `build`.

## Questions

### Q1 — Run Tasks 2-6 on your hosts and paste each output here

**Why it matters:** Tasks 2-6 and everything after them (the doc edits in Task 8, the comments in Task 7, any defect in Task 10) depend on real output from your machines, which this session cannot produce. Each command is from the plan, with your values in the angle brackets:
- Task 2 (Linux): `bash tests/serve-live.sh --issue <issue A> --branch <branch A>`, then `/codeo:init #<spare issue>` in the home container, then a VS Code attach, then `codeo rm <issue A>` and `codeo rm <spare issue>`.
- Task 3 (Mac): `bash tests/serve-live.sh`, and the keychain note from `codeo go`.
- Task 4 (WSL2, in the distribution): `bash tests/serve-live.sh`.
- Task 5 (optional, from Linux): `bash tests/serve-live.sh --pool mac=<user>@<address> --pool wsl=<user>@<address>[:<port>] --issue <issue A> --branch <branch A> --issue2 <issue B> --branch2 <branch B>`.
- Task 6 (from this branch's checkout, not `main`): `codeo home --rebuild`, `docker image inspect codeo-dev:codeo-home`, `/codeo:doctor`, then one comment line added to `.devcontainer/Dockerfile` and `/codeo:doctor` again, then `git checkout .devcontainer/Dockerfile`.
**Options:** paste the output of each task you have run, saying which you skipped (a skipped host keeps its "not verified" line) · run them later and re-invoke `/codeo:implement` · none can be run now.

**Answer:**

### Q2 — May I post to #294 now?

**Why it matters:** Task 9 (the footprint decision, with its evidence) does not depend on any host run, and Task 7 posts the output of Tasks 1-6 and ticks the issue body's boxes. Both publish to the issue.
**Options:** post Task 9 now and Task 7 once Q1's output is in · post both only after Q1 is answered · do not post; keep it all in this dossier.

**Answer:**

## Notes

### Task 1 — rulesets and doctor, re-checked (2026-12-09, in this container)

`bash tools/rulesets.sh check` → no output, exit 0.

`bash scripts/doctor.sh` → exit 0; the ruleset rows and `plugin-allow`:

```
ok plugin-allow: kbajpai/codeo@v1.1.0
ok ruleset: main requires: tests qc-verdict from GitHub Actions
ok ruleset-base: main has pull_request, non_fast_forward and deletion
ok ruleset-review: main requires 1 approving review(s), code-owner review on
ok ruleset-bypass: no actor bypasses main always or exempt
ok ruleset-branches: chore/**, docs/**, feat/** and fix/** block deletion and force-push
ok ruleset-tags: v* tags restrict creation, update and deletion
ok ruleset-claims: no active branch ruleset blocks codeo-claim/** or codeo-live/**
```

Proof of done: `check` exit 0, and seven `ok ruleset*` rows (`ruleset`, `-base`, `-review`, `-bypass`, `-branches`, `-tags`, `-claims`). This is the #194 Task 15 / #201 Task 9 checkbox; it matches what #310 recorded on 2026-12-08, with no drift since #293 and #319.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-09 — Task 1 done; Q1-Q2 raised · cost: codeo 1.1.0 · 1m · sonnet-5-5 13k in + 350k cached / 1k out
