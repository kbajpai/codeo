# Issue #198 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/198 |
| Branch | `feat/198-stop-run-files-intake-drafts` |
| Owner | kbajpai |
| Updated | 2026-11-29 |

## Where this stands

Branch `feat/198-stop-run-files-intake-drafts` cut off `main` at `cd4a786cf4cfeadc2cf15b956ca7bcbdbd1fbc4a`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/198 — Stop run files, intake drafts, the triage ledger and the archive colliding between engineers |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/198-stop-run-files-intake-drafts` off `main` at `cd4a786` |
| Board | Ready → In progress |

**Problem.** Triage and cleanup run files are named `<date>.md` with `-2` chosen from the local listing, so same-day runs by two engineers overwrite each other and step 0 "resumes" another engineer's open run file (B6). The ledger merge is date-only (`scripts/intake.sh:259`), so a later `deferred` row overwrites `filed #N` or `dismissed` and the item is filed twice (B7). Two `new-<slug>` drafts with one slug overwrite each other and `--drop` deletes the other engineer's draft (B8, A12). `git mv` into an existing `done/<N>` nests it (B11).

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Two logins running triage the same day produce two run files.
- [ ] A `deferred` row cannot replace `filed #N`.
- [ ] Two drafts with one slug do not overwrite each other.
- [ ] Archiving into an existing `done/<N>` fails clearly.
- [ ] Tests cover each case.

**Out of scope.** Changing the dossier format otherwise.

**Open at intake.** None.

## Log

- 2026-11-29 — initialized: branch feat/198-stop-run-files-intake-drafts off main at cd4a786cf4cfeadc2cf15b956ca7bcbdbd1fbc4a · cost: unavailable (usage.sh output not captured)
