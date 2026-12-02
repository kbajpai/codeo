# Issue #259 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/259 |
| Branch | `fix/259-doctor-s-containers-check-cannot` |
| Owner | kbajpai |
| Updated | 2026-12-01 |

## Where this stands

Branch `fix/259-doctor-s-containers-check-cannot` cut off `main` at `91240f96ec673f35331f3c3a67d016e929b3f1b7`. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/259 — Doctor's containers check cannot tell project files newer than the plugin's templates from older ones, and its --force advice downgrades them |
| State | open · labels `bug`, `priority: high` |
| Branch | `fix/259-doctor-s-containers-check-cannot` off `main` at `91240f96ec673f35331f3c3a67d016e929b3f1b7` |
| Board | Ready → In progress |

**Problem.** `/codeo:doctor`'s `containers` check fails whenever a managed file (`.devcontainer/codeo`, `codeo-container.sh`, `codeo-track.sh`, `.sbx/codeo-sandbox.sh`) differs from the running plugin's template, and always advises `containers.sh --force`. It cannot tell a file older than the template (refresh is right) from one newer (`--force` downgrades it). Seen twice, latest in #196: `main` carries #258's template changes, `plugin.ref` pins 1.0.14, and `--force` overwrites the files with the older 1.0.14 templates. The fix: a template-version stamp in each managed file, a direction-aware doctor and `--check`, a `--force` that refuses to downgrade without `--allow-downgrade`, and a CI guard that this repo's rendered copies match its HEAD templates.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With files stamped newer than the plugin's templates, doctor's containers check does not print a --force command and names plugin.ref as the fix.
- [ ] With files older, it prints the --force refresh command.
- [ ] A byte difference under an equal stamp is reported as locally edited.
- [ ] `containers.sh --force` exits non-zero and writes nothing over a newer-stamped file; with `--allow-downgrade` it writes.
- [ ] CI fails when a rendered copy in this repo differs from the HEAD template.
- [ ] Tests cover the three classifications and the refusal.

**Out of scope.** Releasing v1.0.15 and bumping the pin.

**Open at intake.** None. (How the stamp is encoded in each file is `/codeo:plan`'s design.)

## Log

- 2026-12-01 — initialized: branch `fix/259-doctor-s-containers-check-cannot` off `main` at `91240f96ec673f35331f3c3a67d016e929b3f1b7` · cost: unavailable
