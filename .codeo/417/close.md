# Issue #417 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/417 |
| Branch | `fix/417-fix-codeo-doctor-bugs-claude` |
| Updated | 2026-12-15 |

## Where this stands

Sent back to `/codeo:implement` for a CI failure on #436 (see Round 2). Merging is the engineer's; running `/codeo:close` again after the merge finishes the workflow.

## Questions

None.

## Notes

- 2026-12-15 — no pull request template exists in the repository. `overlap.sh 417` printed nothing; `origin/main` had not moved since QC graded (`421fced`).
- 2026-12-15 — follow-ups still to file with `/codeo:issue`: a pool where every host hung shows ✅ for `host-service`; `mapfile` and `${x,,}` ahead of the `deps` row need bash 4; `docs/configuration.md` says `cannot verify` without the ⚠️ mark.

## Outcome

### Round 1 — pull request opened

2026-12-15

#436 https://github.com/kbajpai/codeo/pull/436

Went out on `qc.md` round 2: **clear** (quoted: "Verdict: clear — forward to /codeo:close"). No override.

### Round 2 — review feedback

2026-12-15

The engineer reported the pull request's CI as failed. Failing checks on #436 (head d9df15f): `shard 3/6` and the aggregate `tests` (https://github.com/kbajpai/codeo/actions/runs/49436361939/job/152174435050). Failing case: `init.test.sh`, assertion "doctor's fail rows are not exactly plugin-pin, plugin-allow and five ruleset rows". Output on CI carried one extra row, `fail git-identity: user.name is not set …; user.email is not set …`. Cause: the scratch clone in that test has no git identity on the CI runner (this container has a global one, so it passed in QC), and the new always-printed `git-identity` row fails there. `tests/init.test.sh` (line 86-88) needs the identity set for the scratch clone, or `git-identity` added to the expected rows. Other shards, `shellcheck`, `containers` and `qc-verdict` passed; `macos` was still running.

qc round at review: 2

## Log

- 2026-12-15 — archived the dossier, opened #436, board: board.sh: #417 In progress → In review on #3 Codeo · cost: codeo 1.1.1 · 1m · sonnet-5-5 39k in + 2M cached / 5k out · time: model 0m35s · tools 0m20s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m55s · on linux-x86_64
- 2026-12-15 — review feedback (CI failure) sent back to implement, board: board.sh: #417 In review → In progress on #3 Codeo · cost: codeo 1.1.1 · 9m · sonnet-5-5 210k in + 2.5M cached / 5k out · time: model 0m40s · tools 0m20s · network 0m00s · engineer 7m48s · idle 0m00s · wall 8m48s · on linux-x86_64
