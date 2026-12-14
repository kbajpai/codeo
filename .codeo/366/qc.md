# Issue #366 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/366 |
| Branch | `feat/366-run-shellcheck-ci-add-macos` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

Round 1 graded: clear, forward to `/codeo:close`. No blocking finding. One acceptance criterion (the macOS job passing) can only be checked by its first run on the pull request, and one test case fails in this environment on `origin/main` too.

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

## Log

- 2026-12-14 — graded round 1: clear · cost: codeo 1.1.1 · 54m · opus-5-5 394k in + 3.8M cached / 21k out · sonnet-5-5 40k in + 3M cached / 9k out · time: model 43m17s · tools 10m23s · network 0m00s · engineer 0m00s · idle 0m00s · wall 53m40s · on linux-x86_64
