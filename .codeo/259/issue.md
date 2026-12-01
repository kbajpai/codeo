# Issue #259 — issue

| | |
|---|---|
| Updated | 2026-11-30 |

## Where this stands

Shape settled in conversation with the engineer (parts 1 and 2 chosen, release of v1.0.15 out of scope). Draft below awaits the review gate. No open questions.

## Questions

None open. Decided: direction-aware doctor/--check via a per-file template stamp; --force refuses to downgrade without --allow-downgrade; CI guard against the repo's own templates; release PR bumps version and plugin.ref together.

## Draft

Title: Doctor's containers check cannot tell project files newer than the plugin's templates from older ones, and its --force advice downgrades them

### Description
`/codeo:doctor` fails `containers` when a managed file differs from the running plugin's template, and always advises `containers.sh --force`. It cannot tell a file that is *older* than the template (refresh is right) from one that is *newer* (--force downgrades it). Seen twice, latest in #196: main carries #258's template changes (post-1.0.14), `plugin.ref` pins 1.0.14, doctor reports `containers` red, and following its advice overwrites .devcontainer/codeo, codeo-container.sh, codeo-track.sh and .sbx/codeo-sandbox.sh with the 1.0.14 templates, dropping #258's fail-closed changes.

### Key Requirements
- Each managed file carries a template-version stamp written by containers.sh (extends the #200/#253 version stamp).
- doctor and `containers.sh --check` classify: older than the plugin's template -> "refresh with --force"; newer -> "plugin is behind, update plugin.ref" with no --force suggestion; same stamp but different bytes -> "locally edited".
- `containers.sh --force` refuses to replace a newer-stamped file unless `--allow-downgrade` is passed.
- CI in this repo runs `containers.sh --check` with CODEO_PLUGIN_ROOT set to the repo, so committed rendered copies must match HEAD templates.
- Process: a release PR bumps the version and plugin.ref together; until then doctor shows the "plugin behind" note, not a failure.

### Acceptance Criteria
- [ ] With files stamped newer than the plugin's templates, doctor's containers check does not print a --force command and names plugin.ref as the fix.
- [ ] With files older, it prints the --force refresh command.
- [ ] A byte difference under an equal stamp is reported as locally edited.
- [ ] `containers.sh --force` exits non-zero and writes nothing over a newer-stamped file; with `--allow-downgrade` it writes.
- [ ] CI fails when a rendered copy in this repo differs from the HEAD template.
- [ ] Tests cover the three classifications and the refusal.

### Out of Scope
Releasing v1.0.15 and bumping the pin.

### Reference
#196 (latest occurrence), #258 (template changes), #253 / #200 (version stamp), #255 (pin bump).

Type: none (no issue types). Labels: bug. Priority: priority: high — a defect affecting normal use (doctor's advice destroys committed changes) with no safe automatic workaround.
