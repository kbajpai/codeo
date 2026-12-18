# Issue #487 — issue

| | |
|---|---|
| Draft | `new-docs-leftovers-from-483.kbajpai` |
| Updated | 2026-12-18 |

## Where this stands

Delegated by `/codeo:triage` run `2026-12-18.kbajpai.5` (Q1+Q2, answered "file it", one combined issue, `docs/release-checklist.md` step 5 prominent, low priority). The engineer's answers fix the shape, so no question is open. Draft waits at the review gate.

## Questions

None.

## Notes

- Proposed title: `Close the documentation leftovers from #483 (release-checklist ruleset step, gate docs, installer and clock lines)`
- Proposed type: none (`issue-types` printed nothing). Proposed labels: `documentation`, `priority: low` (rubric `low`: cleanup nobody is waiting on).
- agy was not asked for.

## Outcome

Filed as #487 (https://github.com/kbajpai/codeo/issues/487), labels `documentation` and `priority: low`.

## Draft body

### Description

Close the documentation leftovers that #483 (the v1.4.0 release and local-gate enablement) recorded but did not fix. One of them has a consequence: `docs/release-checklist.md` step 5 tells the releaser to run `bash scripts/doctor.sh` to check the rulesets, but under this repository's `gate.mode: local` the seven `ruleset` rows print `not checked`, so `bash tools/rulesets.sh check` is the only ruleset check. The rest are pages and one comment that say less than, or something different from, the code. No code behaviour changes.

### Motivation / Context

Found by `/codeo:qc` (round 2, F7 and F8) and listed as "Promises for `/codeo:triage`" in #483's `implement.md`, then collected by `/codeo:triage`. None is covered by an open issue (#476, #461, #407 and #482 were checked and do not name these lines).

### Key Requirements

1. **`docs/release-checklist.md` step 5** must say that under `gate.mode: local` `doctor`'s seven `ruleset` rows read `not checked`, and that `bash tools/rulesets.sh check` is then the only ruleset check, so the releaser does not take a `doctor` exit 0 as proof.
2. **`CONTRIBUTING.md`, the `flock`/`setsid` sentence (F7):** say that every macOS host checkout of this repository gets `fail gate` from `doctor` (stock macOS has neither command; `scripts/doctor.sh:902-910`), and that the list of commands whose absence fails it is longer than `flock` and `setsid` (`git`, `gh`, `jq`, and `tar` with the Mac gate on).
3. **`CONTRIBUTING.md`, the `ssh` probe sentence:** say that `doctor` probes the Mac host over `ssh` only when `macMode` is not `off`.
4. **`docs/gate.md` "Four things have not been run" (F8):** bring it up to date with what #483 Part 2 actually ran on real hardware (`--no-merge` and its proof comment, a pull request merged through the gate). Check against what Part 2 proved before editing; leave a thing in the list if it was not run.
5. **`docs/installing.md`:** document the two `install.sh` messages it omits: the replaced-launcher line printed after `--replace-command`, and the part-way failure line.
6. **`docs/setting-up.md` and `.devcontainer/README.md`:** say that the `triage`, `cleanup` and `issue` overlays need the home-sync sentence copied by hand.
7. **`usage.sh`:** document the `usage.sh: the agy runs could not be read` line where the other `usage.sh` lines are documented.
8. **`scripts/clock.sh:5`:** the header comment says `ISO-8601 UTC`; make it say what the script accepts.
9. **`docs/clock.md`:** name the `±HHMM` offset that `lib/epoch.jq` also accepts, next to `±HH:MM`.

### Acceptance Criteria
- [ ] `docs/release-checklist.md` step 5 states that `doctor` skips the ruleset checks under `gate.mode: local` and that `bash tools/rulesets.sh check` is the only ruleset check.
- [ ] `CONTRIBUTING.md` says a macOS host checkout fails `doctor`'s `gate` row, names every command whose absence fails it, and says the `ssh` probe runs only when `macMode` is not `off`.
- [ ] `docs/gate.md` lists as "not run" only what Part 2 of #483 did not run.
- [ ] `docs/installing.md` documents both `install.sh` messages; `docs/setting-up.md` and `.devcontainer/README.md` carry the overlay home-sync pointer; the `usage.sh` agy-runs line is documented.
- [ ] `scripts/clock.sh:5` and `docs/clock.md` agree with `lib/epoch.jq` on the accepted offset forms.
- [ ] Every added sentence was checked against the script it describes, and `tests/run.sh` shows no new failure.

### Out of Scope

- Any change to what `doctor`, `gate`, `install.sh`, `usage.sh` or `clock.sh` do.
- #476, #482, #461 and #407, which stay as they are.
- The `review.test.sh` case that fails in the container (a harness `rm` wrapper, already dismissed in the ledger).

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `.codeo/done/483/qc.md` round 2, F7 and F8, on `origin/main`.
- `.codeo/done/483/implement.md` `## Notes`, "Promises for `/codeo:triage`" and the parked minors.
- `/codeo:triage` run `2026-12-18.kbajpai.5`, Q1 and Q2.
- Related, not covering: #476, #482, #461, #407.
