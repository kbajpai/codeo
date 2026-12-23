# Issue #568 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/568 |
| Branch | `feat/568-wire-single-engine-host-modes` |
| Updated | 2026-12-23 |

## Where this stands

Round 1, implementing `docs/plans/2026-12-23-single-engine-host-modes-568.md`. Q1-Q3 are answered. Task 1 is done; `agy` did read past the 24000-byte skill cut in both trial runs.

## Questions

### Q1 — Overlap with #566 (`feat/566-enforce-local-codeo-gate-results`, kbajpai, init (working)): proceed?

**Why it matters:** decides whether implementation starts now. Overlaps: `glob:docs/configuration.md`, `glob:docs/gate.md`, `glob:docs/handoff.md`, `glob:docs/plans/2026-12-23-gate-commit-status-required-check-566.md`, `glob:docs/release-checklist.md`, `glob:docs/troubleshooting.md`, `glob:tests/fixtures/gate-lib.sh`, `glob:tests/gate.test.sh`, `glob:tests/rulesets.test.sh`.
**Options:** proceed and coordinate · sequence after #566 · re-scope.

**Answer:**
Proceed and coordinate.
(Answered in the conversation, 2026-12-23; recorded here.)

### Q2 — Overlap with #570 (`fix/570-quiet-output-can-hide-real`, kbajpai, init (working)): proceed?

**Why it matters:** decides whether implementation starts now; both change the container scripts and template stamps. Overlaps: `glob:.devcontainer/codeo-container.sh`, `glob:.devcontainer/scripts/devcontainer-start.sh`, `glob:changelog.d/**`, `glob:docs/plans/2026-12-23-quiet-output-hides-reason-570.md`, `glob:docs/troubleshooting.md`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo-container.sh`, `glob:tests/devcontainer.test.sh`, `glob:tests/host-launch.test.sh`.
**Options:** proceed and coordinate · sequence after #570 · re-scope.

**Answer:**
Proceed and coordinate.
(Answered in the conversation, 2026-12-23; recorded here.)

### Q3 — `codeo go` under `agy`: the override needs every command allowed. Accept it?

**Why it matters:** plan.md Q2 approved per-run settings "allowing only what init needs". Task 1 (`docs/plans/2026-12-23-agy-headless-init-568-findings.md`) found that a command-name list is refused on init's `$(...)` calls; the working JSON allows `command(*)` and replaces the saved `ask` list with `command(sudo)`. Saved `deny` rules stay.
**Options:** allow all commands · containers only · no unattended init.

**Answer:**
Allow all commands.
(Answered in the conversation, 2026-12-23; recorded here.)

## Notes

## Outcome

_Pending — written at the hand-off._

## Log
