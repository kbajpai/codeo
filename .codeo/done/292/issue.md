# Issue #292 — issue

Filed from `/codeo:triage` 2026-12-06 (consolidated from several questions; the engineer chose "go with your picks & file them"), no question pass beyond that. Body:

### Description

Fix the unfiled findings of the local build context (#273) and the image drift check (#271), the most important being that `codeo home --rebuild` builds from whatever branch the clone has checked out.

### Motivation / Context

#273's QC F1 (reviewer: Important): after `gh pr checkout <n>`, the clone's `origin` is still this repository, so `codeo home --rebuild` builds the `codeo-home` image from that PR's Dockerfile, and that container mounts the `codeo-gh` and `codeo-git` volumes. The plan chose "local for `home` whatever branch the clone is on", so QC left a decision "after the merge". #271's round 4 recorded F3–F10 as "stay recorded and unchanged", with F4 and F9 routed to `/codeo:triage`.

### Key Requirements

**#273**
- Decide and implement the F1 safeguard: require the base branch for `home` (as `issue` requires its branch), or at least name the branch in the printed reason.
- `choose_context`'s `dir=$(cd "$dir" …)` is immune to an exported `CDPATH` (`CDPATH= cd -- "$dir"`) (F6).
- The reason text when git is unusable reads correctly (F4: "the local checkout is on git is not usable").
- Docs: the lead-in "a clone with a Dockerfile" (docs/setting-up.md, docs/container-templates.md, `.devcontainer/README.md`) and `changelog.d/273.md` state the conditions (the branch for `issue`, the origin for `codeo`) (F2); the README no longer says `codeo` sets `CODEO_CHECKOUT` (it always overwrites or unsets it) (F3); the README example does not use a clone at `~/codeo` (F7).
- `examples/csharp-angular/scripts/host-run.sh` also unsets `CODEO_CHECKOUT` (F5).
- Tests for the `(no branch)` and `git is not usable` reasons and for a checkout path with a space; the man page is rendered once.

**#271**
- A `trap` removes the export directory made by `mktemp -d` when the build is interrupted (F3).
- A remote that needs `core.sshCommand` or `GIT_SSH` does not give `codeo.ref=unknown` because of the forced `GIT_SSH_COMMAND ... -oBatchMode=yes` (F4).
- When Docker cannot export a remote context, a later Dockerfile edit does not read `unverifiable` instead of `mismatch`, or the limit is documented (F5).
- A `.dockerignore` excluding `Dockerfile` does not make the export build fail where the remote build worked (fall back to the remote when `$export_dir/Dockerfile` is missing) (F6).
- From a git worktree inside a container, `image-check.sh` names a rebuild command that works (F7).
- The issue-form fix text `codeo issue <N> --rebuild` (`image-check.sh:39`) works when the saved default kind is a sandbox (add `--container`) (F9).
- The deferred minors of round 1 (F8): a test for a failed final `docker build`, the doubled "the image check failed" TODO text in `devcontainer-start.sh`, two assertions that could be stronger, the repeated `cannot verify, ` wording.

### Acceptance Criteria

- [ ] After `gh pr checkout <n>` in the clone, `codeo home --rebuild` either refuses or says which branch it is building from, per the decision recorded in the plan.
- [ ] An exported `CDPATH` with a relative checkout path no longer falls back to the remote.
- [ ] Interrupting a build leaves no export directory in `$TMPDIR`.
- [ ] A `.dockerignore` that excludes `Dockerfile` still builds.
- [ ] The fix text in the issue form is accepted for a sandbox default.
- [ ] `bash tests/run.sh` passes.

### Out of Scope

A rebuild from a source behind the clone reproducing the mismatch (F10: README and troubleshooting already say so). The real BuildKit export on a host belongs to the live-checks issue.

### Reference

Surfaced by `/codeo:triage` 2026-12-06 Q3, Q9. Sources: `origin/main:.codeo/done/273/qc.md` (F1–F7, "Not done, by decision") and `.codeo/done/271/{qc,implement}.md` (F3–F10); `.devcontainer/codeo-container.sh`, `image-check.sh`.

## Outcome

Filed as #292, board Backlog.
