# Issue #572 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/572 |
| Branch | `feat/572-mac-check-runs-no-codeo` |
| Updated | 2026-12-23 |

## Where this stands

Round 1. The plan is approved and saved; nothing is open. Next is `/codeo:implement`.

## Questions

### Q1 — May the Mac check require `flock` (`brew install flock`) on the Mac that runs it?

**Why it matters:** `.devcontainer/codeo` takes a lock with `flock` and has no fallback, and
`docs/home-checkout.md` already lists it as a Mac requirement. Stock macOS does not have it. Your
gate's Mac check is required, so once these suites are added a gate Mac without `flock` blocks
every merge. The CI `macos` job already installs it.
**Options:**
- Require it (recommended): the plan adds it to the Mac setup text in `docs/gate.md`, and you run
  `brew install flock` on `studio.lan` and on the Mac you test with, if it is not there.
- Do not require it: every case that reaches the lock is skipped with its reason when `flock` is
  absent. The branch lookup in `go` and `issue` then gets no Mac coverage on such a Mac.

**Answer:**
(given in conversation, 2026-12-23)
Require `flock` — document `brew install flock` in `docs/gate.md` (`studio.lan` already has `flock` installed, and CI `macos` installs it too).

### Q2 — Port the Linux-only test code so those cases run on a Mac, or skip them there?

**Why it matters:** this is most of the work. Beyond the harness fixes (which are needed either
way), the suites use GNU forms of `sed -i`, `stat -c`, `find -printf`, `script -c` and `timeout`,
about a dozen terminal cases among them. Some of these abort a whole file on a Mac.
**Options:**
- Port everything that can be ported, and skip with a written reason only what truly cannot run
  (recommended): more edits to the test files, full coverage on a Mac, which is what the issue is
  after.
- Port only what aborts a file, and skip the terminal cases and the other GNU-only cases on a Mac:
  a smaller change, but the spinner and prompt behaviour is never checked against BSD tools.

**Answer:**
(given in conversation, 2026-12-23)
Port everything that can be ported to BSD/macOS (including `sed`, `stat`, `find`, `shasum`, `script`, `gtimeout`, and `TMPDIR` symlink resolution), and skip with a written reason only what truly cannot run on macOS.

### Q3 — If a Mac run shows a real bug in `.devcontainer/codeo`, fix it here or file it?

**Why it matters:** nothing has run these suites on a Mac, and the files that abort early hide
later cases, so product bugs may surface only during `/codeo:implement`. The answer decides
whether the plan's footprint includes `.devcontainer/codeo` and the docs for it.
**Options:**
- Fix small ones here; file anything larger as its own issue and skip its case with that issue's
  number (recommended).
- Test files only: file every product bug and skip its case.

**Answer:**
(given in conversation, 2026-12-23)
Fix small bugs in `.devcontainer/codeo` here; file anything larger as its own issue and skip that case citing the issue number.

### Q4 — Overlap with #566

**Why it matters:** #566 (`feat/566-enforce-local-codeo-gate-results`, kbajpai, at plan) also changes `glob:docs/gate.md`, `glob:CONTRIBUTING.md` and `glob:changelog.d/566.md` (the last only through `changelog.d/**`; the files differ).
**Options:** proceed and coordinate · sequence after it · re-scope.

**Answer:**
(given in conversation, 2026-12-23)
Proceed and coordinate. "#571 is also editing `tests/codeo-command-go-done-serve.test.sh`, #568 touches `templates/containers/.devcontainer/codeo` and `tests/fixtures/codeo-command-lib.sh`, and #566 touches `docs/gate.md` (fine to proceed and coordinate)."

### Q5 — Overlap with #568

**Why it matters:** #568 (`feat/568-wire-single-engine-host-modes`, kbajpai, at plan) also changes `glob:.devcontainer/**`, `glob:changelog.d/568.md`, `glob:docs/**`, `glob:templates/containers.manifest`, `glob:templates/containers/**` and `glob:tests/**`; its plan edits the harness, the `codeo` template and several `codeo-command` suites.
**Options:** proceed and coordinate · sequence after it · re-scope.

**Answer:**
(given in conversation, 2026-12-23)
Proceed and coordinate. "#571 is also editing `tests/codeo-command-go-done-serve.test.sh`, #568 touches `templates/containers/.devcontainer/codeo` and `tests/fixtures/codeo-command-lib.sh`, and #566 touches `docs/gate.md` (fine to proceed and coordinate)."

### Q6 — Overlap with #571

**Why it matters:** #571 (`fix/571-timing-sensitive-codeo-go-tests`, kbajpai, at init, no footprint yet) rewrites the terminal cases in `tests/codeo-command-go-done-serve.test.sh`, including `go_pty_setup` and the TERM case that this plan also edits.
**Options:** proceed and coordinate · sequence after it · re-scope.

