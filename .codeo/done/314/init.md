# Issue #314 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/314 |
| Branch | `fix/314-remove-empty-pp-codeo-man` |
| Owner | kbajpai |
| Updated | 2026-12-08 |

## Where this stands

Branch `fix/314-remove-empty-pp-codeo-man` cut off `main` at `0cded90d491a89efcf5a0f5d62c68726da52443b`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-08 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/314 — Remove the empty `.PP` in the `codeo` man page's ENVIRONMENT section so `tests/manpage.test.sh` passes where mandoc is installed |
| State | open · labels `bug`, `documentation`, `priority: high` |
| Branch | `fix/314-remove-empty-pp-codeo-man` off `main` at `0cded90` |
| Board | Ready → In progress |

**Problem.** `bash tests/manpage.test.sh` fails `case_renders_when_a_renderer_exists` wherever mandoc is installed, as in the dev container image: mandoc warns `.devcontainer/codeo.1:191:2: WARNING: skipping paragraph macro: PP empty`. Line 191 is an empty `.PP` right before the `.TP` that opens the `CODEO_HOME` entry in `ENVIRONMENT`; `templates/containers/.devcontainer/codeo.1` has the same lines, so `bash tests/run.sh` ends `failed: manpage.test.sh`. The empty `.PP` dates from #273 (PR #279); #292 switched the render check to `mandoc -W warning` and exposed it.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `mandoc -T utf8 -W warning` prints nothing for `.devcontainer/codeo.1` and for `templates/containers/.devcontainer/codeo.1` (rendered with its placeholders filled as the template is installed).
- [ ] `bash tests/manpage.test.sh` passes in the dev container with mandoc installed, and still skips the render cleanly where no renderer exists.
- [ ] Re-adding an empty `.PP` to either copy makes `tests/manpage.test.sh` fail.
- [ ] `bash tests/run.sh` no longer lists `manpage.test.sh` among its failures in the dev container.

**Out of scope.** Other content changes to the man page. The `tests/init.test.sh` doctor `image` row failure (#307).

**Open at intake.** Nothing: the issue leaves no question open. Its requirements also say the rendered text of `ENVIRONMENT` is otherwise unchanged, that the render check covers the template's copy as well as `.devcontainer/codeo.1`, and that the check stays as strict as #292 made it.

**Adopted.** `.codeo/314/issue.md`, from `codeo/intake`.

**Footprint note (for `/codeo:plan`).** Known files: `.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo.1`, `tests/manpage.test.sh`. #291 plans man-page edits (the `codeo serve` help sentence) and #309 may touch the man page template; check with `overlap.sh` at plan. #310 does not.

## Log

- 2026-12-08 — initialized: branch fix/314-remove-empty-pp-codeo-man off main at 0cded90 · cost: codeo 1.1.0 · 0m · sonnet-5-5 16k in + 122k cached / 435 out
