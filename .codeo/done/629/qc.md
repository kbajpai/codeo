# Issue #629 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/629 |
| Branch | `fix/629-codeo-rm-sandbox-hint-says` |
| Updated | 2026-12-25 |

## Where this stands

Round 1 QC clear. Diff inspected against `origin/main`, all targeted suites, template checks, `shellcheck`, and dossier checks pass. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

2026-12-25

- Graded base: `7a7f8a313a20406a8fa173b250903e9e814deb49`
- Commit graded: `a04b5b59728eb0274455bb5b09c611e2edc754d9`
- Diff review (`git diff origin/main..HEAD`):
  - `templates/containers/.devcontainer/codeo` and rendered `.devcontainer/codeo` (`codeo-template: 266`, `templates/containers.manifest` stamped): `cmd_rm()` sandbox refusal hint now reads `codeo: codeo rm $n --force removes it anyway; commits on its branches are kept in $(home_dir)/$proj_codename-$n; uncommitted work, stashes and commits only on a detached HEAD are not`, matching `codeo help rm` and `codeo.1`.
  - `.devcontainer/README.md` and `.sbx/README.md`: verbatim quotes of the sandbox refusal hint updated to match.
  - `tests/codeo-command-rm.test.sh` and `tests/readme.test.sh`: pin exact hint wording, reject stale overbroad phrasing, and verify both READMEs stay aligned.
  - `changelog.d/629.md`: concise `Fixed` entry referencing `#629`.
  - No changes to what `--force` keeps (out of scope respected).
- Suites and checks verified:
  - `bash scripts/containers.sh --check` — pass (all managed files `ok`)
  - `bash tools/man-embed.sh --check` — pass
  - `bash tools/shellcheck.sh` — pass
  - `bash tests/codeo-command-rm.test.sh` — pass (`all cases passed`)
  - `bash tests/sandbox.test.sh` — pass (`all cases passed`)
  - `bash tests/readme.test.sh` — pass (`all cases passed`)
  - `bash tests/containers.test.sh` — pass (`all cases passed`)
  - `bash scripts/dossier-check.sh .codeo/629` — pass (zero FAILs)
- Blocking findings: none.
- Non-blocking findings: none.

| Criterion | Verdict | Evidence |
|---|---|---|
| The hint names stashes and detached-HEAD commits as not kept. | met | `templates/containers/.devcontainer/codeo` (`cmd_rm`) and `.devcontainer/codeo` print `commits on its branches are kept in $(home_dir)/$proj_codename-$n; uncommitted work, stashes and commits only on a detached HEAD are not`; `.devcontainer/README.md` and `.sbx/README.md` match. |
| A test pins the wording. | met | `tests/codeo-command-rm.test.sh` (`t_rm_sandbox`, `t_rm_sandbox_hints`, `t_rm_sandbox_work_refusal_hint`) pins the exact stderr line with `grep -qxF` and rejects the stale phrase; `tests/readme.test.sh` (`sandbox-rm-hint`) pins both READMEs. |

Documentation pages changed under `docs/`: none (`.devcontainer/README.md` and `.sbx/README.md` updated).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25 — QC round 1: clear (diff review, containers --check, man-embed --check, shellcheck, targeted tests, and dossier-check green); forwarded to `/codeo:close` · cost: unavailable · time: unavailable
