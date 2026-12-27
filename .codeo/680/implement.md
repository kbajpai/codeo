# Issue #680 — implement

| | |
|---|---|
| Issue | [#680](https://github.com/kbajpai/codeo/issues/680) |
| Branch | `fix/680-fix-tests-authz-manpage-worktree` |
| Updated | 2026-12-27 |

## Where this stands

Implementation complete and verified. Next: `/codeo:qc`.

## Questions

None.

## Outcome

**Root cause of `authz.test.sh` (`release_approvers_gate`).** Not a release permission gap — an environment-dependent test. `tests/authz.test.sh` runs `scripts/release.sh v1.10.0 --dry-run` (not `tools/release.sh`) as `bob` (`sde`) expecting exit 1 (`denied release for bob`), without overriding `CODEO_DOCKERENV`, `CODEO_CONTAINERENV`, or `CODEO_SANDBOX_MARK`. Inside a dev container, `/.dockerenv` exists, so `scripts/release.sh`'s `in_container()` check triggers its intentional read-only container preview early-exit (`print_preview ...; exit 0`, zero `gh` calls, zero mutations) before Step 1 Preflight where `scripts/authz.sh check release` runs. On a host checkout (where releases execute, including `--dry-run` and `--prepare-only`), `in_container()` is false and `authz.sh check release` denies `bob` with exit 1 before any worktree, push, PR, merge, or publish happens.

**Built.**
- `tests/authz.test.sh`: exported `CODEO_DOCKERENV="$scratch/no-dockerenv"`, `CODEO_CONTAINERENV="$scratch/no-containerenv"`, and `CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark"` during harness setup; added a regression assertion in `release_approvers_gate` confirming that simulated container mode (`CODEO_DOCKERENV=<existing-file>`) takes the read-only preview path (exit 0, zero `gh` calls) while isolated host mode denies `bob` (exit 1, `denied release for bob`).
- `templates/containers/.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo`, `.devcontainer/codeo.1`, `.devcontainer/codeo`, `templates/containers.manifest`: wrapped all five >80-byte source text lines in `codeo.1` (lines 73, 570, 705, 715, 861) cleanly at word/flag boundaries without changing rendered output, then regenerated via `bash tools/man-embed.sh` and `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
- `tests/manpage.test.sh`: added a renderer-free `case_input_lines_fit_80_bytes` check (with 80/81-byte self-check probes) so >80-byte text lines in `codeo.1` fail even on hosts without `mandoc`.
- `tests/worktree-pool.test.sh`: unset `CLAUDE_CODE_REMOTE` and exported `CODEO_DOCKERENV="$work/no-dockerenv"`, `CODEO_CONTAINERENV="$work/no-containerenv"`, and `CODEO_SANDBOX_MARK="$work/no-sandbox-mark"` during harness setup; added a simulated-container regression check in `t_worktree_lifecycle_and_isolation` confirming `role.sh` returns `stray` when `CODEO_DOCKERENV` exists and `issue:42` under isolated host mode.

**Documentation.** `changelog.d/680.md`, `docs/plans/680-fix-dev-container-test-failures.md`.

**Build.** `bash tools/man-embed.sh --check`, `bash scripts/containers.sh --check`, and `bash tools/shellcheck.sh` exit 0. `mandoc -T lint` reports 0 messages (exit 0) on both `.devcontainer/codeo.1` and `templates/containers/.devcontainer/codeo.1`. `bash tests/run.sh authz manpage worktree-pool` exits 0 both inside a container with `/.dockerenv` + `mandoc` and on the host, and direct caller `CODEO_DOCKERENV=<existing-file>` runs of `tests/authz.test.sh` and `tests/worktree-pool.test.sh` exit 0.

**Deviations.** None.

## Log

- 2026-12-27 — implemented fixes and regression tests for authz, manpage, and worktree-pool dev-container failures · cost: unavailable · time: unavailable
