# Issue #292 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/292 |
| Branch | `fix/292-fix-open-findings-local-build` |
| Owner | kbajpai |
| Updated | 2026-12-07 |

## Where this stands

Branch `fix/292-fix-open-findings-local-build` cut off `main` at `c075be9`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/292 — Fix the open findings of the local build context and the image drift check (#273, #271) |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/292-fix-open-findings-local-build` off `main` at `c075be9` |
| Board | Ready → In progress |

**Problem.** `codeo home --rebuild` builds the `codeo-home` image from whatever branch the clone has checked out, so after `gh pr checkout <n>` it builds that PR's Dockerfile and mounts the `codeo-gh` and `codeo-git` volumes. The issue also collects the open #273 findings (CDPATH, wording, docs, tests, `host-run.sh`) and the #271 image drift findings (export-directory trap, `core.sshCommand`, `.dockerignore`, worktree rebuild command, sandbox default in the fix text).

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] After `gh pr checkout <n>` in the clone, `codeo home --rebuild` either refuses or says which branch it is building from, per the decision recorded in the plan.
- [ ] An exported `CDPATH` with a relative checkout path no longer falls back to the remote.
- [ ] Interrupting a build leaves no export directory in `$TMPDIR`.
- [ ] A `.dockerignore` that excludes `Dockerfile` still builds.
- [ ] The fix text in the issue form is accepted for a sandbox default.
- [ ] `bash tests/run.sh` passes.

**Out of scope.** A rebuild from a source behind the clone reproducing the mismatch (F10: README and troubleshooting already say so). The real BuildKit export on a host belongs to the live-checks issue.

**Open at intake.** Nothing.

**Adopted.** `.codeo/292/issue.md`, from `codeo/intake`.

## Log

- 2026-12-07 — initialized: branch fix/292-fix-open-findings-local-build off main at c075be9 · cost: codeo 1.1.0 · 1m · sonnet-5-5 21k in + 1.1M cached / 5k out
