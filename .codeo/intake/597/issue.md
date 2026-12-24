# Issue #597 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/597 |
| Branch | none |
| Updated | 2026-12-24 |

## Where this stands

Q1-Q4 answered. Two drafts are at the review gate: this one (first) and `new-cli-ux-plugin-scripts` (second). Filed as #597.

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
(a) keep the uncoloured spinner under `NO_COLOR` on a terminal, with no ANSI escapes.

### Q2 — When stderr is not a terminal, should the newly covered commands print plain step lines?

**Why it matters:** the request bans escape codes there but does not say whether new text appears.
`codeo go` and `codeo gate` already print plain lines. `doctor.sh`, `review.sh`, `wiki.sh`, `install.sh` and
`codeo-init.sh` print none, and skills, tests and scripts capture their stderr, sometimes merged with
stdout.
**Options:** (a) newly covered commands add nothing off a terminal unless `CODEO_PROGRESS=1`; `codeo go` and
`codeo gate` stay as they are (recommended) · (b) they print plain `[N/M]` lines by default.

**Answer:**
(a) newly covered commands stay quiet off a terminal unless `CODEO_PROGRESS=1`.

### Q3 — One issue, or two?

**Why it matters:** the request leaves "one PR or two" to `/codeo:plan`, but a workflow has one branch and
one pull request per issue, so two PRs means two issues. It covers about ten scripts. #593 (open, high
priority) also reworks `scripts/gate.sh`.
**Options:** (a) two issues: first the shared look, `codeo`, `codeo-container.sh`, `install.sh` and the
gate's visual alignment; then `codeo-init.sh`, `doctor.sh`, `review.sh`, `wiki.sh` and `tools/release.sh`,
depending on the first (recommended) · (b) one issue, one PR · (c) one issue, with the split left as an
open question for `/codeo:plan`.

**Answer:**
(a) two issues; the first notes coordination with #593 on `gate.sh`.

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
(a) correct the text; include the `codeo serve` fix; the existing spinners are upgraded, not added.

## Notes

- `scripts/gate.sh` already formats durations as `48s` / `1m 48s`; `codeo` and `codeo-container.sh` print
  raw seconds such as `(852s)`.
- The line numbers in the request have moved; the issue will name functions (`prog_*`, `cap_spin_*`,
  `gate_prog_*`) instead.
- `CODEO_PROGRESS=0` will be worded as hiding progress only, never results such as doctor's rows, `init:`
  lines or errors.
- Left for `/codeo:plan`, as the request asks: the spinner glyphs and the tick rate on macOS and Linux.
- `issue.priority` is on, so a priority is proposed with the draft. The repository has no Issue Types.

