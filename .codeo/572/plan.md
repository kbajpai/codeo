# Issue #572 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/572 |
| Branch | `feat/572-mac-check-runs-no-codeo` |
| Updated | 2026-12-23 |

## Where this stands

Round 1. Exploration is done: adding the pattern to `tests/mac-check.sh` is one line, but the seven
`codeo-command` suites would fail on a Mac as written, mostly because of the shared test harness.
The plan is drafted once Q1-Q3 are answered.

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

### Q3 — If a Mac run shows a real bug in `.devcontainer/codeo`, fix it here or file it?

**Why it matters:** nothing has run these suites on a Mac, and the files that abort early hide
later cases, so product bugs may surface only during `/codeo:implement`. The answer decides
whether the plan's footprint includes `.devcontainer/codeo` and the docs for it.
**Options:**
- Fix small ones here; file anything larger as its own issue and skip its case with that issue's
  number (recommended).
- Test files only: file every product bug and skip its case.

**Answer:**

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

_Pending — written at the hand-off._

## Log
- 2026-12-23 — Q1-Q3 raised · cost: codeo 1.7.0 · 5m · fable-5-2 86k in + 498k cached / 5k out · sonnet-5-6 372k in + 1.9M cached / 37k out ·  · time: model 4m32s · tools 0m04s · network 0m01s · engineer 0m00s · idle 0m00s · wall 4m37s · on linux-x86_64
