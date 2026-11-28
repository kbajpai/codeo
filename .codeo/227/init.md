# Issue #227 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/227 |
| Branch | `chore/227-close-223-qc-leftovers-untrue` |
| Owner | kbajpai |
| Updated | 2026-11-28 |

## Where this stands

Branch `chore/227-close-223-qc-leftovers-untrue` cut off `main` at `ca8683f9c24fba677f5f05ecdc2979f5fcf893f1`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/227 — Close the #223 QC leftovers (`/codeo:meta` and the host record) |
| State | open · labels `priority: low` |
| Branch | `chore/227-close-223-qc-leftovers-untrue` off `main` at `ca8683f` |
| Board | Ready → In progress |

**Problem.** The non-blocking findings `/codeo:qc` and `/codeo:implement` left on #223 have no issue. Two make `/codeo:meta` print untrue lines (F18, F20); the rest are wrong-looking facts on unusual hosts, doc and comment slips, and test gaps. All are fixed or ruled out in one pull request.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `/codeo:meta` on a record with `after_creation=yes` prints a heading and footer that say it was recorded after the container was created; a test covers it.
- [ ] A host with `nmcli` and no active Wi-Fi network, and a macOS "not associated" reply, each record a true reason; a test covers each.
- [ ] A public address, a `172.18.x` bridge address and a WSL1 host are not recorded as a LAN IP or as WSL2 without a caveat; a test covers each.
- [ ] `meta.sh`'s advice and "not a container" text are right for an sbx sandbox and for a VS Code container whose placeholder write failed.
- [ ] A test runs a real `codeo-host.sh capture` into `meta.sh` and passes.
- [ ] The role-guard comment, `containers.sh` header and `docs/skills.md` statements listed above match the code.
- [ ] Each finding listed above is fixed or recorded as accepted in the pull request description, including the real-Mac check.
- [ ] `bash tests/readme.test.sh` and `bash tests/run.sh` pass.

**Out of scope.** Container ownership and naming (#199), the #207 and #217 leftovers (#226), CI flakes (#220); refreshing or live-querying the host record, a public IP lookup, and using the record anywhere but `/codeo:meta`.

**Open at intake.** None.

## Log

- 2026-11-28 — initialized: branch chore/227-close-223-qc-leftovers-untrue off main at ca8683f9c24fba677f5f05ecdc2979f5fcf893f1 · cost: unavailable