### Draft — first issue (label enhancement, priority: low)

    ### Description
    
    codeo reports progress through three separate spinner implementations: `prog_*` in `codeo`, `cap_spin_*` in `codeo-container.sh` and `gate_prog_*` in `scripts/gate.sh`. All tick once a second with an ASCII `-\|/` spinner, and they differ in colour and in how they show elapsed time (`codeo gate` prints `1m 48s`, the other two print raw seconds such as `(852s)`).
    
    Coverage is uneven:
    
    - `codeo-container.sh` shows a spinner for build, sidecars, clone, start and configure, without step numbers.
    - `codeo update`, `codeo list` and `codeo rm` show a transient spinner for some waits.
    - `codeo serve` starts its spinner and clears it before the work runs, so nothing is seen.
    - `install.sh` shows no live progress.
    
    ### Motivation / Context
    
    On a slow command it is hard to tell what is running, how far along it is, whether it is stuck and what to do next.
    
    This is the first of two issues. It sets the shared look and applies it to the host commands and the gate. The second extends it to the remaining plugin scripts. #593 also changes `scripts/gate.sh`, so the two need coordinating.
    
    ### Key Requirements
    
    - One smooth animated UTF-8 spinner (a rotating square such as `◰ ◳ ◲ ◱`, or similar) ticking about every 100–150 ms where `sleep` accepts fractions. It falls back to a 1 s tick without fractions, and to ASCII `-\|/` on non-UTF-8 or dumb terminals.
    - A plain-bash UI helper in `lib/ui.sh` for plugin scripts, with matching bash 3.2-safe helpers in the standalone `install.sh`, `codeo-container.sh` and `codeo`: the same symbols (`✓` pass, `✗` fail, `!` warning or to-do, cyan spinner) and elapsed times (`45s`, `1m 48s`, `12m 05s`).
    - The cursor is hidden while a spinner runs and restored on normal exit, `SIGINT` and `SIGTERM`, with no leftover process or half-drawn line.
    - Multi-step commands show `[step/total]` with a one-line plain-English description, and settle each step with its outcome and elapsed time.
    - Applies to `install.sh`, `codeo-container.sh` (`home` and `issue`), `codeo update`, `codeo rm`, `codeo serve` (`install`, `add`, `check`) and `codeo list` when it probes pool hosts. `codeo go` and `codeo done` take the new look.
    - `codeo serve` progress stays visible while the work runs.
    - `codeo gate` keeps its live test counts, failure notices and non-terminal heartbeats; only its spinner, symbols and durations are aligned.
    - On a terminal, a multi-step command ends with a line on stderr giving total time and the next command where there is one (for example `Done in 1m 12s · Next: codeo shell <number>`). On failure, the active step settles with `✗`, followed by the short cause and any recovery command.
    - All progress goes to stderr. stdout output, exit codes and existing options such as `codeo update --quiet` and `--color` behave as before.
    - With `NO_COLOR` on a terminal the spinner stays, uncoloured and with no ANSI escape codes; carriage returns are allowed there.
    - When stderr is not a terminal there are no escape codes or carriage returns. Progress that is new with this issue prints only with `CODEO_PROGRESS=1`; lines printed today (such as those from `codeo go` and `codeo gate`) stay.
    - `CODEO_PROGRESS=0` hides progress only, never results or errors. `CODEO_VERBOSE=1` still streams raw output.
    - Committed scripts stay plain bash with no Python or Node dependency; host scripts stay bash 3.2-compatible.
    
    ### Acceptance Criteria
    
    - [ ] On a UTF-8 terminal, each slow step in the commands listed above shows the animated spinner, a description and the elapsed time, and settles to `✓` or `✗`.
    - [ ] On a non-UTF-8 or dumb terminal, the spinner is ASCII.
    - [ ] Multi-step commands among them show `[step/total]` and end with a total time and, where there is one, the next command.
    - [ ] `codeo serve install`, `add` and `check` show progress for as long as the work runs.
    - [ ] Elapsed times of a minute or more read as minutes and seconds in every command listed, including `codeo gate`.
    - [ ] With `NO_COLOR=1` on a terminal, output has no ANSI escape codes and the spinner still moves.
    - [ ] With stderr not a terminal, output has no ANSI escape codes or carriage returns, and the newly covered commands add no lines unless `CODEO_PROGRESS=1`.
    - [ ] With `CODEO_PROGRESS=0`, no progress is printed.
    - [ ] After `SIGINT` or `SIGTERM` during a spinner, the cursor is visible and no spinner process remains.
    - [ ] stdout and exit codes are unchanged.
    - [ ] Tests cover spinner frames and cleanup on a terminal, non-terminal output, `NO_COLOR`, `CODEO_PROGRESS=0`, duration formatting and unchanged stdout.
    - [ ] Affected docs are updated (`docs/gate.md`, `.devcontainer/README.md`, the `codeo.1` man page, re-embedded and re-stamped as needed).
    - [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh` and `bash tests/run.sh` pass.
    
    ### Out of Scope
    
    - `scripts/codeo-init.sh`, `scripts/doctor.sh`, `scripts/review.sh`, `scripts/wiki.sh` and `tools/release.sh` (the second issue).
    - A full-screen TUI (ncurses, dialog, gum) or any non-bash runtime dependency.
    - Interactive sessions (`codeo shell`, `codeo open`) and workflow skill prose.
    
    Open for `/codeo:plan`: the exact spinner glyphs (rotating square or braille) and the tick rate on macOS and Linux.
    
    ### Reference
    
    - Builds on #523, #556, #573, #578. Coordinate with #593.
    - `templates/containers/.devcontainer/codeo` (`prog_*`), `templates/containers/.devcontainer/codeo-container.sh` (`cap_spin_*`), `scripts/gate.sh` (`gate_prog_*`), `install.sh`

## Outcome

Filed as #597 with labels enhancement and priority: low, approved by the engineer.

## Log

- 2026-12-24 — Q1-Q4 raised · cost: codeo 1.7.0 · 1m · opus-5-6 92k in + 406k cached / 7k out
- 2026-12-24 — Q1-Q4 answered, two drafts presented
- 2026-12-24 — filed as #597
