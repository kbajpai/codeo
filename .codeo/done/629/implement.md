# Issue #629 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/629 |
| Branch | `fix/629-codeo-rm-sandbox-hint-says` |
| Updated | 2026-12-25 |

## Where this stands

Implementation complete and pushed. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

Implemented `docs/plans/2026-12-25-rm-sandbox-force-hint-629.md` with zero deviations:

- `templates/containers/.devcontainer/codeo`: updated `cmd_rm()` sandbox refusal hint to `codeo: codeo rm $n --force removes it anyway; commits on its branches are kept in $(home_dir)/$proj_codename-$n; uncommitted work, stashes and commits only on a detached HEAD are not`, matching `codeo help rm` and `codeo.1` (already updated in `#606`).
- Stamped and rendered managed container templates via `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` (updating `.devcontainer/codeo` and `templates/containers.manifest`).
- Updated the verbatim quotes of the hint in `.devcontainer/README.md` and `.sbx/README.md` to match.
- Updated `tests/codeo-command-rm.test.sh` (`t_rm_sandbox`, `t_rm_sandbox_hints`, `t_rm_sandbox_work_refusal_hint`) to pin the exact hint wording and reject the stale phrase, and added a `sandbox-rm-hint` check in `tests/readme.test.sh` pinning both READMEs.
- Added `changelog.d/629.md`.
- Verified targeted suites (`tests/codeo-command-rm.test.sh`, `tests/sandbox.test.sh`, `tests/readme.test.sh`, `tests/containers.test.sh`), `scripts/containers.sh --check`, `tools/man-embed.sh --check`, and `tools/shellcheck.sh` — all passing.

Documentation pages changed under `docs/`: none (`.devcontainer/README.md` and `.sbx/README.md` updated).

## Log

- 2026-12-25 — implemented: docs/plans/2026-12-25-rm-sandbox-force-hint-629.md (targeted tests, containers --check, man-embed --check, and shellcheck green) · cost: unavailable · time: unavailable
