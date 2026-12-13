# Issue #393 — issue

## Questions

Scope and priority answered by the engineer in `/codeo:triage` 2026-12-13 (run file `2026-12-13.kbajpai.md`); no further questions.

## Draft (approved and filed)

### Description

QC of #351 recorded six non-blocking findings in the clock classifier and `compare`. None has an issue.

### Motivation / Context

The network bucket can over-count in rare quoted commands, and `compare` leaves a temp file and a misleading hint on some failures. Nothing breaks, but the numbers and messages say more than they know.

### Key Requirements

- F1: `lib/clock.jq` must not count a quoted string that merely ends in `github.sh` and holds a separator as network (`git commit -m "docs: tidy; scripts/github.sh"`, `echo "see x; github.sh"`).
- F2: `$( )` inside double quotes (`N="$(gh pr view …)"`) is classified as the doc says, a split point.
- F3: `docs/clock.md` Limits says every `mcp__*` call counts as network, local MCP servers included; decide how `WebSearch` counts and document it.
- F4: `scripts/clock.sh` `compare` appends its config hint only to a missing-config failure, not to auth or network failures.
- F5: the `gh_err` temp file is removed on every exit (`trap 'rm -f "$gh_err"' EXIT`).
- F6: a multi-line `gh` error prints as one line, and the test regains its line-count check.

### Acceptance Criteria

- [ ] The F1 commands classify as tools, with fixtures and `expected.tsv` rows.
- [ ] A quoted `$( )` command classifies as the doc says.
- [ ] `docs/clock.md` Limits names `mcp__*` and `WebSearch`.
- [ ] An auth failure prints no config hint.
- [ ] No `gh_err` file is left after a failed run.
- [ ] A multi-line `gh` error prints one line.
- [ ] `bash tests/run.sh` passes.

### Out of Scope

- The network-bucket change itself (done in #351).

### Reference

- `.codeo/done/351/qc.md` (F1–F6) on `origin/main`.
- Surfaced by `/codeo:triage` on 2026-12-13.

## Outcome

Filed as #393 and left in the Backlog.

## Log

- 2026-12-13 — filed #393 · cost: unavailable
