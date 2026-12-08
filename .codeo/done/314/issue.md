# Issue #314 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/314 |
| Branch | none |
| Updated | 2026-12-07 |

## Where this stands

Request restated and reproduced as far as this container allows (no mandoc here, so the case prints `skip: no man renderer`; the source matches the report). No duplicate found (searched "manpage PP mandoc", "codeo.1 warning"). One question open, with a proposed answer; the draft below assumes it.

## Questions

### Q1 — Should the render check also cover the template's copy?

**Why it matters:** `templates/containers/.devcontainer/codeo.1` has the same empty `.PP`, but `case_renders_when_a_renderer_exists` renders only `.devcontainer/codeo.1`, so fixing the template is checked by nothing. Proposed: yes, both copies must render without a warning, and the test checks both, so the template cannot drift back.

**Answer.**
Go with your pick: yes, both copies are checked.

## Findings (Phase 1)

- `.devcontainer/codeo.1:191` is an empty `.PP` directly before the `.TP` that opens the `CODEO_HOME` entry in `ENVIRONMENT`; `templates/containers/.devcontainer/codeo.1:191` is the same.
- `git blame`: the `.PP` came from `1b72fd4` (#273, PR #279, 2026-12-03), not #292.
- #292 (`ecbe9ce`) rewrote `render_page` in `tests/manpage.test.sh` to prefer `mandoc -T utf8 -W warning` and fail on any stderr, and added mandoc to the dev image. Before, the check used `man -l` (groff), which does not flag an empty `.PP`. So the defect predates #292 and #292 is what makes it fail: in an image with mandoc the case fails; without one it skips.
- Reported by the engineer: `mandoc` prints `.devcontainer/codeo.1:191:2: WARNING: skipping paragraph macro: PP empty`; `bash tests/run.sh` ends `failed: manpage.test.sh`.

## Draft

**Title:** Remove the empty `.PP` in the `codeo` man page's ENVIRONMENT section so `tests/manpage.test.sh` passes where mandoc is installed

**Type:** none (the repository has no Issue Types) · **Labels:** `bug`, `documentation` · **Priority:** `priority: high` — #307's acceptance criteria need `bash tests/run.sh` green in the dev container, so committed work depends on it.

### Description

`bash tests/manpage.test.sh` fails `case_renders_when_a_renderer_exists` wherever mandoc is installed, as it is in the dev container image. mandoc reports:

```
.devcontainer/codeo.1:191:2: WARNING: skipping paragraph macro: PP empty
```

Line 191 is an empty `.PP` directly before the `.TP` that opens the `CODEO_HOME` entry in `ENVIRONMENT`. `templates/containers/.devcontainer/codeo.1` has the same lines. As a result `bash tests/run.sh` ends `failed: manpage.test.sh`.

Steps to reproduce: on `main` (`ecbe9ce`), in a dev container built from the current Dockerfile (which installs mandoc), run `bash tests/manpage.test.sh`. Without mandoc on `PATH` the case prints `skip: no man renderer` and passes.

### Motivation / Context

The empty `.PP` has been in both copies since #273 (PR #279, `1b72fd4`). It went unnoticed because the render check used `man -l`, and groff does not warn about it. #292 switched the check to `mandoc -W warning`, failing on any warning, and added mandoc to the dev image, so the defect now turns the suite red. A red suite hides real regressions, and #307's acceptance criteria need `bash tests/run.sh` to end `all cases passed` in the dev container.

### Key Requirements

- Both copies of the page render with no mandoc warning; the rendered text of the `ENVIRONMENT` section is otherwise unchanged.
- The render check covers the template's copy as well as `.devcontainer/codeo.1`, so the two cannot drift apart unnoticed.
- The check stays as strict as #292 made it: any mandoc warning still fails it.

### Acceptance Criteria

- [ ] `mandoc -T utf8 -W warning` prints nothing for `.devcontainer/codeo.1` and for `templates/containers/.devcontainer/codeo.1` (rendered with its placeholders filled as the template is installed).
- [ ] `bash tests/manpage.test.sh` passes in the dev container with mandoc installed, and still skips the render cleanly where no renderer exists.
- [ ] Re-adding an empty `.PP` to either copy makes `tests/manpage.test.sh` fail.
- [ ] `bash tests/run.sh` no longer lists `manpage.test.sh` among its failures in the dev container.

### Out of Scope

- Other content changes to the man page.
- The `tests/init.test.sh` doctor `image` row failure (#307).

### Reference

- `.devcontainer/codeo.1:191`, `templates/containers/.devcontainer/codeo.1:191`
- `tests/manpage.test.sh` (`render_page`, `case_renders_when_a_renderer_exists`)
- #273 / PR #279 (`1b72fd4`) introduced the `.PP`; #292 (`ecbe9ce`) made the render check use mandoc
- Related: #307

## Log

- 2026-12-07 — drafted; Q1 open
