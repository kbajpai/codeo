# Issue #200 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/200 |
| Branch | `feat/200-detect-report-codeo-version-skew` |
| Owner | kbajpai |
| Updated | 2026-11-30 |

## Where this stands

Branch `feat/200-detect-report-codeo-version-skew` cut off `main` at 0d9592f and pushed. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/200 — Detect and report codeo version skew between engineers and the repository state |
| State | open · no labels |
| Branch | `feat/200-detect-report-codeo-version-skew` off `main` at 0d9592f |
| Board | Ready → In progress |

**Problem.** Engineers' codeo installs can differ from each other and from the repository state they share, and the mismatch is silent. Unknown config keys are ignored, so a misspelt guard key does nothing. The dossier does not record the codeo version that wrote it, only the config schema is checked and not the installed plugin against `plugin.ref`, and dossier regexes can change between versions. Mixed versions fail quietly (for example "malformed row, left untouched, nothing recorded"). Parent #194; audit findings D10, C7.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] An older codeo reading a newer dossier prints one `codeo:` line.
- [ ] `doctor` fails on a plugin/pin mismatch and on an unknown config key.
- [ ] Tests cover each case.

**Out of scope.** Automatic upgrades.

**Open at intake.** Nothing.

## Log

- 2026-11-30 — initialized: branch feat/200-detect-report-codeo-version-skew off main at 0d9592f · cost: 0m · sonnet-5-5 16k in + 790k cached / 3k out
