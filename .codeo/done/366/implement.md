# Issue #366 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/366 |
| Branch | `feat/366-run-shellcheck-ci-add-macos` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

Done. Round 4 merged `main` (#367) and restamped `codeo` and `codeo-serve.sh` above its stamps; rounds 1-3 stand. The next step is `/codeo:qc`.

## Questions

### Q1 — #379 (`feat/379-make-codeo-open-attach-vs`, kbajpai, at `init`) changes three of the same paths: proceed beside it, wait for it, or re-scope?

The overlap check printed three lines against #379, and this one question covers all three: `glob:.devcontainer/codeo`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`. #379's footprint also lists the `codeo-container.sh`, `codeo.1` and `devcontainer.json` templates, which this plan does not touch. #379's own plan.md is still waiting on its Q5 and Q6.

**Why it matters:** Task 3 edits the `codeo` template at lines 103, 910, 1002, 1279, 1899 and 2990, and #367 (already answered beside, plan Q8) edits it too. The manifest and the stamp line conflict whichever merges second, fixed by re-running `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force`; #379 also changes `codeo.1`, so the man-page copy embedded in `codeo` moves too, and `man-embed.sh` regenerates it. Waiting would hold Task 3, and the green `tests` check that needs it, behind a workflow that has not finished planning.
**Options:** proceed and coordinate: implement as planned and the second to merge re-runs the three commands above (recommended) · sequence after #379: implement Task 3 once it has merged · re-scope: drop the `codeo` template fixes from this issue.

**Answer:**
Proceed and coordinate with #379 (as recommended, matching #379's Q5) — edits don't collide, and whoever merges second resolves the embedded man page and manifest stamps mechanically via `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, and `bash scripts/containers.sh --force`.

### Q2 — #381 and #387 now overlap on the manifest and two more templates: proceed beside them, wait, or re-scope?

The overlap check, run before the hand-off, printed twelve lines, and this one question covers all of them. Against #381 (`fix/381-preserve-docker-desktop-cli-plugins`, kbajpai, at `implement`): `.devcontainer/codeo-serve.sh`, `glob:.devcontainer/codeo-serve.sh`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo-serve.sh`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo-serve.sh`. Against #387 (`fix/387-close-remaining-gaps-codeo-track`, kbajpai, at `qc`): `.devcontainer/codeo-track.sh`, `glob:.devcontainer/codeo-track.sh`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo-track.sh`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo-track.sh`. Neither was in flight with a footprint when the plan was written or when this round started.

**Why it matters:** all six workflows that touch the container templates (#367, #379, #381, #387 and this one) bump the same `templates/containers.manifest`, so the later merges each conflict there and in the stamp lines of the templates they share. Here that is `codeo-serve.sh` (with #381 and #367) and `codeo-track.sh` (with #387, whose branch is already at `qc`). The line edits do not collide on a text merge as far as the footprints show (this change edits `codeo-serve.sh` lines 260 and 447 and five places in `codeo-track.sh`), but whoever merges second must re-run `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force`. Waiting would hold a finished, reviewed branch behind workflows that may take days; re-scoping would drop the `codeo-serve.sh` and `codeo-track.sh` fixes from this issue and leave the shellcheck gate failing on them.
**Options:** proceed and coordinate, the second to merge re-runs the three commands above (recommended, as for #367 and #379) · sequence after #381 and #387 · re-scope.

**Answer:**
Proceed & Coordinate

## Notes

- Role check passed; lock verified; `sync-main.sh`: the branch already contains `origin/main`.

## Outcome

Round 1. Plan `docs/plans/2026-12-13-shellcheck-ci-macos-366.md`, 8 tasks, built through `superpowers:subagent-driven-development` on the `sonnet` subagent model (every implementer, reviewer and fix dispatch); each task had its own spec and quality review, all approved, and a whole-branch review said ready to merge with no critical or important findings.

**What was built**
- Task 1 (`8bcba73`): `tools/shellcheck.sh` (scope from `git ls-files` over eight roots; `--list`, `--pin`, `<file>...`), `.shellcheckrc` (`external-sources=true`, `disable=SC1007` with its reason), `tests/shellcheck.test.sh`.
- Task 2 (`63b8832`): the 18 warnings in `scripts/`, `tools/` and `lib/` fixed. `scope.sh` `skip_res` was a false positive (filled through a nameref), and `release.sh` `keep` is read by an EXIT trap, so both are an initialisation or an inline disable with the reason.
- Task 3 (`9a11d22`): the container-template warnings fixed in `templates/containers/.devcontainer/` and re-rendered; stamps and manifest updated. `codeo-track.sh` had four more discarded `read` fields than the plan listed; all five became `_`.
- Task 4 (`b218ef2`): the case `shipped_scripts_are_shellcheck_clean`, proved to fail by a temporary mutation of `lib/machine.sh`.
- Task 5 (`ead1e83`): the `shellcheck` job in `ci.yml` (0.11.0, SHA-256 checked) and `tests` now needs `[containers, shard, shellcheck]`; no new required check name.
- Task 6 (`0543eff`): the `macos` job (outside the aggregator, no `continue-on-error`) and `tests/mac-check.sh` (`/bin/bash -n` on four host scripts, then eleven suite patterns).
- Task 7 (`640e9c0`): `CONTRIBUTING.md` section `## Shellcheck and the macOS job` and `changelog.d/366.md`.
- Fix round (`aa3cdf0`): the full suite found two `producer | grep -q` pipelines in the new test that `tests/pipefail-safe.test.sh` rejects; rewritten as `grep -q … <(producer)`.

**Documentation pages changed:** `CONTRIBUTING.md` only, as planned. No wiki pages.

**Build result:** the configured `shell` suite's `build` is `true` and exits 0. `bash tools/shellcheck.sh` exits 0 over 75 files; `bash scripts/containers.sh --check` is green. Full `bash tests/run.sh`: run 1 failed only `pipefail-safe` (fixed in `aa3cdf0`); run 2, after the fix, failed one case, `fingerprint_bounds_the_walk_of_ignored_ignore_files` in `tests/wiki-fingerprint.test.sh`, an 8-second wall-clock assertion (`fast: want [yes] got [no]`). That file is untouched by this branch and passes 3 of 3 when run alone, so it is a timing flake under full-suite load; there is no green full-suite run on record from this round, and `/codeo:qc` runs the suites itself.

**Deviations from the plan:** none in scope. Two findings differed from the plan's table (above). `docs/plans/` file and `.codeo/` untouched by the tasks. The macOS job cannot run here; its first result is its run on the pull request. A suite that fails there for a reason outside this issue leaves `tests/mac-check.sh`'s list and is filed with `/codeo:issue`.

**Overlap:** #367 and #379 (plan Q8, implement Q1) and #381 and #387 (implement Q2) touch the `codeo`, `codeo-serve.sh` and `codeo-track.sh` templates and `templates/containers.manifest`; all four answers are proceed and coordinate. Whichever merges second re-runs `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force`.

**Deferred minors:** `codeo-track.sh:311` comment still names the removed `eff_status`; `codeo-track.sh`'s stamp went 10 to 14 from repeated `--stamp` runs; no retry on the shellcheck download; `flock` Homebrew formula unverified (guarded by `command -v`); the shebang regex also matches zsh and similar; no tests for the exit-2 paths; the ordering check in `tests/ci-workflow.test.sh` uses the first line naming each file.


### Round 2 — 2026-12-14

(send-back from close.md round 1)

`sync-main.sh` merged `origin/main` (b830b4c, the #387 credential-redaction fix) and stopped on three conflicts, all from that commit: `.devcontainer/codeo-track.sh`, `templates/containers/.devcontainer/codeo-track.sh` and `templates/containers.manifest`. Each conflict was only a stamp: `main` raised the `codeo-track.sh` stamp 11 → 12 and the manifest row, while this branch raised it to 14. Every other change to `codeo-track.sh` from both sides merged without a conflict.

How each was resolved: kept this branch's side of each conflicted hunk (the higher stamps, the host, pool and serve rows included), then ran `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` (restamped `codeo-track.sh` to 15, above `main`'s 12) and `bash scripts/containers.sh --force`. The merge is committed as fd55234.

Re-check of the files `main` changed that this branch also touched: `codeo-track.sh` (template and rendered copy) and the manifest. `bash -n` passes on both script copies; `bash tools/shellcheck.sh` exits 0; `bash scripts/containers.sh --check` exits 0; `tests/template-manifest.test.sh`, `tests/containers.test.sh`, `tests/shellcheck.test.sh`, `tests/ci-workflow.test.sh`, `tests/track.test.sh` and `tests/track-holder.test.sh` each end `all cases passed`. `overlap.sh 366` prints nothing. Build: the `shell` suite's build is `true`, exit 0.

No code change beyond the merge. QC's non-blocking findings F1-F5 from round 1 are not taken in this round: none was blocking, and the plan's scope is unchanged. They stay recorded in `qc.md`.

### Round 3 — 2026-12-14

(send-back from qc.md round 2)

`sync-main.sh`: the branch already contains `origin/main` (b830b4c); nothing to merge, so no `also changed on main:` lines.

F1 (blocking): checked against git before acting — `.devcontainer/codeo-track.sh` and `templates/containers/.devcontainer/codeo-track.sh` are 100755 on `origin/main` and in both parents of the merge commit fd55234, and were 100644 at HEAD; `git diff --summary origin/main HEAD` printed exactly those two mode changes. It holds. Fixed in 7e8a691: `git update-index --chmod=+x` on both paths. Afterwards `git diff --summary origin/main HEAD` prints no mode change, and `git ls-files -s` shows 100755 for both.

Checks: build (the `shell` suite's `build` is `true`) exit 0; `bash scripts/containers.sh --check` exit 0; `bash tools/shellcheck.sh` exit 0; `tests/template-manifest.test.sh`, `tests/containers.test.sh`, `tests/shellcheck.test.sh` and `tests/track.test.sh` each end `all cases passed`; `overlap.sh 366` prints nothing. The commit changes file modes only, so no stamp or manifest hash moves.

Not taken, all non-blocking and unchanged from `qc.md` round 2: F2 (`cmd-mode` needs `sha256sum`, shows only on the first macOS run), F3 (`codeo-track.sh` and `codeo-host.sh` outside the `/bin/bash -n` loop), F4 (stale `eff_status` comment, which needs a restamp and re-render), F5 (the `fail`-in-subshell test helper, `tools/shellcheck.sh` mode 100644 and its looser exit-code contract) and F6 (header wording). They stay recorded for the engineer; none changes what the pull request does.

### Round 4 — 2026-12-14

(send-back from qc.md round 3)

`sync-main.sh` merged `origin/main` (a970720, the #367 timeout-wrapper fix) and stopped on one conflict: `templates/containers.manifest`. `git merge-tree` listed no other conflicting file; the template bodies, the rendered `.devcontainer/` copies and the scripts `main` changed merged without conflict.

The finding (qc round 3 F2) held: `main` stamped `.devcontainer/codeo` 95 and `codeo-serve.sh` 53, the same numbers this branch used for its own edits to those two templates, with different contents on each side. Resolution: kept this branch's side of the conflicted hunk, then `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` (restamped `codeo` to 96 and `codeo-serve.sh` to 54, above `main`'s 95 and 53) and `bash scripts/containers.sh --force`. The merge is 0bd559e. The two `codeo-track.sh` copies are still 100755, and `git diff --summary origin/main HEAD` prints no mode change.

Checks: build (the `shell` suite's `build` is `true`) exit 0; `bash scripts/containers.sh --check` exit 0; `bash tools/shellcheck.sh` exit 0; `tests/template-manifest.test.sh`, `tests/containers.test.sh`, `tests/shellcheck.test.sh`, `tests/ci-workflow.test.sh`, `tests/track.test.sh` and `tests/serve-portable.test.sh` each end `all cases passed`; `overlap.sh 366` and `overlap.sh --outside 366` print nothing.

Not taken, all non-blocking and unchanged in `qc.md` round 2: F2-F6.

## Log

- 2026-12-13 — Q1 raised (overlap with #379) · cost: codeo 1.1.1 · 1m · sonnet-5-5 18k in + 932k cached / 3k out · time: model 0m07s · tools 0m25s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m32s · on linux-x86_64
- 2026-12-14 — built 8 tasks; Q2 raised (overlap with #381, #387) · cost: codeo 1.1.1 · 138m · sonnet-5-5 791k in + 26.1M cached / 124k out · time: model 98m33s · tools 10m12s · network 0m00s · engineer 29m20s · idle 0m00s · wall 138m05s · on linux-x86_64
- 2026-12-14 — Q2 answered; implemented plan docs/plans/2026-12-13-shellcheck-ci-macos-366.md (8 tasks, build ok) · cost: codeo 1.1.1 · 142m · sonnet-5-5 795k in + 27M cached / 127k out · time: model 98m50s · tools 10m33s · network 0m00s · engineer 32m53s · idle 0m00s · wall 142m16s · on linux-x86_64
- 2026-12-14 — round 2: merged origin/main, resolved 3 stamp conflicts, restamped codeo-track.sh to 15; build ok · cost: codeo 1.1.1 · 7m · sonnet-5-5 22k in + 1.6M cached / 5k out · time: model 0m39s · tools 6m34s · network 0m00s · engineer 0m00s · idle 0m00s · wall 7m13s · on linux-x86_64
- 2026-12-14 — round 3: restored exec bit on both codeo-track.sh copies (qc round 2 F1); build ok · cost: codeo 1.1.1 · 4m · sonnet-5-5 21k in + 839k cached / 3k out · time: model 0m24s · tools 3m48s · network 0m00s · engineer 0m00s · idle 0m00s · wall 4m12s · on linux-x86_64
- 2026-12-14 — round 4: merged origin/main (a970720), resolved the manifest, restamped codeo to 96 and codeo-serve.sh to 54; build ok · cost: codeo 1.1.1 · 6m · sonnet-5-5 47k in + 1.6M cached / 4k out · time: model 0m27s · tools 6m00s · network 0m00s · engineer 0m00s · idle 0m00s · wall 6m27s · on linux-x86_64
