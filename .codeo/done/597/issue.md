# Issue #597: Give codeo host commands and the gate one animated, step-by-step progress style

- URL: https://github.com/kbajpai/codeo/issues/597
- Goal: Create `lib/ui.sh` (plain bash) and matching bash 3.2-safe helpers in `install.sh`, `codeo-container.sh`, `codeo`, and align `scripts/gate.sh` to one smooth animated UTF-8 rotating-square spinner (`◰ ◳ ◲ ◱`, ~100–150ms fractional sleep with 1s fallback, ASCII `-\|/` on non-UTF-8/dumb terminals), shared symbols (`✓`, `✗`, `!`, cyan spinner), duration formatting (`45s`, `1m 48s`, `12m 05s`), cursor hide/restore on EXIT/INT/TERM, `[step/total]` + final `Done in ... · Next: ...` on TTY, visible progress during `codeo serve install/add/check`, `NO_COLOR`, `CODEO_PROGRESS=0|1`, clean non-TTY output, unchanged stdout & exit codes.
