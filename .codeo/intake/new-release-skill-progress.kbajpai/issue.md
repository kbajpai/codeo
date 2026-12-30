# Issue (new) — issue

| | |
|---|---|
| Issue | not filed yet |
| Updated | 2026-12-30 |

## Where this stands

Request, in the engineer's words: "codeo:release does not shows progress; can we create an issue for that?"

`/codeo:release` runs `scripts/release.sh`, which has numbered progress steps (`[1/N] preflight` and so on), but the engineer sees none of them when the skill runs it. Reproduced and located; the draft waits on Q1-Q3.

## Questions

### Q1 — Where did you see no progress: in the `/codeo:release` skill, or in `codeo release` on a host terminal?

**Why it matters:** they are two different gaps. In the skill, all step lines are silent. On a terminal the steps do show, but the gate step's output is piped, so it has no live spinner or counts, only plain periodic lines. The answer decides whether the issue covers one or both.
**Options:** the skill only (recommended) · the host terminal only · both.

**Answer:**
`codeo release` on a host terminal. "It has been stuck for more that 15 minutes".

### Q2 — What should count as fixed in the skill?

**Why it matters:** it becomes the acceptance criteria. Claude Code may not display a command's output until it ends, so "the script prints step lines" and "the engineer sees each step while it runs" are different promises.
**Options:** the engineer sees each step start and finish, with elapsed time, while the release is still running, including the gate step (recommended) · the step lines only need to be in the output at the end.

**Answer:**
Each step's start and finish seen live, with elapsed time, including the gate.

### Q3 — Only `/codeo:release`, or every skill that runs a slow script?

**Why it matters:** `/codeo:doctor` and others also call scripts whose progress is silent off a terminal. A wider issue is larger and touches many skills.
**Options:** `/codeo:release` only, others as a follow-up (recommended) · all skills with slow scripts.

**Answer:**
The release flow only; other skills as a follow-up.

### Q4 — What did the stuck run last show, and what was it running?

**Why it matters:** decides whether the issue is only missing progress or also a hang with a cause to fix.
**Options:** paste the last lines of the terminal, the process list and the step logs.

**Answer:**
Pasted from the host: `release.sh v1.14.0 --dry-run`, at step 5, running `tests/run.sh`; `tests/init.test.sh` for 33m, in `codeo-init.sh` then `doctor.sh`.

### Q5 — What is the hung `doctor.sh` waiting on, and is the hang its own issue?

**Why it matters:** the process list was cut off above the blocked command. A hang and missing progress have different acceptance criteria.
**Options:** two issues, progress here and the hang separately (recommended) · one issue for both.

**Answer:**

## Notes

- `--dry-run` with no open PR runs containers check, shellcheck and `tests/run.sh` directly on the host, not through `codeo gate`. It stops the spinner and leaves `CODEO_TEST_PROGRESS` unset, so `run.sh` prints nothing for passing files.
- `tests/run.sh` has no per-file timeout (the `180` in the process list is the file count), so one hung file blocks the release indefinitely.

- 2026-12-30T02:21Z, read from GitHub during the stuck run: no open release PR and no `release/*` or `chore/pin-sha-*` branch on origin; latest release v1.13.2. So that run had not pushed, and the gate had not started.
- `release.sh` sends the output of pins (`pins.log`), docs check (`docs.log`) and prepare (`prepare.log`) to files under `${TMPDIR:-/tmp}/codeo-release-run.*`, so a slow or blocked command there shows nothing of its own.

Evidence, at main abf0ea5e:

- `lib/ui.sh` `ui_step_start` / `ui_step_done` print nothing when stderr is not a terminal and `CODEO_PROGRESS` is unset. Confirmed by running one step three ways: no output off a terminal, two plain lines with `CODEO_PROGRESS=1`, a spinner on a terminal.
- That silence is deliberate: #598 required no added lines off a terminal unless `CODEO_PROGRESS=1`.
- `skills/release/SKILL.md` steps 1 and 4 run `release.sh` without `CODEO_PROGRESS=1`, and say nothing about running it in the background or relaying progress. #598 put skill prose out of scope; #608 added the skill later.
- Step 4 (`--prepare-only`) includes full `codeo gate` validation. The Bash tool's maximum is 600 s in the foreground, so a long gate could outlast it. Not measured.
- `release.sh` pipes `gate.sh` through `tee`, so the gate never sees a terminal and falls back to plain heartbeats (every 30 s by default).
- No live release was run; the behaviour above comes from the shared library and from reading the code.
- Duplicates searched: #597, #598, #608 and #523 are related and closed. None covers this.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-30 — Q1-Q3 raised · cost: codeo 1.13.2 · 1m · opus-5-6 123k in + 497k cached / 5k out
- 2026-12-30 — Q1-Q3 answered, Q4 raised · cost: codeo 1.13.2 · 8m · opus-5-6 124k in + 639k cached / 5k out · sonnet-5-6 139k in + 466k cached / 4k out
- 2026-12-30 — Q4 answered, Q5 raised · cost: codeo 1.13.2 · 10m · opus-5-6 124k in + 639k cached / 5k out · sonnet-5-6 157k in + 950k cached / 9k out
