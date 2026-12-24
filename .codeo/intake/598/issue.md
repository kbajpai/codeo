# Issue #598 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/598 |
| Branch | none |
| Updated | 2026-12-24 |

## Where this stands

Second of two issues split from `new-cli-ux-progress.kbajpai` (its Q3). Filed as #598.

## Questions

## Notes

### Draft — second issue (label enhancement, priority: low)

    ### Description
    
    `scripts/codeo-init.sh`, `scripts/doctor.sh`, `scripts/review.sh`, `scripts/wiki.sh` and `tools/release.sh` show no live progress. Project init, doctor's network and SSH probes, an `agy` or `claude -p` run and a release can each sit silent while they work.
    
    ### Motivation / Context
    
    The user cannot tell a slow run from a stuck one. This is the second of two issues: it depends on #<FIRST>, which creates the shared UI helper and sets the look.
    
    ### Key Requirements
    
    - Use the shared helper, spinner, symbols and duration format from #<FIRST>.
    - Live progress while slow work runs: the steps of `codeo-init.sh`; doctor's network and SSH probes; the model run in `review.sh` and `wiki.sh`; `release.sh prepare` and `publish`.
    - Multi-step commands show `[step/total]` with a one-line description, and on a terminal end with total time and the next command where there is one. A failure settles the step with `✗`, the short cause and any recovery command.
    - The terminal behaviour of #<FIRST> applies: `NO_COLOR`, `CODEO_PROGRESS=0`, cursor and process cleanup on `SIGINT` and `SIGTERM`.
    - When stderr is not a terminal, these scripts add no progress lines unless `CODEO_PROGRESS=1`, because skills, tests and scripts capture their output.
    - Progress goes to stderr. stdout output (doctor's rows, `init:` lines, review findings) and exit codes are unchanged.
    
    ### Acceptance Criteria
    
    - [ ] On a terminal, each of the five scripts shows a spinner with a description and elapsed time during its slow work, settling to `✓` or `✗`.
    - [ ] Multi-step runs show `[step/total]` and end with a total time and, where there is one, the next command.
    - [ ] With stderr not a terminal and `CODEO_PROGRESS` unset, their output is the same as before.
    - [ ] `NO_COLOR=1`, `CODEO_PROGRESS=0`, `SIGINT` and `SIGTERM` behave as in #<FIRST>.
    - [ ] stdout and exit codes are unchanged.
    - [ ] Tests cover the above, affected docs are updated, and `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh` and `bash tests/run.sh` pass.
    
    ### Out of Scope
    
    - The host commands and `codeo gate` (#<FIRST>).
    - A full-screen TUI or any non-bash runtime dependency.
    - Workflow skill prose.
    
    ### Reference
    
    - Depends on #<FIRST>. Builds on #523 and #578.
    - `scripts/codeo-init.sh`, `scripts/doctor.sh`, `scripts/review.sh`, `scripts/wiki.sh`, `tools/release.sh`

## Outcome

Filed as #598 with labels enhancement and priority: low, approved by the engineer.

## Log

- 2026-12-24 — draft split from the first issue and presented
- 2026-12-24 — filed as #598
