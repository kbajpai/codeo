# Issue #366 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/366 |
| Branch | `feat/366-run-shellcheck-ci-add-macos` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

Round 4: clear — `main` (a970720) is merged, the manifest conflict is resolved and restamped, the full suite fails only the pre-existing `wiki-fingerprint` case, and the independent review found nothing blocking. Next is `/codeo:close`. Non-blocking N1-N5 are recorded in round 4.

## Questions

None.

## Notes

- Later work, no issue yet: `tests/wiki-fingerprint.test.sh` case `fingerprint_bounds_the_walk_of_ignored_ignore_files` (an 8-second wall-clock assertion) fails in full-suite runs here on `origin/main` as well as on this branch. `/codeo:issue` is refused in this checkout; file it with `/codeo:issue` in the home checkout.
- Later work, no issue yet, only if the first macOS run shows it: `tests/cmd-mode.test.sh` needs `sha256sum` (lines 127, 172, 186) and has no `shasum -a 256` fallback; a suite that fails on macOS for an outside reason leaves `tests/mac-check.sh`'s list and is filed (plan Q7).

## Outcome

### Round 1 — 2026-12-14

Graded base: 508162f19444ad90cccc09caeb9152d8c69843bd

Synced: `sync-main: the branch already contains origin/main`. Overlap check (`overlap.sh 366`): no lines, exit 0. Footprint check (`overlap.sh --outside 366`): no lines, exit 0.

**Scope.** `scope.sh origin/main HEAD` ended `suite.shell=true` (exit 0; it listed 16 changed paths as unclassified, all run by the `shell` suite). The `shell` suite is the only one.

**Build.** The `shell` suite's `build` is `true`; exit 0.

**Tests.**
- `bash tools/shellcheck.sh`: exit 0, no output, 75 files in scope (`--list`), `--pin` prints `0.11.0`.
- `bash scripts/containers.sh --check`: exit 0, every file `ok`.
- `bash tests/ci-workflow.test.sh`: `all cases passed`.
- `bash tests/run.sh` (full suite, serial): exit 1. The only failure is `wiki-fingerprint.test.sh`: `FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]` (1 case failed). The same command on `origin/main` in a scratch worktree, here, printed the identical failure and exit 1, so the failure is not from this change; the file is not in the diff.

