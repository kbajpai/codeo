# Issue #224 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/224 |
| Branch | `feat/224-release-v1-0-12-main` |
| Updated | 2026-11-28 |

## Where this stands

Round 1 is **done**; the next step is `/codeo:qc`. All twelve tasks of `docs/plans/2026-11-28-release-v1-0-12.md` are complete and nothing is open. Task 12 passed: after the rebuild of the issue container `codeo-224` and a new session, `claude plugin list` shows `codeo@codeo` at `Version: 1.0.12` for both the user-scope and the project-scope entry. Tasks 7-11: #228 merged as `c6b4deb0b5d5ac9e9cc9d97dc2261eaf12fef8cb`; a clean clone there reports `1.0.12` and `bash tests/run.sh` ends `all cases passed`; `git ls-remote --tags origin v1.0.12` prints `c6b4deb0b5d5ac9e9cc9d97dc2261eaf12fef8cb	refs/tags/v1.0.12` (lightweight); `gh release view v1.0.12` shows `["v1.0.12","v1.0.12",false,false]`, `Latest`, notes starting `Config schema: 1 (unchanged)`; `.codeo/config.json` `plugin.ref` is `v1.0.12` (`5bdc186`), the base merged in (`9d70d40`).

**Release pull request: https://github.com/kbajpai/codeo/pull/228** (`release/v1.0.12`, base `main`, opened 2026-11-28T21:21:21Z, head `317fa35`). It changes exactly the eleven planned files and no `.codeo/` path: `.claude-plugin/plugin.json`, `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo`, `CHANGELOG.md`, `changelog.d/207.md` and `changelog.d/223.md` (deleted), `README.md`, `.devcontainer/README.md`, `docs/updating.md`, `tests/install.test.sh`, `tests/meta-skill.test.sh`. On that head `bash tests/run.sh` and `bash tests/readme.test.sh` end `all cases passed`. The changelog heading's date is `2026-11-28`, the UTC date the pull request opened, which is the date `docs/release-checklist.md` asks for. The required checks `tests` and `qc-verdict` were pending when this was written.

Commits on `release/v1.0.12`: `63e2bc7` versions (Task 1), `8ac67b7` meta-skill test (Task 2), `a7ceed7` and `c1bb560` README mismatches (Task 3), `9636d59` README omissions (Task 4), `317fa35` changelog (Task 5).

**What you do next:** run `/codeo:qc`. Criterion 7 (the pin merged through its own pull request) is met when `/codeo:close`'s pull request merges.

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

| | |
|---|---|
| Plan | `docs/plans/2026-11-28-release-v1-0-12.md` (all 12 tasks done) |
| Build | no application build: the suites' `build` is `true`; the checks are `bash tests/run.sh` and `bash tests/readme.test.sh`, both `all cases passed` on the release head, on the merge commit in a clean clone and on this branch after the pin |

**What was built.** The release v1.0.12 of codeo, cut from `main` at `3c30e5c` and merged as pull request #228 (`c6b4deb0b5d5ac9e9cc9d97dc2261eaf12fef8cb`, 2026-11-28 21:28 UTC), tagged `v1.0.12` (lightweight, by the engineer), published as a GitHub Release, and this project pinned to it. The release pull request changed eleven files: the version in `.claude-plugin/plugin.json` and both `CODEO_VERSION` lines, `CHANGELOG.md` (`## v1.0.12 — 2026-11-28`, assembled from the fragments of #181, #207, #217 and #223 by `tools/changelog.sh`, after `## Unreleased` was folded into `changelog.d/181.md` and `changelog.d/217.md`), the README and `.devcontainer/README.md`, `docs/updating.md`, `tests/install.test.sh` and `tests/meta-skill.test.sh` (it now reads `bash tools/changelog.sh cat`, so it passes before and after the assembly).

**Documentation pages changed:** `README.md` (five mismatches corrected: the `CODEO_HOME` refusal, the container count 23/24, which of `codeo go` and `codeo done` need `claude` and `jq`, when `/codeo:close` runs `base-moved.sh`, which skills have no extension points; and added: `codeo go`/`done`/`update`, `--approved`, three troubleshooting entries, the `/codeo:close` row, two documentation pages, the changelog fragments), `.devcontainer/README.md` (the `claude` and `jq` sentence) and `docs/updating.md` (version numbers only). No wiki module.

**Deviations from the plan.** (1) Task 1's count of the two refused stubs is `1`, not at least `2` (both on one line). (2) The README's home-directory lead stays `~/<codename>`; the implementer's `~/codeo` was codeo's own rendering and was reverted in `c1bb560`. (3) `codeo done` lists five proofs, not six, as `cleanup.sh prove` reports no `name` proof. (4) The release worktree was `/workspaces/codeo-224-release`, as the plan says, and is removed. (5) No whole-branch reviewer was dispatched; the controller read each diff and `/codeo:qc` is the independent review. No `Deployed revision:` (no shared environment).

**Risk for `/codeo:qc`.** The README additions of Task 4 (the three troubleshooting entries, the `codeo update` sentence and the host-clone sentences) were read against `.devcontainer/codeo` but are the largest prose change; check each quoted message against the template. Criterion 7 is met only when `/codeo:close`'s pull request merges. The older README omissions are not fixed (Q1) and are not filed: file them with `/codeo:issue` in the home checkout.

## Log

- 2026-11-28 — Tasks 1-6 done; release pull request #228 opened; waiting for the merge (Task 7) · cost: unavailable (the invocation spans several stops; the subagents' cost is not summed)
- 2026-11-28 — Tasks 7-8 done: #228 merged as `c6b4deb`; clean-clone test passed; waiting for the tag (Task 9) · cost: unavailable
- 2026-11-28 — Tasks 9-11 done: tag `v1.0.12` on `c6b4deb`, GitHub Release published, pin moved to `v1.0.12` (`5bdc186`); waiting for the container rebuild check (Task 12) · cost: unavailable
- 2026-11-28 — Task 12 passed (codeo 1.0.12 at user and project scope); round 1 complete: all 12 tasks of the plan done, release v1.0.12 shipped and pinned · cost: 27m · sonnet-5-5 293k in + 12.6M cached / 55k out
