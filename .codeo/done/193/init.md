# Issue #193 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/193 |
| Branch | `docs/193-close-179-182-qc-leftovers` |
| Owner | kbajpai |
| Updated | 2026-11-28 |

## Where this stands

Branch `docs/193-close-179-182-qc-leftovers` cut off `main` at `ca8683f9c24fba677f5f05ecdc2979f5fcf893f1`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/193 — Close the #179 and #182 QC leftovers: lock-entry and README wording, three test guards, doctor-skip wording and the changelog |
| State | open · labels `documentation`, `priority: low` |
| Branch | `docs/193-close-179-182-qc-leftovers` off `main` at `ca8683f` |
| Board | Ready → In progress |

**Problem.** `/codeo:qc` left twelve non-blocking findings on #179 and #182 with no issue number: small inaccuracies in README and docs wording (lock entry, `README.md:27`, the doctor-skip wording, `docs/home-checkout.md:49`, the changelog) and weak test guards (`tests/readme.test.sh`'s `lock-entry`, `setup-steps` and `pipefail-safe` checks, GNU-only `sed`, and `t_latest_installed_without_version` still using v1.0.9). None is false or broken at runtime; this closes them in one pass.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Each finding above is fixed, or recorded in the dossier with the reason it is not.
- [ ] The README lock entry's wording agrees with what `scripts/lock.sh` prints and counts.
- [ ] `README.md:27` is true after a review send-back and with the background watch.
- [ ] The README skip wording for an unusable config names every check `scripts/doctor.sh` skips.
- [ ] `docs/home-checkout.md:49` reads "on any exit other than 0 and 1".
- [ ] The `pipefail-safe` guard catches the forms in J1 and no longer flags the correct code listed there.
- [ ] The lock-entry check does not depend on GNU sed's `\n`.
- [ ] `t_latest_installed_without_version` no longer treats v1.0.9 as the latest release.
- [ ] The test suite passes.

**Out of scope.** Changing what `scripts/lock.sh` prints or counts (the docs follow the script); findings from other issues' QC (#185 covers #173, #176 and #170; #188 covers #177).

**Open at intake.** None.

## Log

- 2026-11-28 — initialized: branch docs/193-close-179-182-qc-leftovers off main at ca8683f9c24fba677f5f05ecdc2979f5fcf893f1 · cost: unavailable
