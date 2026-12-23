# Issue — draft (`new-mac-check-gnu-free-followups.kbajpai`)

| | |
|---|---|
| Issue | _not yet filed_ |
| Branch | _none — intake only_ |
| Owner | kbajpai |
| Updated | 2026-12-23 |

## Where this stands

Drafted from `/codeo:triage` run 3 (`Q3`, `Q4` from `#572`). At the Step 6 review gate awaiting explicit approval from the engineer before filing on GitHub.

**Restated problem.** Two follow-up gaps remain from `#572` (`tests/mac-check.sh` running the `codeo-command` test suites): (1) `tests/gnu-free.test.sh` misses `script -q -c`, `script --command`, `stat --format`, and `stat --printf` (and skips the entire `bsd_re` check on any line holding `stat -f`), and hard-codes the seven `codeo-command*` suites while `tests/mac-check.sh` matches `^codeo-command` dynamically; and (2) `tests/mac-check.sh` exits 1 when `flock` is absent while `scripts/gate-mac.sh` only checks `bash 4.3+` and `git` for exit 3 (infrastructure), so a gate Mac missing `flock` fails and unqueues the PR instead of exiting 4 (`EX_INFRA`).

**Verified:**
- `tests/gnu-free.test.sh:34-37,89`: `macos_tests` hard-codes the 7 `codeo-command*` names; `bsd_re` omits `script -q -c`, `script --command`, `stat --format`, `stat --printf`; line 89 gates all of `bsd_re` on `$line != *'stat -f'*`.
- `tests/mac-check.sh:15-18,34`: exits 1 when `flock` is missing; selects `^codeo-command`.
- `scripts/gate-mac.sh:29-37,91`: checks `bash 4.3+` and `git` (exit 3 = infrastructure), and maps exit 3 from `tests/mac-check.sh` to 1.
- Searched issues (`gnu-free`, `flock`): no open duplicate.

## Questions

None — scope settled by `#572` QC findings F2, F8, F9 and triage run 3 (`Q3`, `Q4`). Implementation choices (dynamic discovery vs coverage guard, unconditional vs conditional `flock` check in `gate-mac.sh`) are recorded under `### Open Questions` for `/codeo:plan`.

## Draft

- **Title:** `Harden gnu-free.test.sh macOS coverage and classify missing flock as infrastructure in gate-mac.sh (#572 follow-ups)`
- **Issue Type:** _none (user-owned repository has no Issue Types)_
- **Labels:** `bug`, `priority: medium`
- **Priority rubric reason:** `priority: medium` — "worth doing; there is a workaround, or the effect is limited, and the default when neither `blocker`, `high` nor `low` fits" (`studio.lan` already has `flock`, and the Mac gate catches GNU regressions even if `gnu-free.test.sh` misses a variant).

### Description

Two follow-up gaps left by #572 (`tests/mac-check.sh` running the `codeo-command` test suites):

1. **`tests/gnu-free.test.sh` misses BSD-unsafe `script`/`stat` forms and hard-codes the `codeo-command` suites:**
   - `bsd_re` (`tests/gnu-free.test.sh:37`) only matches `stat ... -c`, `find ... -printf`, and `script -<flags>c`. It misses `script -q -c` (separate flag before `-c`), `script --command`, `stat --format`, and `stat --printf`. In addition, the scan condition at `tests/gnu-free.test.sh:89` (`[[ $line =~ $bsd_re && $line != *'stat -f'* ]]`) skips the entire `bsd_re` check on any line containing `stat -f`, even if the same line also uses `find -printf` or `script -c`.
   - `macos_tests` (`tests/gnu-free.test.sh:34-35`) lists the seven `codeo-command*` suites by hand, whereas `tests/mac-check.sh:34` selects `^codeo-command` dynamically. Any newly added `tests/codeo-command-*.test.sh` suite runs on macOS without being covered by `gnu-free.test.sh`.
2. **Missing `flock` on the gate Mac is reported as a PR failure instead of infrastructure:**
   - `tests/mac-check.sh:15-18` checks for `flock` and exits 1 when it is absent.
   - `scripts/gate-mac.sh` checks host prerequisites (`bash 4.3+` at line 29, `git` at line 34) and exits 3 (`infra` in `scripts/gate.sh`), while intentionally mapping exit 3 from `tests/mac-check.sh` to 1 (line 91) so a PR cannot forge an infrastructure exit. Because `flock` is only checked inside `tests/mac-check.sh`, a gate Mac missing `flock` causes `codeo gate` to fail and unqueue the pull request instead of exiting 4 (`EX_INFRA`) and retrying once the Mac is fixed.

