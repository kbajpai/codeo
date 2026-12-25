# Issue #598: Add live progress to init, doctor, review, wiki and release scripts

- URL: https://github.com/kbajpai/codeo/issues/598
- Depends on: #597 (merged as `89c8e801`).
- Goal: Wire the shared `lib/ui.sh` animated progress style (rotating-square UTF-8 spinner with ASCII fallback, `✓`/`✗`/`!` status marks, `45s`/`1m 48s` durations, cursor hide/restore on `EXIT`/`INT`/`TERM`, `[step/total]` + `Done in ... · Next: ...` on TTY, `NO_COLOR`, `CODEO_PROGRESS=0|1`, strictly silent on plain non-TTY stderr so stdout/stderr/exit codes stay identical for tests and skills) into:
  1. `scripts/codeo-init.sh`
  2. `scripts/doctor.sh`
  3. `scripts/review.sh`
  4. `scripts/wiki.sh`
  5. `tools/release.sh`
