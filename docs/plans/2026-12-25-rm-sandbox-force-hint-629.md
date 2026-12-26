# Implementation Plan: Fix `codeo rm` Sandbox `--force` Hint Wording (`#629`)

## Problem

When `codeo rm <N>` refuses to remove a sandbox over unsaved work, `cmd_rm()` in `templates/containers/.devcontainer/codeo` prints:

```text
codeo: codeo rm <N> --force removes it anyway; its unpushed commits are kept in <CODEO_HOME>/<codename>-<N>, its uncommitted work is not
```

This overpromises: `codeo-sandbox.sh end <N> --force` only fetches and sets aside commits reachable from the sandbox's **branches** (under `refs/codeo/ended/` in the clone). Uncommitted work, **stashes**, and **commits only on a detached HEAD** are discarded when `sbx rm --force` removes the sandbox.

Both `.devcontainer/README.md` and `.sbx/README.md` quote the old hint verbatim. (`codeo help rm` and `codeo.1` were already corrected in `#606` to say "the commits on a sandbox's branches are kept under `refs/codeo/ended/` in its clone; uncommitted work, stashes and commits only on a detached HEAD are not.")

## Changes

1. **Hint Wording (`templates/containers/.devcontainer/codeo`):**
   - In `cmd_rm()`, update the sandbox work-refusal hint on stderr to:
     ```bash
     echo "codeo: codeo rm $n --force removes it anyway; commits on its branches are kept in $(home_dir)/$proj_codename-$n; uncommitted work, stashes and commits only on a detached HEAD are not" >&2
     ```
   - Re-stamp and render container templates via:
     `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`
     updating `.devcontainer/codeo` and `templates/containers.manifest`.
2. **Documentation (`.devcontainer/README.md`, `.sbx/README.md`):**
   - Update the quoted hint in `.devcontainer/README.md` (*Removing a finished container*) to:
     `codeo rm <N> --force removes it anyway; commits on its branches are kept in <CODEO_HOME>/codeo-<N>; uncommitted work, stashes and commits only on a detached HEAD are not`
   - Update the quoted hint in `.sbx/README.md` (*Ending a sandbox*) to:
     `codeo rm <N> --force removes it anyway; commits on its branches are kept in ~/codeo/codeo-<N>; uncommitted work, stashes and commits only on a detached HEAD are not`
3. **Tests (`tests/codeo-command-rm.test.sh`, `tests/readme.test.sh`):**
   - Update the exact hint assertions in `t_rm_sandbox`, `t_rm_sandbox_hints`, and `t_rm_sandbox_work_refusal_hint` in `tests/codeo-command-rm.test.sh`, and assert that stashes and detached-HEAD commits are explicitly named as not kept (and that the old overbroad phrase "its unpushed commits are kept" is absent).
   - Add a wording pin in `tests/readme.test.sh` verifying that `.devcontainer/README.md` and `.sbx/README.md` quote the updated hint and no longer contain the stale phrasing.
4. **Changelog (`changelog.d/629.md`):**
   - Add a `Fixed` fragment for `#629`.

## Out of Scope

- Changing what `codeo-sandbox.sh end --force` keeps or discards.

## Verification

- `bash tests/codeo-command-rm.test.sh`
- `bash tests/sandbox.test.sh`
- `bash tests/readme.test.sh`
- `bash tests/containers.test.sh`
- `bash scripts/containers.sh --check`
- `bash tools/shellcheck.sh`
- `bash scripts/dossier-check.sh .codeo/629`
