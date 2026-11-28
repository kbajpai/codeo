# Issue #224 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/224 |
| Branch | `feat/224-release-v1-0-12-main` |
| Updated | 2026-11-28 |

## Where this stands

Round 1 is **paused at Task 12**, waiting for your container rebuild. Task 9 is done: `git ls-remote --tags origin v1.0.12` printed `c6b4deb0b5d5ac9e9cc9d97dc2261eaf12fef8cb	refs/tags/v1.0.12` (lightweight, no `^{}` line). Task 10 is done: `gh release view v1.0.12` shows `["v1.0.12","v1.0.12",false,false]`, `Latest` above `v1.0.11`, and the body starts `Config schema: 1 (unchanged)`. Task 11 is done: `.codeo/config.json` `plugin.ref` is `v1.0.12` (`5bdc186`), the base merged in (`9d70d40`, one commit: the release), `bash tests/run.sh` ends `all cases passed`. Task 7 is done: #228 merged as `c6b4deb0b5d5ac9e9cc9d97dc2261eaf12fef8cb` (2026-11-28T21:28:23Z); the release worktree is removed. Task 8 is done: in a clean clone at that SHA, `git rev-parse HEAD` printed it, `jq -r .version .claude-plugin/plugin.json` printed `1.0.12` and `bash tests/run.sh` ended `all cases passed`. Tasks 1-6 of `docs/plans/2026-11-28-release-v1-0-12.md` are done and nothing is open (no question; `sync-main.sh` found the branch already holding `origin/main`, and `overlap.sh 224` printed nothing).

**Release pull request: https://github.com/kbajpai/codeo/pull/228** (`release/v1.0.12`, base `main`, opened 2026-11-28T21:21:21Z, head `317fa35`). It changes exactly the eleven planned files and no `.codeo/` path: `.claude-plugin/plugin.json`, `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo`, `CHANGELOG.md`, `changelog.d/207.md` and `changelog.d/223.md` (deleted), `README.md`, `.devcontainer/README.md`, `docs/updating.md`, `tests/install.test.sh`, `tests/meta-skill.test.sh`. On that head `bash tests/run.sh` and `bash tests/readme.test.sh` end `all cases passed`. The changelog heading's date is `2026-11-28`, the UTC date the pull request opened, which is the date `docs/release-checklist.md` asks for. The required checks `tests` and `qc-verdict` were pending when this was written.

Commits on `release/v1.0.12`: `63e2bc7` versions (Task 1), `8ac67b7` meta-skill test (Task 2), `a7ceed7` and `c1bb560` README mismatches (Task 3), `9636d59` README omissions (Task 4), `317fa35` changelog (Task 5).

**What you do next (Task 12):** rebuild or restart the dev container, start a new Claude Code session and tell me. I then run `claude plugin list` and expect `codeo@codeo` at `Version: 1.0.12`; a project-scope entry showing another version is recorded as a finding, not hidden. Then `/codeo:qc`.

## Questions

None.

## Notes

**Rulings at pre-flight and review:**
- R1: Task 1's `grep -c 'v1.0.9.1\|v1.0.9;x' tests/install.test.sh` is `1`, not "at least 2": both strings share line 335, and `grep -c` counts lines. The stubs are intact.
- R2: the implementer rewrote the README's `~/<codename>` home-directory lead to `~/codeo` after reading codeo's own rendered `.devcontainer/codeo`. The template renders `@CODENAME@`, so `~/<codename>` is right for an adopter's README; restored in `c1bb560`.
- R3: Task 4 lists five proofs for `codeo done` (issue, pull-request, branch, dossier, lease), not six: `cleanup.sh prove` reports no `name` proof (it appears only in the listing mode).
- R4: Task 2's failing check ends `FAIL changelog.d/223.md lacks the cmd-mode rule`, not `… does not exist`: an earlier message of the same run. The old test failed as expected either way.

**How it was checked.** Tasks 1, 2 and 5 are mechanical and the controller read each diff against its own dry-run of the same edits (same file stat, stubs intact, every assertion of `tests/meta-skill.test.sh` kept); Tasks 3 and 4 were read line by line against the cited code, and R2 was the one correction. No separate whole-branch reviewer was dispatched: `/codeo:qc` is the independent review.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-11-28 — Tasks 1-6 done; release pull request #228 opened; waiting for the merge (Task 7) · cost: unavailable (the invocation spans several stops; the subagents' cost is not summed)
- 2026-11-28 — Tasks 7-8 done: #228 merged as `c6b4deb`; clean-clone test passed; waiting for the tag (Task 9) · cost: unavailable
- 2026-11-28 — Tasks 9-11 done: tag `v1.0.12` on `c6b4deb`, GitHub Release published, pin moved to `v1.0.12` (`5bdc186`); waiting for the container rebuild check (Task 12) · cost: unavailable
