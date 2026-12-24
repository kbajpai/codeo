# Issue #576 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/576 |
| Branch | `fix/576-url-credential-redaction-can-delete` |
| Updated | 2026-12-23 |

## Where this stands

Implemented and verified on `4c78648`. Next is `/codeo:qc`.

## Questions

None.

## Notes

## Outcome

**Built.**
- Replaced `s#://[^/]*@#://#g` with `s#://[^/[:space:]]*@#://#g` in `.devcontainer/scripts/devcontainer-start.sh` and the four managed templates (`templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-serve.sh`, `templates/containers/.sbx/codeo-sandbox.sh`), then stamped and rendered all managed copies (`scripts/containers.sh --stamp` and `--force`).
- Added `t_redact_stream_never_crosses_whitespace` and a cross-space assertion in `t_redact_line_strips_userinfo` in `tests/codeo-command-go-done-serve.test.sh` covering all five files.
- Added `changelog.d/576.md`.

**Build.** Suite `shell`, build command `true`: exit 0.

**Test evidence.** On `4c78648`: `bash tools/shellcheck.sh` exit 0, `bash scripts/containers.sh --check` exit 0, `bash tests/gnu-free.test.sh` exit 0, `bash tests/codeo-command-go-done-serve.test.sh` exit 0, `bash tests/devcontainer.test.sh` exit 0.

## Log

- 2026-12-23 — implemented #576 (`4c78648`), checks green · cost: unavailable · time: unavailable
