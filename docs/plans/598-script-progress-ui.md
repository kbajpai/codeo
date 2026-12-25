# Plan: Live Progress in `init`, `doctor`, `review`, `wiki`, and `release` Scripts (#598)

## Overview

Wire the shared `lib/ui.sh` helper introduced by #597 into `scripts/codeo-init.sh`, `scripts/doctor.sh`, `scripts/review.sh`, `scripts/wiki.sh`, and `tools/release.sh`.

## Design Invariants

- **Stderr only; stdout & exit codes unchanged:** all progress output goes to stderr via `lib/ui.sh`. Every existing stdout contract (`init:` lines, doctor rows/table, review JSON, wiki stdout, `release:` lines) and exit code is preserved verbatim.
- **Zero noise on plain non-TTY stderr:** when stderr is not a terminal and `CODEO_PROGRESS` is unset, none of the five scripts emit progress lines (`announce=0`), keeping captured output for skills, pipelines, and tests unchanged.
- **Full #597 terminal behavior:** UTF-8 rotating square (`◰ ◳ ◲ ◱`) with ASCII (`-\|/`) fallback on `TERM=dumb` or non-UTF-8 locales, cyan spinner, `✓`/`✗`/`!`, `45s`/`1m 48s`/`12m 05s` durations, `NO_COLOR=1` (zero `\033` bytes), `CODEO_PROGRESS=0` (silent), `CODEO_PROGRESS=1` (plain non-TTY lines), and cursor + spinner cleanup on `EXIT`/`INT`/`TERM` chained cleanly with every existing trap.
- **No prompt or stdout collision:** active spinners always stop before interactive prompts (`codeo_ask`, `codeo_confirm`, `release.sh` `[y/N]`) and before stdout output.

## Per-Script Plan

1. **`scripts/codeo-init.sh`**: source `lib/ui.sh` with `EXIT`/`INT`/`TERM` traps; wrap the 6 work steps (`[1/6] preflight`, `[2/6] install`, `[3/6] config`, `[4/6] suites`, `[5/6] containers`, `[6/6] doctor`) with `ui_step_start`/`ui_step_done`/`ui_step_fail` (no spinner during interactive questions; pause spinner around `doctor.sh` so nested output never collides), and end with `ui_done_summary`.
2. **`scripts/doctor.sh`**: source `lib/ui.sh` and call `ui_cleanup` in `fetch_cleanup()`; show live spinner settling to `✓`/`✗` on slow network probes (`fetch_get` / serial `fetch_start`) and the synchronous `gate` SSH probe before each `report()` call, plus `ui_done_summary` on completion.
3. **`scripts/review.sh`**: source `lib/ui.sh` and call `ui_cleanup` in `cleanup()` and `status()`; show live spinner during the `agy` or `claude` model run (`review.sh run`) and during `review.sh status` sign-in probe, settling to `✓`/`✗` (with failure cause) before emitting JSON or error lines.
4. **`scripts/wiki.sh`**: source `lib/ui.sh` with `EXIT`/`INT`/`TERM` traps (chained with `stage`'s `tree` cleanup); show live progress during `stage` (`git fetch`), `clone`, `generate` (suppressing duplicate nested `review.sh` spinner via `CODEO_PROGRESS=0` while `wiki.sh` owns the step), and `publish` (`[1/3] verify`, `[2/3] commit`, `[3/3] push`) with `ui_done_summary`.
5. **`tools/release.sh`**: source `lib/ui.sh` (GNU-free, safe under `tests/gnu-free.test.sh`), chain `ui_cleanup` with `restore_tree` and `tmp` traps; show `[1/5]`..`[5/5]` in `prepare` and `[1/5]`..`[5/5]` (`--dry-run`) or `[1/7]`..`[7/7]` (`publish`) with spinner stopped before the `[y/N]` confirmation prompt, settling failed steps in `die()`, and ending with `ui_done_summary`.

## Verification

- New portable Linux/macOS PTY & non-TTY test suite `tests/script-progress.test.sh` (registered in `tests/mac-check.sh` and `tests/gnu-free.test.sh`) exercising all five scripts for TTY spinner + `[step/total]` + `✓`/`✗` + `Done in ...`, `NO_COLOR=1`, `CODEO_PROGRESS=0|1`, `SIGINT`/`SIGTERM` cursor & process cleanup, and plain non-TTY invariance.
- Update docs (`docs/setting-up.md`, `docs/wiki.md`, `docs/review.md`, `docs/releasing.md` where relevant, plus `changelog.d/598.md`).
- Pass `scripts/containers.sh --check`, `tools/shellcheck.sh`, `tests/gnu-free.test.sh`, affected test suites, independent adversarial QC review, and full `codeo gate` (Linux + `studio.lan` macOS).
