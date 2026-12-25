# QC — Issue #598

## Outcome

### Round 1 — 2026-12-25

Graded base: 89c8e801dc0d3dea9a524f76352eec4ff569dbe8
Graded head: 4036849142929da2c40d7d4858de6a00ee32dc3e

Independent adversarial review found 3 blocking issues:
1. `scripts/wiki.sh` `[1/3] verify` kept a TTY spinner active across helper failures (`require_clone`, `remote_head`, `only_pages`, `clone_tree`), colliding stderr errors with the spinner and leaving `[1/3] verify` unsettled.
2. `tools/release.sh` `[6/7] release` left `gh release create` stdout uncaptured while the spinner was active.
3. `tools/release.sh` `cmd_prepare` `[3/5]`/`[4/5]` wrapped subcommand failures with `die`, adding an extra `release:` line and coercing non-1 exit codes on plain non-TTY runs.

**Verdict: blocking — route back to `/codeo:implement`.**

### Round 2 — 2026-12-25

Graded base: 89c8e801dc0d3dea9a524f76352eec4ff569dbe8
Graded head: b5ba49ef29ff0a1e57a232a908e6c7b85b6e196d

All 3 blocking findings and all 5 non-blocking improvements verified resolved (`wiki_fail` + `codeo_die` override + `clone_tree`/`stage` stderr capture, `rel_capture`/`rel_replay`/`rel_fail_passthrough` in `tools/release.sh`, expanded `doctor_probe_label` + expected-404 handling in `scripts/doctor.sh`, `codeo-init.sh` config/containers/doctor polish, and expanded `tests/script-progress.test.sh` coverage).
No blocking findings remain. Two minor non-blocking notes recorded.

**Verdict: clear — forward to `/codeo:close`.**

### Round 3 — 2026-12-25

Graded base: 89c8e801dc0d3dea9a524f76352eec4ff569dbe8
Graded head: 3752d1a1cd6711f8d53355dbd1a0d6bf57a8988d

Fixed pre-existing BSD `sed` syntax error in `scripts/wiki.sh:329,429` caught by `studio.lan` macOS gate (`tests/script-progress.test.sh` running `wiki.sh stage`). Re-verified against `studio.lan` BSD `sed`, `tools/shellcheck.sh`, `tests/script-progress.test.sh`, and `tests/wiki.test.sh`. Independent reviewer confirmed no blocking or non-blocking findings.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25: Round 1 adversarial review by independent `research` subagent returned `VERDICT: BLOCKING`.
- 2026-12-25: Fixed all findings in commit `b5ba49e`; re-verified `tools/shellcheck.sh`, `tests/gnu-free.test.sh`, `tests/script-progress.test.sh`, `tests/init.test.sh`, `tests/wiki.test.sh`, `tests/release.test.sh`, and `tests/gnu-free-release.test.sh`.
- 2026-12-25: Round 2 independent adversarial review returned `VERDICT: CLEAR`.
- 2026-12-25: PR #603 gate passed 163/163 Linux, failed 1/26 on `studio.lan` macOS (`wiki.sh stage` BSD `sed`); fixed in `3752d1a`; Round 3 independent QC returned `VERDICT: CLEAR`.