**Answer:**
(given in conversation, 2026-12-23)
Proceed and coordinate. "#571 is also editing `tests/codeo-command-go-done-serve.test.sh`, #568 touches `templates/containers/.devcontainer/codeo` and `tests/fixtures/codeo-command-lib.sh`, and #566 touches `docs/gate.md` (fine to proceed and coordinate)."

### Q7 — Overlap with #570

**Why it matters:** #570 (`fix/570-quiet-output-can-hide-real`, kbajpai, at plan) also changes `glob:templates/containers.manifest`; this change touches it only if a Mac run exposes a bug in `codeo`.
**Options:** proceed and coordinate · sequence after it · re-scope.

**Answer:**
(given in conversation, 2026-12-23)
Proceed and coordinate (chosen at the question prompt).

## Notes

- Found by reading, not yet run on a Mac:
  - `tests/fixtures/codeo-command-lib.sh` builds the tool directory from `/usr/bin` and `/bin`
    only, so on a Mac the cases would get bash 3.2, no `flock`, and no `sha256sum` or `shasum`.
  - `TMPDIR` on a Mac is a symlink, and several cases compare the unresolved path.
  - `tests/codeo-command-check.test.sh:29` uses `find -printf`; on a Mac its unchanged-file check
    would likely pass while checking nothing.
- Proof on a Mac: this session runs in a Linux container, so the plan will mark a task
  `Runs on: the engineer's host` for `bash tests/mac-check.sh`, and expect more than one round.
- Runtime, an estimate: the seven suites add about 300 Linux file-seconds, perhaps 2 to 4 minutes
  on the CI `macos` job (341-679 s today, against the project's 900 s bar).

## Outcome

**Plan:** `docs/plans/2026-12-23-mac-check-codeo-command-suites-572.md`, a scoped plan with no
reference doc. Approved by the engineer on 2026-12-23.

**Decisions.**
- `^codeo-command` joins the patterns in `tests/mac-check.sh`; the Mac that runs it needs `flock` (Q1).
- All GNU-only test code is ported; only what cannot run on macOS is skipped, with its reason (Q2).
- Small `codeo` bugs a Mac run exposes are fixed here, in
  `templates/containers/.devcontainer/codeo`; larger ones are filed and their case skipped (Q3).
- The portability scan in `tests/gnu-free.test.sh` covers the seven suites, so a new GNU-only call
  fails in Linux CI too.

**Rejected:** skipping the lock or terminal cases on a Mac; test-only changes that never touch
`codeo`; `/bin/bash -n` on `.devcontainer/codeo` (out of scope in the issue).

**Documentation:** `docs/gate.md` ("Setting up the Mac"), `CONTRIBUTING.md` ("Shellcheck and the
macOS job"), `changelog.d/572.md`.

**Still to happen on a Mac:** Task 10 runs on the engineer's host, likely more than once.

### Footprint

```
files:      tests/mac-check.sh, tests/codeo-command*.test.sh, tests/fixtures/codeo-command-lib.sh, tests/portable-helpers.sh, tests/gnu-free.test.sh, tests/ci-workflow.test.sh, templates/containers/.devcontainer/codeo, .devcontainer/codeo, templates/containers.manifest, docs/gate.md, CONTRIBUTING.md, changelog.d/**, docs/plans/2026-12-23-mac-check-codeo-command-suites-572.md
wiki:       none
exclusive:  none
sequenced:  beside #566 — glob:docs/gate.md, glob:CONTRIBUTING.md (Q4); beside #568 — glob:templates/containers/**, glob:tests/** (Q5); beside #571 — tests/codeo-command-go-done-serve.test.sh (Q6); beside #570 — glob:templates/containers.manifest (Q7)
```

## Log
- 2026-12-23 — Q1-Q3 raised · cost: codeo 1.7.0 · 5m · fable-5-2 86k in + 498k cached / 5k out · sonnet-5-6 372k in + 1.9M cached / 37k out ·  · time: model 4m32s · tools 0m04s · network 0m01s · engineer 0m00s · idle 0m00s · wall 4m37s · on linux-x86_64
- 2026-12-23 — planned: docs/plans/2026-12-23-mac-check-codeo-command-suites-572.md · cost: codeo 1.7.0 · 39m · fable-5-2 86k in + 498k cached / 5k out · sonnet-5-6 440k in + 4.2M cached / 65k out · time: model 7m24s · tools 0m15s · network 0m18s · engineer 30m59s · idle 0m00s · wall 38m56s · on linux-x86_64
