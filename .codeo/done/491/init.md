# Issue #491 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/491 |
| Branch | `fix/491-check-ruleset-claims-under-gate` |
| Owner | kbajpai |
| Updated | 2026-12-20 |

## Where this stands

Branch `fix/491-check-ruleset-claims-under-gate` cut off `main` at `408712eb242449959c6a344776155dff91b38a4f`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-20 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/491 — Check ruleset-claims under gate.mode local and fix the plugin-pin miss on a direct doctor run |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/491-check-ruleset-claims-under-gate` off `main` at `408712e` |
| Board | Ready → In progress |

**Problem.** Two gaps in `scripts/doctor.sh` that #487's plan promised to triage. (1) Under `gate.mode: local`, `doctor` prints `ruleset` and the six `ruleset-*` rows as `ok … not checked, gate.mode is local`, and `tools/rulesets.sh check` has no claims check, so a branch ruleset blocking `codeo-claim/**` or `codeo-live/**` goes unnoticed on a local project, although `ruleset-claims` still matters there. (2) The `plugin-pin` row can miss an older installed plugin when `doctor` is run directly as `bash scripts/doctor.sh` from a `codeo` checkout, though `/codeo:doctor` catches it. The cause of the second gap is not shown and was not reproduced for the issue.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With `gate.mode: local` and a live branch ruleset blocking `codeo-claim/**`, `doctor` prints `fail ruleset-claims` and exits non-zero.
- [ ] With `gate.mode: local` and no such ruleset, `doctor` prints `ok ruleset-claims` with a detail that is not `not checked`.
- [ ] With `gate.mode: local`, `ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches` and `ruleset-tags` are still `ok … not checked, gate.mode is local`.
- [ ] A direct `bash scripts/doctor.sh` from a `codeo` checkout, with an older plugin installed than `plugin.ref` pins, prints the same `plugin-pin` result as `/codeo:doctor`.
- [ ] `docs/` pages that describe the `local`-mode rows (`docs/gate.md`, `docs/release-checklist.md` step 5, `CONTRIBUTING.md`) match the new behaviour.
- [ ] `bash tests/run.sh` shows no new failure.

**Out of scope.** Moving the claim check into `tools/rulesets.sh`, or any other design choice; `/codeo:plan` decides. The documentation wording leftovers from #487 (#490). The `plugin-pin` doc note in #475.

**Open at intake.** The cause of the `plugin-pin` miss on a direct run is not shown; it comes from #487's plan notes and was not reproduced for the issue. `/codeo:plan` reproduces it first.

## Log

- 2026-12-20 — initialized: branch fix/491-check-ruleset-claims-under-gate off main at 408712eb242449959c6a344776155dff91b38a4f · cost: codeo 1.4.0 · 0m · sonnet-5-5 20k in + 116k cached / 449 out · time: model 0m03s · tools 0m00s · network 0m20s · engineer 0m00s · idle 0m00s · wall 0m23s · on linux-x86_64
