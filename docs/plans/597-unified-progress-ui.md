# Plan: Unified Animated Step-by-Step Progress Style for Host Commands and Gate (#597)

## Goal

Unify all progress reporting across `codeo`, `codeo-container.sh`, `install.sh`, and `scripts/gate.sh` onto one shared visual style and helper design (`lib/ui.sh` for plugin scripts, plus matching bash 3.2-safe helpers in standalone host scripts): smooth UTF-8 rotating-square spinner (`◰ ◳ ◲ ◱`, ~120ms tick when fractional sleep works, 1s fallback, ASCII `-\|/` on non-UTF-8 or `dumb` terminals), shared symbols (`✓` green pass, `✗` red fail, `!` warning, cyan spinner), shared duration formatting (`45s`, `1m 48s`, `12m 05s`), cursor hide/restore on normal exit / `SIGINT` / `SIGTERM`, `[step/total]` multi-step summaries (`Done in <dur> · Next: <cmd>` on TTY), visible spinner during `codeo serve install|add|check`, full `NO_COLOR`, `CODEO_PROGRESS=0|1`, `CODEO_VERBOSE=1`, and clean non-TTY output with unchanged stdout and exit codes.

## Architecture

```mermaid
flowchart TD
    A["lib/ui.sh (plain bash, sourced by scripts/gate.sh and #598 scripts)"] --> B["Duration: ui_fmt_secs -> 45s / 1m 48s / 12m 05s"]
    A --> C["Terminal detection: ui_is_tty, ui_use_color, ui_is_utf8 (TERM!=dumb + UTF-8 locale)"]
    A --> D["Spinner: ◰ ◳ ◲ ◱ (~120ms fractional tick, 1s fallback) / -\\|/ ASCII; cursor hide/restore"]
    A --> E["Step & summary: ui_step_start / ui_step_done / ui_step_fail / ui_done_summary"]
    F["Standalone bash 3.2 copies (install.sh, codeo-container.sh, codeo)"] --> B
    F --> C
    F --> D
    F --> E
```

## Components

1. **`lib/ui.sh` (NEW):**
   - Plain bash helper sourced by `scripts/gate.sh` (and ready for `#598`).
   - Functions: `ui_fmt_secs`, `ui_is_tty`, `ui_use_color`, `ui_is_utf8`, `ui_tick_interval`, `ui_cursor_hide`, `ui_cursor_show`, `ui_spin_start`, `ui_spin_stop`, `ui_step_start`, `ui_step_done`, `ui_step_fail`, `ui_notice`, `ui_done_summary`.
   - Zero ANSI escapes under `NO_COLOR` (no cursor hide/show, no colour, no `\033[K`; uses fixed-width CR overwrite).
   - Zero ANSI escapes and zero CR on non-TTY stderr; new progress suppressed on non-TTY unless `CODEO_PROGRESS=1`.
   - `CODEO_PROGRESS=0` hides all progress while preserving stdout, errors, and exit codes.
2. **`scripts/gate.sh`:**
   - Source `lib/ui.sh`.
   - Align `gate_prog_*` spinner frames (`◰ ◳ ◲ ◱` on UTF-8 TTY / `-\|/` on ASCII/dumb), cyan spinner glyph, cursor hide/restore on start/stop/cleanup, fractional ~120ms tick on TTY (1s fallback / non-TTY), `ui_fmt_secs` durations, and `Done in <dur>` TTY summary while preserving all live test counts, early-failure/Mac notices, `gate.run` updates, and non-TTY heartbeats.
3. **`templates/containers/.devcontainer/codeo`:**
   - Upgrade `prog_*` to the unified style: UTF-8 `◰ ◳ ◲ ◱` / ASCII `-\|/`; ~120ms fractional tick (with 1s fallback) using `$SECONDS` elapsed time formatted via `prog_fmt_secs` (`45s`, `1m 48s`); cyan spinner; cursor hide (`\033[?25l`) and restore (`\033[?25h`) on stop/EXIT/INT/TERM (omitted under `NO_COLOR`).
   - Fix `cmd_serve` (`install`, `add`, `check`, `sync`, `remove`, `uninstall`) so the spinner stays visible **while** `codeo-serve.sh` / `codeo-pool.sh` runs (capturing stderr/stdout cleanly or running foreground-safe transient spinner during work, settling with `✓`/`✗`, while preserving exact stdout/stderr and exit codes).
   - Add TTY final summary (`Done in <dur> · Next: ...`) to multi-step `codeo go` and `codeo done` (and `codeo update` when not `--quiet`).
   - Keep `codeo list`, `codeo rm`, `codeo update` transient spinners aligned.
4. **`templates/containers/.devcontainer/codeo-container.sh`:**
   - Upgrade `cap_spin_*` (bash 3.2-safe) to UTF-8 `◰ ◳ ◲ ◱` / ASCII `-\|/`, ~120ms fractional sleep with 1s fallback, `cap_fmt_secs` (`1m 48s`), cyan spinner, cursor hide/restore (omitted under `NO_COLOR`), `[step/total]` step counters and settled `✓`/`✗` lines on TTY (plus `Done in <dur> · Next: codeo shell home|<N>` on TTY; non-TTY emits nothing unless `CODEO_PROGRESS=1`).
5. **`install.sh`:**
   - Add bash 3.2-safe `inst_ui_*` helpers (matching `lib/ui.sh`) for its multi-step flow (`[step/total]` across preflight, resolve release, CLI install, plugin install) with animated spinner on TTY, settled `✓`/`✗`, final `Done in <dur> · Next: ...` on TTY, silent on non-TTY unless `CODEO_PROGRESS=1`, and clean `NO_COLOR`/`CODEO_PROGRESS=0`/`SIGINT`/`SIGTERM` cleanup.
6. **Tests & docs:**
   - Add `tests/ui.test.sh` (included in `tests/mac-check.sh` and `tests/gnu-free.test.sh`) covering `lib/ui.sh`, `install.sh`, `codeo-container.sh`, `codeo` (including `codeo serve install|add|check`), and `scripts/gate.sh`: UTF-8 spinner frames, ASCII fallback on `TERM=dumb`/`LC_ALL=C`, duration formatting (`45s`, `1m 48s`, `12m 05s`), cursor hide/restore and zero stray processes after `SIGINT`/`SIGTERM`, `[step/total]` and `Done in ... · Next: ...`, `NO_COLOR=1`, non-TTY clean output + `CODEO_PROGRESS=0|1`, and unchanged stdout/exit codes.
   - Update `docs/gate.md`, `.devcontainer/README.md`, `templates/containers/.devcontainer/codeo.1` (re-embedded & re-stamped), and `changelog.d/597.md`.
