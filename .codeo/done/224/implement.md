# Issue #224 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/224 |
| Branch | `feat/224-release-v1-0-12-main` |
| Updated | 2026-11-28 |

## Where this stands

Round 2 is **done** (see `## Outcome`); the next step is `/codeo:qc`. Round 1 (the release) is below as written. All twelve tasks of `docs/plans/2026-11-28-release-v1-0-12.md` are complete and nothing is open. Task 12 passed: after the rebuild of the issue container `codeo-224` and a new session, `claude plugin list` shows `codeo@codeo` at `Version: 1.0.12` for both the user-scope and the project-scope entry. Tasks 7-11: #228 merged as `c6b4deb0b5d5ac9e9cc9d97dc2261eaf12fef8cb`; a clean clone there reports `1.0.12` and `bash tests/run.sh` ends `all cases passed`; `git ls-remote --tags origin v1.0.12` prints `c6b4deb0b5d5ac9e9cc9d97dc2261eaf12fef8cb	refs/tags/v1.0.12` (lightweight); `gh release view v1.0.12` shows `["v1.0.12","v1.0.12",false,false]`, `Latest`, notes starting `Config schema: 1 (unchanged)`; `.codeo/config.json` `plugin.ref` is `v1.0.12` (`5bdc186`), the base merged in (`9d70d40`).

**Release pull request: https://github.com/kbajpai/codeo/pull/228** (`release/v1.0.12`, base `main`, opened 2026-11-28T21:21:21Z, head `317fa35`). It changes exactly the eleven planned files and no `.codeo/` path: `.claude-plugin/plugin.json`, `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo`, `CHANGELOG.md`, `changelog.d/207.md` and `changelog.d/223.md` (deleted), `README.md`, `.devcontainer/README.md`, `docs/updating.md`, `tests/install.test.sh`, `tests/meta-skill.test.sh`. On that head `bash tests/run.sh` and `bash tests/readme.test.sh` end `all cases passed`. The changelog heading's date is `2026-11-28`, the UTC date the pull request opened, which is the date `docs/release-checklist.md` asks for. The required checks `tests` and `qc-verdict` were pending when this was written.

Commits on `release/v1.0.12`: `63e2bc7` versions (Task 1), `8ac67b7` meta-skill test (Task 2), `a7ceed7` and `c1bb560` README mismatches (Task 3), `9636d59` README omissions (Task 4), `317fa35` changelog (Task 5).

**What you do next:** run `/codeo:qc` again, which grades round 2. Criterion 7 (the pin merged through its own pull request) is met when `/codeo:close`'s pull request merges.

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

### Round 2

2026-11-28
(send-back from qc.md round 1)

| | |
|---|---|
| Plan | `docs/plans/2026-11-28-release-v1-0-12-round-2.md` (all 5 tasks done) |
| Build | no application build: the suite's `build` is `true`; `bash tests/run.sh` and `bash tests/readme.test.sh` end `all cases passed` on `f7d72e2` |

**Sync.** `sync-main.sh`: `sync-main: the branch already contains origin/main` (no `also changed on main:` lines); `overlap.sh 224` printed nothing. The findings were re-checked against the code before any edit (none was wrong): F1 against `role.sh:53`, `codeo-root.sh:36` and `cleanup.sh prove`; F2 against the v1.0.11 README's "is not at"; F3 against the two twin sentences; F4 against `cmd_open`; F5 against `cmd_go`'s `jq` check, which runs before `claude -p`.

**What was built.** Four commits on this branch, no release file touched: `171525c` (F1: `codeo done` needs `jq` and does not run `claude`, in `README.md` and `.devcontainer/README.md`), `d1d906a` (F2, F3, F4: the home-directory condition leads "is not at `~/<codename>`" and lists the commands that stop, with `open`, `rm` and `done` qualified to their sandbox forms, in `README.md`, `.devcontainer/README.md` and `docs/container-templates.md`), `c0f6834` (F5: the `codeo go` troubleshooting Cause names a missing `jq`, which stops `go` before the headless run, apart from a stopped run) and `f7d72e2` (`changelog.d/224.md`, one bullet ending `(#224).`). `bash tools/changelog.sh cat | grep -c '(#224)\.$'` prints `1`. `git diff --name-only origin/main` adds `.devcontainer/README.md`, `README.md`, `docs/container-templates.md`, `changelog.d/224.md` and the round-2 plan to round 1's files, and no `CHANGELOG.md`, `plugin.json` or `CODEO_VERSION`.

**Documentation pages changed:** `README.md`, `.devcontainer/README.md`, `docs/container-templates.md` (sentences only).

**Deviations from the plan.** (1) `changelog.d/` did not exist on this branch (the release assembled and deleted it), so Task 4 created it with the one fragment. (2) `.devcontainer/README.md` line 106, a paragraph on which commands stop, still omits `go` and `done`; no task named it, so it is left alone (plan gap, below). (3) The implementer read the sandbox forms of `open`, `rm` and `done` through the `home_dir` and `ensure_home` call sites and line 106, not line by line. (4) The controller read each diff and ran Task 5; no per-task reviewer was dispatched (`/codeo:qc` is the independent review).

**Plan gap, for `/codeo:qc` or `/codeo:triage`.** `.devcontainer/README.md` line 106 lists the commands that stop at the home directory without `go` and `done`; a later page fix.

**Criterion 2** is met on this branch, so on `main` once `/codeo:close`'s pull request merges, and not in the `v1.0.12` tag (a pushed tag is never moved); no release is cut (Q3).

**Risk for `/codeo:qc`.** The `open`, `rm` and `done` sandbox/container split in the three pages rests on call sites, not on a line-by-line read of each command's sandbox branch.

## Log

- 2026-11-28 — Tasks 1-6 done; release pull request #228 opened; waiting for the merge (Task 7) · cost: unavailable (the invocation spans several stops; the subagents' cost is not summed)
- 2026-11-28 — Tasks 7-8 done: #228 merged as `c6b4deb`; clean-clone test passed; waiting for the tag (Task 9) · cost: unavailable
- 2026-11-28 — Tasks 9-11 done: tag `v1.0.12` on `c6b4deb`, GitHub Release published, pin moved to `v1.0.12` (`5bdc186`); waiting for the container rebuild check (Task 12) · cost: unavailable
- 2026-11-28 — Task 12 passed (codeo 1.0.12 at user and project scope); round 1 complete: all 12 tasks of the plan done, release v1.0.12 shipped and pinned · cost: 27m · sonnet-5-5 293k in + 12.6M cached / 55k out
- 2026-11-28 — round 2 (send-back from qc.md round 1): plan committed and pushed; Tasks 1-5 done, four documentation commits and one changelog fragment on this branch; suite passes; next step `/codeo:qc` · cost: 7m · sonnet-5-5 86k in + 3.5M cached / 11k out
