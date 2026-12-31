# Claude Code Instructions (`kbajpai/codeo`)

@AGENTS.md

Follow [AGENTS.md](AGENTS.md) and [CONTRIBUTING.md](CONTRIBUTING.md) on every pass:
- Keep committed code plain bash (no Python outside `examples/`).
- After editing container templates or `codeo.1`, run `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, and `bash scripts/containers.sh --check`.
- Keep host scripts and portable tests Bash 3.2, BSD/macOS, and `set -euo pipefail` safe (see `tests/pipefail-safe.test.sh`, `tests/gnu-free.test.sh`, and `tests/system-path.test.sh`).
- Run `bash scripts/dossier-check.sh .codeo/<N>` and `bash scripts/overlap.sh --outside <N>` before `/codeo:qc`, and `bash scripts/qc-verdict.sh origin/main HEAD` after archiving.
- Write release notes as `changelog.d/<issue>.md`, never by editing `CHANGELOG.md` directly.
