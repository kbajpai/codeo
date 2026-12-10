# Issue #347 — issue

### Q1. Consolidated from triage run 2026-12-10 — file as drafted?
Filed from `/codeo:triage` findings; the engineer approved all four drafts at the review gate (consolidated A-D).
**Answer:** approved, filed as #347: Correct wording that says more than the code or the record shows

## Draft

### Description

Statements in shipped docs, comments and changelog fragments say more than the code or the record shows:

- `.devcontainer/README.md:748` words the volume refusal differently from `check_volume`, and `templates/containers/.devcontainer/codeo.1:63` and the `codeo list` help write `\fBcodeo\-\fIN\fR` where the page uses `@CODENAME@`.
- `tests/fixtures/system-mirror.sh:3` and `CONTRIBUTING.md` call it "the one file" and "the one exemption"; `CONTRIBUTING.md:39` tells a single case to append to `system_hidden` before `system_mirror`, which it cannot do; `changelog.d/308.md:3` overclaims what the tests no longer find.
- `.devcontainer/README.md:345` and `:385-386`: "runs nothing else" and "has run" go past what was observed on the Mac and WSL2.
- Test hygiene from #308: `tests/release.test.sh:727-739` builds its own mirror without `gh`, `tests/fixtures/help-harness.sh` builds its mirror when sourced (about 5 s under load), and `tests/serve.test.sh` keeps about 30 `PATH` lines with no stated reason.

### Motivation / Context

Non-blocking findings from `/codeo:qc` on #290, #308 and #294, left unfiled. Nothing breaks; the docs and comments mislead.

### Key Requirements

- Each statement matches the code or the record.
- The release test's mirror is closed or its reason recorded, the help harness builds its mirror on first use, and `tests/serve.test.sh` says why its `PATH` lines are safe.

### Acceptance Criteria

- [ ] Every statement listed above is corrected or removed.
- [ ] `tests/release.test.sh` hides `gh` through the shared mirror, or a comment gives the reason it keeps its own.
- [ ] The help harness builds the mirror in `h_setup` on first use.
- [ ] `tests/serve.test.sh` has one comment saying why its `PATH` lines cannot reach a host `sbx` or `code`.

### Out of Scope

The #294 pool rotation check (#339).

### Reference

`.codeo/done/290/qc.md` (F3, F4), `.codeo/done/308/qc.md` (F3-F8), `.codeo/done/294/qc.md` (F4, F5, G3)

## Outcome
Filed as #347, board Backlog.

## Log
2026-12-10 — filed #347