| Criterion | Settled by | Verdict |
|---|---|---|
| `ci.yml` runs `shellcheck` on every pull request and push to `main`, and fails on warnings | `.github/workflows/ci.yml` triggers `pull_request` and `push: [main]` (lines 4-6) and has the `shellcheck` job running `bash tools/shellcheck.sh` (`--severity=warning`); `tests` `needs` it; `tests/ci-workflow.test.sh` cases `shellcheck_job_runs_the_pinned_release_with_a_checksum` and the two aggregator cases pass | met |
| Every script in the configured shellcheck scope passes cleanly | `bash tools/shellcheck.sh` exit 0 over 75 files; `tests/shellcheck.test.sh` case `shipped_scripts_are_shellcheck_clean` | met |
| `ci.yml` runs a `macos-latest` portability job that passes on `main` | the `macos` job exists (`runs-on: macos-latest`, not in `tests`' `needs`, no `continue-on-error`); `tests/mac-check.sh` passes on Linux; whether it passes on a Mac runner needs its first run | not yet checkable — the job's first result is its run on the pull request (see F1) |
| `bash tests/run.sh` passes and `bash scripts/containers.sh --check` is green | `--check` exit 0; `tests/run.sh` exit 1 on one case that also fails on `origin/main` here | not yet checkable — the one failing case is not this change's and fails on `origin/main` too; CI's own run settles it |

**Documentation.** `CONTRIBUTING.md` gained `## Shellcheck and the macOS job`; every claim in it was checked against `tools/shellcheck.sh`, `.shellcheckrc`, `tests/shellcheck.test.sh`, `ci.yml` and `tests/mac-check.sh` and holds, with the exit-code wording in F5. No issue numbers or history wording. The plan said no other page moves; nothing else describes a CI job. `changelog.d/366.md` has the entry.

**Review (independent, Claude on `opus`).** Ready to merge: with fixes. Its one Important finding is F1; the rest are minor.

**Findings**
- F1 — non-blocking, `/codeo:implement`'s. `tests/mac-check.sh:24` lists `cmd-mode`, and `tests/cmd-mode.test.sh` calls `sha256sum` at lines 127, 172 and 186 with no `shasum -a 256` fallback; the project treats `sha256sum` as absent on stock macOS. If the runner lacks it, the `macos` job fails on its first run. Not blocking because the plan's rule for this (Q7) is that a suite failing on macOS for an outside reason leaves the list and is filed, and nothing can prove it before the first run. Fix when it shows: add the fallback to the test, or drop `cmd-mode` from the list.
- F2 — non-blocking, `/codeo:implement`'s. `codeo-track.sh` and `codeo-host.sh` both say "Bash 3.2 and macOS portable" and this change edits both, but `tests/mac-check.sh` runs `/bin/bash -n` only on serve, pool, home-launch and container; add both to the loop and to the matching case in `tests/ci-workflow.test.sh`, and update CONTRIBUTING's "four host scripts".
- F3 — non-blocking, `/codeo:implement`'s. The comment at `codeo-track.sh:310-311` (template and rendered copy) still documents the removed `eff_status`; rewording needs another stamp bump and the `man-embed`, `--stamp`, `--force` sequence.
- F4 — non-blocking, `/codeo:implement`'s. `tests/shellcheck.test.sh:44-46`: `fail` runs inside `$(scope)`, so a failure is lost; if `--list` errored, `scope_leaves_out_tests_examples_and_non_shell_files` would still pass.
- F5 — non-blocking, `/codeo:implement`'s. `tools/shellcheck.sh` is committed as mode 100644 although its header shows direct invocations (`tools/changelog.sh` is 100755); the script also passes shellcheck's own exit codes 2 to 4 through, so the "0, 1, 2" contract in the header and in CONTRIBUTING is looser than stated. CI and the docs use `bash tools/shellcheck.sh`, which works.
- F6 — non-blocking, pre-existing, not this change's. The `wiki-fingerprint` timing case above fails on `origin/main` too; recorded under `## Notes`.

No blocking finding.

**Verdict: clear — forward to `/codeo:close`.**

### Round 2 — 2026-12-14

Graded base: b830b4c1800d52f5084a91e9234c1c07bca43238

Synced: `sync-main: the branch already contains origin/main` (the merge is fd55234, from implement round 2). Overlap check (`overlap.sh 366`): no lines, exit 0. Footprint check (`overlap.sh --outside 366`): no lines, exit 0.

**Scope.** `scope.sh origin/main HEAD` ended `suite.shell=true`, exit 0. **Build.** The `shell` suite's `build` is `true`; exit 0.

**Tests.**
- `bash tools/shellcheck.sh`: exit 0, no output. `bash scripts/containers.sh --check`: exit 0.
- `bash tests/run.sh` (full suite, serial): exit 1. The only failure is `wiki-fingerprint.test.sh`: `FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]` (1 case failed). Round 1 showed the identical failure and exit 1 on `origin/main` itself, and the file is not in the diff, so it is not from this change.
- The reviewer also ran `bash tests/shellcheck.test.sh` and `bash tests/ci-workflow.test.sh` (both `all cases passed`) and checked the pinned 0.11.0 tarball's SHA-256 against `ci.yml`.

| Criterion | Settled by | Verdict |
|---|---|---|
| `ci.yml` runs `shellcheck` on every pull request and push to `main`, and fails on warnings | the `shellcheck` job runs `bash tools/shellcheck.sh` (`--severity=warning`); `tests` needs it; `tests/ci-workflow.test.sh` cases pass | met |
| Every script in the configured shellcheck scope passes cleanly | `bash tools/shellcheck.sh` exit 0; `tests/shellcheck.test.sh` case `shipped_scripts_are_shellcheck_clean` | met |
| `ci.yml` runs a `macos-latest` portability job that passes on `main` | the `macos` job exists, outside `tests`' `needs`, no `continue-on-error`; no run exists on GitHub yet | not yet checkable — the job's first result is its run on the pull request (round 1 F1 still stands) |
| `bash tests/run.sh` passes and `bash scripts/containers.sh --check` is green | `--check` exit 0; `tests/run.sh` exit 1 on the one case that also fails on `origin/main` here | not yet checkable — CI's own run settles the one case that fails on `origin/main` too |

**Documentation.** `CONTRIBUTING.md`'s shellcheck section was re-read by the reviewer against the scripts and workflow and holds; nothing in this round changes a documented behaviour.

**Review (independent, Claude on `opus`).** Ready to merge: with fixes. It confirmed the merged `codeo-track.sh` keeps both `main`'s #387 changes and this branch's, that the template and rendered copies and the manifest agree, and found F1 below. I verified F1 with `git ls-tree`.

**Findings**
- F1 — blocking, `/codeo:implement`'s. The merge commit fd55234 dropped the executable bit on `codeo-track.sh`: `.devcontainer/codeo-track.sh` and `templates/containers/.devcontainer/codeo-track.sh` are 100755 on `origin/main` and in both parents of fd55234, and 100644 at HEAD (`git diff --summary origin/main HEAD` prints both mode changes). `containers.sh` renders with `chmod --reference`, so projects rendering the templates get a non-executable tracker, whose usage text documents running it directly. Restore the mode on both paths (`git update-index --chmod=+x`), then `bash scripts/containers.sh --check` must stay green.
- F2 — non-blocking, `/codeo:implement`'s, carried from round 1 F1. `tests/mac-check.sh` lists `cmd-mode`, and `tests/cmd-mode.test.sh` needs `sha256sum` with no `shasum -a 256` fallback; it fails only if the macOS runner lacks it, which the first PR run shows.
- F3 — non-blocking, `/codeo:implement`'s, carried from round 1 F2. `codeo-track.sh` and `codeo-host.sh` claim bash 3.2 portability but are not in `tests/mac-check.sh`'s `/bin/bash -n` loop.
- F4 — non-blocking, `/codeo:implement`'s, carried from round 1 F3. The comment at `codeo-track.sh:325-326` (template and rendered copy) still documents the removed `eff_status`.
- F5 — non-blocking, `/codeo:implement`'s, carried from round 1 F4 and F5. `tests/shellcheck.test.sh` calls `fail` inside `$(scope)`, so a failure is lost, and `tools/shellcheck.sh` is committed non-executable with a looser exit-code contract than documented.
- F6 — non-blocking, `/codeo:implement`'s, new. The header comment of `tools/shellcheck.sh` says it works from the repository root "so `.shellcheckrc` is found"; shellcheck finds the rc by searching up from each file's directory, so only the wording is off.
- F7 — non-blocking, pre-existing, not this change's. The `wiki-fingerprint` timing case; recorded under `## Notes`.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-14

`sync-main.sh --abort-on-conflict` exited 2 with `sync-main: conflict: templates/containers.manifest`; the merge was aborted and the tree is as before (`git status --porcelain` prints nothing). `main` moved from b830b4c to a970720 since round 2, by one commit, which is the only change on `main` to the conflicting file:

- `templates/containers.manifest` — a970720 fix: use timeout, then gtimeout, then no bound across the remaining timeout-guarded scripts (#367) (#422)

That commit raised the `.devcontainer/codeo` stamp 94 → 95 and the `.devcontainer/codeo-serve.sh` stamp 52 → 53, the same numbers this branch gave its own edits to those two templates (#367 is the overlap answered "proceed and coordinate" in `plan.md` Q8). Both sides now claim stamps 95 and 53 for different contents, so after the merge both templates need stamps above `main`'s, through `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force`, and `bash scripts/containers.sh --check` must pass. `git merge-tree` lists only the manifest as conflicting; the template bodies themselves merge.

The pass stopped here, at step 2: no build, suite or review ran on this round's tree.

| Criterion | Settled by | Verdict |
|---|---|---|
| `ci.yml` runs `shellcheck` on every pull request and push to `main`, and fails on warnings | — | not yet checkable — pass stopped at step 2 |
| Every script in the configured shellcheck scope passes cleanly | — | not yet checkable — pass stopped at step 2 |
| `ci.yml` runs a `macos-latest` portability job that passes on `main` | — | not yet checkable — pass stopped at step 2 |
| `bash tests/run.sh` passes and `bash scripts/containers.sh --check` is green | — | not yet checkable — pass stopped at step 2 |

**Findings**
- F1 (blocking in round 2) — fixed by 7e8a691: `git diff --summary origin/main...HEAD` prints no mode change; both `codeo-track.sh` copies are 100755.
- F2 — blocking, `/codeo:implement`'s. The branch conflicts with `main` (a970720, #367) in `templates/containers.manifest`, with the stamp collision on `codeo` (95) and `codeo-serve.sh` (53) described above. Merge `main`, restamp and re-render.
- Round 2's non-blocking F2–F6 are unchanged and still recorded there.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-14

Graded base: a970720664d327acd1c6b02f7ce3e0133ab62cfd

Synced: `sync-main: the branch already contains origin/main` (the merge is 0bd559e, from implement round 4, which resolved round 3's manifest conflict). Overlap check (`overlap.sh 366`): no lines, exit 0. Footprint check (`overlap.sh --outside 366`): no lines, exit 0. `git diff --summary origin/main...HEAD` prints no mode change; `git ls-files -s` shows both `codeo-track.sh` copies at 100755.

**Scope.** `scope.sh origin/main HEAD` ended `suite.shell=true`, exit 0. **Build.** The `shell` suite's `build` is `true`; exit 0.

**Tests.**
- `bash tools/shellcheck.sh`: exit 0, no output. `bash scripts/containers.sh --check`: exit 0.
- `bash tests/run.sh` (full suite, serial): exit 1. The only failure is `wiki-fingerprint.test.sh`: `FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]` (1 case failed). Rounds 1 and 2 recorded the identical failure, which also fails on `origin/main` itself, and the file is not in the diff.
- The reviewer also ran `bash tools/shellcheck.sh` (exit 0), `bash scripts/containers.sh --check`, `tests/shellcheck.test.sh` and `tests/ci-workflow.test.sh` (both `all cases passed`), and checked the pinned 0.11.0 tarball's SHA-256 against `ci.yml`.

| Criterion | Settled by | Verdict |
|---|---|---|
| `ci.yml` runs `shellcheck` on every pull request and push to `main`, and fails on warnings | the `shellcheck` job runs `bash tools/shellcheck.sh` (`--severity=warning`, pinned 0.11.0 with SHA-256); `tests` needs `[containers, shard, shellcheck]` and fails on any non-success; `tests/ci-workflow.test.sh` cases pass | met |
| Every script in the configured shellcheck scope passes cleanly | `bash tools/shellcheck.sh` exit 0 over the 75-file scope; `tests/shellcheck.test.sh` passes | met |
| `ci.yml` runs a `macos-latest` portability job that passes on `main` | the `macos` job exists, outside `tests`' `needs`, no `continue-on-error`; no run exists on GitHub yet | not yet checkable — the job's first result is its run on the pull request |
| `bash tests/run.sh` passes and `bash scripts/containers.sh --check` is green | `--check` exit 0; `tests/run.sh` exit 1 on the one case that also fails on `origin/main` here | not yet checkable — CI's own run settles the one case that fails on `origin/main` too |

**Documentation.** The reviewer read `CONTRIBUTING.md`'s shellcheck section against the scripts and workflow: it holds, apart from the exit-code wording in N4 below. `changelog.d/366.md` is accurate. Nothing in this round changes a documented behaviour.

**Review (independent, Claude on `opus`).** Ready to merge: with fixes (its one "important" item is the `cmd-mode` risk, N1, which only the first macOS run can settle; no critical item). It confirmed that the merge keeps both `main`'s #367 changes and this branch's in every template and rendered copy, that the stamps (codeo 96, codeo-serve.sh 54, codeo-host.sh 2, codeo-pool.sh 32, codeo-track.sh 15) are above `main`'s and agree with `templates/containers.manifest`, that file modes match `main`, that every renamed or removed variable in the 18 script fixes has no dangling read under `set -u`, and that the `tests` aggregator still fails on a skipped or cancelled `shellcheck` job.

**Findings**
- F1 (blocking in round 2) — fixed by 7e8a691: both `codeo-track.sh` copies are 100755 at HEAD.
- F2 (blocking in round 3) — fixed by the merge 0bd559e: the manifest conflict with a970720 is resolved, `codeo` is restamped 96 and `codeo-serve.sh` 54, and `bash scripts/containers.sh --check` passes.
- N1 — non-blocking, `/codeo:implement`'s, carried from round 2 F2. `tests/mac-check.sh` lists `cmd-mode`, and `tests/cmd-mode.test.sh` (lines 127, 172, 186) needs `sha256sum`, with only `mktemp tr sha256sum rm sed` linked into its restricted `PATH`; it fails only if the macOS runner lacks `sha256sum`, which the first PR run shows. If it fails: add `shasum -a 256` there or drop `cmd-mode` from the list.
- N2 — non-blocking, `/codeo:implement`'s, carried from round 2 F3. `codeo-track.sh` and `codeo-host.sh` claim bash 3.2 portability but are not in `tests/mac-check.sh`'s `/bin/bash -n` loop (`CONTRIBUTING.md` says "four host scripts").
- N3 — non-blocking, `/codeo:implement`'s, carried from round 2 F4. The comment at `codeo-track.sh:325-326` (template and rendered copy) still documents the removed `eff_status`.
- N4 — non-blocking, `/codeo:implement`'s, carried from round 2 F5 and F6. `tests/shellcheck.test.sh` (lines ~446-448) calls `fail` inside `$(scope)`, so a failure is lost to the subshell; `tools/shellcheck.sh` is committed 100644 although its header shows direct invocation; it passes shellcheck's own exit codes 2-4 through, so `CONTRIBUTING.md`'s "2 on a usage error or when shellcheck is not installed" is narrower than the behaviour; its header overstates "works at the repository root so `.shellcheckrc` is found".
- N5 — non-blocking, `/codeo:implement`'s, new. The shebang test in `tools/shellcheck.sh` (`^#!.*(bash|sh)`) also matches `zsh` and `fish`, and `tests/shellcheck.test.sh` copies the same regex, so it is not an independent check; no such file is in scope today.
- N6 — non-blocking, pre-existing, not this change's. The `wiki-fingerprint` timing case; recorded under `## Notes`.

No blocking finding is open. Environment: none configured.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-14 — graded round 1: clear · cost: codeo 1.1.1 · 54m · opus-5-5 394k in + 3.8M cached / 21k out · sonnet-5-5 40k in + 3M cached / 9k out · time: model 43m17s · tools 10m23s · network 0m00s · engineer 0m00s · idle 0m00s · wall 53m40s · on linux-x86_64
- 2026-12-14 — graded round 2: back to /codeo:implement (F1: merge dropped exec bit on codeo-track.sh) · cost: codeo 1.1.1 · 22m · opus-5-5 326k in + 3.3M cached / 17k out · sonnet-5-5 33k in + 1.8M cached / 5k out · time: model 12m56s · tools 1m16s · network 0m00s · engineer 8m04s · idle 0m00s · wall 22m16s · on linux-x86_64
- 2026-12-14 — round 3: stopped at step 2, conflict with main (a970720) in templates/containers.manifest; back to /codeo:implement · cost: codeo 1.1.1 · 1m · opus-5-5 293k in + 648k cached / 3k out · time: model 0m26s · tools 0m11s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m37s · on linux-x86_64
- 2026-12-14 — graded round 4: clear (merged tree at a970720; full suite fails only the pre-existing wiki-fingerprint case) · cost: codeo 1.1.1 · 22m · opus-5-5 137k in + 2.8M cached / 17k out · sonnet-5-5 172k in + 1.3M cached / 6k out · time: model 17m48s · tools 0m13s · network 0m00s · engineer 4m13s · idle 0m00s · wall 22m14s · on linux-x86_64