### Motivation / Context

#572 added the `codeo-command` suites to the Mac gate and extended `tests/gnu-free.test.sh` to catch BSD incompatibilities on Linux CI first. Closing these two gaps keeps future GNU-only flags and new `codeo-command` suites from slipping past Linux CI, and stops a missing host dependency on a gate Mac from blaming pull requests.

### Key Requirements

- **Complete `bsd_re` scanning (`tests/gnu-free.test.sh`):** Detect `script -q -c` (and any preceding short flags before `-c`), `script --command`, `stat --format`, and `stat --printf` in addition to the existing forms. Ensure an allowed `stat -f` fallback on a line does not suppress `find -printf` or `script` checks on that same line. Add self-test cases in `tests/gnu-free.test.sh` covering each new form.
- **Keep `macos_tests` in sync with `tests/mac-check.sh` (`tests/gnu-free.test.sh`):** Ensure every `tests/codeo-command*.test.sh` file selected by `tests/mac-check.sh` is scanned automatically (or guarded by a failing test when a new `codeo-command*.test.sh` is added without being scanned).
- **Classify missing `flock` on the gate Mac as infrastructure (`scripts/gate-mac.sh` / `tests/mac-check.sh`):** When a gate Mac lacks `flock`, `codeo gate` must treat it as an infrastructure failure (exit 4, PR label kept, not blamed on the PR) rather than a test failure, while preserving the rule that a PR's own `tests/mac-check.sh` cannot forge exit 3 and preserving standalone `bash tests/mac-check.sh` reporting a missing `flock` clearly.

### Acceptance Criteria

- [ ] `tests/gnu-free.test.sh` catches `script -q -c`, `script --command`, `stat --format`, and `stat --printf` (verified by self-tests in `tests/gnu-free.test.sh`), and a line containing `stat -f` alongside `find -printf` or `script -c` is still flagged.
- [ ] Adding a new `tests/codeo-command-*.test.sh` file is automatically scanned by `tests/gnu-free.test.sh` (or fails a coverage case in `tests/gnu-free.test.sh` / `tests/ci-workflow.test.sh`), so no `codeo-command` suite can run in `mac-check.sh` without being scanned.
- [ ] Running `scripts/gate-mac.sh` on a host without `flock` exits 3 (infrastructure) with a clear message naming `brew install flock`, so `codeo gate` exits 4 without failing or unqueueing the PR; standalone `bash tests/mac-check.sh` still reports missing `flock` cleanly; covered by tests in `tests/gate*.test.sh`.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Replacing `flock` in `.devcontainer/codeo` or making `flock` optional on macOS.
- Updating `CONTRIBUTING.md` timings or minor doc/comment polish from #572 (dismissed in triage).
- Fixing BSD `script` EOF timing in `go_pty_setup` (tracked in #571).

### Open Questions

For `/codeo:plan`:
- Should `tests/gnu-free.test.sh` discover `tests/codeo-command*.test.sh` dynamically at scan time, or keep an explicit list guarded by a test comparing against `tests/mac-check.sh`'s `^codeo-command` match?
- Should `scripts/gate-mac.sh` check `flock` unconditionally (since `codeo`'s `mac-check.sh` requires it) or only when the repo uses `flock`? Note that `gate-mac.sh` is shipped by `codeo` for this repository's Mac gate.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- #572 (`qc.md` findings F2, F8, F9).
- `tests/gnu-free.test.sh`: `macos_tests` (lines 34–35), `bsd_re` (line 37), scan loop (lines 86–92).
- `tests/mac-check.sh`: `flock` check (lines 15–18), `patterns` (line 34).
- `scripts/gate-mac.sh`: prerequisite checks (lines 29–37), exit-code mapping (line 91).

## Notes

- Engine cue: none typed; `CODEO_REVIEW_DEFAULT` unset → no agy review.

## Outcome

_Pending — at the review gate._

## Log

- 2026-12-23 — drafted from triage run 3 (Q3, Q4), at the review gate
