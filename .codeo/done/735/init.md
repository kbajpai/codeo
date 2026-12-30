# Issue #735 — init

| | |
|---|---|
| Issue | [#735](https://github.com/kbajpai/codeo/issues/735) |
| Branch | `docs/735-docs-complete-doctor-warning-rows` |
| Owner | `kbajpai` |
| Base | `main` at `8443b60dcc5d6e584153c216af8453a624e1eb38` |
| Updated | 2026-12-30 |

## Where this stands

Branch `docs/735-docs-complete-doctor-warning-rows` cut off `main` at `8443b60dcc5d6e584153c216af8453a624e1eb38`. Next: `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2026-12-30 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/735 — docs: complete the doctor warning rows and two related statements |
| State | open · labels `documentation`, `priority: low` |
| Branch | `docs/735-docs-complete-doctor-warning-rows` off `main` at `8443b60dcc5d6e584153c216af8453a624e1eb38` |
| Board | Ready → In progress |

**Problem.** Three statements about `/codeo:doctor` and test isolation are incomplete.
The ⚠️ row list under `## doctor` in `docs/skills.md` omits several rows `scripts/doctor.sh` reports as unverified.
The **plugin-allow** entry in `docs/troubleshooting.md` does not cover a timed-out or unanswered default-branch lookup.
`CONTRIBUTING.md` overstates the test SSH guard, which covers SSH started by `git`, not a direct `ssh` call.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] The ⚠️ list in `docs/skills.md` names every row `scripts/doctor.sh` can report as unverified.
- [ ] The **plugin-allow** entry in `docs/troubleshooting.md` covers the timed-out or unanswered lookup.
- [ ] The sentence in `CONTRIBUTING.md` says the guard covers SSH started by `git`.
- [ ] The existing test suites pass.

**Out of scope.** Changing what `/codeo:doctor` checks or reports. Changing what the test harness blocks.

**Open at intake.** None.

## Log

- 2026-12-30 — initialized: branch docs/735-docs-complete-doctor-warning-rows off main at 8443b60dcc5d6e584153c216af8453a624e1eb38 · cost: codeo 1.14.0 · 1m · sonnet-5-6 57k in + 282k cached / 4k out · time:  · time: model 0m24s · tools 0m01s · network 0m08s · engineer 0m00s · idle 0m00s · wall 0m33s · on unrecorded
