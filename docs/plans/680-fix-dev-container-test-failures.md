# Plan: Fix Dev-Container Failures in `authz`, `manpage`, and `worktree-pool` Tests (#680)

## Goal

Make `bash tests/run.sh` and `bash tests/mac-check.sh` exit 0 inside a dev container (where `/.dockerenv` and `mandoc` are present) as well as on host Linux and macOS machines, and establish whether the `authz.test.sh` failure was a release permission gap or a test-environment dependency.

## Root Causes

1. **`tests/authz.test.sh` (`release_approvers_gate`) — environment-dependent test, NOT a release permission gap.**
   - `release_approvers_gate` runs `scripts/release.sh v1.10.0 --dry-run` as `bob` (`sde`) and expects exit 1 (`denied release for bob`).
   - `tests/authz.test.sh` never overrides `CODEO_DOCKERENV`, `CODEO_CONTAINERENV`, or `CODEO_SANDBOX_MARK`. Inside a dev container, `/.dockerenv` exists, so `scripts/release.sh`'s `in_container()` check returns true and exits 0 via its intentional read-only container preview early-exit (`print_preview ...; exit 0`) with zero mutations and zero `gh` calls, before reaching Step 1 Preflight where `scripts/authz.sh check release` runs.
   - Because container preview only reads `origin/<base>` metadata (`plugin.json`, `changelog.d/*.md`) and never prepares a branch, opens a PR, merges, tags, or publishes, this is not a release permission gap. On a host checkout (`in_container()` false), `scripts/release.sh` enforces `scripts/authz.sh check release` in Step 1 Preflight before any mutation, even under `--dry-run` and `--prepare-only`.

2. **`tests/manpage.test.sh` (`case_mandoc_lint_is_silent`) — source lines longer than 80 bytes in `codeo.1`.**
   - `mandoc -T lint` emits `STYLE: input text line longer than 80 bytes` on both `.devcontainer/codeo.1` and `templates/containers/.devcontainer/codeo.1`.
   - Five non-macro input text lines in `templates/containers/.devcontainer/codeo.1` exceed 80 bytes (lines 73, 570, 705, 715, 861). Because hosts without `mandoc` skip `case_mandoc_lint_is_silent`, those lines slipped past local runs without `mandoc`.

3. **`tests/worktree-pool.test.sh` (`t_worktree_lifecycle_and_isolation`) — container markers leak into host-worktree `role.sh` check.**
   - `t_worktree_lifecycle_and_isolation` tests host-side native git worktrees named `<codename>-<owner>-<hash>-<N>` (`codeo-alice-2bd806c9-42`) and calls `.devcontainer/scripts/role.sh` expecting `issue:42`.
   - `tests/worktree-pool.test.sh` did not isolate `CODEO_DOCKERENV`, `CODEO_CONTAINERENV`, `CODEO_SANDBOX_MARK`, or `CLAUDE_CODE_REMOTE`. Inside a dev container, `/.dockerenv` makes `role.sh` treat the checkout as a container checkout; because `codeo-alice-2bd806c9-42` is neither `codeo-home` nor `codeo-<N>`, `role.sh` returns `stray`.

## Changes

1. **`tests/authz.test.sh`:**
   - Export `CODEO_DOCKERENV="$scratch/no-dockerenv"`, `CODEO_CONTAINERENV="$scratch/no-containerenv"`, and `CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark"` during harness setup so host-side tests are isolated from the runner's container markers.
   - Add a regression check in `release_approvers_gate` confirming that with a simulated container marker (`CODEO_DOCKERENV=<existing-file>`), `scripts/release.sh v1.10.0 --dry-run` takes the read-only preview path (exit 0, no `gh` calls, no mutations), while under isolated host mode `sde` (`bob`) is denied (exit 1, `denied release for bob`).
2. **`templates/containers/.devcontainer/codeo.1` (and rendered outputs):**
   - Wrap the five >80-byte text lines (lines 73, 570, 705, 715, 861) cleanly at word/flag boundaries (preserving `\c` on the `.TP` synopsis tag line) without changing rendered output.
   - Regenerate `templates/containers/.devcontainer/codeo` via `bash tools/man-embed.sh`, and regenerate `templates/containers.manifest`, `.devcontainer/codeo.1`, and `.devcontainer/codeo` via `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
3. **`tests/manpage.test.sh`:**
   - Add a renderer-free `case_input_lines_fit_80_bytes` guard (with self-check probes) checking that no non-macro line in `.devcontainer/codeo.1` or `templates/containers/.devcontainer/codeo.1` exceeds 80 bytes (`LC_ALL=C`), so the lint failure is caught even on hosts without `mandoc`.
4. **`tests/worktree-pool.test.sh`:**
   - Unset `CLAUDE_CODE_REMOTE` and export `CODEO_DOCKERENV="$work/no-dockerenv"`, `CODEO_CONTAINERENV="$work/no-containerenv"`, and `CODEO_SANDBOX_MARK="$work/no-sandbox-mark"` during harness setup.
   - Add a regression check in `t_worktree_lifecycle_and_isolation` confirming that when `CODEO_DOCKERENV` points to an existing file, `role.sh` returns `stray` for the host worktree folder while the isolated host-mode call returns `issue:42`.
5. **`changelog.d/680.md`:**
   - Record the bugfix changelog entry.

## Verification

- `bash tools/man-embed.sh --check` and `bash scripts/containers.sh --check` exit 0.
- `bash tools/shellcheck.sh` exits 0.
- `mandoc -T lint` reports zero messages (exit 0) on both `.devcontainer/codeo.1` and `templates/containers/.devcontainer/codeo.1` inside a container with `mandoc`.
- `bash tests/run.sh authz manpage worktree-pool` passes in a container with `/.dockerenv` and `mandoc`.
- Full `bash tests/run.sh` and `bash tests/mac-check.sh` exit 0 both on the host and inside the dev container image (`/.dockerenv` present).
- `bash scripts/dossier-check.sh .codeo/680` and `bash scripts/overlap.sh --outside 680 --base origin/main` pass.
