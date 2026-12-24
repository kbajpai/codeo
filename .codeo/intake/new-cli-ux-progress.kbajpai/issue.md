# Issue draft — issue

| | |
|---|---|
| Issue | not filed yet |
| Branch | none |
| Updated | 2026-12-24 |

## Where this stands

**Problem as understood.** codeo's commands report progress through three separate spinner
implementations (`codeo`, `codeo-container.sh`, `scripts/gate.sh`) that tick once a second and differ in
colour and duration format. The installer, project init, doctor, the review and wiki runs and the
release tool show no live progress at all, and few multi-step commands say which step they are on or
what to run next. The request is one consistent look, live feedback on every slow command, and no
change to stdout or exit codes.

No duplicate found: #523, #556, #573 and #578 are closed and this builds on them. Q1-Q4 are open; the
issue is drafted once they are answered.

## Questions

### Q1 — Under `NO_COLOR` on a terminal, keep an uncoloured spinner or show no animation?

**Why it matters:** the request says `NO_COLOR` means zero ANSI codes *and* zero carriage returns. An
in-place spinner needs a carriage return, and today all three implementations keep an uncoloured spinner
under `NO_COLOR` using one. As written, the criterion removes that spinner for `NO_COLOR` users.
**Options:** (a) keep the spinner, uncoloured: no ANSI codes, so no cursor hiding either, but carriage
returns allowed on a terminal (recommended, today's behaviour) · (b) no animation: plain step lines only,
as the request is worded.
Non-terminal output has neither codes nor carriage returns in both options.

**Answer:**

### Q2 — When stderr is not a terminal, should the newly covered commands print plain step lines?

**Why it matters:** the request bans escape codes there but does not say whether new text appears.
`codeo go` and `codeo gate` already print plain lines. `doctor.sh`, `review.sh`, `wiki.sh`, `install.sh` and
`codeo-init.sh` print none, and skills, tests and scripts capture their stderr, sometimes merged with
stdout.
**Options:** (a) newly covered commands add nothing off a terminal unless `CODEO_PROGRESS=1`; `codeo go` and
`codeo gate` stay as they are (recommended) · (b) they print plain `[N/M]` lines by default.

**Answer:**

### Q3 — One issue, or two?

**Why it matters:** the request leaves "one PR or two" to `/codeo:plan`, but a workflow has one branch and
one pull request per issue, so two PRs means two issues. It covers about ten scripts. #593 (open, high
priority) also reworks `scripts/gate.sh`.
**Options:** (a) two issues: first the shared look, `codeo`, `codeo-container.sh`, `install.sh` and the
gate's visual alignment; then `codeo-init.sh`, `doctor.sh`, `review.sh`, `wiki.sh` and `tools/release.sh`,
depending on the first (recommended) · (b) one issue, one PR · (c) one issue, with the split left as an
open question for `/codeo:plan`.

**Answer:**

### Q4 — Correct the list of "silent" commands to match current `main`?

**Why it matters:** the request says these have no spinner, but on `main` at 50d22f51:

- `codeo-container.sh` already spins on build, sidecars, clone, start and configure (#573).
- `codeo update`, `codeo list` and `codeo rm` already show transient spinners for some waits.
- `codeo serve` starts its spinner and clears it on the next line, before the work runs, so nothing is seen.
- `install.sh`, `codeo-init.sh`, `doctor.sh`, `review.sh`, `wiki.sh` and `tools/release.sh` have none.

**Options:** (a) yes: the first two groups need only the new look, step numbers and summaries, `serve` is
described as a defect, and the last group needs progress added (recommended) · (b) no, something is still
silent for you in the first two groups: say which command and when.

**Answer:**

## Notes

- `scripts/gate.sh` already formats durations as `48s` / `1m 48s`; `codeo` and `codeo-container.sh` print
  raw seconds such as `(852s)`.
- The line numbers in the request have moved; the issue will name functions (`prog_*`, `cap_spin_*`,
  `gate_prog_*`) instead.
- `CODEO_PROGRESS=0` will be worded as hiding progress only, never results such as doctor's rows, `init:`
  lines or errors.
- Left for `/codeo:plan`, as the request asks: the spinner glyphs and the tick rate on macOS and Linux.
- `issue.priority` is on, so a priority is proposed with the draft. The repository has no Issue Types.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-24 — Q1-Q4 raised · cost: codeo 1.7.0 · 1m · opus-5-6 92k in + 406k cached / 7k out
