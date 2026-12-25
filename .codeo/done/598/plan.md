# Plan — Issue #598

## Outcome

Approved plan saved at `docs/plans/598-script-progress-ui.md` (autonomous `/goal` execution).
All 5 scripts source `lib/ui.sh`, show live animated progress with `[step/total]`, `✓`/`✗`, elapsed time, cursor/signal cleanup, and TTY `Done in ...` summaries on stderr during slow work, and emit zero extra lines on plain non-TTY stderr (`CODEO_PROGRESS` unset) while keeping stdout and exit codes unchanged.
