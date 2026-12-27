# Issue #680 — plan

| | |
|---|---|
| Issue | [#680](https://github.com/kbajpai/codeo/issues/680) |
| Branch | `fix/680-fix-tests-authz-manpage-worktree` |
| Updated | 2026-12-27 |

## Where this stands

Plan written and approved under the autonomous workflow. Next: `/codeo:implement`.

## Questions

None.

## Notes

- Reproduced all three failures inside a container image with `/.dockerenv` and `mandoc`.
- Confirmed `authz.test.sh` (`release_approvers_gate`) invokes `scripts/release.sh v1.10.0 --dry-run` (not `tools/release.sh`) and is an environment-dependent test rather than a release permission gap.

## Outcome

Plan: `docs/plans/680-fix-dev-container-test-failures.md`.

**Decisions.**
- `tests/authz.test.sh`: isolate container marker env vars (`CODEO_DOCKERENV`, `CODEO_CONTAINERENV`, `CODEO_SANDBOX_MARK`) to absent scratch paths at startup and verify both host-mode denial (`sde` refused with exit 1) and simulated-container read-only preview (`exit 0`, zero `gh` calls). Leave `scripts/release.sh` preview behavior unchanged because container preview is strictly read-only and never mutates or calls `gh`.
- `templates/containers/.devcontainer/codeo.1` + `tests/manpage.test.sh`: wrap all five >80-byte text lines (lines 73, 570, 705, 715, 861), re-embed and re-stamp/re-render via `tools/man-embed.sh` and `scripts/containers.sh`, and add a renderer-free `case_input_lines_fit_80_bytes` check in `tests/manpage.test.sh`.
- `tests/worktree-pool.test.sh`: unset `CLAUDE_CODE_REMOTE`, isolate `CODEO_DOCKERENV`, `CODEO_CONTAINERENV`, and `CODEO_SANDBOX_MARK` to absent scratch paths at startup, and add a simulated-container regression assertion for `role.sh`.

**Rejected.** Running `authz.sh check release` inside `scripts/release.sh` container preview mode: container preview is intentionally offline/read-only (asserted by `tests/release-runner.test.sh` Cases 4–5: zero `gh` calls), and release mutations are already gated by `authz.sh check release` in Step 1 Preflight whenever `scripts/release.sh` runs on the host.

**Documentation.** `changelog.d/680.md`, `templates/containers/.devcontainer/codeo.1` (wrapped source lines, identical rendered output).

### Footprint

```
files:      tests/authz.test.sh, tests/manpage.test.sh, tests/worktree-pool.test.sh, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/codeo, templates/containers.manifest, docs/plans/680-fix-dev-container-test-failures.md, changelog.d/680.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-27 — planned: docs/plans/680-fix-dev-container-test-failures.md · cost: unavailable · time: unavailable
