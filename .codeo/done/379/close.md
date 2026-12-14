# Issue #379 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/379 |
| Branch | `feat/379-make-codeo-open-attach-vs` |
| Updated | 2026-12-14 |

## Where this stands

The pull request is open: #424. The workflow stays open until it merges; run `/codeo:close` again after review. Plan Task 8 (the hand check of the VS Code attach on a Mac and over Remote-SSH) is still the engineer's.

## Questions

None.

## Notes

- 2026-12-14 — To file with `/codeo:issue` at triage, separate from #379: the `codeo` command runs `codeo-container.sh` from `$CODEO_HOME` (default `~/codeo`), a copy downloaded once, from the base branch, and never refreshed. After the script gains a verb, the old copy answers `codeo open <N>` with its usage line (found in plan Task 8: `usage: codeo-container.sh home | issue | shell`, no `open`), where it should say the script is out of date and to run `codeo update`. Plan Task 8 of this workflow did not say to copy the branch's `codeo-container.sh` into `~/codeo` before trying a branch-only verb.

## Outcome

### Round 1 — pull request opened

2026-12-14

#424 https://github.com/kbajpai/codeo/pull/424

Went out on `qc.md` round 4, **clear** (quoted as plain text: Verdict: clear — forward to /codeo:close). No override.

## Log

- 2026-12-14 — archived and opened #424; board: board.sh: #379 In progress → In review on #3 Codeo · cost: codeo 1.1.1 · 1m · sonnet-5-5 38k in + 1.8M cached / 5k out · time: model 0m36s · tools 0m18s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m54s · on linux-x86_64
