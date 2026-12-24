# Issue #576 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/576 |
| Branch | `fix/576-url-credential-redaction-can-delete` |
| Updated | 2026-12-23 |

## Where this stands

Planned and approved for unattended overnight execution. Next is `/codeo:implement`.

## Questions

None.

## Notes

- Straightforward bug fix: replace `s#://[^/]*@#://#g` with POSIX `s#://[^/[:space:]]*@#://#g` in all five files (and their templates via `scripts/containers.sh --stamp` / `--force`), plus a test covering all five files for both preservation (`see https://github.com for codeo@codeo`) and redaction (`https://user:token@host/path` and `https://token@host/path`).

## Outcome

**Decided.**
- Change `s#://[^/]*@#://#g` to `s#://[^/[:space:]]*@#://#g` in `.devcontainer/scripts/devcontainer-start.sh` and the four managed templates (`templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-serve.sh`, `templates/containers/.sbx/codeo-sandbox.sh`), then run `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force` so installed copies and `templates/containers.manifest` stay in step.
- Add a test case in `tests/codeo-command-go-done-serve.test.sh` (which runs on both Linux and macOS `mac-check.sh`) exercising the actual redaction logic of all five files on both `see https://github.com for codeo@codeo` and `https://user:token@host/path` / `https://token@host/path`.
- Add `changelog.d/576.md`. No user docs need changing.

### Footprint

```
files:      .devcontainer/scripts/devcontainer-start.sh, .devcontainer/codeo-container.sh, .devcontainer/codeo, .devcontainer/codeo-serve.sh, .sbx/codeo-sandbox.sh, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-serve.sh, templates/containers/.sbx/codeo-sandbox.sh, templates/containers.manifest, tests/codeo-command-go-done-serve.test.sh, changelog.d/576.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-23 — planned inline for #576 · cost: unavailable · time: unavailable
