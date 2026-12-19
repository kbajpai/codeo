# Issue #487 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/487 |
| Branch | `docs/487-close-documentation-leftovers-483-release` |
| Owner | kbajpai |
| Updated | 2026-12-18 |

## Where this stands

Branch `docs/487-close-documentation-leftovers-483-release` cut off `main` at `814a0f61968202ec63f21c419274f4918c8b7b13`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-18 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/487 — Close the documentation leftovers from #483 (release-checklist ruleset step, gate docs, installer and clock lines) |
| State | open · labels `documentation`, `priority: low` |
| Branch | `docs/487-close-documentation-leftovers-483-release` off `main` at `814a0f6` |
| Board | Ready → In progress |

**Problem.** #483 (the v1.4.0 release and local-gate enablement) recorded documentation leftovers it did not fix. `docs/release-checklist.md` step 5 tells the releaser to run `bash scripts/doctor.sh` to check the rulesets, but under `gate.mode: local` the seven `ruleset` rows print `not checked`, so `bash tools/rulesets.sh check` is the only ruleset check. Eight more pages or comments say less than, or something different from, the code (CONTRIBUTING.md, docs/gate.md, docs/installing.md, docs/setting-up.md, .devcontainer/README.md, the usage.sh agy line, scripts/clock.sh:5, docs/clock.md). No code behaviour changes.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `docs/release-checklist.md` step 5 states that `doctor` skips the ruleset checks under `gate.mode: local`, that `bash tools/rulesets.sh check` is then the only ruleset check (and does not run `ruleset-claims`), and stays consistent with F7 on macOS host checkouts.
- [ ] `CONTRIBUTING.md` says a macOS host checkout fails `doctor`'s `gate` row, names every command whose absence fails it (`flock`, `setsid`, `git`, `gh`, `jq`, `shellcheck`, and `tar` when `macMode` is not `off`), and says the `ssh` probe runs only when `macMode` is not `off`.
- [ ] `docs/gate.md` reflects that `--no-merge` (with its proof comment) and `gate.macHost` from `.codeo/config.json` have been run on real hardware, and lists as "not run" only what Part 2 of #483 did not run (a pull request merged through the gate, and `codeo gate watch`).
- [ ] `docs/installing.md` documents both `install.sh` messages (`install.sh:774` and `install.sh:785`); `docs/setting-up.md` and `.devcontainer/README.md` carry the overlay home-sync pointer; the `usage.sh` agy-runs stderr line (`scripts/usage.sh:72`) is documented.
- [ ] `scripts/clock.sh`, `docs/clock.md`, and sibling comments (`lib/epoch.jq:2`, `lib/clock.jq:29`, `scripts/usage.sh:11`) agree with `lib/epoch.jq:7` on the accepted ISO-8601 offset forms (`Z`, `±HH:MM`, `±HHMM`).
- [ ] Every added sentence was checked against the script it describes, and `tests/run.sh` shows no new failure.

**Out of scope.** Any change to what `doctor`, `gate`, `install.sh`, `usage.sh` or `clock.sh` do; #476, #482, #461 and #407, which stay as they are; the container-only `review.test.sh` failure (a harness `rm` wrapper, already dismissed in the ledger).

**Open at intake.** The issue leaves nothing open. `docs/gate.md` "Four things have not been run" must be checked against what #483 Part 2 actually ran before it is edited.

## Log

- 2026-12-18 — initialized: branch docs/487-close-documentation-leftovers-483-release off main at 814a0f61968202ec63f21c419274f4918c8b7b13 · cost: codeo 1.4.0 · 1m · sonnet-5-5 25k in + 796k cached / 3k out · time: model 0m21s · tools 0m10s · network 0m06s · engineer 0m00s · idle 0m00s · wall 0m37s · on linux-x86_64
